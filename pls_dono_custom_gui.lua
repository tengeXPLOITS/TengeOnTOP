local bundledModules, bundledAutoexecSource = ...

repeat
    task.wait()
until game:IsLoaded()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    return
end

local SharedEnv = (type(getgenv) == "function" and getgenv()) or _G
local function cloneRef(v)
    if type(cloneref) == "function" then
        return cloneref(v)
    end
    return v
end

local function resolveGuiParent()
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
    if playerGui then
        return playerGui
    end

    local ok, coreGui = pcall(function()
        return cloneRef(game:GetService("CoreGui"))
    end)
    if ok and coreGui then
        return coreGui
    end

    return nil
end

local GuiParent = resolveGuiParent()
if not GuiParent then
    return
end

if GuiParent:FindFirstChild("PlsDonoLoading") or (SharedEnv.PLS_DONO_CUSTOM_GUI_LOADED and GuiParent:FindFirstChild("PlsDonoCustomGui")) then
    return
end

-- Recover gracefully if a previous run crashed before creating the UI.
SharedEnv.PLS_DONO_CUSTOM_GUI_LOADED = nil
SharedEnv.PLS_DONO_CUSTOM_GUI_LOADED = true

local startupGui = Instance.new("ScreenGui")
startupGui.Name = "PlsDonoLoading"
startupGui.IgnoreGuiInset = true
startupGui.ResetOnSpawn = false
startupGui.DisplayOrder = 55

local loadingCard = Instance.new("CanvasGroup")
loadingCard.Name = "LoadingCard"
loadingCard.AnchorPoint = Vector2.new(0.5, 0.5)
loadingCard.Position = UDim2.fromScale(0.5, 0.5)
loadingCard.Size = UDim2.fromOffset(150, 150)
loadingCard.BackgroundColor3 = Color3.fromRGB(29, 29, 29)
loadingCard.Parent = startupGui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 17)
corner.Parent = loadingCard
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(140, 140, 140)
stroke.Parent = loadingCard
local loadingText = Instance.new("TextLabel")
loadingText.Name = "LoadingTitle"
loadingText.BackgroundTransparency = 1
loadingText.Size = UDim2.fromScale(1, 1)
loadingText.TextColor3 = Color3.fromRGB(248, 248, 248)
loadingText.Font = Enum.Font.BuilderSansBold
loadingText.TextSize = 19
loadingText.Text = "PLS DONATE 💸"
loadingText.Parent = loadingCard
startupGui.Parent = GuiParent

local function startupFailed(detail)
    warn("[PLS DONATE] Could not start:", detail)
    loadingText.Text = "Could not load.\nTry again."
    loadingText.TextSize = 15
    SharedEnv.PLS_DONO_CUSTOM_GUI_LOADED = nil
    task.delay(3, function() startupGui:Destroy() end)
end

local DEFAULT_PLS_DONATE_PLACE_ID = 8737602449
local VC_PLS_DONATE_PLACE_ID = 8943844393
local EXTRA_PLS_DONATE_PLACE_ID = 127213917680436
local ADDITIONAL_PLS_DONATE_PLACE_ID = 18852429314

local DEFAULT_AUTOEXEC_URL = "https://raw.githubusercontent.com/tengeXPLOITS/TengeOnTOP/refs/heads/main/pls_dono_custom_gui.lua"
local DEFAULT_CONFIG_MODULE_URL = "https://raw.githubusercontent.com/tengeXPLOITS/TengeOnTOP/refs/heads/main/config.lua"

if type(SharedEnv.PLS_DONO_AUTOEXEC_URL) ~= "string" or SharedEnv.PLS_DONO_AUTOEXEC_URL == "" then
    SharedEnv.PLS_DONO_AUTOEXEC_URL = DEFAULT_AUTOEXEC_URL
end
if type(bundledAutoexecSource) == "string" then
    SharedEnv.PLS_DONO_AUTOEXEC_SOURCE = bundledAutoexecSource
elseif type(SharedEnv.PLS_DONO_AUTOEXEC_SOURCE) ~= "string" or SharedEnv.PLS_DONO_AUTOEXEC_SOURCE == "" then
    SharedEnv.PLS_DONO_AUTOEXEC_SOURCE = "loadstring(game:HttpGet('" .. SharedEnv.PLS_DONO_AUTOEXEC_URL .. "'))()"
end
if type(SharedEnv.PLS_DONO_CONFIG_URL) ~= "string" or SharedEnv.PLS_DONO_CONFIG_URL == "" then
    SharedEnv.PLS_DONO_CONFIG_URL = DEFAULT_CONFIG_MODULE_URL
end

local function loadModule(fileName, inlineSource, url)
    local source = type(bundledModules) == "table" and bundledModules[fileName] or inlineSource
    if not source and type(readfile) == "function" then
        local readOk, localSource = pcall(readfile, fileName)
        if readOk and type(localSource) == "string" and localSource ~= "" then source = localSource end
    end
    if not source then
        source = game:HttpGet(url or DEFAULT_CONFIG_MODULE_URL:gsub("config%.lua$", fileName))
    end
    local chunk, compileError = loadstring(source, "@" .. fileName)
    assert(chunk, compileError)
    return chunk()
end

local TextChatService = game:GetService("TextChatService")
local CONFIG_MODULE_URL = SharedEnv.PLS_DONO_CONFIG_URL or DEFAULT_CONFIG_MODULE_URL
local configModuleOk, ConfigModule = pcall(function()
    local override = SharedEnv.PLS_DONO_CONFIG_SOURCE
    if type(override) ~= "string" or override == "" then override = nil end
    local module = loadModule("config.lua", override, CONFIG_MODULE_URL)
    assert(type(module) == "table" and type(module.defaults) == "table" and type(module.create) == "function" and type(module.emoteOptions) == "table", "config module has an invalid interface")
    return module
end)
if not configModuleOk then
    startupFailed(ConfigModule)
    return
end

local uiOk, UIModule = pcall(loadModule, "pls_dono_ui.lua")
local hopOk, HopModule = pcall(loadModule, "pls_dono_hop.lua")
if not uiOk or type(UIModule) ~= "table" or type(UIModule.create) ~= "function" then
    startupFailed(UIModule)
    return
end
if not hopOk or type(HopModule) ~= "table" or type(HopModule.new) ~= "function"
    or type(HopModule.normalizeCount) ~= "function" then
    startupFailed(hopOk and "pls_dono_hop.lua is out of date. Use the matching module or the standalone build." or HopModule)
    return
end

local notificationTimestamps = {}
local avatarThumbnailCache = {}
local getNearestPlayerInfo
local localized

local function notify(title, text, duration, dedupeKey, cooldown)
    local now = tick()
    if dedupeKey and cooldown then
        local last = notificationTimestamps[dedupeKey] or 0
        if now - last < cooldown then
            return
        end
        notificationTimestamps[dedupeKey] = now
    end

    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = tostring(title or "PLS DONATE"),
            Text = tostring(text or ""),
            Duration = tonumber(duration) or 4,
        })
    end)
end

local function trimText(value)
    return tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function normalizeMessageList(value, fallback)
    local normalized = {}
    if type(value) == "table" then
        for _, entry in ipairs(value) do
            local text = trimText(entry)
            if text ~= "" then
                table.insert(normalized, text)
            end
        end
    end

    if #normalized == 0 and type(fallback) == "table" then
        for _, entry in ipairs(fallback) do
            local text = trimText(entry)
            if text ~= "" then
                table.insert(normalized, text)
            end
        end
    end

    return normalized
end

local sendChatMessage
local serverHopNow
local suppressBoothTextAutoApply = (type(SharedEnv.PLS_DONO_BOOTH_TEXT_SUPPRESS) == "boolean" and SharedEnv.PLS_DONO_BOOTH_TEXT_SUPPRESS) or false

local function queueScriptOnTeleport()
    local queueOnTeleport = (syn and syn.queue_on_teleport)
        or queue_on_teleport
        or queueonteleport
        or (fluxus and fluxus.queue_on_teleport)
    if not queueOnTeleport then
        return false
    end

    local restoreState = [[
        local SharedEnv = (type(getgenv) == "function" and getgenv()) or _G
        if type(SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT) == "table" then
            SharedEnv.plsdonoSettings = SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT
        end
    ]]

    local primarySource
    if type(SharedEnv.PLS_DONO_AUTOEXEC_SOURCE) == "string" and SharedEnv.PLS_DONO_AUTOEXEC_SOURCE ~= "" then
        primarySource = SharedEnv.PLS_DONO_AUTOEXEC_SOURCE
    elseif type(SharedEnv.PLS_DONO_AUTOEXEC_URL) == "string" and SharedEnv.PLS_DONO_AUTOEXEC_URL ~= "" then
        primarySource = "loadstring(game:HttpGet('" .. SharedEnv.PLS_DONO_AUTOEXEC_URL .. "'))()"
    end

    if primarySource then
        return pcall(function()
            queueOnTeleport(restoreState .. "\n" .. primarySource)
        end)
    end

    return false
end

local rejoinAfterUserBoothUpdate
local showHopStatus

local function cleanupWorkspaceCollisionModels()
    local names = {
        "Bench",
        "WaterFountain",
    }

    local lookup = {}
    for _, name in ipairs(names) do
        lookup[name] = true
    end

    for _, descendant in ipairs(Workspace:GetDescendants()) do
        if descendant:IsA("Model") and lookup[descendant.Name] then
            descendant:Destroy()
        end
    end
end

local function watchWorkspaceCollisionModelCleanup()
    Workspace.ChildAdded:Connect(function(child)
        if child:IsA("Model") and (child.Name == "Bench" or child.Name == "WaterFountain") then
            task.delay(0.1, function()
                if child.Parent then
                    child:Destroy()
                end
            end)
        end
    end)
end

local SETTINGS_FILE = "plsdono_custom_settings.json"
local SETTINGS_BACKUP_FILE = "plsdono_custom_settings_backup.json"
local LEGACY_SETTINGS_FILE = "plsdonatesettings.txt"
local LEGACY_SETTINGS_BACKUP_FILE = "plsdonatesettingsbackup.txt"

local defaults = ConfigModule.defaults

local boothFontOptions = {"SciFi"}
do
    local ok, enumItems = pcall(function()
        return Enum.Font:GetEnumItems()
    end)
    if ok and type(enumItems) == "table" and #enumItems > 0 then
        boothFontOptions = {}
        for _, fontItem in ipairs(enumItems) do
            table.insert(boothFontOptions, fontItem.Name)
        end
        table.sort(boothFontOptions)
    end
end

local settings = {}

local function deepCopy(tbl)
    local out = {}
    for k, v in pairs(tbl) do
        if type(v) == "table" then
            out[k] = deepCopy(v)
        else
            out[k] = v
        end
    end
    return out
end

local function mergeDefaults(target, defs)
    for k, v in pairs(defs) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = deepCopy(v)
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            mergeDefaults(target[k], v)
        end
    end
end

local function canUseFiles()
    return type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"
end

local function migrateLegacySettings(data)
    if type(data) ~= "table" then
        return data
    end

    data.hexBox = nil
    return data
end

local function saveSettings()
    SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT = deepCopy(settings)
    SharedEnv.plsdonoSettings = settings

    if not canUseFiles() then
        return
    end

    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(settings)
    end)
    if not ok then
        return
    end

    pcall(function()
        writefile(SETTINGS_FILE, encoded)
        writefile(SETTINGS_BACKUP_FILE, encoded)
        writefile(LEGACY_SETTINGS_FILE, encoded)
        writefile(LEGACY_SETTINGS_BACKUP_FILE, encoded)
    end)
end

local function readSettingsFile(fileName)
    if not canUseFiles() or not isfile(fileName) then
        return nil
    end

    local ok, content = pcall(function()
        return readfile(fileName)
    end)
    if not ok or type(content) ~= "string" or content == "" then
        return nil
    end

    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(content)
    end)
    if not decodeOk or type(data) ~= "table" then
        return nil
    end

    return migrateLegacySettings(data)
end

local function loadSettings()
    settings = deepCopy(defaults)

    if type(SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT) == "table" then
        settings = migrateLegacySettings(deepCopy(SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT))
        mergeDefaults(settings, defaults)
    end

    if not canUseFiles() then
        SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT = deepCopy(settings)
        SharedEnv.plsdonoSettings = settings
        return
    end

    local candidates = {
        SETTINGS_FILE,
        SETTINGS_BACKUP_FILE,
        LEGACY_SETTINGS_FILE,
        LEGACY_SETTINGS_BACKUP_FILE,
    }

    for _, fileName in ipairs(candidates) do
        local data = readSettingsFile(fileName)
        if type(data) == "table" then
            settings = deepCopy(data)
            mergeDefaults(settings, defaults)
            SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT = deepCopy(settings)
            SharedEnv.plsdonoSettings = settings
            saveSettings()
            return
        end
    end

    settings = deepCopy(defaults)
    SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT = deepCopy(settings)
    SharedEnv.plsdonoSettings = settings
    saveSettings()
end

loadSettings()
settings.jumpOnDonation = settings.jumpOnDonation == true
settings.minPlayerCount = HopModule.normalizeCount(settings.minPlayerCount, defaults.minPlayerCount)
settings.maxPlayerCount = HopModule.normalizeCount(settings.maxPlayerCount, defaults.maxPlayerCount)
settings.plusMemberTarget = HopModule.normalizeCount(settings.plusMemberTarget, defaults.plusMemberTarget)
settings.thanksMessage = normalizeMessageList(settings.thanksMessage, defaults.thanksMessage)
settings.begMessage = normalizeMessageList(settings.begMessage, defaults.begMessage)
SharedEnv.PLS_DONO_SETTINGS_SNAPSHOT = deepCopy(settings)
SharedEnv.plsdonoSettings = settings
saveSettings()

local function humanizeLabel(value)
    local text = tostring(value or "")
    text = text:gsub("(%l)(%u)", "%1 %2")
    text = text:gsub("(%d)(%a)", "%1 %2")
    text = text:gsub("(%a)(%d)", "%1 %2")
    text = text:gsub("^tab%w+", function(part)
        return part:match("^tab(.+)$") or part
    end)
    text = text:gsub("^%s+", "")
    text = text:gsub("%s+", " ")
    if text ~= "" then
        text = text:sub(1, 1):upper() .. text:sub(2)
    end
    return text
end

local labelTextMap = {
    webhookTitle = "@%s has gotten tipped %dR$ by %s, check your balance! 🎉",
    serverHopTitle = "@%s serverhopped.",
    donationJump = "1R$ = +1 Jump",
    tabBooth = "Booth",
    tabMain = "Main",
    tabChat = "Chat",
    tabWebhook = "Webhook",
    tabServerHop = "Server Hop",
    boothSection = "Booth Settings",
    mainSection = "Main Settings",
    chatSection = "Chat Settings",
    webhookSection = "Webhook Settings",
    serverSection = "Serverhop Settings",
    textUpdate = "Text Update",
    goalBarColor = "Goal Bar Color",
    goalBarHeader = "Goal Bar Header:",
    goalBarHint = "Use $G here if you want the current goal amount.",
    pasteGoalBar = "Paste Goal Bar",
    customBoothText = "Custom Booth Text:",
    boothTextPlaceholder = "Write the exact booth text here...",
    boothTextTokens = "$C = current | $G = goal | $BAR = goal progress",
    textColors = "Text colors: green, blue, yellow, black, white, red, orange, pink, purple, gray/grey, or #RRGGBB",
    font = "Font",
    update = "Update",
    standingPosition = "Standing Position",
    boothMovementMode = "Booth Move Mode",
    helicopter = "Helicopter On-Donation",
    spin = "1R$= +1 Spin Speed",
        catalogEmote = "Catalog Emote",
        animSpeed = "Anim Speed",
        animSpeedMultiplier = "Anim Speed Multiplier",
        animSpeedPerRobux = "1R$= +1 Anim Speed",
    testDonationAmount = "Test Donation Amount (R$)",
    testDonation = "Test Donation",
    autoThanks = "Auto Thank You",
    thanksDelay = "Thanks Delay (S)",
    thanksMessages = "Thank You Messages",
    autoBeg = "Auto Beg",
    begDelay = "Beg Delay (S)",
    begMessages = "Begging Messages",
    webhookEnabled = "Webhook Enabled",
    webhookUrl = "Webhook URL",
    notifyPerHop = "Notify Per Hop",
    antiAfk = "Anti AFK",
    autoServerHop = "Auto Server Hop",
    serverHopDelay = "Server Hop Delay (Minutes)",
    minPlayers = "Min Players in Server",
    maxPlayers = "Max Players in Server",
    smallServer = "Hop When Server Is Small",
    smallThreshold = "Small Server Threshold",
    plusHop = "Plus Hop",
    plusMemberTarget = "Plus Members Target",
    modEvader = "Mod Evader",
    serverHopNow = "Server Hop Now",
    vcServerHop = "VC Server Hop (All Servers)",
}

localized = function(key, ...)
    local rawKey = tostring(key or "")
    local value = labelTextMap[rawKey]
    if value == nil then
        value = humanizeLabel(rawKey)
        if rawKey:sub(1, 3) == "tab" then
            value = humanizeLabel(rawKey:sub(4))
        end
    end
    if select("#", ...) > 0 then
        return value:format(...)
    end
    return value
end

local boothScanAnchor = Vector3.new(165.161, 0, 311.636)
local claimedBoothSlot
local claimAttemptRunning = false
local findOwnedBoothSlot
local preferredRemoteModule

local function findRemoteModules()
    local modules = {}
    for _, child in ipairs(ReplicatedStorage:GetChildren()) do
        if child:IsA("ModuleScript") and child.Name:find("Remote") then
            local ok, module = pcall(require, child)
            if ok and module and type(module.Event) == "function" then
                table.insert(modules, module)
            end
        end
    end
    return modules
end

local RemoteModules = findRemoteModules()

local function findPreferredRemoteModule()
    for _, module in ipairs(RemoteModules) do
        local ok, remote = pcall(function()
            return module.Event("SetCustomization")
        end)
        if ok and remote and type(remote.FireServer) == "function" then
            return module
        end
    end
    return RemoteModules[1]
end

local function fireSetCustomizationPayload(payload)
    if type(payload) ~= "table" then
        return false
    end

    local tried = false

    if preferredRemoteModule and preferredRemoteModule.Event then
        local ok = pcall(function()
            local event = preferredRemoteModule.Event("SetCustomization")
            if event and type(event.FireServer) == "function" then
                event:FireServer(payload, "booth")
                tried = true
            end
        end)
        if ok and tried then
            return true
        end
    end

    for _, remoteModule in ipairs(RemoteModules or {}) do
        local ok = pcall(function()
            if remoteModule and remoteModule.Event then
                local event = remoteModule.Event("SetCustomization")
                if event and type(event.FireServer) == "function" then
                    event:FireServer(payload, "booth")
                    preferredRemoteModule = remoteModule
                    tried = true
                end
            end
        end)
        if ok and tried then
            return true
        end
    end

    return false
end

preferredRemoteModule = findPreferredRemoteModule()

local function getBoothLocation()
    local worldMapUi = Workspace:FindFirstChild("MapUI")
    if worldMapUi then
        return worldMapUi
    end

    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if not playerGui then
        return nil
    end

    local container = playerGui:FindFirstChild("MapUIContainer")
    if container and container:FindFirstChild("MapUI") then
        return container.MapUI
    end

    return playerGui:FindFirstChild("MapUI")
end

local function boothOwnedByLocalPlayer(ownerText)
    local owner = tostring(ownerText or "")
    return owner:find(LocalPlayer.DisplayName, 1, true) ~= nil or owner:find(LocalPlayer.Name, 1, true) ~= nil
end

local requestServerHop
local updateBoothTextNow

local modUsernames = {
    ["haz3mn"] = true,
    ["zenuux"] = true,
    ["kreekcraft"] = true,
    ["itsmuneeeb"] = true,
    ["p_rrgatory"] = true,
    ["clutchquickly"] = true,
    ["0bid0"] = true,
    ["blastii"] = true,
    ["olix"] = true,
    ["subsical"] = true,
}

local hopCooldownSeconds = 0.35
local lastHopTick = 0
local hopTimerResetTick = tick()
local lastDonationTick = 0
local donationHopBlockSeconds = 1.2

local function parseIdFromTemplate(tmpl)
    if not tmpl then
        return nil
    end
    local id = tostring(tmpl):match("(%d+)")
    return id and tonumber(id) or nil
end

sendChatMessage = function(message)
    local text = tostring(message or "")
    if text == "" then
        return
    end

    local ok, sent = pcall(function()
        if TextChatService then
            local channels = TextChatService:FindFirstChild("TextChannels")
            local general = channels and channels:FindFirstChild("RBXGeneral")
            if general and general.SendAsync then
                general:SendAsync(text)
                return true
            end
        end

        if Players and type(Players.Chat) == "function" then
            Players:Chat(text)
            return true
        end

        return false
    end)

    if ok and sent == true then
        return
    end

    pcall(function()
        if Players and type(Players.Chat) == "function" then
            Players:Chat(text)
        end
    end)
end

local function performHttpRequest(options)
    if syn and syn.request then
        return syn.request(options)
    end
    if request then
        return request(options)
    end
    if http_request then
        return http_request(options)
    end
    return nil
end

local function postWebhookJson(url, payload)
    local webhookUrl = tostring(url or ""):match("%S+")
    if not webhookUrl or webhookUrl == "" then
        return false
    end

    local encodedBody = HttpService:JSONEncode(payload or {})
    local requestOptions = {
        Url = webhookUrl,
        Method = "POST",
        Headers = {
            ["Content-Type"] = "application/json",
            ["User-Agent"] = "PLS-DONATE/1.0",
        },
        Body = encodedBody,
    }

    local ok, result = pcall(function()
        local httpResult = performHttpRequest(requestOptions)
        if httpResult and type(httpResult.StatusCode) == "number" then
            return httpResult
        end

        if type(game.HttpPost) == "function" then
            game:HttpPost(webhookUrl, encodedBody)
            return { StatusCode = 204 }
        end

        return nil
    end)

    if not ok then
        return false
    end

    if not result then
        return false
    end

    local statusCode = tonumber(result.StatusCode) or tonumber(result.statusCode) or 0
    if statusCode >= 200 and statusCode < 300 then
        return true
    end

    if type(result.Body) == "string" and result.Body ~= "" then
        return true
    end

    return statusCode == 0
end

local function httpGetBody(url)
    local body = nil
    local okRequest = pcall(function()
        local response = performHttpRequest({
            Url = url,
            Method = "GET",
            Headers = { ["Content-Type"] = "application/json" },
        })
        if response and type(response.Body) == "string" and response.Body ~= "" then
            body = response.Body
        end
    end)

    if okRequest and body then
        return body
    end

    local okHttpGet, result = pcall(function()
        return game:HttpGet(url)
    end)
    if okHttpGet and type(result) == "string" and result ~= "" then
        return result
    end

    return nil
end

getNearestPlayerInfo = function()
    local myCharacter = LocalPlayer.Character
    local myHumanoid = myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
    local myRoot = myHumanoid and myHumanoid.RootPart
    if not myRoot then
        return {
            name = "Unknown",
            displayName = "Unknown",
            userId = 0,
        }
    end

    local nearestPlayer = nil
    local nearestDistance = math.huge
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LocalPlayer and pl.Character then
            local hum = pl.Character:FindFirstChildOfClass("Humanoid")
            local root = hum and hum.RootPart
            if root then
                local dist = (root.Position - myRoot.Position).Magnitude
                if dist < nearestDistance then
                    nearestDistance = dist
                    nearestPlayer = pl
                end
            end
        end
    end

    if nearestPlayer then
        return {
            name = tostring(nearestPlayer.Name or "Unknown"),
            displayName = tostring(nearestPlayer.DisplayName or nearestPlayer.Name or "Unknown"),
            userId = tonumber(nearestPlayer.UserId) or 0,
        }
    end

    -- Fallback: if no one is near, just pick the first other player in the server
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LocalPlayer then
            return {
                name = tostring(pl.Name or "Unknown"),
                displayName = tostring(pl.DisplayName or pl.Name or "Unknown"),
                userId = tonumber(pl.UserId) or 0,
            }
        end
    end

    return {
        name = "Unknown",
        displayName = "Unknown",
        userId = 0,
    }
end

local function getCurrentRaisedAmount()
    local raised = 0
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if not leaderstats then
        return raised
    end

    local valueObj = leaderstats:FindFirstChild("Raised") or leaderstats:FindFirstChild("Donated")
    if valueObj and type(valueObj.Value) == "number" then
        raised = valueObj.Value
    end
    return raised
end

local function findDetectedModPlayer()
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LocalPlayer then
            local username = tostring(pl.Name or ""):lower()
            if modUsernames[username] then
                return pl
            end
        end
    end

    return nil
end

local function getRobloxAvatarThumbnailUrl(userId, size, isCircular)
    userId = tonumber(userId) or 0
    if userId <= 0 then
        return nil
    end

    local cacheKey = table.concat({tostring(userId), tostring(size or "420x420"), tostring(isCircular == true)}, ":")
    if avatarThumbnailCache[cacheKey] then
        return avatarThumbnailCache[cacheKey]
    end

    local thumbSize = tostring(size or "420x420")
    local circleFlag = isCircular == true and "true" or "false"
    local endpoint = ("https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=%d&size=%s&format=Png&isCircular=%s"):format(
        userId,
        HttpService:UrlEncode(thumbSize),
        circleFlag
    )

    local ok, imageUrl = pcall(function()
        local body = httpGetBody(endpoint)
        if type(body) ~= "string" or body == "" then
            return nil
        end

        local decoded = HttpService:JSONDecode(body)
        local items = decoded and decoded.data
        local firstItem = type(items) == "table" and items[1] or nil
        local resolved = firstItem and firstItem.imageUrl
        if type(resolved) == "string" and resolved ~= "" then
            return resolved
        end
        return nil
    end)

    if ok and imageUrl then
        avatarThumbnailCache[cacheKey] = imageUrl
        return imageUrl
    end

    return nil
end

local function sendDonationWebhook(amount, donorInfo)
    if not settings.webhookToggle then
        return false
    end

    local url = tostring(settings.webhookBox or ""):match("%S+")
    if not url or url == "" then
        return false
    end

    local received = math.max(0, tonumber(amount) or 0)
    local taxed = math.floor((tonumber(amount) or 0) * 0.6)
    local donorName = trimText(donorInfo and donorInfo.name) ~= "" and tostring(donorInfo.name) or "Unknown"
    local donorDisplay = trimText(donorInfo and donorInfo.displayName) ~= "" and tostring(donorInfo.displayName) or donorName
    local donorLabel
    if donorName ~= "Unknown" and donorDisplay ~= donorName then
        donorLabel = donorDisplay .. " (@" .. donorName .. ")"
    elseif donorName ~= "Unknown" then
        donorLabel = "@" .. donorName
    else
        donorLabel = donorDisplay
    end

    return postWebhookJson(url, {
        username = "PLS DONATE",
        embeds = {{
            color = 0x2ECC71,
            title = localized(
                "webhookTitle",
                tostring(LocalPlayer.Name or "Unknown"),
                received,
                donorLabel
            ),
            description = string.format(
                "**%d R$** by **%s**\n- After Tax: %d R$\n- Total Raised: %d R$",
                received,
                donorLabel,
                taxed,
                getCurrentRaisedAmount()
            ),
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        }},
    })
end

local function reportServerHopArrival()
    if SharedEnv.PLS_DONO_LAST_REPORTED_HOP == game.JobId then return end
    SharedEnv.PLS_DONO_LAST_REPORTED_HOP = game.JobId
    if not settings.notifyPerHopToggle then return end
    local url = tostring(settings.webhookBox or ""):match("%S+")
    if not url then return end
    postWebhookJson(url, {
        content = localized("serverHopTitle", LocalPlayer.Name),
        allowed_mentions = { parse = {} },
    })
end

local function resetHopTimer()
    hopTimerResetTick = tick()
end

local function pickRandomMessage(list, fallback)
    if type(list) == "table" and #list > 0 then
        local index = math.random(1, #list)
        return tostring(list[index] or fallback or "")
    end
    return tostring(fallback or "")
end

local function getRaisedStatObject()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats") or LocalPlayer:WaitForChild("leaderstats", 12)
    if not leaderstats then
        return nil
    end
    return leaderstats:FindFirstChild("Raised") or leaderstats:WaitForChild("Raised", 8)
end

local function formatBoothNumber(n)
    local value = tonumber(n) or 0
    if value == 420 or value == 425 then
        value += 10
    end
    if value >= 10000 then
        return string.format("%.1fk", value / 1000)
    elseif value >= 1000 then
        return string.format("%.2fk", value / 1000)
    end
    return tostring(math.floor(value))
end

local function escapeRichTextText(value)
    local text = tostring(value or "")
    text = text:gsub("&", "&amp;")
    text = text:gsub("<", "&lt;")
    text = text:gsub(">", "&gt;")
    text = text:gsub('"', "&quot;")
    text = text:gsub("'", "&apos;")
    return text
end

local function getGoalProgressSnapshot()
    local current = tonumber(getCurrentRaisedAmount()) or 0
    local goal = math.max(250, current + 250)
    local safeGoal = math.max(goal, 1)
    local ratio = math.clamp(current / safeGoal, 0, 1)
    return current, goal, ratio
end

local function getNamedTextColorMap()
    return {
        green = Color3.fromRGB(50, 205, 50),
        blue = Color3.fromRGB(30, 144, 255),
        yellow = Color3.fromRGB(255, 215, 0),
        black = Color3.fromRGB(0, 0, 0),
        white = Color3.fromRGB(255, 255, 255),
        red = Color3.fromRGB(255, 69, 69),
        orange = Color3.fromRGB(255, 140, 0),
        pink = Color3.fromRGB(255, 105, 180),
        purple = Color3.fromRGB(170, 102, 255),
        gray = Color3.fromRGB(145, 145, 150),
        grey = Color3.fromRGB(145, 145, 150),
    }
end

local function color3ToRgbText(color)
    local r = math.floor((color.R * 255) + 0.5)
    local g = math.floor((color.G * 255) + 0.5)
    local b = math.floor((color.B * 255) + 0.5)
    return string.format("rgb(%d,%d,%d)", r, g, b)
end

local function getGoalBarColorName()
    local value = tostring(settings.goalBarColor or "blue"):lower()
    local allowed = {
        green = true,
        blue = true,
        red = true,
        orange = true,
        purple = true,
    }
    if allowed[value] then
        return value
    end
    return "blue"
end

local function buildGoalProgressBar()
    local current, goal, ratio = getGoalProgressSnapshot()
    local totalSegments = 21
    local filledSegments = math.clamp(math.floor((ratio * totalSegments) + 0.5), 0, totalSegments)

    if current > 0 and goal > 0 and filledSegments == 0 then
        filledSegments = 1
    end

    local emptySegments = math.max(0, totalSegments - filledSegments)
    local namedColors = getNamedTextColorMap()
    local filledColor = namedColors[getGoalBarColorName()] or namedColors.blue
    return string.format(
        "<font color=\"%s\" size=\"17\">%s</font><font color=\"rgb(70,70,70)\" size=\"17\">%s</font>",
        color3ToRgbText(filledColor),
        string.rep("|", filledSegments),
        string.rep("|", emptySegments)
    )
end

local function buildBoothText()
    local text = tostring(settings.customBoothText or "")
    local current, goal = getGoalProgressSnapshot()

    text = text:gsub("%$C", formatBoothNumber(current))
    text = text:gsub("%$G", formatBoothNumber(goal))
    text = text:gsub("%$BAR", buildGoalProgressBar())
    text = text:gsub("%$JPR", "1")
    return text
end

local function buildDonationBoothText()
    local reactions = {}
    if settings.spinSet then table.insert(reactions, "the faster I spin") end
    if settings.helicopterEnabled then table.insert(reactions, "the higher I fly") end
    if settings.jumpOnDonation then table.insert(reactions, "the more I jump") end
    if settings.animSpeedPerRobux and settings.catalogEmote ~= "Disabled"
        and table.find(ConfigModule.emoteOptions, settings.catalogEmote) then
        table.insert(reactions, "the faster I dance")
    end

    local message = "the closer I get to my goal"
    if #reactions == 1 then
        message = reactions[1]
    elseif #reactions > 1 then
        local lastReaction = table.remove(reactions)
        message = table.concat(reactions, ", ") .. " and " .. lastReaction
    end
    return '<font color="#32CD32">The more you donate 💸</font><font color="#FFFFFF">'
        .. escapeRichTextText(" ----> " .. message .. "!") .. "</font>"
end

local function buildGoalBarTemplate()
    local current, goal = getGoalProgressSnapshot()
    local raisedText = string.format("Raised: %s / %s", formatBoothNumber(current), formatBoothNumber(goal))
    local headerText = escapeRichTextText(raisedText)

    return table.concat({
        "<font size=\"22\"><b>",
        headerText,
        "</b></font><br/>",
        "<stroke thickness=\"3\" color=\"rgb(0,0,0)\">",
        "$BAR",
        "</stroke>",
    })
end

local function hexToColor3(hex)
    local namedColors = getNamedTextColorMap()
    local rawValue = tostring(hex or "#32CD32"):gsub("^%s+", ""):gsub("%s+$", "")
    local named = namedColors[rawValue:lower()]
    if named then
        return named
    end

    local value = rawValue:gsub("#", "")
    if #value ~= 6 then
        return Color3.fromRGB(50, 205, 50)
    end

    local r = tonumber(value:sub(1, 2), 16)
    local g = tonumber(value:sub(3, 4), 16)
    local b = tonumber(value:sub(5, 6), 16)
    if not r or not g or not b then
        return Color3.fromRGB(50, 205, 50)
    end
    return Color3.fromRGB(r, g, b)
end

updateBoothTextNow = function(forceApply)
    if not forceApply and suppressBoothTextAutoApply then
        return false, "suppressed"
    end

    local text = buildBoothText()
    if text == "" then
        return false, "empty-text"
    end

    local boothLocation = getBoothLocation()
    local boothUiFolder = boothLocation and boothLocation:FindFirstChild("BoothUI")
    if boothUiFolder and not claimedBoothSlot then
        claimedBoothSlot = findOwnedBoothSlot(boothUiFolder)
    end

    local payload = {
        text = text,
        textFont = settings.boothTextLegacy and Enum.Font.Legacy or Enum.Font.BuilderSansExtraBold,
        richText = true,
        strokeColor = Color3.new(0, 0, 0),
        strokeOpacity = 0,
        textColor = hexToColor3("#32CD32"),
        buttonStrokeColor = Color3.new(0, 0, 0),
        buttonTextColor = Color3.new(1, 1, 1),
        buttonColor = Color3.new(98 / 255, 1, 0),
        buttonHoverColor = Color3.new(98 / 255, 1, 0),
        buttonLayout = "",
    }

    local applied = fireSetCustomizationPayload(payload)

    if boothUiFolder and claimedBoothSlot then
        local boothFrame = boothUiFolder:FindFirstChild("BoothUI" .. tostring(claimedBoothSlot))
        if boothFrame then
            for _, desc in ipairs(boothFrame:GetDescendants()) do
                if desc:IsA("TextLabel") then
                    local nameLower = tostring(desc.Name or ""):lower()
                    if nameLower:find("sign", 1, true) or nameLower:find("text", 1, true) then
                        desc.Font = payload.textFont
                        desc.RichText = payload.richText
                        desc.Text = text
                    end
                end
            end
        end
    end

    return applied, applied and "updated" or "local-preview-only"
end

local function choosePlaceId()
    if game.PlaceId == EXTRA_PLS_DONATE_PLACE_ID or game.PlaceId == ADDITIONAL_PLS_DONATE_PLACE_ID then
        return game.PlaceId
    end

    if settings.vcServerHopToggle then
        return VC_PLS_DONATE_PLACE_ID
    end

    return DEFAULT_PLS_DONATE_PLACE_ID
end

local hop = HopModule.new({
    status = function(message, mode)
        if showHopStatus then showHopStatus(message, mode) end
    end,
    options = function()
        return {
            fromJob = game.JobId,
            placeId = choosePlaceId(),
            minimum = settings.minPlayerCount,
            maximum = settings.maxPlayerCount,
            plusTarget = settings.plusHopToggle and settings.plusMemberTarget or 0,
        }
    end,
    fetch = function(placeId, cursor)
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100&excludeFullGames=true"):format(placeId)
        if cursor then url ..= "&cursor=" .. HttpService:UrlEncode(cursor) end
        local body = httpGetBody(url)
        if body then return HttpService:JSONDecode(body) end
    end,
    join = function(job, serverId)
        queueScriptOnTeleport()
        if job.rejoin then
            return TeleportService:TeleportToPlaceInstance(job.placeId, serverId, LocalPlayer)
        end
        return TeleportService:TeleportToPlaceInstance(job.placeId, serverId, LocalPlayer, "", {
            plsDonoHop = {
                fromJob = job.fromJob,
                serverId = serverId,
                placeId = job.placeId,
                userId = LocalPlayer.UserId,
                sentAt = os.time(),
                plusTarget = job.plusTarget > 0 and job.plusTarget or nil,
                recentPlusServers = job.recentPlusServers,
            },
        })
    end,
})
serverHopNow = hop.start

rejoinAfterUserBoothUpdate = function()
    if game.JobId == "" then
        notify("Booth Text", "Rejoining requires a live server.", 4, "booth-rejoin-failed", 1)
        return
    end
    suppressBoothTextAutoApply = true
    if not hop.rejoin(game.PlaceId, game.JobId) then
        notify("Booth Text", "Could not start rejoin.", 4, "booth-rejoin-failed", 1)
    end
end

local teleportFailureConnection = TeleportService.TeleportInitFailed:Connect(function(player, _, _, placeId, options)
    if player ~= LocalPlayer then return end
    hop.onFailure(placeId, options and options.ServerInstanceId)
end)

requestServerHop = function(reason)
    local now = tick()
    local activeCooldown = (reason == "manual-button" or reason == "auto-timer") and 0.2 or hopCooldownSeconds
    if now - lastHopTick < activeCooldown then
        return false
    end
    if now - lastDonationTick < donationHopBlockSeconds then
        return false
    end
    lastHopTick = now
    return serverHopNow(reason)
end

local function checkPlusServer(recentPlusServers)
    local target = settings.plusMemberTarget
    if not settings.plusHopToggle or target <= 0 then return end

    local roster = Players:GetPlayers()
    local ok, count = pcall(function()
        local members = 0
        for _, player in ipairs(roster) do
            if player ~= LocalPlayer and player.HasRobloxSubscription then
                members += 1
            end
        end
        return members
    end)
    if not ok then
        notify("Plus Hop", "Roblox Plus status is unavailable in this client.", 5, "plus-unavailable", 5)
        return
    end
    local otherPlayers = #roster - 1
    local inRange = otherPlayers >= settings.minPlayerCount and otherPlayers <= settings.maxPlayerCount
    if count >= target and inRange then
        notify("Plus Hop", ("Found %d Roblox Plus members. Staying here."):format(count), 4, "plus-match", 3)
        return
    end

    if serverHopNow("plus-hop", recentPlusServers) then
        local message = inRange and ("Found %d of %d Roblox Plus members. Looking for another server."):format(count, target)
            or ("Server population changed. Looking for %d–%d players."):format(settings.minPlayerCount, settings.maxPlayerCount)
        notify("Plus Hop", message, 4, "plus-search", 3)
    end
end

local function handleServerHopArrival()
    local ok, data = pcall(TeleportService.GetLocalPlayerTeleportData, TeleportService)
    if not ok then return end
    local arrival = HopModule.takeArrival(data, LocalPlayer.UserId, game.PlaceId, game.JobId, os.time())
    if not arrival then return end

    if type(arrival.plusTarget) == "number" and arrival.plusTarget > 0 and settings.plusHopToggle then
        task.delay(4, checkPlusServer, arrival.recentPlusServers)
    end
    reportServerHopArrival()
end

findOwnedBoothSlot = function(boothUiFolder)
    if not boothUiFolder then
        return nil
    end

    for _, uiFrame in ipairs(boothUiFolder:GetChildren()) do
        local details = uiFrame:FindFirstChild("Details")
        local ownerLabel = details and details:FindFirstChild("Owner")
        if ownerLabel and boothOwnedByLocalPlayer(ownerLabel.Text) then
            local boothNum = tonumber(uiFrame.Name:match("%d+"))
            if boothNum then
                return boothNum
            end
        end
    end

    return nil
end

local function collectUnclaimedBooths(boothUiFolder, interactionsFolder)
    local unclaimed = {}
    local anchor2D = Vector3.new(boothScanAnchor.X, 0, boothScanAnchor.Z)

    for _, uiFrame in ipairs(boothUiFolder:GetChildren()) do
        local details = uiFrame:FindFirstChild("Details")
        local ownerLabel = details and details:FindFirstChild("Owner")
        if ownerLabel and tostring(ownerLabel.Text):lower() == "unclaimed" then
            local boothNum = tonumber(uiFrame.Name:match("%d+"))
            if boothNum then
                for _, interact in ipairs(interactionsFolder:GetChildren()) do
                    if interact:GetAttribute("BoothSlot") == boothNum then
                        local pos2D = Vector3.new(interact.Position.X, 0, interact.Position.Z)
                        if (pos2D - anchor2D).Magnitude < 92 then
                            table.insert(unclaimed, boothNum)
                            break
                        end
                    end
                end
            end
        end
    end

    return unclaimed
end

local function findBoothPartBySlot(slot)
    local interactions = Workspace:FindFirstChild("BoothInteractions")
    if not interactions then
        return nil
    end

    for _, part in ipairs(interactions:GetChildren()) do
        if part:GetAttribute("BoothSlot") == slot then
            return part
        end
    end

    return nil
end

local function getBoothTargetCFrameForStand(slot, standOverride)
    local boothPart = findBoothPartBySlot(slot)
    if not boothPart then
        return nil, "missing-booth-part"
    end

    local stand = tostring(standOverride or settings.standingPosition or "Front")
    local sideOffset, forwardOffset
    if stand == "Left" then
        sideOffset, forwardOffset = -6, 0
    elseif stand == "Right" then
        sideOffset, forwardOffset = 6, 0
    elseif stand == "Behind" then
        sideOffset, forwardOffset = 0, 6
    else
        sideOffset, forwardOffset = 0, -4
    end
    local targetPos = boothPart.Position
        + boothPart.CFrame.RightVector * sideOffset
        + boothPart.CFrame.LookVector * forwardOffset
        + Vector3.new(0, 2, 0)
    local awayDir = Vector3.new(targetPos.X - boothPart.Position.X, 0, targetPos.Z - boothPart.Position.Z)
    if awayDir.Magnitude < 0.001 then
        awayDir = Vector3.new(-boothPart.CFrame.LookVector.X, 0, -boothPart.CFrame.LookVector.Z)
    end
    awayDir = awayDir.Unit
    return CFrame.new(targetPos, targetPos + awayDir)
end

local function getClaimedBoothTargetCFrame(slot)
    return getBoothTargetCFrameForStand(slot)
end

local function moveToClaimedBooth(slot)
    local targetCF, err = getClaimedBoothTargetCFrame(slot)
    if not targetCF then
        return false, err or "missing-booth-part"
    end

    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not hrp then
        return false, "missing-character"
    end

    humanoid.Sit = false
    humanoid.AutoRotate = true

    local mode = tostring(settings.boothMovementMode or "Teleport")
    if mode == "Walk" then
        local goalPos = targetCF.Position
        local currentPos = hrp.Position
        local distance = (goalPos - currentPos).Magnitude
        if distance <= 2 then
            local lookAt = Vector3.new(goalPos.X, currentPos.Y, goalPos.Z)
            hrp.CFrame = CFrame.new(currentPos, lookAt)
            return true, "walk"
        end

        local lookTarget = Vector3.new(goalPos.X, currentPos.Y, goalPos.Z)
        local direction = (goalPos - currentPos)
        local desiredLook = direction.Magnitude > 0.01 and (currentPos + direction.Unit) or lookTarget
        hrp.CFrame = CFrame.new(currentPos, desiredLook)
        humanoid:MoveTo(goalPos)

        task.spawn(function()
            local deadline = tick() + 2.5
            while tick() < deadline do
                if not hrp or not hrp.Parent or not humanoid or humanoid.Health <= 0 then
                    return
                end
                if humanoid.Sit then
                    humanoid.Sit = false
                end
                local dist = (hrp.Position - goalPos).Magnitude
                if dist <= 1.5 then
                    humanoid:MoveTo(goalPos)
                    return
                end
                humanoid:MoveTo(goalPos)
                task.wait(0.2)
            end
        end)
        return true, "walk"
    end

    hrp.CFrame = targetCF
    task.delay(0.15, function()
        if hrp and hrp.Parent then
            hrp.CFrame = targetCF
        end
    end)
    return true, "teleport"
end

local function claimBoothNow()
    if claimAttemptRunning then
        return false, "claim-in-progress"
    end

    claimAttemptRunning = true

    local success, result, extra = pcall(function()
        if not RemoteModules or #RemoteModules == 0 then
            return false, "missing-remotes"
        end

        local boothLocation = getBoothLocation()
        if not boothLocation then
            return false, "missing-mapui"
        end

        local boothUiFolder = boothLocation:FindFirstChild("BoothUI") or boothLocation:WaitForChild("BoothUI", 5)
        local interactionsFolder = Workspace:FindFirstChild("BoothInteractions") or Workspace:WaitForChild("BoothInteractions", 5)
        if not boothUiFolder or not interactionsFolder then
            return false, "missing-booth-data"
        end

        local alreadyOwned = findOwnedBoothSlot(boothUiFolder)
        if alreadyOwned then
            claimedBoothSlot = alreadyOwned
            return true, alreadyOwned
        end

        local candidates = collectUnclaimedBooths(boothUiFolder, interactionsFolder)
        if #candidates == 0 then
            local ownedAfterScan = findOwnedBoothSlot(boothUiFolder)
            if ownedAfterScan then
                claimedBoothSlot = ownedAfterScan
                return true, ownedAfterScan
            end
            return false, "no-unclaimed-booths"
        end

        for _, slot in ipairs(candidates) do
            for _, remoteModule in ipairs(RemoteModules) do
                pcall(function()
                    remoteModule.Event("ClaimBooth"):InvokeServer(slot)
                end)
            end

            local claimedFrame = boothUiFolder:FindFirstChild("BoothUI" .. slot)
            if claimedFrame and claimedFrame:FindFirstChild("Details") and claimedFrame.Details:FindFirstChild("Owner") then
                if boothOwnedByLocalPlayer(claimedFrame.Details.Owner.Text) then
                    claimedBoothSlot = slot
                    return true, slot
                end
            end

            task.wait(1)

            claimedFrame = boothUiFolder:FindFirstChild("BoothUI" .. slot)
            if claimedFrame and claimedFrame:FindFirstChild("Details") and claimedFrame.Details:FindFirstChild("Owner") then
                if boothOwnedByLocalPlayer(claimedFrame.Details.Owner.Text) then
                    claimedBoothSlot = slot
                    return true, slot
                end
            end
        end

        return false, "claim-failed"
    end)

    claimAttemptRunning = false

    if not success then
        return false, tostring(result)
    end

    return result, extra
end

do
    queueScriptOnTeleport()
end

do
    for _, existing in ipairs(GuiParent:GetChildren()) do
        if existing:IsA("ScreenGui") and existing.Name == "PlsDonoCustomGui" then
            existing:Destroy()
        end
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "PlsDonoCustomGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 50
gui.Parent = GuiParent

local shellOk, shell = pcall(UIModule.create, gui)
if not shellOk then
    gui:Destroy()
    hop.stop()
    teleportFailureConnection:Disconnect()
    startupFailed(shell)
    return
end
showHopStatus = shell.showHopStatus
gui.Destroying:Connect(function()
    teleportFailureConnection:Disconnect()
    hop.stop()
end)

local UI_FONT = UIModule.font
local THEME = UIModule.colors
local function createCorner(object, radius)
    return UIModule.rounded(object, radius or 9)
end

local function styleTextBox(box, alignment, multiline)
    box.BackgroundColor3 = THEME.input
    box.TextColor3 = THEME.text
    box.PlaceholderColor3 = THEME.muted
    box.Font = UI_FONT
    box.TextSize = 16
    box.ClearTextOnFocus = false
    box.TextXAlignment = alignment or Enum.TextXAlignment.Center
    box.TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
    box.MultiLine = multiline == true
    box.TextWrapped = multiline == true
    box.BorderSizePixel = 0
end

local function createStyledButton(parent, text, size, position)
    local button = Instance.new("TextButton")
    button.Text = text or ""
    button.TextSize = 15
    button.Size = size
    if position then button.Position = position end
    UIModule.styleButton(button)
    button.Parent = parent
    return button
end

local function controlCard(parent, height, title)
    local card = Instance.new("Frame")
    card.Name = "SettingsRow"
    card.BackgroundColor3 = THEME.background
    card.BorderSizePixel = 0
    card.Size = UDim2.new(1, 0, 0, height)
    card.LayoutOrder = #parent:GetChildren()
    createCorner(card)
    card.Parent = parent
    local label
    if title then
        label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Position = UDim2.fromOffset(12, 8)
        label.Size = UDim2.new(1, -24, 0, 24)
        label.Font = UI_FONT
        label.TextSize = 16
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextColor3 = THEME.text
        label.Text = title
        label.Parent = card
    end
    return card, label
end

local createTab = shell.createTab
local settingHandlers
local animSpeedSliderUpdate

local antiSitConnection

local function setAntiSitEnabled(enabled)
    if antiSitConnection then
        antiSitConnection:Disconnect()
        antiSitConnection = nil
    end

    if not enabled then
        return
    end

    antiSitConnection = RunService.Heartbeat:Connect(function()
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.AutoRotate = true
            if humanoid.Sit then
                humanoid.Sit = false
            end
        end
    end)
end

setAntiSitEnabled(true)

local function createToggle(parent, text, key)
    local card, label = controlCard(parent, 54, text)
    label.Position = UDim2.fromOffset(12, 15)
    label.Size = UDim2.new(1, -112, 0, 24)
    local button = Instance.new("TextButton")
    button.AnchorPoint = Vector2.new(1, 0.5)
    button.Position = UDim2.new(1, -12, 0.5, 0)
    button.Text = settings[key] == true and "ON" or "OFF"
    UIModule.styleSwitch(button)
    button.Parent = card
    button.Activated:Connect(function()
        settings[key] = settings[key] ~= true
        button.Text = settings[key] and "ON" or "OFF"
        saveSettings()
        if settingHandlers[key] then pcall(settingHandlers[key], settings[key], true) end
    end)
end

local pendingDonationJumps = 0
local jumpWorker
local featuresOk, features = pcall(function()
    return ConfigModule.create({
        LocalPlayer = LocalPlayer,
        settings = settings,
        getClaimedBoothSlot = function()
            return claimedBoothSlot
        end,
        getBoothTargetCFrameForStand = getBoothTargetCFrameForStand,
        sendChatMessage = sendChatMessage,
        isDonationJumpActive = function() return jumpWorker ~= nil end,
    })
end)
if not featuresOk then
    gui:Destroy()
    startupFailed(features)
    return
end

local requiredFeatureMethods = {
    "applySpinDonation",
    "addDonationAnimSpeed",
    "applyCurrentAnimSpeed",
    "applySpinState",
    "isHelicopterBusy",
    "performHelicopterDonationSequence",
    "resetSpinAccumulator",
    "resetDonationAnimSpeedBoost",
    "setAntiAfkEnabled",
        "playCatalogEmoteByName",
    "startHelicopterIdleMode",
    "stopAstronautIdle",
        "stopCatalogEmoteTrack",
    "stopHelicopterIdleTask",
    "stopHelicopterSpin",
}
for _, methodName in ipairs(requiredFeatureMethods) do
    if type(features) ~= "table" or type(features[methodName]) ~= "function" then
        gui:Destroy()
        startupFailed("Config module is missing " .. methodName)
        return
    end
end

local function queueDonationJumps(amount)
    if not settings.jumpOnDonation then return 0 end
    local count = math.floor(tonumber(amount) or 0)
    if not (count > 0 and count < math.huge) then return 0 end
    pendingDonationJumps += count
    if jumpWorker then return count end

    jumpWorker = task.defer(function()
        local jumping = Enum.HumanoidStateType.Jumping
        local air = Enum.Material.Air
        while settings.jumpOnDonation and pendingDonationJumps > 0 and LocalPlayer.Parent do
            local character = LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = humanoid and humanoid.RootPart
            if not features.isHelicopterBusy() and root and not root.Anchored
                and humanoid.Health > 0 and not humanoid.Sit and not humanoid.PlatformStand
                and humanoid.FloorMaterial ~= air and humanoid:GetState() ~= jumping
                and humanoid:GetStateEnabled(jumping) then
                -- Older config modules cancel vertical motion during helicopter idle.
                if not features.preservesDonationJumpVelocity and settings.helicopterEnabled then
                    features.stopHelicopterIdleTask()
                end
                humanoid:ChangeState(jumping)
                if humanoid:GetState() == jumping then
                    pendingDonationJumps -= 1
                    task.wait(0.45)
                    while LocalPlayer.Parent and LocalPlayer.Character == character and humanoid.Health > 0
                        and humanoid.FloorMaterial == air and not features.isHelicopterBusy() do
                        task.wait(0.1)
                    end
                    continue
                end
                if not features.preservesDonationJumpVelocity and settings.helicopterEnabled then
                    features.startHelicopterIdleMode()
                end
            end
            task.wait(0.1)
        end
        jumpWorker = nil
        pendingDonationJumps = 0
        if not features.preservesDonationJumpVelocity and settings.helicopterEnabled and LocalPlayer.Parent
            and not features.isHelicopterBusy() then
            features.startHelicopterIdleMode()
        end
    end)
    return count
end

print("[PLS DONATE] Config module connected successfully.")

local function getCharacterHumanoidRoot()
    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = humanoid and humanoid.RootPart or (character and character:FindFirstChild("HumanoidRootPart"))
    return character, humanoid, root
end

local function applyGoalBarTemplateIfActive()
    if settings.boothTextLegacy then return false end
    local currentText = tostring(settings.customBoothText or "")
    if currentText == "" or currentText:find("%$BAR") ~= nil or currentText:find("GOAL") ~= nil or currentText:find("goal") ~= nil then
        local generated = buildGoalBarTemplate()
        if generated ~= currentText then
            settings.customBoothText = generated
            saveSettings()
            return true
        end
    end
    return false
end

local function restoreRuntimeSettings()
    if type(settingHandlers) ~= "table" then
        return
    end

    for key, value in pairs(settings) do
        local handler = settingHandlers[key]
        if type(handler) == "function" then
            pcall(handler, value)
        end
    end
end

settingHandlers = {
    helicopterEnabled = function(value)
        if value then
            features.startHelicopterIdleMode()
        else
            features.stopHelicopterIdleTask()
            features.stopHelicopterSpin()
            features.stopAstronautIdle()
        end
    end,
    antiAfkToggle = function(value)
        features.setAntiAfkEnabled(value == true)
    end,
    catalogEmote = function(value)
        local played, status = features.playCatalogEmoteByName(value)
        if not played and status ~= "disabled" then
            warn("[PLS DONATE] Could not play catalog emote:", status)
        end
    end,
    animSpeedSetting = function()
        features.applyCurrentAnimSpeed()
    end,
    animSpeedMultiplier = function(value)
        settings.animSpeedMultiplier = math.max(0, tonumber(value) or 1)
        saveSettings()
        features.applyCurrentAnimSpeed()
    end,
    animSpeedPerRobux = function(value)
        settings.animSpeedPerRobux = value == true
        if settings.animSpeedPerRobux then
            features.applyCurrentAnimSpeed()
        else
            features.resetDonationAnimSpeedBoost()
        end
        saveSettings()
    end,
    textUpdateToggle = function(value)
        if value and updateBoothTextNow then
            updateBoothTextNow()
        end
    end,
    goalBarColor = function(value)
        local lower = tostring(value or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local allowed = {
            green = true,
            blue = true,
            red = true,
            orange = true,
            purple = true,
        }
        settings.goalBarColor = allowed[lower] and lower or defaults.goalBarColor
        saveSettings()
        if applyGoalBarTemplateIfActive() and updateBoothTextNow then
            updateBoothTextNow()
        elseif updateBoothTextNow then
            updateBoothTextNow()
        end
    end,
    goalBarHeaderText = function()
        saveSettings()
        if applyGoalBarTemplateIfActive() and updateBoothTextNow then
            updateBoothTextNow()
        elseif updateBoothTextNow then
            updateBoothTextNow()
        end
    end,
    standingPosition = function(value)
        local positionMap = {
            Front = 3,
            Left = -6,
            Right = 6,
            Behind = -5.5,
        }
        settings.boothPosition = positionMap[tostring(value)] or 3
        saveSettings()
    end,
    boothMovementMode = function(value)
        local mode = tostring(value or "Teleport")
        if mode ~= "Walk" then
            mode = "Teleport"
        end
        settings.boothMovementMode = mode
        saveSettings()
    end,
    jumpOnDonation = function(enabled)
        if not enabled then pendingDonationJumps = 0 end
    end,
    spinSet = function()
        if not settings.spinSet then
            features.resetSpinAccumulator()
        end
        features.applySpinState()
    end,
    serverHopDelay = function(value)
        hopTimerResetTick = tick()
    end,
    minPlayerCount = function(value)
        settings.minPlayerCount = HopModule.normalizeCount(value, defaults.minPlayerCount)
        saveSettings()
    end,
    maxPlayerCount = function(value)
        settings.maxPlayerCount = HopModule.normalizeCount(value, defaults.maxPlayerCount)
        saveSettings()
    end,
    plusMemberTarget = function(value)
        settings.plusMemberTarget = HopModule.normalizeCount(value, defaults.plusMemberTarget)
        saveSettings()
    end,
    plusHopToggle = function(value, userInitiated)
        settings.plusHopToggle = value == true
        saveSettings()
        if userInitiated and settings.plusHopToggle then checkPlusServer() end
    end,
    vcServerHopToggle = function(value, userInitiated)
        if value and userInitiated then
            requestServerHop("vc-server-hop-toggle")
        end
    end,
}

local handledClaimSlot
local function onBoothClaimDetected(slot)
    if not slot then
        return
    end

    claimedBoothSlot = slot
    if handledClaimSlot == slot then
        return
    end

    handledClaimSlot = slot
    moveToClaimedBooth(slot)

    if not suppressBoothTextAutoApply and settings.textUpdateToggle and settings.customBoothText and tostring(settings.customBoothText) ~= "" and updateBoothTextNow then
        task.delay(0.35, function()
            pcall(function()
                updateBoothTextNow()
            end)
        end)
    end

end

local dropdownCloseFns = {}
local activeDropdown

local function createTextBox(parent, text, key, numeric)
    local card, label = controlCard(parent, numeric and 56 or 84, text)
    label.Size = UDim2.new(1, numeric and -130 or -24, 0, 24)
    if numeric then label.Position = UDim2.fromOffset(12, 16) end
    local box = Instance.new("TextBox")
    box.AnchorPoint = numeric and Vector2.new(1, 0.5) or Vector2.new(0, 0)
    box.Position = numeric and UDim2.new(1, -12, 0.5, 0) or UDim2.fromOffset(12, 37)
    box.Size = numeric and UDim2.fromOffset(96, 34) or UDim2.new(1, -24, 0, 34)
    styleTextBox(box, numeric and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left, false)
    box.Text = tostring(settings[key] or "")
    if not numeric then
        box.PlaceholderText = "Paste your Discord webhook URL"
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = box
    end
    createCorner(box)
    box.Parent = card
    box.FocusLost:Connect(function()
        local value = trimText(box.Text)
        if numeric then value = tonumber(value) end
        if value ~= nil then
            settings[key] = value
            saveSettings()
            if settingHandlers[key] then pcall(settingHandlers[key], value) end
        end
        box.Text = tostring(settings[key] or "")
    end)
end

local function createPlainTextBox(parent, placeholder, key, height, multiline, explicitApply)
    local row = Instance.new("Frame")
    row.BackgroundTransparency = 1
    local boxHeight = math.max(38, tonumber(height) or 38)
    row.Size = UDim2.new(1, 0, 0, boxHeight + 6)
    row.LayoutOrder = #parent:GetChildren()
    row.Parent = parent

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, 0, 0, boxHeight)
    box.Position = UDim2.new(0, 0, 0, 3)
    styleTextBox(box, Enum.TextXAlignment.Left, multiline)
    box.PlaceholderText = placeholder
    box.Text = tostring(settings[key] or "")
    box.Parent = row

    local boxPadding = Instance.new("UIPadding")
    boxPadding.PaddingLeft = UDim.new(0, 8)
    boxPadding.PaddingRight = UDim.new(0, 8)
    boxPadding.Parent = box

    createCorner(box, 9)

    local boxStroke = Instance.new("UIStroke")
    boxStroke.Thickness = 1
    boxStroke.Color = THEME.edge
    boxStroke.Parent = box

    if not explicitApply then
        box.FocusLost:Connect(function()
            settings[key] = tostring(box.Text or "")
            saveSettings()
            if settingHandlers[key] then
                pcall(settingHandlers[key], settings[key])
            end
        end)
    end

    return box
end

local function createDropdown(parent, text, key, options)
    local row, title = controlCard(parent, 56, text)
    title.Position = UDim2.fromOffset(12, 16)
    title.Size = UDim2.new(1, -200, 0, 24)
    local button = createStyledButton(row, "", UDim2.fromOffset(172, 34))
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, -12, 0, 11)
    local list = Instance.new("Frame")
    list.Visible = false
    list.BackgroundTransparency = 1
    list.Position = UDim2.fromOffset(12, 54)
    list.Size = UDim2.new(1, -24, 0, 0)
    list.Parent = row
    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.new(0.5, -4, 0, 34)
    grid.CellPadding = UDim2.fromOffset(8, 6)
    grid.FillDirectionMaxCells = 2
    grid.SortOrder = Enum.SortOrder.LayoutOrder
    grid.Parent = list

    local listHeight = math.ceil(#options / 2) * 40
    list.Size = UDim2.new(1, -24, 0, listHeight)
    local index = table.find(options, settings[key]) or 1
    local optionButtons = {}
    local function refresh()
        button.Text = tostring(options[index]) .. (list.Visible and "  ▲" or "  ▼")
        for i, option in ipairs(optionButtons) do
            option.Text = (i == index and "✓  " or "") .. tostring(options[i])
            option:SetAttribute("WinterSelected", i == index)
        end
    end
    local function setOpen(open)
        list.Visible = open
        row.Size = UDim2.new(1, 0, 0, open and 62 + listHeight or 56)
        refresh()
    end
    dropdownCloseFns[row] = function() setOpen(false) end
    for i, value in ipairs(options) do
        local option = createStyledButton(list, tostring(value), UDim2.fromOffset(140, 34))
        option.LayoutOrder = i
        optionButtons[i] = option
        option.Activated:Connect(function()
            index = i
            settings[key] = value
            saveSettings()
            if settingHandlers[key] then pcall(settingHandlers[key], value) end
            setOpen(false)
            activeDropdown = nil
        end)
    end
    refresh()
    button.Activated:Connect(function()
        if activeDropdown and activeDropdown ~= row then dropdownCloseFns[activeDropdown]() end
        setOpen(not list.Visible)
        activeDropdown = list.Visible and row or nil
    end)
end

local function createMessageDropdown(parent, text, key, fallback)
    local row = Instance.new("Frame")
    row.BackgroundTransparency = 1
    row.Size = UDim2.new(1, 0, 0, 30)
    row.LayoutOrder = #parent:GetChildren()
    row.Parent = parent

    local baseHeight = 30
    local contentHeight = 216

    local btn = createStyledButton(row, text, UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0.5, -12))

    local content = Instance.new("Frame")
    content.Visible = false
    content.BackgroundColor3 = THEME.surface
    content.BorderSizePixel = 0
    content.Position = UDim2.new(0, 0, 0, baseHeight)
    content.Size = UDim2.new(1, 0, 0, contentHeight)
    content.Parent = row

    createCorner(content, 9)

    local contentStroke = Instance.new("UIStroke")
    contentStroke.Thickness = 1
    contentStroke.Color = THEME.edge
    contentStroke.Parent = content

    local contentPad = Instance.new("UIPadding")
    contentPad.PaddingTop = UDim.new(0, 6)
    contentPad.PaddingBottom = UDim.new(0, 6)
    contentPad.PaddingLeft = UDim.new(0, 6)
    contentPad.PaddingRight = UDim.new(0, 6)
    contentPad.Parent = content

    local editor = Instance.new("TextBox")
    editor.Size = UDim2.new(1, 0, 0, 140)
    editor.BackgroundColor3 = THEME.background
    editor.TextColor3 = THEME.text
    editor.PlaceholderColor3 = THEME.muted
    editor.Font = UI_FONT
    editor.TextSize = 12
    editor.ClearTextOnFocus = false
    editor.TextXAlignment = Enum.TextXAlignment.Left
    editor.TextYAlignment = Enum.TextYAlignment.Top
    editor.MultiLine = true
    editor.TextWrapped = false
    editor.PlaceholderText = "One message per line (no limit)"
    editor.Parent = content

    local editorPad = Instance.new("UIPadding")
    editorPad.PaddingTop = UDim.new(0, 6)
    editorPad.PaddingBottom = UDim.new(0, 6)
    editorPad.PaddingLeft = UDim.new(0, 8)
    editorPad.PaddingRight = UDim.new(0, 8)
    editorPad.Parent = editor

    createCorner(editor, 9)

    local editorStroke = Instance.new("UIStroke")
    editorStroke.Thickness = 1
    editorStroke.Color = THEME.edge
    editorStroke.Parent = editor

    local saveBtn = createStyledButton(content, "Save", UDim2.new(0.5, -3, 0, 24), UDim2.new(0, 0, 0, 146))
    local closeBtn = createStyledButton(content, "Close", UDim2.new(0.5, -3, 0, 24), UDim2.new(0.5, 3, 0, 146))
    local nextLineBtn = createStyledButton(content, "Skip To Next Line", UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, 174))

    local currentList = normalizeMessageList(settings[key], defaults[key])
    settings[key] = currentList
    editor.Text = table.concat(currentList, "\n")

    local expanded = false
    local function setExpanded(open)
        expanded = open
        content.Visible = open
        row.Size = open and UDim2.new(1, 0, 0, baseHeight + contentHeight + 2) or UDim2.new(1, 0, 0, baseHeight)
        btn.Text = (open and "▼ " or "") .. text
    end

    dropdownCloseFns[row] = function()
        setExpanded(false)
    end

    saveBtn.MouseButton1Click:Connect(function()
        local parsed = {}
        for line in tostring(editor.Text or ""):gmatch("[^\r\n]+") do
            local message = trimText(line)
            if message ~= "" then
                table.insert(parsed, message)
            end
        end

        settings[key] = normalizeMessageList(parsed, {fallback})
        editor.Text = table.concat(settings[key], "\n")
        saveSettings()
        notify("Chat Messages", text .. " saved.", 3, "chat-message-save-" .. key, 0.5)
    end)

    closeBtn.MouseButton1Click:Connect(function()
        setExpanded(false)
        activeDropdown = nil
    end)

    nextLineBtn.MouseButton1Click:Connect(function()
        editor.Text = tostring(editor.Text or "") .. "\n"
        pcall(function()
            editor:CaptureFocus()
            editor.CursorPosition = #editor.Text + 1
        end)
    end)

    btn.MouseButton1Click:Connect(function()
        if activeDropdown and activeDropdown ~= row and dropdownCloseFns[activeDropdown] then
            dropdownCloseFns[activeDropdown]()
        end

        if expanded then
            setExpanded(false)
            activeDropdown = nil
        else
            setExpanded(true)
            activeDropdown = row
        end
    end)
end

local function createButton(parent, text, callback)
    local card = controlCard(parent, 54)
    local btn = createStyledButton(card, text, UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 10))

    btn.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then
            warn("Button callback error:", err)
        end
    end)
end

local function createSlider(parent, text, key, minVal, maxVal)
    local row = controlCard(parent, 62)

    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, 0, 0, 16)
    lbl.Position = UDim2.fromOffset(12, 9)
    lbl.Font = UI_FONT
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = THEME.text
    lbl.Parent = row

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -30, 0, 8)
    track.Position = UDim2.fromOffset(15, 39)
    track.BackgroundColor3 = THEME.surface
    track.BorderSizePixel = 0
    track.Parent = row

    createCorner(track, 9)

    local trackStroke = Instance.new("UIStroke")
    trackStroke.Thickness = 1
    trackStroke.Color = THEME.edge
    trackStroke.Parent = track

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = THEME.highlight
    fill.BorderSizePixel = 0
    fill.Parent = track

    createCorner(fill, 9)

    local thumb = Instance.new("Frame")
    thumb.Size = UDim2.new(0, 14, 0, 14)
    thumb.AnchorPoint = Vector2.new(0.5, 0.5)
    thumb.BackgroundColor3 = THEME.highlight
    thumb.BorderSizePixel = 0
    thumb.Position = UDim2.new(0, 0, 0.5, 0)
    thumb.ZIndex = 5
    thumb.Parent = track

    createCorner(thumb, 2)

    local function updateVisuals(val)
        val = math.clamp(tonumber(val) or minVal, minVal, maxVal)
        local ratio = (val - minVal) / (maxVal - minVal)
        fill.Size = UDim2.new(ratio, 0, 1, 0)
        thumb.Position = UDim2.new(ratio, 0, 0.5, 0)
        local rounded = math.floor((val * 100) + 0.5) / 100
        local displayValue = rounded == math.floor(rounded) and tostring(math.floor(rounded)) or string.format("%.2f", rounded):gsub("0+$", ""):gsub("%.$", "")
        lbl.Text = text .. ": " .. displayValue
    end

    local currentValue = math.clamp(tonumber(settings[key]) or minVal, minVal, maxVal)
    updateVisuals(currentValue)

    local dragging = false

    local function setFromAbsoluteX(absX)
        local trackAbsPos = track.AbsolutePosition
        local trackAbsSize = track.AbsoluteSize
        if trackAbsSize.X <= 0 then return end
        local ratio = math.clamp((absX - trackAbsPos.X) / trackAbsSize.X, 0, 1)
        local newVal = math.clamp(math.floor(minVal + ratio * (maxVal - minVal) + 0.5), minVal, maxVal)
        if newVal ~= settings[key] then
            settings[key] = newVal
            updateVisuals(newVal)
            saveSettings()
            if settingHandlers and settingHandlers[key] then
                pcall(settingHandlers[key], settings[key])
            end
        end
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromAbsoluteX(input.Position.X)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            setFromAbsoluteX(input.Position.X)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    return updateVisuals
end

local function createInfoLabel(parent, text)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, 0, 0, 16)
    label.Font = UI_FONT
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextColor3 = THEME.text
    label.TextWrapped = true
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.Text = tostring(text)
    label.LayoutOrder = #parent:GetChildren()
    label.Parent = parent
    return label
end

local handleDonationDelta

local function buildSettingsTabs()
    local boothTab = createTab("Booth", localized("tabBooth"))
    local mainTab = createTab("Main", localized("tabMain"))
    local chatTab = createTab("Chat", localized("tabChat"))
    local webhookTab = createTab("Webhook", localized("tabWebhook"))
    local serverTab = createTab("Server Hop", localized("tabServerHop"))

    local function section(parent, text)
        local heading = createInfoLabel(parent, text)
        heading.Font = UI_FONT
        heading.TextSize = 17
        heading.LayoutOrder = #parent:GetChildren()
        local padding = Instance.new("UIPadding")
        padding.PaddingTop = UDim.new(0, 6)
        padding.PaddingLeft = UDim.new(0, 3)
        padding.Parent = heading
    end

    local boothSection = boothTab
    section(boothSection, "Booth Text")
    local boothTextBox = createPlainTextBox(boothSection, localized("boothTextPlaceholder"), "customBoothText", 68, true, true)
    local function applyBoothEdit(text, useLegacyFont)
        if #text > 221 then
            notify("Booth Text", "Use 221 characters or fewer.", 4, "booth-text-limit", 1)
            return
        end
        settings.customBoothText = text
        settings.boothTextLegacy = useLegacyFont == true
        boothTextBox.Text = text
        saveSettings()
        suppressBoothTextAutoApply = false
        SharedEnv.PLS_DONO_BOOTH_TEXT_SUPPRESS = false
        local sent, mode = updateBoothTextNow(true)
        if sent then
            rejoinAfterUserBoothUpdate()
        elseif mode == "local-preview-only" then
            notify("Booth Text", "Saved locally. The update could not be sent.", 4, "booth-text-preview", 2)
        else
            notify("Booth Text", "Could not update booth text.", 4, "booth-text-fail", 2)
        end
    end
    createButton(boothSection, "Update & Rejoin", function()
        applyBoothEdit(boothTextBox.Text, settings.boothTextLegacy and boothTextBox.Text == settings.customBoothText)
    end)
    createButton(boothSection, "Refresh Text", function()
        applyBoothEdit(buildDonationBoothText(), true)
    end)
    createToggle(boothSection, localized("textUpdate"), "textUpdateToggle")
    createInfoLabel(boothSection, localized("boothTextTokens"))

    section(boothSection, "Goal Bar")
    createDropdown(boothSection, localized("goalBarColor"), "goalBarColor", {"green", "blue", "red", "orange", "purple"})
    local goalBarHeaderBox = createPlainTextBox(boothSection, "GOAL $G", "goalBarHeaderText", 38, false)
    createInfoLabel(boothSection, localized("goalBarHint"))
    createButton(boothSection, "Apply Goal Bar & Rejoin", function()
        settings.goalBarHeaderText = goalBarHeaderBox.Text
        applyBoothEdit(buildGoalBarTemplate())
    end)

    section(boothSection, "Character Placement")
    createDropdown(boothSection, localized("standingPosition"), "standingPosition", {"Front", "Left", "Right", "Behind"})
    createDropdown(boothSection, localized("boothMovementMode"), "boothMovementMode", {"Teleport", "Walk"})

    do
        local mainSection = mainTab
        section(mainSection, "On Donation")
        createToggle(mainSection, localized("donationJump"), "jumpOnDonation")
        createToggle(mainSection, localized("spin"), "spinSet")
        createTextBox(mainSection, "Spin Speed Mult.", "spinSpeedMultiplier", true)
        createToggle(mainSection, localized("helicopter"), "helicopterEnabled")
        section(mainSection, "Emotes")
        createDropdown(mainSection, localized("catalogEmote"), "catalogEmote", ConfigModule.emoteOptions)
        animSpeedSliderUpdate = createSlider(mainSection, localized("animSpeed"), "animSpeedSetting", 1, 100)
        createTextBox(mainSection, localized("animSpeedMultiplier"), "animSpeedMultiplier", true)
        createToggle(mainSection, localized("animSpeedPerRobux"), "animSpeedPerRobux")
        section(mainSection, "Utilities")
        createToggle(mainSection, localized("antiAfk"), "antiAfkToggle")
        createTextBox(mainSection, localized("testDonationAmount"), "testDonationAmount", true)
        createButton(mainSection, localized("testDonation"), function()
            local amount = math.max(1, math.floor(tonumber(settings.testDonationAmount) or 6))
            amount = amount < math.huge and amount or 6
            local jumps = queueDonationJumps(amount)
            local jumpStatus = jumps > 0 and ("Queued %d jump%s."):format(jumps, jumps == 1 and "" or "s")
                or "Turn on 1R$ = +1 Jump to test jumping."
            if jumps > 0 and settings.helicopterEnabled then
                jumpStatus ..= " Jumping after the flight."
            end
            notify("Test Donation", ("Simulated +%d R$. %s"):format(amount, jumpStatus), 4, "test-dono", 1)
            if handleDonationDelta then handleDonationDelta(amount, nil, true) end
        end)
    end

    do
        local chatSection = chatTab
        section(chatSection, "Thank You Messages")
        createToggle(chatSection, localized("autoThanks"), "autoThanks")
        createTextBox(chatSection, localized("thanksDelay"), "thanksDelay", true)
        createMessageDropdown(chatSection, localized("thanksMessages"), "thanksMessage", "Thank you")
        section(chatSection, "Begging Messages")
        createToggle(chatSection, localized("autoBeg"), "autoBeg")
        createTextBox(chatSection, localized("begDelay"), "begDelay", true)
        createMessageDropdown(chatSection, localized("begMessages"), "begMessage", "Please donate")
    end

    do
        local webhookSection = webhookTab
        section(webhookSection, "Discord Destination")
        createTextBox(webhookSection, localized("webhookUrl"), "webhookBox", false)
        section(webhookSection, "Alerts")
        createToggle(webhookSection, "Donation Alerts", "webhookToggle")
        createToggle(webhookSection, "Server Hop Alerts", "notifyPerHopToggle")
    end

    do
        local serverSection = serverTab
        section(serverSection, "Find a Server")
        createButton(serverSection, localized("serverHopNow"), function() requestServerHop("manual-button") end)
        createTextBox(serverSection, localized("minPlayers"), "minPlayerCount", true)
        createTextBox(serverSection, localized("maxPlayers"), "maxPlayerCount", true)
        createToggle(serverSection, localized("vcServerHop"), "vcServerHopToggle")

        section(serverSection, "Automatic Hops")
        createToggle(serverSection, localized("autoServerHop"), "serverHopToggle")
        createTextBox(serverSection, localized("serverHopDelay"), "serverHopDelay", true)
        createToggle(serverSection, localized("smallServer"), "populationHopToggle")
        createTextBox(serverSection, localized("smallThreshold"), "populationHopThreshold", true)

        section(serverSection, "Server Preferences")
        createToggle(serverSection, localized("plusHop"), "plusHopToggle")
        createTextBox(serverSection, localized("plusMemberTarget"), "plusMemberTarget", true)
        createToggle(serverSection, localized("modEvader"), "modEvader")
    end

end

cleanupWorkspaceCollisionModels()
watchWorkspaceCollisionModelCleanup()

local tabsOk, tabsError = pcall(buildSettingsTabs)
if not tabsOk then
    gui:Destroy()
    startupFailed(tabsError)
    return
end
shell.selectTab("Main")
shell.reveal(startupGui)
task.defer(handleServerHopArrival)

task.spawn(function()
    task.wait(2)
    local claimed, info = claimBoothNow()
    if claimed then
        onBoothClaimDetected(info)
    end
end)

task.defer(function()
    restoreRuntimeSettings()
end)

task.spawn(function()
    while task.wait(0.8) do
        local boothLocation = getBoothLocation()
        local boothUiFolder = boothLocation and boothLocation:FindFirstChild("BoothUI")
        local ownedSlot = boothUiFolder and findOwnedBoothSlot(boothUiFolder)
        if ownedSlot then
            onBoothClaimDetected(ownedSlot)
        end
    end
end)

task.spawn(function()
    local lastPopulationHopTick = 0
    while task.wait(1) do
        if settings.populationHopToggle then
            local threshold = math.max(1, tonumber(settings.populationHopThreshold) or 15)
            local playerCount = #Players:GetPlayers()
            if playerCount < threshold and (tick() - lastPopulationHopTick) > 10 then
                lastPopulationHopTick = tick()
                notify("Server Hop", ("Server has %d players (below %d). Hopping..."):format(playerCount, threshold), 5, "population-hop", 6)
                requestServerHop("population-hop")
            end
        else
            lastPopulationHopTick = tick()
        end
    end
end)

task.spawn(function()
    local lastModHopTick = 0
    while task.wait(1) do
        if settings.modEvader then
            task.wait(3)
            local detectedPlayer = findDetectedModPlayer()
            if detectedPlayer and (tick() - lastModHopTick) > 8 then
                local displayName = tostring(detectedPlayer.DisplayName or detectedPlayer.Name or "Unknown")
                local username = tostring(detectedPlayer.Name or "Unknown")
                if requestServerHop("mod-detection") then
                    lastModHopTick = tick()
                    notify("Mod Evader", ("Flagged user detected: %s (@%s). Hopping..."):format(displayName, username), 5, "mod-evader-hop", 8)
                end
            end
        end
    end
end)

local activeDonationListener = nil
local activeRaisedObject
local activeDonationVfxListener = nil
local lastDonationSignature = ""
local lastDonationHandledAt = 0

handleDonationDelta = function(delta, donorInfo, isTest)
    local amount = math.max(0, tonumber(delta) or 0)
    if amount <= 0 then
        return
    end

    if not isTest then
        local donorName = tostring((donorInfo and donorInfo.name) or (donorInfo and donorInfo.displayName) or LocalPlayer.Name or "Unknown")
        local now = tick()
        local signature = donorName .. ":" .. tostring(amount)
        if signature == lastDonationSignature and now - lastDonationHandledAt < 1 then
            return
        end
        lastDonationSignature = signature
        lastDonationHandledAt = now
        lastDonationTick = now
    end

    if features.addDonationAnimSpeed(amount) then
        if animSpeedSliderUpdate then
            animSpeedSliderUpdate(settings.animSpeedSetting)
        end
        saveSettings()
        notify("Anim Speed", "Anim speed reset to 1 after reaching the cap.", 4, "anim-speed-reset", 2)
    end

    features.applySpinDonation(amount)

    if settings.helicopterEnabled then
        features.performHelicopterDonationSequence(amount)
    end

    if isTest then return end

    if settings.webhookToggle then
        sendDonationWebhook(amount, donorInfo or getNearestPlayerInfo())
    end

    if settings.autoThanks then
        sendChatMessage(math.random(1, 2) == 1 and "/e wave" or "/e laugh")
        task.spawn(function()
            task.wait(math.max(4, tonumber(settings.thanksDelay) or 0))
            local thankYouText = pickRandomMessage(settings.thanksMessage, "Thank you")
            if thankYouText ~= "" then
                sendChatMessage(thankYouText)
            else
                sendChatMessage("Thank you")
            end
        end)
    end
end

local function bindDonationListener()
    local raisedObj = getRaisedStatObject()
    if not raisedObj then
        return
    end

    if activeDonationListener and activeRaisedObject == raisedObj then
        return
    end

    if activeDonationListener then
        activeDonationListener:Disconnect()
        activeDonationListener = nil
    end

    activeRaisedObject = raisedObj
    local lastRaised = tonumber(raisedObj.Value) or 0
    activeDonationListener = raisedObj.Changed:Connect(function(value)
        local current = tonumber(value) or tonumber(raisedObj.Value) or 0
        local delta = current - lastRaised
        lastRaised = current
        if delta > 0 then
            queueDonationJumps(delta)
            handleDonationDelta(delta, getNearestPlayerInfo())
        end
    end)

    local vfxContainer = ReplicatedStorage:FindFirstChild("VFXObjects")
    local vfxEvent = vfxContainer and vfxContainer:FindFirstChild("CreateVfx")
    if activeDonationVfxListener then
        activeDonationVfxListener:Disconnect()
        activeDonationVfxListener = nil
    end

    if vfxEvent and vfxEvent.OnClientEvent then
        activeDonationVfxListener = vfxEvent.OnClientEvent:Connect(function(...)
            local args = { ... }
            if type(args[1]) ~= "string" or args[1] ~= "GiveCurrency" then
                return
            end

            local targetCharacter = args[3]
            if targetCharacter ~= LocalPlayer.Character and targetCharacter ~= (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")) then
                return
            end

            local donationAmount = tonumber(args[4]) or tonumber(args[5]) or 0
            if donationAmount <= 0 then
                return
            end

            handleDonationDelta(donationAmount, getNearestPlayerInfo())
        end)
    end
end

task.spawn(function()
    bindDonationListener()
    while task.wait(1.25) do
        if getRaisedStatObject() then
            bindDonationListener()
        end
    end
end)

if LocalPlayer.Character then
    if settings.helicopterEnabled then
        task.delay(1.5, features.startHelicopterIdleMode)
    end
end

LocalPlayer.CharacterAdded:Connect(function()
    task.delay(1.5, function()
        local character = LocalPlayer.Character
        if character then
        end
        if claimedBoothSlot then
            moveToClaimedBooth(claimedBoothSlot)
        end
        features.stopAstronautIdle()
        features.stopHelicopterIdleTask()
        features.stopHelicopterSpin()
        restoreRuntimeSettings()
        bindDonationListener()
    end)
end)

task.spawn(function()
    while task.wait(1) do
        if settings.serverHopToggle then
            local delayMinutes = math.max(1, tonumber(settings.serverHopDelay) or 15)
            if tick() - hopTimerResetTick >= (delayMinutes * 60) then
                if requestServerHop("auto-timer") then
                    resetHopTimer()
                end
            end
        else
            hopTimerResetTick = tick()
        end
    end
end)

task.spawn(function()
    local lastBegTick = 0
    while task.wait(1) do
        if settings.autoBeg then
            local delaySeconds = math.max(3, tonumber(settings.begDelay) or 300)
            if tick() - lastBegTick >= delaySeconds then
                lastBegTick = tick()
                sendChatMessage(pickRandomMessage(settings.begMessage, "Please donate"))
            end
        else
            lastBegTick = tick()
        end
    end
end)

task.spawn(function()
    while task.wait(0.4) do
        if settings.spinSet and claimedBoothSlot and not features.isHelicopterBusy() then
            local _, _, root = getCharacterHumanoidRoot()
            local targetCF = getClaimedBoothTargetCFrame(claimedBoothSlot)
            if root and targetCF then
                local distance = (root.Position - targetCF.Position).Magnitude
                if distance > 12 then
                    root.CFrame = targetCF
                    task.delay(0.1, function()
                        if root and root.Parent and settings.spinSet then
                            root.CFrame = targetCF
                        end
                    end)
                end
            end
        end
    end
end)

