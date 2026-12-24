local UI = {}

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI_FONT = Enum.Font.BuilderSansBold
local UI_COLORS = {
    background = Color3.fromRGB(29, 29, 29),
    panel = Color3.fromRGB(39, 39, 39),
    surface = Color3.fromRGB(56, 56, 56),
    input = Color3.fromRGB(45, 45, 45),
    active = Color3.fromRGB(82, 82, 82),
    edge = Color3.fromRGB(89, 89, 89),
    text = Color3.fromRGB(244, 244, 244),
    muted = Color3.fromRGB(181, 181, 181),
    highlight = Color3.fromRGB(221, 221, 221),
    badge = Color3.fromRGB(48, 48, 48),
    badgeText = Color3.fromRGB(227, 227, 227),
    badgeEdge = Color3.fromRGB(107, 107, 107),
    titleTop = Color3.fromRGB(71, 71, 71),
    titleBottom = Color3.fromRGB(52, 52, 52),
}
local function readToggleState(button)
    local text = button.Text:upper()
    if text == "ON" or text:match(": ON$") then return true end
    if text == "OFF" or text:match(": OFF$") then return false end
    return nil
end
local function buttonUsesActiveColor(button)
    return button:GetAttribute("WinterSelected") == true or readToggleState(button) == true
end
local function addButtonSounds(screen)
    local clickId = "rbxassetid://139719503904449"
    local toggleId = "rbxassetid://100772509583336"
    local function makeSound(name, assetId, volume, speed)
        local sound = Instance.new("Sound")
        sound.Name = name
        sound.SoundId = assetId
        sound.Volume = volume
        sound.PlaybackSpeed = speed or 1
        sound.Parent = screen
        return sound
    end

    local hoverSound = makeSound("ButtonHover", clickId, 1.25)
    local actionSound = makeSound("ButtonTap", clickId, 2.10)
    local toggleSound = makeSound("SettingToggle", toggleId, 2.50)
    local fallback = makeSound("ButtonSoundFallback", "rbxasset://sounds/volume_slider.ogg", 0.35, 1.5)
    local sounds = {hoverSound, actionSound, toggleSound, fallback}
    task.defer(function()
        if not screen.Parent then return end
        pcall(function() game:GetService("ContentProvider"):PreloadAsync(sounds) end)
    end)

    local playingSound
    local currentEffect
    local function play(sound)
        if playingSound then playingSound:Stop() end
        playingSound = sound.IsLoaded and sound or fallback
        currentEffect = sound
        if playingSound == fallback then fallback.Volume = sound.Volume end
        playingSound:Play()
    end
    local lastHoverAt = -math.huge
    local lastActionAt = -math.huge
    local connected = setmetatable({}, {__mode = "k"})
    local function connectButton(button)
        if not button:IsA("GuiButton") or connected[button] then return end
        connected[button] = true
        button.MouseEnter:Connect(function()
            if not screen.Enabled or not button.Visible or not button.Interactable then return end
            if currentEffect ~= hoverSound and playingSound and playingSound.IsPlaying then return end
            local now = os.clock()
            if now - lastHoverAt < 0.12 or now - lastActionAt < 0.18 then return end
            lastHoverAt = now
            play(hoverSound)
        end)
        local enabled
        if button:IsA("TextButton") then enabled = readToggleState(button) end
        if enabled == nil then
            button.Activated:Connect(function()
                if screen.Enabled and button:IsDescendantOf(screen) then
                    local now = os.clock()
                    if currentEffect == toggleSound and playingSound.IsPlaying and now - lastActionAt < 0.06 then return end
                    lastActionAt = now
                    play(actionSound)
                end
            end)
            return
        end
        button:GetPropertyChangedSignal("Text"):Connect(function()
            local nextEnabled = readToggleState(button)
            if nextEnabled == nil or nextEnabled == enabled then return end
            enabled = nextEnabled
            if not screen.Enabled or not button:IsDescendantOf(screen) then return end
            lastActionAt = os.clock()
            play(toggleSound)
        end)
    end
    for _, object in ipairs(screen:GetDescendants()) do
        connectButton(object)
    end
    screen.DescendantAdded:Connect(connectButton)
end
local function styleButton(btn)
    if not btn then return end
    pcall(function()
        btn.AutoButtonColor = false
        btn.Font = UI_FONT
        btn.TextSize = math.clamp(btn.TextSize, 15, 17)
        btn.TextColor3 = UI_COLORS.text
        local function baseColor()
            return buttonUsesActiveColor(btn) and UI_COLORS.active or UI_COLORS.surface
        end
        local base = baseColor()
        local colorTween
        btn.BackgroundColor3 = base
        local function refreshBase()
            base = baseColor()
            if colorTween then colorTween:Cancel() end
            btn.BackgroundColor3 = base
        end
        btn:GetAttributeChangedSignal("WinterSelected"):Connect(refreshBase)
        btn:GetPropertyChangedSignal("Text"):Connect(function()
            task.defer(function()
                if btn.Parent then refreshBase() end
            end)
        end)
        local corner = btn:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, (btn.Text == "ON" or btn.Text == "OFF") and 12 or 6)
        corner.Parent = btn
        local stroke = btn:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Thickness = 1
        stroke.Transparency = 0.18
        stroke.Color = UI_COLORS.edge
        stroke.Parent = btn
        if not btn:IsA("TextButton") then return end
        local function tint(color, duration)
            if colorTween then colorTween:Cancel() end
            colorTween = TweenService:Create(btn, TweenInfo.new(duration, Enum.EasingStyle.Quad), {BackgroundColor3 = color})
            colorTween:Play()
        end
        btn.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch then return end
            tint(base:Lerp(UI_COLORS.highlight, 0.18), 0.08)
            local point = Vector2.new(input.Position.X, input.Position.Y) - btn.AbsolutePosition
            local logicalSize = btn.Size
            local scale = btn.AbsoluteSize.Y / math.max(1, logicalSize.Y.Offset)
            if logicalSize.Y.Scale ~= 0 or scale <= 0 then scale = 1 end
            local diameter = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 2 / scale
            if diameter <= 0 then return end
            local ripple = Instance.new("Frame")
            ripple.Name = "TapRipple"
            ripple.Size = UDim2.fromOffset(0, 0)
            ripple.Position = UDim2.fromOffset(math.clamp(point.X, 0, btn.AbsoluteSize.X) / scale, math.clamp(point.Y, 0, btn.AbsoluteSize.Y) / scale)
            ripple.AnchorPoint = Vector2.new(0.5, 0.5)
            ripple.BackgroundColor3 = UI_COLORS.highlight
            ripple.BackgroundTransparency = 0.7
            ripple.BorderSizePixel = 0
            ripple.ZIndex = btn.ZIndex + 1
            ripple.Parent = btn
            local round = Instance.new("UICorner")
            round.CornerRadius = UDim.new(1, 0)
            round.Parent = ripple
            btn.ClipsDescendants = true
            local wave = TweenService:Create(ripple, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(diameter, diameter), BackgroundTransparency = 1,
            })
            wave.Completed:Connect(function() ripple:Destroy() end)
            wave:Play()
        end)
        btn.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                tint(base, 0.16)
            end
        end)
        btn.MouseEnter:Connect(function() tint(base:Lerp(UI_COLORS.highlight, 0.07), 0.16) end)
        btn.MouseLeave:Connect(function() tint(base, 0.16) end)
    end)
end


local function rounded(object, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = object
    return corner
end

local function label(parent, value, size)
    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Font = UI_FONT
    text.Text = value
    text.TextSize = size
    text.TextColor3 = UI_COLORS.text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.Parent = parent
    return text
end

local function styleSwitch(button)
    button.Size = UDim2.fromOffset(74, 34)
    button.TextTransparency = 1
    button.BackgroundTransparency = 1
    button.BorderSizePixel = 0
    button.AutoButtonColor = false

    local track = Instance.new("Frame")
    track.Name = "SwitchTrack"
    track:SetAttribute("SettingsControlVisual", true)
    track.Size = UDim2.fromScale(1, 1)
    track.BorderSizePixel = 0
    track.ZIndex = button.ZIndex + 1
    rounded(track, 12)
    track.Parent = button

    local knob = Instance.new("Frame")
    knob:SetAttribute("SettingsControlVisual", true)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Size = UDim2.fromOffset(20, 20)
    knob.BorderSizePixel = 0
    knob.ZIndex = track.ZIndex + 1
    rounded(knob, 10)
    knob.Parent = track
    local badge = label(track, "", 11)
    badge.AnchorPoint = Vector2.new(0.5, 0.5)
    badge.TextXAlignment = Enum.TextXAlignment.Center
    badge.Size = UDim2.fromOffset(32, 24)
    badge.ZIndex = track.ZIndex + 1
    local motion, previousState
    local function update(animate)
        local enabled = readToggleState(button) == true
        if previousState == enabled then return end
        previousState = enabled
        badge.Text = enabled and "ON" or "OFF"
        badge.Position = UDim2.new(0, enabled and 21 or 53, 0.5, 0)
        track.BackgroundColor3 = enabled and UI_COLORS.active or UI_COLORS.input
        knob.BackgroundColor3 = enabled and UI_COLORS.highlight or UI_COLORS.muted
        local position = UDim2.new(0, enabled and 57 or 17, 0.5, 0)
        if motion then motion:Cancel() end
        if animate then
            motion = TweenService:Create(knob, TweenInfo.new(0.17, Enum.EasingStyle.Quad), {Position = position})
            motion:Play()
        else
            knob.Position = position
        end
    end
    update(false)
    button:GetPropertyChangedSignal("Text"):Connect(function() update(true) end)
end


local function border(object)
    local stroke = Instance.new("UIStroke")
    stroke.Color = UI_COLORS.edge
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = object
end

function UI.create(root)
    local window = Instance.new("Frame")
    window.Name = "Main"
    window.Size = UDim2.fromOffset(620, 500)
    window.AnchorPoint = Vector2.new(0, 1)
    window.Position = UDim2.new(0, 12, 1, -12)
    window.BackgroundColor3 = UI_COLORS.background
    window.BorderSizePixel = 0
    window.ClipsDescendants = true
    window.Visible = false
    rounded(window, 17)
    border(window)
    window.Parent = root

    local scale = Instance.new("UIScale")
    scale.Parent = window
    local function fitViewport()
        local camera = workspace.CurrentCamera
        if not camera then return end
        local size = camera.ViewportSize
        scale.Scale = math.clamp(math.min((size.X - 24) / 620, (size.Y - 24) / 500), 0.35, 1)
        window.Position = UDim2.new(0, 12, 1, -12)
    end
    fitViewport()
    local cameraConnection
    local function watchCamera()
        if cameraConnection then cameraConnection:Disconnect() end
        local camera = workspace.CurrentCamera
        cameraConnection = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitViewport)
        fitViewport()
    end
    watchCamera()
    local cameraChanged = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, -16, 0, 40)
    header.Position = UDim2.fromOffset(8, 6)
    header.BackgroundColor3 = Color3.new(1, 1, 1)
    header.BorderSizePixel = 0
    header.Active = true
    rounded(header, 17)
    header.Parent = window
    local gradient = Instance.new("UIGradient")
    gradient.Color = ColorSequence.new(UI_COLORS.titleTop, UI_COLORS.titleBottom)
    gradient.Rotation = 90
    gradient.Parent = header
    local title = label(header, "PLS DONATE 💸 | @happily misread on tiktok", 18)
    title.Position = UDim2.fromOffset(46, 0)
    title.Size = UDim2.new(1, -60, 1, 0)

    local fold = Instance.new("TextButton")
    fold.Name = "TitleFoldButton"
    fold.BackgroundTransparency = 1
    fold.Text = ""
    fold.Size = UDim2.fromOffset(32, 32)
    fold.Position = UDim2.fromOffset(9, 4)
    fold.AutoButtonColor = false
    fold.Parent = header
    local triangle = Instance.new("Frame")
    triangle.BackgroundTransparency = 1
    triangle.AnchorPoint = Vector2.new(0.5, 0.5)
    triangle.Position = UDim2.fromScale(0.5, 0.5)
    triangle.Size = UDim2.fromOffset(16, 8)
    triangle.Parent = fold
    for i = 0, 7 do
        local stripe = Instance.new("Frame")
        stripe.AnchorPoint = Vector2.new(0.5, 0)
        stripe.Position = UDim2.new(0.5, 0, 0, i)
        stripe.Size = UDim2.fromOffset(16 - i * 2, 1)
        stripe.BackgroundColor3 = UI_COLORS.text
        stripe.BorderSizePixel = 0
        stripe.Parent = triangle
    end

    local function panel(name, size, position)
        local frame = Instance.new("Frame")
        frame.Name = name
        frame.Size = size
        frame.Position = position
        frame.BackgroundColor3 = UI_COLORS.panel
        frame.BorderSizePixel = 0
        rounded(frame, 9)
        border(frame)
        frame.Parent = window
        return frame
    end
    local sidebar = panel("Sidebar", UDim2.new(0, 150, 1, -70), UDim2.fromOffset(12, 58))
    local pages = panel("Pages", UDim2.new(0, 434, 1, -70), UDim2.fromOffset(174, 58))
    sidebar.ClipsDescendants = true
    pages.ClipsDescendants = true

    local sidebarLayout = Instance.new("UIListLayout")
    sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
    sidebarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sidebarLayout.Padding = UDim.new(0, 7)
    sidebarLayout.Parent = sidebar
    local caption = label(sidebar, "MENU", 11)
    caption.TextColor3 = UI_COLORS.muted
    caption.Size = UDim2.new(1, -36, 0, 23)

    local pointer, origin, position
    local folded, folding = false, false
    local function dragTo(input)
        local delta = input.Position - origin
        local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        local x = position.X.Offset + delta.X
        local y = position.Y.Offset + delta.Y
        if viewport then
            x = math.clamp(x, 0, math.max(0, viewport.X - window.AbsoluteSize.X))
            y = math.clamp(y, math.min(0, window.AbsoluteSize.Y - viewport.Y), 0)
        end
        window.Position = UDim2.new(0, x, 1, y)
    end
    header.InputBegan:Connect(function(input)
        if folding or pointer then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            pointer, origin, position = input, input.Position, window.Position
        end
    end)
    local moved = UserInputService.InputChanged:Connect(function(input)
        if not pointer then return end
        if input == pointer or (pointer.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseMovement) then dragTo(input) end
    end)
    local released = UserInputService.InputEnded:Connect(function(input)
        if pointer and (input == pointer or (pointer.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1)) then pointer = nil end
    end)
    fold.Activated:Connect(function()
        if folding then return end
        folding = true
        pointer = nil
        folded = not folded
        local height = folded and 50 or 500
        local targetY = window.Position.Y.Offset + (height - window.Size.Y.Offset) * scale.Scale
        if not folded then sidebar.Visible, pages.Visible = true, true end
        local motion = TweenService:Create(window, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
            Size = UDim2.fromOffset(620, height), Position = UDim2.new(0, window.Position.X.Offset, 1, targetY),
        })
        TweenService:Create(triangle, TweenInfo.new(0.26), {Rotation = folded and 180 or 0}):Play()
        motion.Completed:Once(function()
            sidebar.Visible, pages.Visible = not folded, not folded
            folding = false
        end)
        motion:Play()
    end)
    root.Destroying:Connect(function()
        moved:Disconnect()
        released:Disconnect()
        cameraChanged:Disconnect()
        if cameraConnection then cameraConnection:Disconnect() end
    end)

    local tabs = {}
    local function selectTab(name)
        for key, tab in pairs(tabs) do
            local selected = name == key
            tab.panel.Visible = selected
            tab.button:SetAttribute("WinterSelected", selected)
            tab.accent.Visible = selected
        end
    end
    local function createTab(name, captionText)
        local slot = Instance.new("Frame")
        slot.BackgroundTransparency = 1
        slot.Size = UDim2.new(1, -16, 0, 36)
        slot.LayoutOrder = #sidebar:GetChildren()
        slot.Parent = sidebar

        local button = Instance.new("TextButton")
        button.Text = captionText
        button.TextSize = 15
        button.AnchorPoint = Vector2.new(0.5, 0.5)
        button.Position = UDim2.fromScale(0.5, 0.5)
        button.Size = UDim2.new(1, 0, 0, 36)
        button.Parent = slot
        styleButton(button)
        local accent = Instance.new("Frame")
        accent.Size = UDim2.fromOffset(3, 22)
        accent.Position = UDim2.fromOffset(6, 7)
        accent.BackgroundColor3 = UI_COLORS.highlight
        accent.BorderSizePixel = 0
        accent.Visible = false
        accent.Parent = button
        local zoom = Instance.new("UIScale")
        zoom.Parent = button
        local motion
        local function scaleTo(size)
            if motion then motion:Cancel() end
            motion = TweenService:Create(zoom, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {Scale = size})
            motion:Play()
        end
        button.MouseEnter:Connect(function() scaleTo(1.055) end)
        button.MouseLeave:Connect(function() scaleTo(1) end)
        button.Activated:Connect(function() selectTab(name) end)

        local page = Instance.new("Frame")
        page.Size = UDim2.fromScale(1, 1)
        page.BackgroundTransparency = 1
        page.Visible = false
        page.Parent = pages
        local heading = label(page, captionText, 21)
        heading.Position = UDim2.fromOffset(14, 6)
        heading.Size = UDim2.new(1, -28, 0, 34)
        local scroll = Instance.new("ScrollingFrame")
        scroll.Position = UDim2.fromOffset(0, 44)
        scroll.Size = UDim2.new(1, 0, 1, -44)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.fromOffset(0, 0)
        scroll.ScrollingDirection = Enum.ScrollingDirection.Y
        scroll.ScrollBarThickness = 4
        scroll.ScrollBarImageColor3 = UI_COLORS.edge
        scroll.Parent = page
        local content = Instance.new("Frame")
        content.BackgroundTransparency = 1
        content.Size = UDim2.new(1, -26, 0, 0)
        content.Position = UDim2.fromOffset(12, 0)
        content.AutomaticSize = Enum.AutomaticSize.Y
        content.Parent = scroll
        local layout = Instance.new("UIListLayout")
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 8)
        layout.Parent = content
        local pad = Instance.new("UIPadding")
        pad.PaddingBottom = UDim.new(0, 12)
        pad.Parent = content
        tabs[name] = {panel = page, button = button, accent = accent}
        return content
    end
    addButtonSounds(root)

    local notice = Instance.new("CanvasGroup")
    notice.Name = "ServerHopStatus"
    notice.AnchorPoint = Vector2.new(1, 1)
    notice.Position = UDim2.new(1, -12, 1, -12)
    notice.Size = UDim2.new(0.9, 0, 0, 70)
    notice.BackgroundColor3 = UI_COLORS.panel
    notice.GroupTransparency = 1
    notice.Visible = false
    notice.ZIndex = 10
    rounded(notice, 12)
    border(notice)
    notice.Parent = root
    local maxSize = Instance.new("UISizeConstraint")
    maxSize.MaxSize = Vector2.new(360, 70)
    maxSize.Parent = notice
    local noticeTitle = label(notice, "SERVER HOP RETRIER", 14)
    noticeTitle.Position = UDim2.fromOffset(12, 5)
    noticeTitle.Size = UDim2.new(1, -24, 0, 21)
    local noticeText = label(notice, "", 13)
    noticeText.Position = UDim2.fromOffset(12, 27)
    noticeText.Size = UDim2.new(1, -24, 0, 34)
    noticeText.TextWrapped = true
    local noticeTween
    local function showHopStatus(message, mode)
        if noticeTween then noticeTween:Cancel() end
        if message then
            noticeText.Text = message
            noticeTitle.Text = mode == "rejoin" and "BOOTH UPDATE" or "SERVER HOP RETRIER"
            notice.Visible = true
        end
        local motion = TweenService:Create(notice, TweenInfo.new(0.22, Enum.EasingStyle.Quad), {GroupTransparency = message and 0 or 1})
        noticeTween = motion
        motion.Completed:Once(function()
            if noticeTween == motion and not message then notice.Visible = false end
        end)
        motion:Play()
    end
    local function reveal(loader)
        window.Visible = true
        if not loader then return end
        local card = loader:FindFirstChild("LoadingCard")
        if not card then loader:Destroy(); return end
        local finalSize = UDim2.fromOffset(620 * scale.Scale, 500 * scale.Scale)
        local finalPosition = UDim2.new(0, 12 + finalSize.X.Offset / 2, 1, -12 - finalSize.Y.Offset / 2)
        window.Visible = false
        local animation = TweenService:Create(card, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Size = finalSize,
            Position = finalPosition,
            GroupTransparency = 0.28,
        })
        animation.Completed:Once(function()
            window.Visible = true
            loader:Destroy()
        end)
        animation:Play()
    end
    return {window = window, createTab = createTab, selectTab = selectTab, showHopStatus = showHopStatus, reveal = reveal}
end

UI.colors = UI_COLORS
UI.font = UI_FONT
UI.rounded = rounded
UI.styleButton = styleButton
UI.styleSwitch = styleSwitch
return UI

