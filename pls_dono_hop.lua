local Hop = {}

local SEARCH_TIMEOUT = 8
local TELEPORT_TIMEOUT = 10
local RETRY_DELAY = 0.35
local REFRESH_DELAY = 1
local RETRY_SERVER_AFTER = 18
local RANGE_GRACE = 10

local function boundPlayers(value, fallback)
    local number = tonumber(value)
    if not number or number ~= number then number = fallback end
    return math.clamp(math.floor(number), 0, 100)
end

function Hop.new(deps)
    local active = false
    local cancelled = false
    local requestedJob
    local failed = false
    local pendingRejoin
    local status = deps.status

    local function matchingServers(data, tried, currentJob, minimum, maximum, premiumTarget, localIsPremium)
        local preferred, available = {}, {}
        for _, record in ipairs(data) do
            if type(record) ~= "table" then continue end
            local id = record.id
            local population = tonumber(record.playing)
            local capacity = tonumber(record.maxPlayers)
            if type(id) ~= "string" or id == "" or id == currentJob or (tried[id] and tried[id] > os.clock())
                or not population or not capacity or population < 0 or population >= capacity then continue end

            local server = {id = id, playing = population, capacity = capacity}
            table.insert(available, server)
            if population >= minimum and population <= maximum then
                local premiumCount = tonumber(record.premiumPlayers or record.premium or record.plusPlayers
                    or record.plusMembers or record.premiumMembers or record.memberCount) or 0
                if localIsPremium then premiumCount = math.max(0, premiumCount - 1) end
                server.premiumMatch = premiumCount >= premiumTarget
                table.insert(preferred, server)
            end
        end
        table.sort(preferred, function(a, b)
            if a.premiumMatch ~= b.premiumMatch then return a.premiumMatch end
            if a.playing ~= b.playing then return a.playing > b.playing end
            return a.id < b.id
        end)
        table.sort(available, function(a, b)
            if a.playing ~= b.playing then return a.playing > b.playing end
            return a.id < b.id
        end)
        return preferred, available
    end

    local function requestPage(place, cursor)
        local done, result
        local requestThread = task.spawn(function()
            local ok, data = pcall(deps.fetch, place, cursor)
            if ok then result = data end
            done = true
        end)
        local deadline = os.clock() + SEARCH_TIMEOUT
        while not cancelled and not pendingRejoin and not done and os.clock() < deadline do task.wait(0.1) end
        if not done then pcall(task.cancel, requestThread) end
        return result
    end

    local function teleport(request, serverId)
        requestedJob = {placeId = request.placeId, serverId = serverId}
        failed = false
        local ok, result = pcall(deps.join, request, serverId)
        if ok and result ~= false then
            local deadline = os.clock() + TELEPORT_TIMEOUT
            while not cancelled and not failed and os.clock() < deadline do task.wait(0.1) end
        end
        requestedJob = nil
    end

    local function runRejoin(request)
        for _ = 1, 3 do
            if cancelled then return end
            status("Rejoining…", "rejoin")
            teleport(request, request.fromJob)
            if not cancelled then task.wait(RETRY_DELAY) end
        end
        if not cancelled then
            status("Couldn't rejoin this server.")
            task.wait(3)
        end
    end

    local function run(request)
        local start = os.clock()
        local tried = {}
        local cursor
        local candidates = {}
        local attempt = 0
        while not cancelled and not pendingRejoin do
            attempt += 1
            status(("Search %d · %d–%d players"):format(attempt, request.minimum, request.maximum))
            local response = requestPage(request.placeId, cursor)
            if cancelled or pendingRejoin then return end
            local now = os.clock()
            for id, retryAt in pairs(tried) do
                if retryAt <= now then tried[id] = nil end
            end
            for id, entry in pairs(candidates) do
                if entry.expiresAt <= now then candidates[id] = nil end
            end
            if type(response) == "table" and type(response.data) == "table" then
                for _, candidate in ipairs(response.data) do
                    if type(candidate) == "table" and type(candidate.id) == "string" then
                        candidates[candidate.id] = {record = candidate, expiresAt = now + RETRY_SERVER_AFTER}
                    end
                end
                cursor = type(response.nextPageCursor) == "string" and response.nextPageCursor ~= ""
                    and response.nextPageCursor or nil
            else
                cursor = nil
            end

            local knownServers = {}
            for _, candidate in pairs(candidates) do table.insert(knownServers, candidate.record) end
            local preferred, available = matchingServers(knownServers, tried, request.fromJob, request.minimum,
                request.maximum, request.premiumTarget, request.localIsPremium)
            local selected = preferred[1]
            if not selected and os.clock() - start >= RANGE_GRACE then selected = available[1] end
            if selected then
                status(("Joining %d/%d players · attempt %d"):format(selected.playing, selected.capacity, attempt))
                teleport(request, selected.id)
                if cancelled or pendingRejoin then return end
                tried[selected.id] = os.clock() + RETRY_SERVER_AFTER
                status("Trying another server…")
            end
            task.wait(selected and RETRY_DELAY or (cursor and RETRY_DELAY or REFRESH_DELAY))
        end
    end

    local function start(reason)
        if active or cancelled then return false end
        local request = deps.options()
        request.reason = reason
        request.minimum = boundPlayers(request.minimum, 13)
        request.maximum = math.max(request.minimum, boundPlayers(request.maximum, 24))
        request.premiumTarget = math.max(0, tonumber(request.premiumTarget) or 0)
        active = true
        task.defer(function()
            while not cancelled do
                if pendingRejoin then
                    local ok, err = pcall(runRejoin, pendingRejoin)
                    requestedJob = nil
                    pendingRejoin = nil
                    if not ok then warn("[PLS DONATE] Rejoin stopped:", err) end
                    if request.reason == "booth-update" then break end
                else
                    local ok, err = pcall(run, request)
                    requestedJob = nil
                    if not ok then
                        warn("[PLS DONATE] Retrying server search:", err)
                        task.wait(REFRESH_DELAY)
                    end
                end
            end
            active = false
            if not cancelled then status(nil) end
        end)
        return true
    end

    local function onFailure(placeId, serverId)
        if not requestedJob or (placeId and placeId ~= requestedJob.placeId) then return end
        if serverId and serverId ~= "" and serverId ~= requestedJob.serverId then return end
        failed = true
    end

    local function rejoin(placeId, serverId)
        if cancelled or pendingRejoin or serverId == "" then return false end
        pendingRejoin = {placeId = placeId, fromJob = serverId, rejoin = true}
        status("Rejoining…", "rejoin")
        if not active then start("booth-update") end
        return true
    end

    return {start = start, rejoin = rejoin, onFailure = onFailure, stop = function() cancelled = true end}
end

function Hop.takeArrival(data, userId, placeId, jobId, now)
    local info = type(data) == "table" and data.plsDonoHop
    if type(info) ~= "table" or info.userId ~= userId or info.placeId ~= placeId
        or info.serverId ~= jobId or jobId == "" or type(info.fromJob) ~= "string"
        or info.fromJob == "" or info.fromJob == jobId then return nil end
    local sentAt = tonumber(info.sentAt)
    if not sentAt or sentAt > now + 30 or now - sentAt > 900 then return nil end
    return info
end

return Hop

