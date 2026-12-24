local Hop = {}

local SEARCH_TIMEOUT = 8
local TELEPORT_TIMEOUT = 10
local RETRY_DELAY = 0.35
local REFRESH_DELAY = 1
local RETRY_SERVER_AFTER = 18
local PLUS_VISIT_COOLDOWN = 90
local MAX_RECENT_PLUS_SERVERS = 24

function Hop.normalizeCount(value, fallback)
    local number = tonumber(value)
    if not number or not (number > -math.huge and number < math.huge) then number = fallback end
    return math.clamp(math.floor(number), 0, 100)
end

local function rememberPlusServer(previous, currentId, now)
    local recent = {{id = currentId, seenAt = now}}
    if type(previous) ~= "table" then return recent end
    for _, entry in ipairs(previous) do
        if #recent >= MAX_RECENT_PLUS_SERVERS then break end
        if type(entry) == "table" and type(entry.id) == "string" and entry.id ~= "" and entry.id ~= currentId
            and type(entry.seenAt) == "number" and entry.seenAt <= now and now - entry.seenAt < PLUS_VISIT_COOLDOWN then
            table.insert(recent, {id = entry.id, seenAt = entry.seenAt})
        end
    end
    return recent
end

function Hop.new(deps)
    local active = false
    local cancelled = false
    local requestedJob
    local failed = false
    local pendingRejoin
    local status = deps.status

    local function pickServer(candidates, tried, request, recentUntil, now)
        local best
        local minimum = math.max(request.minimum, request.plusTarget)
        local currentTime = os.time()
        for _, candidate in pairs(candidates) do
            local record = candidate.record
            local id = record.id
            local population = tonumber(record.playing)
            local capacity = tonumber(record.maxPlayers)
            if id == "" or id == request.fromJob or (tried[id] and tried[id] > now)
                or not population or not capacity or not (population < capacity)
                or not (population >= minimum and population <= request.maximum) then continue end
            if request.plusTarget > 0 and (recentUntil[id] or 0) > currentTime then continue end
            if not best or population > best.playing or (population == best.playing and id < best.id) then
                best = {id = id, playing = population, capacity = capacity}
            end
        end
        return best
    end

    local function getRequest(reason)
        local request = deps.options()
        request.reason = reason
        request.minimum = Hop.normalizeCount(request.minimum, 23)
        request.maximum = Hop.normalizeCount(request.maximum, 24)
        request.plusTarget = Hop.normalizeCount(request.plusTarget, 0)
        return request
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

    local function run(reason, previousPlusServers)
        local recentPlusServers = rememberPlusServer(previousPlusServers, deps.options().fromJob, os.time())
        local recentUntil = {}
        for _, entry in ipairs(recentPlusServers) do recentUntil[entry.id] = entry.seenAt + PLUS_VISIT_COOLDOWN end
        local tried = {}
        local placeId
        local cursor
        local candidates = {}
        local attempt = 0
        local failedPages = 0
        while not cancelled and not pendingRejoin do
            local request = getRequest(reason)
            if reason == "plus-hop" and request.plusTarget == 0 then return true end
            if request.minimum > request.maximum then
                status("Min players must be at most max players.")
                task.wait(REFRESH_DELAY)
                continue
            end
            if request.plusTarget > request.maximum then
                status("Plus members target exceeds max players.")
                task.wait(REFRESH_DELAY)
                continue
            end
            if placeId ~= request.placeId then
                placeId = request.placeId
                cursor = nil
                failedPages = 0
                table.clear(tried)
                table.clear(candidates)
            end
            attempt += 1
            local label = request.plusTarget > 0 and "Plus Hop" or "Search"
            status(("%s %d · %d–%d players"):format(label, attempt, request.minimum, request.maximum))
            local response = requestPage(placeId, cursor)
            if cancelled or pendingRejoin then return end
            request = getRequest(reason)
            if reason == "plus-hop" and request.plusTarget == 0 then return true end
            if placeId ~= request.placeId or request.minimum > request.maximum or request.plusTarget > request.maximum then
                continue
            end
            local now = os.clock()
            for id, retryAt in pairs(tried) do
                if retryAt <= now then tried[id] = nil end
            end
            for id, entry in pairs(candidates) do
                if entry.expiresAt <= now then candidates[id] = nil end
            end
            if type(response) == "table" and type(response.data) == "table" then
                failedPages = 0
                for _, candidate in ipairs(response.data) do
                    if type(candidate) == "table" and type(candidate.id) == "string" then
                        candidates[candidate.id] = {record = candidate, expiresAt = now + RETRY_SERVER_AFTER}
                    end
                end
                cursor = type(response.nextPageCursor) == "string" and response.nextPageCursor ~= ""
                    and response.nextPageCursor or nil
            else
                failedPages += 1
                if failedPages >= 2 then cursor = nil end
            end

            local selected = pickServer(candidates, tried, request, recentUntil, now)
            if selected then
                if request.plusTarget > 0 then
                    request.recentPlusServers = rememberPlusServer(recentPlusServers, request.fromJob, os.time())
                end
                status(("Joining %d/%d players · attempt %d"):format(selected.playing, selected.capacity, attempt))
                teleport(request, selected.id)
                if cancelled or pendingRejoin then return end
                tried[selected.id] = os.clock() + RETRY_SERVER_AFTER
                status("Trying another server…")
            elseif failedPages > 0 then
                local delay = math.min(20, 2 ^ math.min(failedPages, 5))
                status(("Server list unavailable · retrying in %ds…"):format(delay))
                task.wait(delay)
                continue
            elseif not cursor then
                status(("Waiting for a server with %d–%d players…"):format(math.max(request.minimum, request.plusTarget), request.maximum))
            end
            task.wait(selected and RETRY_DELAY or (cursor and RETRY_DELAY or REFRESH_DELAY))
        end
    end

    local function start(reason, previousPlusServers)
        if active or cancelled then return false end
        active = true
        task.defer(function()
            while not cancelled do
                if pendingRejoin then
                    local ok, err = pcall(runRejoin, pendingRejoin)
                    requestedJob = nil
                    pendingRejoin = nil
                    if not ok then warn("[PLS DONATE] Rejoin stopped:", err) end
                    if reason == "booth-update" then break end
                else
                    local ok, stopped = pcall(run, reason, previousPlusServers)
                    requestedJob = nil
                    if ok and stopped then break end
                    if not ok then
                        warn("[PLS DONATE] Retrying server search:", stopped)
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

