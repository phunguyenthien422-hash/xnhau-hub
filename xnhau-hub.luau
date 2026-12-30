--[[
    Xnhau Hub — Glass Edition
    Logo: rbxassetid://103851320315196
    UI: Phông kính trong suốt (tự viết, không library ngoài)
    Chức năng: Farm, Teleport, ESP, Fly, Player, Config
    Có color picker đổi tông màu chủ đạo
--]]

-- ============================================================
-- SERVICES
-- ============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RepStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")

local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CommF
pcall(function()
    local R = RepStorage:WaitForChild("Remotes", 5)
    if R then CommF = R:WaitForChild("CommF_", 5) end
end)

-- ============================================================
-- STATE
-- ============================================================
local S = {
    ThemeColor = Color3.fromRGB(160, 80, 255),
    AutoFarm = false,
    FarmRange = 300,
    AutoChest = false,
    Fly = false,
    FlySpeed = 60,
    ESPPlayers = false,
    ESPMonsters = false,
    ESPObjects = {},
    FarmThread = nil,
    FlyBV = nil,
    FlyBG = nil,
    ThemeRefresh = {},
}

local function C()
    local tc = S.ThemeColor
    return {
        theme = tc,
        themeLight = tc:Lerp(Color3.new(1,1,1), 0.75),
        themeDark = tc:Lerp(Color3.new(0,0,0), 0.35),
        text = Color3.fromRGB(20, 20, 30),
        textSub = Color3.fromRGB(95, 95, 115),
        textOnTheme = Color3.new(1, 1, 1),
        glass = Color3.fromRGB(255, 255, 255),
        glassT = 0.78,
        cardT = 0.85,
        borderT = 0.55,
    }
end

local Colors = C()

local function refreshTheme()
    Colors = C()
    for _, fn in pairs(S.ThemeRefresh) do pcall(fn) end
end

local function addTheme(fn)
    table.insert(S.ThemeRefresh, fn)
end

-- ============================================================
-- HELPERS
-- ============================================================
local function getChar() return LP.Character or LP.CharacterAdded:Wait() end
local function getRoot()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function teleport(pos, dur)
    local r = getRoot()
    if not r then return end
    dur = dur or 0
    if dur <= 0 then
        r.CFrame = CFrame.new(pos)
    else
        TweenService:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), {CFrame = CFrame.new(pos)}):Play()
    end
end

local function reqEntrance(pos)
    if CommF then pcall(function() CommF:InvokeServer("requestEntrance", pos) end) end
end

local function findNearestMonster(maxR)
    local r = getRoot()
    if not r then return nil end
    maxR = maxR or 1000
    local near, md = nil, math.huge
    for _, o in pairs(workspace:GetChildren()) do
        if o:IsA("Model") and o ~= getChar() then
            local h = o:FindFirstChildOfClass("Humanoid")
            local hrp = o:FindFirstChild("HumanoidRootPart")
            if h and hrp and h.Health > 0 then
                local d = (hrp.Position - r.Position).Magnitude
                if d < md and d < maxR then md = d; near = o end
            end
        end
    end
    return near, md
end

local function attack()
    local c = getChar()
    if not c then return end
    for _, t in pairs(c:GetChildren()) do
        if t:IsA("Tool") then pcall(function() t:Activate() end) end
    end
end

-- ============================================================
-- ESP
-- ============================================================
local hasDrawing = pcall(function() return Drawing end)

local function removeESP(k)
    local e = S.ESPObjects[k]
    if not e then return end
    for _, o in pairs(e) do
        if o and o.Remove then pcall(function() o:Remove() end) end
    end
    S.ESPObjects[k] = nil
end

local function clearESP()
    for k in pairs(S.ESPObjects) do removeESP(k) end
end

local function createESP(k, color)
    if not hasDrawing then return end
    removeESP(k)
    local box = Drawing.new("Square")
    box.Thickness = 1 box.Color = color box.Filled = false box.Visible = false
    local name = Drawing.new("Text")
    name.Size = 14 name.Color = Color3.new(1,1,1) name.Center = true name.Outline = true name.Visible = false
    S.ESPObjects[k] = {box = box, name = name}
end

local function updateESP(target, k, color, label)
    local e = S.ESPObjects[k]
    if not e then return end
    local hrp = target and (target:IsA("BasePart") and target or target:FindFirstChild("HumanoidRootPart"))
    if not hrp then
        e.box.Visible = false
        e.name.Visible = false
        return
    end
    local pos, on = Camera:WorldToViewportPoint(hrp.Position)
    if not on then
        e.box.Visible = false
        e.name.Visible = false
        return
    end
    local d = (hrp.Position - Camera.CFrame.Position).Magnitude
    local sc = math.clamp(1/d, 0.0005, 0.05)
    local sz = Vector2.new(1500*sc, 2500*sc)
    e.box.Size = sz
    e.box.Position = Vector2.new(pos.X - sz.X/2, pos.Y - sz.Y/2)
    e.box.Visible = true
    e.name.Text = label
    e.name.Position = Vector2.new(pos.X, pos.Y - sz.Y/2 - 18)
    e.name.Visible = true
end

-- ============================================================
-- FLY
-- ============================================================
local function stopFly()
    S.Fly = false
    if S.FlyBV then S.FlyBV:Destroy() S.FlyBV = nil end
    if S.FlyBG then S.FlyBG:Destroy() S.FlyBG = nil end
end

local function startFly()
    local r = getRoot()
    if not r then return end
    stopFly()
    S.Fly = true
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5) bv.Velocity = Vector3.zero bv.Parent = r
    S.FlyBV = bv
    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5) bg.P = 1e4 bg.D = 500 bg.Parent = r
    S.FlyBG = bg
    task.spawn(function()
        while S.Fly and S.FlyBV do
            RunService.Heartbeat:Wait()
            local rr = getRoot()
            if not rr then break end
            local mv = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv += Vector3.new(0,0,-1) end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv += Vector3.new(0,0,1) end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv += Vector3.new(-1,0,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv += Vector3.new(1,0,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then mv += Vector3.new(0,1,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then mv += Vector3.new(0,-1,0) end
            if mv.Magnitude > 0 then
                S.FlyBV.Velocity = Camera.CFrame:VectorToWorldSpace(mv.Unit) * S.FlySpeed
            else
                S.FlyBV.Velocity = Vector3.zero
            end
            S.FlyBG.CFrame = Camera.CFrame
        end
    end)
end

-- ============================================================
-- FARM
-- ============================================================
local function stopFarm()
    S.AutoFarm = false
    if S.FarmThread then task.cancel(S.FarmThread) S.FarmThread = nil end
end

local function startFarm()
    stopFarm()
    S.AutoFarm = true
    S.FarmThread = task.spawn(function()
        while S.AutoFarm do
            task.wait(0.1)
            local m = findNearestMonster(S.FarmRange)
            if m then
                local hrp = m:FindFirstChild("HumanoidRootPart")
                if hrp then
                    teleport(hrp.Position + Vector3.new(0, 3, 0), 0)
                    task.wait(0.08)
                    attack()
                end
            end
        end
    end)
end

-- ============================================================
-- UI: BUILD
-- ============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "XnhauHub_Glass"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

local function corner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 10)
    c.Parent = p
    return c
end

local function stroke(p, c, t, th)
    local s = Instance.new("UIStroke")
    s.Color = c or Color3.new(1,1,1)
    s.Transparency = t or 0.5
    s.Thickness = th or 1.5
    s.Parent = p
    return s
end

-- Main window (glass)
local main = Instance.new("Frame")
main.Size = UDim2.new(0, 680, 0, 460)
main.Position = UDim2.new(0.5, -340, 0.5, -230)
main.BackgroundColor3 = Colors.glass
main.BackgroundTransparency = 0.72
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 14)
local mainStroke = stroke(main, Colors.theme, 0.4, 1.5)
addTheme(function()
    main.BackgroundColor3 = Colors.glass
    mainStroke.Color = Colors.theme
end)

-- Draggable
do
    local dragging, start, startPos
    main.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            start = i.Position
            startPos = main.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - start
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

-- Top bar
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 58)
topBar.BackgroundTransparency = 1
topBar.Parent = main

local logo = Instance.new("ImageLabel")
logo.Size = UDim2.new(0, 40, 0, 40)
logo.Position = UDim2.new(0, 14, 0.5, -20)
logo.BackgroundTransparency = 1
logo.Image = "rbxassetid://103851320315196"
logo.Parent = topBar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 260, 0, 24)
title.Position = UDim2.new(0, 62, 0, 8)
title.BackgroundTransparency = 1
title.Text = "Xnhau Hub"
title.TextColor3 = Colors.text
title.TextSize = 22
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topBar
addTheme(function() title.TextColor3 = Colors.text end)

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(0, 260, 0, 16)
subtitle.Position = UDim2.new(0, 62, 0, 32)
subtitle.BackgroundTransparency = 1
subtitle.Text = "Glass Edition"
subtitle.TextColor3 = Colors.textSub
subtitle.TextSize = 12
subtitle.Font = Enum.Font.Gotham
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = topBar
addTheme(function() subtitle.TextColor3 = Colors.textSub end)

-- Color picker button
local colorBtn = Instance.new("TextButton")
colorBtn.Size = UDim2.new(0, 90, 0, 30)
colorBtn.Position = UDim2.new(1, -132, 0.5, -15)
colorBtn.Text = "🎨 Màu"
colorBtn.TextSize = 13
colorBtn.Font = Enum.Font.GothamBold
colorBtn.BorderSizePixel = 0
colorBtn.Parent = topBar
corner(colorBtn, 8)
addTheme(function()
    colorBtn.BackgroundColor3 = Colors.theme
    colorBtn.TextColor3 = Colors.textOnTheme
end)

-- Close button
local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 30, 0, 30)
closeBtn.Position = UDim2.new(1, -38, 0.5, -15)
closeBtn.Text = "✕"
closeBtn.TextSize = 18
closeBtn.Font = Enum.Font.GothamBold
closeBtn.BorderSizePixel = 0
closeBtn.Parent = topBar
corner(closeBtn, 8)
addTheme(function()
    closeBtn.BackgroundColor3 = Colors.theme
    closeBtn.TextColor3 = Colors.textOnTheme
end)
closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

-- ============================================================
-- SIDEBAR
-- ============================================================
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 150, 1, -66)
sidebar.Position = UDim2.new(0, 8, 0, 60)
sidebar.BackgroundTransparency = 1
sidebar.Parent = main

-- Content area
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -170, 1, -70)
content.Position = UDim2.new(0, 162, 0, 60)
content.BackgroundTransparency = 1
content.Parent = main

-- ============================================================
-- BUILDERS
-- ============================================================
local function makeCard(parent, y, h)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, h or 44)
    f.Position = UDim2.new(0, 0, 0, y)
    f.BackgroundColor3 = Colors.glass
    f.BackgroundTransparency = Colors.cardT
    f.BorderSizePixel = 0
    f.Parent = parent
    corner(f, 8)
    addTheme(function()
        f.BackgroundColor3 = Colors.glass
        f.BackgroundTransparency = Colors.cardT
    end)
    return f
end

local function makeTabButton(parent, index, name, icon)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 40)
    btn.Position = UDim2.new(0, 0, 0, (index-1) * 46)
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.BorderSizePixel = 0
    btn.BackgroundTransparency = 1
    btn.Parent = parent

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Colors.theme
    bg.BackgroundTransparency = 1
    bg.BorderSizePixel = 0
    bg.Parent = btn
    corner(bg, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -40, 1, 0)
    lbl.Position = UDim2.new(0, 38, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = name
    lbl.TextColor3 = Colors.text
    lbl.TextSize = 15
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn
    addTheme(function() lbl.TextColor3 = Colors.text end)

    local ic = Instance.new("TextLabel")
    ic.Size = UDim2.new(0, 24, 0, 24)
    ic.Position = UDim2.new(0, 10, 0.5, -12)
    ic.BackgroundTransparency = 1
    ic.Text = icon or "•"
    ic.TextSize = 16
    ic.Parent = btn
    addTheme(function() ic.TextColor3 = Colors.theme end)

    return btn, bg, lbl, ic
end

-- ============================================================
-- TABS
-- ============================================================
local TabList = {
    {name = "Farm", icon = "🌾"},
    {name = "Teleport", icon = "🗺"},
    {name = "ESP", icon = "👁"},
    {name = "Fly", icon = "🕊"},
    {name = "Player", icon = "👤"},
    {name = "Config", icon = "⚙"},
}

local Pages = {}
local TabButtons = {}

for i, t in ipairs(TabList) do
    local btn, bg, lbl, ic = makeTabButton(sidebar, i, t.name, t.icon)
    TabButtons[i] = {btn = btn, bg = bg}
    local page = Instance.new("Frame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = (i == 1)
    page.Parent = content
    Pages[i] = page

    btn.MouseButton1Click:Connect(function()
        for j, p in pairs(Pages) do
            p.Visible = (j == i)
            local t2 = TabButtons[j]
            if t2 then
                if j == i then
                    t2.bg.BackgroundTransparency = 0
                else
                    t2.bg.BackgroundTransparency = 1
                end
            end
        end
    end)
end

-- Default active tab
TabButtons[1].bg.BackgroundTransparency = 0

-- ============================================================
-- COMPONENT BUILDERS
-- ============================================================
local function makeToggle(parent, y, label, default, onChange)
    local card = makeCard(parent, y, 44)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -80, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.text
    lbl.TextSize = 14
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = card
    addTheme(function() lbl.TextColor3 = Colors.text end)

    local switch = Instance.new("Frame")
    switch.Size = UDim2.new(0, 42, 0, 22)
    switch.Position = UDim2.new(1, -56, 0.5, -11)
    switch.BackgroundColor3 = Colors.themeDark
    switch.BackgroundTransparency = 0.5
    switch.BorderSizePixel = 0
    switch.Parent = card
    corner(switch, 11)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 16, 0, 16)
    dot.Position = UDim2.new(0, 3, 0.5, -8)
    dot.BackgroundColor3 = Color3.new(1,1,1)
    dot.BorderSizePixel = 0
    dot.Parent = switch
    corner(dot, 8)

    local on = default or false

    local function setState(v)
        on = v
        if v then
            switch.BackgroundColor3 = Colors.theme
            switch.BackgroundTransparency = 0
            TweenService:Create(dot, TweenInfo.new(0.18), {Position = UDim2.new(1, -19, 0.5, -8)}):Play()
        else
            switch.BackgroundColor3 = Colors.themeDark
            switch.BackgroundTransparency = 0.5
            TweenService:Create(dot, TweenInfo.new(0.18), {Position = UDim2.new(0, 3, 0.5, -8)}):Play()
        end
    end
    setState(on)

    local click = Instance.new("TextButton")
    click.Size = UDim2.new(1, 0, 1, 0)
    click.BackgroundTransparency = 1
    click.Text = ""
    click.Parent = card
    click.MouseButton1Click:Connect(function()
        setState(not on)
        if onChange then pcall(onChange, on) end
    end)

    addTheme(function()
        switch.BackgroundColor3 = on and Colors.theme or Colors.themeDark
    end)

    return card
end

local function makeSlider(parent, y, label, min, max, default, onChange)
    local card = makeCard(parent, y, 60)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 20)
    lbl.Position = UDim2.new(0, 14, 0, 6)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.text
    lbl.TextSize = 14
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = card
    addTheme(function() lbl.TextColor3 = Colors.text end)

    local valueLbl = Instance.new("TextLabel")
    valueLbl.Size = UDim2.new(0, 60, 0, 20)
    valueLbl.Position = UDim2.new(1, -74, 0, 6)
    valueLbl.BackgroundTransparency = 1
    valueLbl.Text = tostring(default)
    valueLbl.TextColor3 = Colors.theme
    valueLbl.TextSize = 14
    valueLbl.Font = Enum.Font.GothamBold
    valueLbl.TextXAlignment = Enum.TextXAlignment.Right
    valueLbl.Parent = card
    addTheme(function() valueLbl.TextColor3 = Colors.theme end)

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -28, 0, 8)
    track.Position = UDim2.new(0, 14, 0, 34)
    track.BackgroundColor3 = Color3.fromRGB(200, 200, 210)
    track.BackgroundTransparency = 0.5
    track.BorderSizePixel = 0
    track.Parent = card
    corner(track, 4)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = Colors.theme
    fill.BorderSizePixel = 0
    fill.Parent = track
    corner(fill, 4)
    addTheme(function() fill.BackgroundColor3 = Colors.theme end)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = UDim2.new(0, -8, 0.5, -8)
    knob.BackgroundColor3 = Color3.new(1,1,1)
    knob.BorderSizePixel = 0
    knob.Parent = fill
    corner(knob, 8)
    local ks = stroke(knob, Colors.theme, 0, 2)
    addTheme(function() ks.Color = Colors.theme end)

    local val = default
    local function update(v)
        val = math.clamp(v, min, max)
        local pct = (val - min) / (max - min)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        valueLbl.Text = tostring(math.floor(val))
        if onChange then pcall(onChange, val) end
    end
    update(default)

    local dragging = false
    track.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            local rel = (i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
            update(min + rel * (max - min))
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local rel = math.clamp((i.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            update(min + rel * (max - min))
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    return card, update
end

local function makeButton(parent, y, label, onClick)
    local btn = makeCard(parent, y, 40)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 1, 0)
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.text
    lbl.TextSize = 14
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.Parent = btn
    addTheme(function() lbl.TextColor3 = Colors.text end)

    local click = Instance.new("TextButton")
    click.Size = UDim2.new(1, 0, 1, 0)
    click.BackgroundTransparency = 1
    click.Text = ""
    click.Parent = btn
    click.MouseButton1Click:Connect(function()
        if onClick then pcall(onClick) end
    end)

    return btn
end

-- ============================================================
-- TAB 1: FARM
-- ============================================================
local farmPage = Pages[1]
makeToggle(farmPage, 0, "Auto Farm Level", false, function(v)
    if v then startFarm() else stopFarm() end
end)

makeSlider(farmPage, 50, "Tầm farm", 50, 1500, 300, function(v)
    S.FarmRange = v
end)

makeToggle(farmPage, 116, "Auto Chest", false, function(v)
    S.AutoChest = v
    if v then
        task.spawn(function()
            while S.AutoChest do
                task.wait(0.5)
                local r = getRoot()
                if r then
                    for _, o in pairs(workspace:GetChildren()) do
                        if o:IsA("Model") and o.Name:lower():find("chest") then
                            local p = o:FindFirstChild("HumanoidRootPart") or o:FindFirstChildWhichIsA("BasePart")
                            if p and (p.Position - r.Position).Magnitude < 500 then
                                teleport(p.Position + Vector3.new(0, 3, 0), 0)
                                task.wait(0.3)
                                break
                            end
                        end
                    end
                end
            end
        end)
    end
end)

-- ============================================================
-- TAB 2: TELEPORT
-- ============================================================
local tpPage = Pages[2]
local Islands = {
    {"Main Island", Vector3.new(0, 100, 0)},
    {"Pirate Village", Vector3.new(1050, 100, 1600)},
    {"Desert", Vector3.new(2400, 100, 1800)},
    {"Snow Island", Vector3.new(1300, 100, -1500)},
    {"Marine Ford", Vector3.new(-1300, 100, -2600)},
    {"Ancient One", Vector3.new(-1292, 56, -3339)},
    {"Kingdom of Rose", Vector3.new(-500, 100, 6000)},
    {"Fountain City", Vector3.new(5500, 100, -1500)},
    {"Temple of Time", Vector3.new(28310, 14895, 109)},
    {"Underwater City", Vector3.new(-171000, 50000, -190000)},
}
for i, isl in ipairs(Islands) do
    makeButton(tpPage, (i-1)*46, "TP: " .. isl[1], function()
        reqEntrance(isl[2])
    end)
end

-- ============================================================
-- TAB 3: ESP
-- ============================================================
local espPage = Pages[3]
makeToggle(espPage, 0, "ESP Người chơi", false, function(v)
    S.ESPPlayers = v
    if not v then
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LP then removeESP(p) end
        end
    end
end)

makeToggle(espPage, 50, "ESP Quái", false, function(v)
    S.ESPMonsters = v
    if not v then
        for k in pairs(S.ESPObjects) do
            if type(k) == "string" and k:find("^m_") then removeESP(k) end
        end
    end
end)

makeButton(espPage, 100, "Xóa tất cả ESP", function()
    clearESP()
    S.ESPPlayers = false
    S.ESPMonsters = false
end)

-- ESP updater
RunService.RenderStepped:Connect(function()
    if S.ESPPlayers then
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                if not S.ESPObjects[p] then createESP(p, Color3.fromRGB(255, 80, 80)) end
                updateESP(p.Character, p, Color3.fromRGB(255, 80, 80), p.Name)
            end
        end
    end
    if S.ESPMonsters then
        for _, o in pairs(workspace:GetChildren()) do
            if o:IsA("Model") and o:FindFirstChildOfClass("Humanoid") and o ~= getChar() then
                local k = "m_" .. tostring(o)
                if not S.ESPObjects[k] then createESP(k, Color3.fromRGB(255, 200, 80)) end
                updateESP(o, k, Color3.fromRGB(255, 200, 80), o.Name)
            end
        end
    end
end)

-- ============================================================
-- TAB 4: FLY
-- ============================================================
local flyPage = Pages[4]
makeToggle(flyPage, 0, "Bật Fly", false, function(v)
    if v then startFly() else stopFly() end
end)

makeSlider(flyPage, 50, "Tốc độ Fly", 10, 300, 60, function(v)
    S.FlySpeed = v
end)

-- ============================================================
-- TAB 5: PLAYER
-- ============================================================
local playerPage = Pages[5]
makeSlider(playerPage, 0, "Walkspeed", 16, 300, 16, function(v)
    local h = getHum()
    if h then h.WalkSpeed = v end
end)

makeSlider(playerPage, 66, "JumpPower", 50, 500, 50, function(v)
    local h = getHum()
    if h then h.JumpPower = v h.UseJumpPower = true end
end)

makeButton(playerPage, 132, "Reset nhân vật", function()
    local h = getHum()
    if h then h.Health = 0 end
end)

-- ============================================================
-- TAB 6: CONFIG (color picker)
-- ============================================================
local cfgPage = Pages[6]

local presets = {
    Color3.fromRGB(160, 80, 255),   -- tím (mặc định)
    Color3.fromRGB(255, 80, 120),   -- hồng
    Color3.fromRGB(80, 180, 255),   -- xanh dương
    Color3.fromRGB(80, 255, 160),   -- xanh lá
    Color3.fromRGB(255, 200, 80),   -- vàng
    Color3.fromRGB(255, 120, 60),   -- cam
    Color3.fromRGB(255, 60, 60),    -- đỏ
    Color3.fromRGB(180, 180, 200),  -- xám
    Color3.fromRGB(120, 255, 255),  -- cyan
    Color3.fromRGB(220, 100, 255),  -- hồng tím
    Color3.fromRGB(100, 100, 255),  -- xanh tím
    Color3.fromRGB(60, 60, 80),     -- tối
}

local palette = Instance.new("Frame")
palette.Size = UDim2.new(1, 0, 0, 120)
palette.Position = UDim2.new(0, 0, 0, 0)
palette.BackgroundTransparency = 1
palette.Parent = cfgPage

for i, color in ipairs(presets) do
    local row = math.floor((i-1) / 6)
    local col = (i-1) % 6
    local sw = Instance.new("TextButton")
    sw.Size = UDim2.new(0, 60, 0, 50)
    sw.Position = UDim2.new(0, col * 68, 0, row * 58)
    sw.BackgroundColor3 = color
    sw.Text = ""
    sw.BorderSizePixel = 0
    sw.Parent = palette
    corner(sw, 10)
    local swStroke = stroke(sw, Color3.new(1,1,1), 0.4, 2)
    addTheme(function()
        swStroke.Color = Colors.theme
    end)
    sw.MouseButton1Click:Connect(function()
        S.ThemeColor = color
        refreshTheme()
    end)
end

makeSlider(cfgPage, 130, "Đỏ (R)", 0, 255, 160, function(v)
    local c = S.ThemeColor
    S.ThemeColor = Color3.fromRGB(v, math.floor(c.G*255), math.floor(c.B*255))
    refreshTheme()
end)

makeSlider(cfgPage, 196, "Xanh lá (G)", 0, 255, 80, function(v)
    local c = S.ThemeColor
    S.ThemeColor = Color3.fromRGB(math.floor(c.R*255), v, math.floor(c.B*255))
    refreshTheme()
end)

makeSlider(cfgPage, 262, "Xanh dương (B)", 0, 255, 255, function(v)
    local c = S.ThemeColor
    S.ThemeColor = Color3.fromRGB(math.floor(c.R*255), math.floor(c.G*255), v)
    refreshTheme()
end)

-- ============================================================
-- ANTI-AFK
-- ============================================================
LP.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

-- ============================================================
-- DONE
-- ============================================================
print("[Xnhau Hub] Glass Edition đã tải. Logo: 103851320315196")
