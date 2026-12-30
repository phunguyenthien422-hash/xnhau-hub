--[[
    Xnhau Hub — Glass Edition
    Logo: rbxassetid://103851320315196
    UI: Glassmorphism tự chứa (không thư viện ngoài)
    Chức năng: Farm, Teleport, ESP, Fly, Player, Quest, Fruit
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RepStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CommF
pcall(function()
    local R = RepStorage:WaitForChild("Remotes", 5)
    if R then CommF = R:WaitForChild("CommF_", 5) end
end)

local S = {
    Theme = Color3.fromRGB(45, 140, 255),
    GlassT = 0.42,
    CardT = 0.62,
    Blur = true,
    DarkGlass = false,
    ActiveTab = "Farm",
    AutoFarm = false, FarmTarget = "Nearest Mob", FarmRange = 300,
    AutoQuest = false, FastAttack = false, KillAura = false, AuraRange = 30,
    ESPPlayers = false, ESPMonsters = false, ESPObjects = {},
    Fly = false, FlySpeed = 65, FlyBV = nil, FlyBG = nil,
    FarmThread = nil, QuestThread = nil,
}

local function invoke(...)
    if not CommF then return nil end
    local ok, res = pcall(function() return CommF:InvokeServer(...) end)
    return ok and res or nil
end
local function getChar() return LP.Character or LP.CharacterAdded:Wait() end
local function getRoot() local c = getChar() return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = getChar() return c and c:FindFirstChildOfClass("Humanoid") end

local function teleport(pos, dur)
    local r = getRoot() if not r then return end
    dur = dur or 0
    if dur <= 0 then r.CFrame = CFrame.new(pos)
    else TweenService:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), {CFrame = CFrame.new(pos)}):Play() end
end
local function requestEntrance(pos) invoke("requestEntrance", pos) end

local function getMonsters()
    local list, char = {}, getChar()
    for _, o in pairs(workspace:GetChildren()) do
        if o:IsA("Model") and o ~= char then
            local h, hrp = o:FindFirstChildOfClass("Humanoid"), o:FindFirstChild("HumanoidRootPart")
            if h and hrp and h.Health > 0 then table.insert(list, {model=o, hum=h, hrp=hrp, name=o.Name}) end
        end
    end
    return list
end

local function findTarget(targetName, range)
    local root = getRoot() if not root then return nil end
    range = range or 1500
    local best, bestD = nil, math.huge
    for _, m in ipairs(getMonsters()) do
        local d = (m.hrp.Position - root.Position).Magnitude
        if d <= range then
            local n = m.name:lower() local match = false
            if targetName == "Nearest Mob" or targetName == "Level" then match = true
            elseif targetName == "Bones" then match = n:find("bone") or n:find("skeleton") or n:find("pirate") or true
            elseif targetName == "Cake Prince" then match = n:find("cake") or n:find("prince") or n:find("dough")
            elseif targetName == "Katakuri" then match = n:find("kata") end
            if match and d < bestD then bestD = d best = m end
        end
    end
    return best
end

local function attackTools()
    local c = getChar() if not c then return end
    for _, t in pairs(c:GetChildren()) do if t:IsA("Tool") then pcall(function() t:Activate() end) end end
end

-- ============================================================
-- FARM / QUEST
-- ============================================================
local function stopFarm()
    S.AutoFarm = false
    if S.FarmThread then task.cancel(S.FarmThread) S.FarmThread = nil end
end
local function startFarm()
    stopFarm() S.AutoFarm = true
    S.FarmThread = task.spawn(function()
        while S.AutoFarm do
            task.wait(0.15)
            local t = findTarget(S.FarmTarget, 2000)
            if t and t.hrp then
                teleport(t.hrp.Position + Vector3.new(0, 4, 0), 0)
                task.wait(0.08) attackTools()
            end
        end
    end)
end
local function stopQuest()
    S.AutoQuest = false
    if S.QuestThread then task.cancel(S.QuestThread) S.QuestThread = nil end
end
local function startQuest()
    stopQuest() S.AutoQuest = true
    S.QuestThread = task.spawn(function()
        while S.AutoQuest do
            task.wait(2)
            pcall(function()
                local team = LP.Team and LP.Team.Name or ""
                if team:lower():find("marine") then invoke("StartQuest", "Marine")
                else invoke("StartQuest", "Pirate") end
            end)
        end
    end)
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
    local r = getRoot() if not r then return end
    stopFly() S.Fly = true
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5,1e5,1e5) bv.Velocity = Vector3.zero bv.Parent = r
    S.FlyBV = bv
    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e5,1e5,1e5) bg.P = 1e4 bg.D = 500 bg.Parent = r
    S.FlyBG = bg
    task.spawn(function()
        while S.Fly and S.FlyBV do
            RunService.Heartbeat:Wait()
            local rr = getRoot() if not rr then break end
            local mv = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv += Vector3.new(0,0,-1) end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv += Vector3.new(0,0,1) end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv += Vector3.new(-1,0,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv += Vector3.new(1,0,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then mv += Vector3.new(0,1,0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then mv += Vector3.new(0,-1,0) end
            if mv.Magnitude > 0 then S.FlyBV.Velocity = Camera.CFrame:VectorToWorldSpace(mv.Unit) * S.FlySpeed
            else S.FlyBV.Velocity = Vector3.zero end
            S.FlyBG.CFrame = Camera.CFrame
        end
    end)
end

-- ============================================================
-- ESP
-- ============================================================
local hasDrawing = pcall(function() return Drawing end)
local function removeESP(k)
    local e = S.ESPObjects[k] if not e then return end
    for _, o in pairs(e) do if o and o.Remove then pcall(function() o:Remove() end) end end
    S.ESPObjects[k] = nil
end
local function clearESP() for k in pairs(S.ESPObjects) do removeESP(k) end end
local function createESP(k, color)
    if not hasDrawing then return end
    removeESP(k)
    local box = Drawing.new("Square") box.Thickness=1 box.Color=color box.Filled=false box.Visible=false
    local name = Drawing.new("Text") name.Size=13 name.Color=Color3.new(1,1,1) name.Center=true name.Outline=true name.Visible=false
    S.ESPObjects[k] = {box=box, name=name}
end
local function updateESP(target, k, label)
    local e = S.ESPObjects[k] if not e then return end
    local hrp = target and (target:IsA("BasePart") and target or target:FindFirstChild("HumanoidRootPart"))
    if not hrp then e.box.Visible=false e.name.Visible=false return end
    local pos, on = Camera:WorldToViewportPoint(hrp.Position)
    if not on then e.box.Visible=false e.name.Visible=false return end
    local d = (hrp.Position - Camera.CFrame.Position).Magnitude
    local sc = math.clamp(1/d, 0.0005, 0.05)
    local sz = Vector2.new(1500*sc, 2500*sc)
    e.box.Size = sz e.box.Position = Vector2.new(pos.X-sz.X/2, pos.Y-sz.Y/2) e.box.Visible=true
    e.name.Text = label.." ["..math.floor(d).."m]"
    e.name.Position = Vector2.new(pos.X, pos.Y-sz.Y/2-16) e.name.Visible=true
end

-- ============================================================
-- THEME & UI
-- ============================================================
local function themeColors()
    local tc, dark = S.Theme, S.DarkGlass
    return {
        theme = tc,
        themeSoft = tc:Lerp(Color3.new(1,1,1),0.65),
        themeDark = tc:Lerp(Color3.new(0,0,0),0.35),
        bg = dark and Color3.fromRGB(18,22,35) or Color3.fromRGB(240,245,255),
        card = dark and Color3.fromRGB(30,36,52) or Color3.fromRGB(255,255,255),
        text = dark and Color3.fromRGB(245,248,255) or Color3.fromRGB(25,30,45),
        sub = dark and Color3.fromRGB(180,190,210) or Color3.fromRGB(95,105,125),
        glassA = S.GlassT, cardA = S.CardT,
    }
end
local T = themeColors()
local RefreshList = {}
local function addRefresh(fn) table.insert(RefreshList, fn) end
local function applyTheme() T = themeColors() for _, fn in ipairs(RefreshList) do pcall(fn) end end

local blur
local function setBlur(on)
    if not blur then blur = Instance.new("BlurEffect") blur.Name="XnhauBlur" blur.Parent=Lighting end
    blur.Enabled = on blur.Size = 8
end
if S.Blur then pcall(setBlur, true) end

local old = CoreGui:FindFirstChild("XnhauHub_Glass")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "XnhauHub_Glass"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

local function corner(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 10) c.Parent=p return c end
local function stroke(p,col,trans,thick)
    local s=Instance.new("UIStroke") s.Color=col or Color3.new(1,1,1) s.Transparency=trans or 0.4 s.Thickness=thick or 1.2 s.Parent=p return s
end

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0,720,0,480)
Main.Position = UDim2.new(0.5,-360,0.5,-240)
Main.BackgroundColor3 = T.bg
Main.BackgroundTransparency = T.glassA
Main.BorderSizePixel = 0
Main.Parent = gui
corner(Main,14)
local MainStroke = stroke(Main, Color3.new(1,1,1), 0.35, 1.5)

local Grad = Instance.new("UIGradient")
Grad.Rotation = 45
Grad.Color = ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,255,255)),ColorSequenceKeypoint.new(0.5,Color3.fromRGB(235,240,255)),ColorSequenceKeypoint.new(1,T.themeSoft)})
Grad.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0.55),NumberSequenceKeypoint.new(0.5,0.82),NumberSequenceKeypoint.new(1,0.65)})
Grad.Parent = Main

-- Kéo cửa sổ
do
    local dragging, startPos, startInput
    Main.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging=true startInput=input.Position startPos=Main.Position
            input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then dragging=false end end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startInput
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset+d.X, startPos.Y.Scale, startPos.Y.Offset+d.Y)
        end
    end)
end

local Top = Instance.new("Frame") Top.Size=UDim2.new(1,0,0,44) Top.BackgroundTransparency=1 Top.Parent=Main
local TopLogo = Instance.new("ImageLabel") TopLogo.Size=UDim2.new(0,28,0,28) TopLogo.Position=UDim2.new(0,12,0.5,-14) TopLogo.BackgroundTransparency=1 TopLogo.Image="rbxassetid://103851320315196" TopLogo.Parent=Top
local TopTitle = Instance.new("TextLabel") TopTitle.Size=UDim2.new(0,320,1,0) TopTitle.Position=UDim2.new(0,46,0,0) TopTitle.BackgroundTransparency=1 TopTitle.Text="Xnhau Hub : Blox Fruits" TopTitle.TextColor3=T.theme TopTitle.TextSize=17 TopTitle.Font=Enum.Font.GothamBold TopTitle.TextXAlignment=Enum.TextXAlignment.Left TopTitle.Parent=Top
local TopClose = Instance.new("TextButton") TopClose.Size=UDim2.new(0,30,0,30) TopClose.Position=UDim2.new(1,-40,0.5,-15) TopClose.BackgroundTransparency=0.8 TopClose.BackgroundColor3=Color3.fromRGB(255,80,80) TopClose.Text="✕" TopClose.TextColor3=T.text TopClose.TextSize=16 TopClose.Font=Enum.Font.GothamBold TopClose.BorderSizePixel=0 TopClose.Parent=Top corner(TopClose,8)
TopClose.MouseButton1Click:Connect(function() gui:Destroy() if blur then blur:Destroy() end end)

local Side = Instance.new("Frame") Side.Size=UDim2.new(0,165,1,-52) Side.Position=UDim2.new(0,8,0,46) Side.BackgroundTransparency=1 Side.Parent=Main
local Search = Instance.new("TextBox") Search.Size=UDim2.new(1,-4,0,30) Search.Position=UDim2.new(0,2,0,0) Search.BackgroundColor3=T.card Search.BackgroundTransparency=T.cardA Search.PlaceholderText="🔍 Search section..." Search.PlaceholderColor3=T.sub Search.Text="" Search.TextColor3=T.text Search.TextSize=12 Search.Font=Enum.Font.Gotham Search.BorderSizePixel=0 Search.ClearTextOnFocus=false Search.Parent=Side corner(Search,8) stroke(Search,T.theme,0.6,1)

local TabScroll = Instance.new("ScrollingFrame") TabScroll.Size=UDim2.new(1,0,1,-38) TabScroll.Position=UDim2.new(0,0,0,36) TabScroll.BackgroundTransparency=1 TabScroll.BorderSizePixel=0 TabScroll.ScrollBarThickness=2 TabScroll.CanvasSize=UDim2.new(0,0,0,0) TabScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y TabScroll.Parent=Side
local TabLayout = Instance.new("UIListLayout") TabLayout.SortOrder=Enum.SortOrder.LayoutOrder TabLayout.Padding=UDim.new(0,4) TabLayout.Parent=TabScroll

local Content = Instance.new("Frame") Content.Size=UDim2.new(1,-185,1,-54) Content.Position=UDim2.new(0,177,0,48) Content.BackgroundTransparency=1 Content.Parent=Main
local CScroll = Instance.new("ScrollingFrame") CScroll.Size=UDim2.new(1,0,1,0) CScroll.BackgroundTransparency=1 CScroll.BorderSizePixel=0 CScroll.ScrollBarThickness=3 CScroll.CanvasSize=UDim2.new(0,0,0,0) CScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y CScroll.Parent=Content

-- Hàm dựng UI
local function card(parent,h,order)
    local f=Instance.new("Frame") f.Size=UDim2.new(1,-8,0,h or 44) f.BackgroundColor3=T.card f.BackgroundTransparency=T.cardA f.BorderSizePixel=0 f.LayoutOrder=order or 1 f.Parent=parent corner(f,9)
    stroke(f,Color3.new(1,1,1),0.45,1)
    addRefresh(function() f.BackgroundColor3=T.card f.BackgroundTransparency=T.cardA end)
    return f
end
local function header(parent,text)
    local h=Instance.new("Frame") h.Size=UDim2.new(1,-8,0,34) h.BackgroundTransparency=1 h.LayoutOrder=0 h.Parent=parent
    local l=Instance.new("TextLabel") l.Size=UDim2.new(1,0,0,24) l.BackgroundTransparency=1 l.Text=text l.TextColor3=T.theme l.TextSize=18 l.Font=Enum.Font.GothamBold l.TextXAlignment=Enum.TextXAlignment.Left l.Parent=h
    local line=Instance.new("Frame") line.Size=UDim2.new(1,0,0,2) line.Position=UDim2.new(0,0,0,28) line.BackgroundColor3=T.theme line.BackgroundTransparency=0.2 line.BorderSizePixel=0 line.Parent=h
    addRefresh(function() l.TextColor3=T.theme line.BackgroundColor3=T.theme end)
    return h
end
local function selector(parent,title,opts,cur,order,cb)
    local c=card(parent,42,order)
    local l=Instance.new("TextLabel") l.Size=UDim2.new(1,-44,1,0) l.Position=UDim2.new(0,14,0,0) l.BackgroundTransparency=1 l.Text=title..": "..tostring(cur) l.TextColor3=T.text l.TextSize=14 l.Font=Enum.Font.GothamBold l.TextXAlignment=Enum.TextXAlignment.Left l.Parent=c
    local a=Instance.new("TextLabel") a.Size=UDim2.new(0,30,1,0) a.Position=UDim2.new(1,-34,0,0) a.BackgroundTransparency=1 a.Text=">" a.TextColor3=T.theme a.TextSize=18 a.Font=Enum.Font.GothamBold a.Parent=c
    local btn=Instance.new("TextButton") btn.Size=UDim2.new(1,0,1,0) btn.BackgroundTransparency=1 btn.Text="" btn.Parent=c
    local i=1 for k,v in ipairs(opts) do if v==cur then i=k break end end
    btn.MouseButton1Click:Connect(function() i=i%#opts+1 local nv=opts[i] l.Text=title..": "..tostring(nv) if cb then pcall(cb,nv) end end)
    addRefresh(function() l.TextColor3=T.text a.TextColor3=T.theme end)
    return c
end
local function toggle(parent,title,desc,def,order,cb)
    local c=card(parent,desc and 52 or 42,order)
    local l=Instance.new("TextLabel") l.Size=UDim2.new(1,-64,0,desc and 22 or 42) l.Position=UDim2.new(0,14,desc and 6 or 0) l.BackgroundTransparency=1 l.Text=title l.TextColor3=T.text l.TextSize=14 l.Font=Enum.Font.GothamBold l.TextXAlignment=Enum.TextXAlignment.Left l.Parent=c
    local sub if desc then sub=Instance.new("TextLabel") sub.Size=UDim2.new(1,-64,0,18) sub.Position=UDim2.new(0,14,0,26) sub.BackgroundTransparency=1 sub.Text=desc sub.TextColor3=T.sub sub.TextSize=12 sub.Font=Enum.Font.Gotham sub.TextXAlignment=Enum.TextXAlignment.Left sub.Parent=c end
    local chk=Instance.new("Frame") chk.Size=UDim2.new(0,20,0,20) chk.Position=UDim2.new(1,-34,0.5,-10) chk.BackgroundColor3=T.theme chk.BackgroundTransparency=0.8 chk.BorderSizePixel=0 chk.Parent=c corner(chk,4)
    local cs=stroke(chk,T.theme,0.2,1.5)
    local dot=Instance.new("Frame") dot.Size=UDim2.new(0,10,0,10) dot.Position=UDim2.new(0.5,-5,0.5,-5) dot.BackgroundColor3=T.theme dot.BorderSizePixel=0 dot.Visible=def or false dot.Parent=chk corner(dot,2)
    local st=def or false local function set(v) st=v dot.Visible=v chk.BackgroundTransparency=v and 0.1 or 0.8 end set(st)
    local btn=Instance.new("TextButton") btn.Size=UDim2.new(1,0,1,0) btn.BackgroundTransparency=1 btn.Text="" btn.Parent=c btn.MouseButton1Click:Connect(function() set(not st) if cb then pcall(cb,st) end end)
    addRefresh(function() l.TextColor3=T.text if sub then sub.TextColor3=T.sub end dot.BackgroundColor3=T.theme cs.Color=T.theme end)
    return c
end
local function button(parent,text,order,cb)
    local c=card(parent,38,order)
    local l=Instance.new("TextLabel") l.Size=UDim2.new(1,-20,1,0) l.Position=UDim2.new(0,10,0,0) l.BackgroundTransparency=1 l.Text=text l.TextColor3=T.text l.TextSize=14 l.Font=Enum.Font.GothamBold l.Parent=c
    local btn=Instance.new("TextButton") btn.Size=UDim2.new(1,0,1,0) btn.BackgroundTransparency=1 btn.Text="" btn.Parent=c btn.MouseButton1Click:Connect(function() if cb then pcall(cb) end end)
    addRefresh(function() l.TextColor3=T.text end)
    return c
end
local function slider(parent,title,min,max,def,order,cb)
    local c=card(parent,56,order)
    local l=Instance.new("TextLabel") l.Size=UDim2.new(1,-70,0,20) l.Position=UDim2.new(0,14,0,5) l.BackgroundTransparency=1 l.Text=title l.TextColor3=T.text l.TextSize=13 l.Font=Enum.Font.GothamBold l.TextXAlignment=Enum.TextXAlignment.Left l.Parent=c
    local vl=Instance.new("TextLabel") vl.Size=UDim2.new(0,60,0,20) vl.Position=UDim2.new(1,-72,0,5) vl.BackgroundTransparency=1 vl.Text=tostring(def) vl.TextColor3=T.theme vl.TextSize=13 vl.Font=Enum.Font.GothamBold vl.TextXAlignment=Enum.TextXAlignment.Right vl.Parent=c
    local tr=Instance.new("Frame") tr.Size=UDim2.new(1,-28,0,8) tr.Position=UDim2.new(0,14,0,34) tr.BackgroundColor3=T.sub tr.BackgroundTransparency=0.7 tr.BorderSizePixel=0 tr.Parent=c corner(tr,4)
    local fill=Instance.new("Frame") fill.Size=UDim2.new(0,0,1,0) fill.BackgroundColor3=T.theme fill.BorderSizePixel=0 fill.Parent=tr corner(fill,4)
    local val=def
    local function upd(v) val=math.clamp(v,min,max) local p=(val-min)/(max-min) fill.Size=UDim2.new(p,0,1,0) vl.Text=tostring(math.floor(val)) if cb then pcall(cb,val) end end upd(def)
    local drag=false
    tr.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then drag=true local r=(i.Position.X-tr.AbsolutePosition.X)/tr.AbsoluteSize.X upd(min+r*(max-min)) end end)
    UserInputService.InputChanged:Connect(function(i) if drag and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then local r=math.clamp((i.Position.X-tr.AbsolutePosition.X)/tr.AbsoluteSize.X,0,1) upd(min+r*(max-min)) end end)
    UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then drag=false end end)
    addRefresh(function() l.TextColor3=T.text vl.TextColor3=T.theme fill.BackgroundColor3=T.theme end)
    return c
end

-- ============================================================
-- TAB DEFINITIONS
-- ============================================================
local TabDefs = {
    {"Farm","🌾"},{"Teleport","🗺"},{"ESP","👁"},{"Fly","🕊"},
    {"Player","👤"},{"Quest","📜"},{"Fruit","🍈"},{"UI / Color","🎨"},
}
local Pages, TabBtns = {}, {}

local function buildPage(name, frame)
    local o=1
    local function no() o+=1 return o end
    header(frame,name)

    if name=="Farm" then
        selector(frame,"Choose Farm Target",{"Nearest Mob","Level","Bones","Cake Prince","Katakuri"},S.FarmTarget,no(),function(v) S.FarmTarget=v end)
        toggle(frame,"Auto Farm","Tự động farm mục tiêu",false,no(),function(v) if v then startFarm() else stopFarm() end end)
        toggle(frame,"Accept Quests","Chấp nhận nhiệm vụ",false,no(),function(v) if v then startQuest() else stopQuest() end end)
        slider(frame,"Tầm Farm",50,1500,300,no(),function(v) S.FarmRange=v end)

    elseif name=="Teleport" then
        local isl={{"Main Island",Vector3.new(0,100,0)},{"Pirate Village",Vector3.new(1050,100,1600)},{"Desert",Vector3.new(2400,100,1800)},{"Snow Island",Vector3.new(1300,100,-1500)},{"Marine Ford",Vector3.new(-1300,100,-2600)},{"Kingdom of Rose",Vector3.new(-500,100,6000)},{"Fountain City",Vector3.new(5500,100,-1500)},{"Temple of Time",Vector3.new(28310,14895,109)}}
        for _,v in ipairs(isl) do button(frame,"TP: "..v[1],no(),function() requestEntrance(v[2]) end) end

    elseif name=="ESP" then
        toggle(frame,"ESP Người chơi","Hiện khung người chơi",false,no(),function(v) S.ESPPlayers=v if not v then for _,p in pairs(Players:GetPlayers()) do if p~=LP then removeESP(p) end end end end)
        toggle(frame,"ESP Quái","Hiện khung quái vật",false,no(),function(v) S.ESPMonsters=v if not v then for k in pairs(S.ESPObjects) do if type(k)=="string" and k:find("^m_") then removeESP(k) end end end end)
        button(frame,"Xóa toàn bộ ESP",no(),clearESP)

    elseif name=="Fly" then
        toggle(frame,"Bật Fly","WASD bay, Space lên, Ctrl xuống",false,no(),function(v) if v then startFly() else stopFly() end end)
        slider(frame,"Tốc độ Fly",20,250,65,no(),function(v) S.FlySpeed=v end)

    elseif name=="Player" then
        slider(frame,"Walkspeed",16,300,16,no(),function(v) local h=getHum() if h then h.WalkSpeed=v end end)
        slider(frame,"JumpPower",50,500,50,no(),function(v) local h=getHum() if h then h.JumpPower=v h.UseJumpPower=true end end)
        button(frame,"Reset nhân vật",no(),function() local h=getHum() if h then h.Health=0 end end)

    elseif name=="Quest" then
        button(frame,"Nhận Quest Pirate",no(),function() invoke("StartQuest","Pirate") end)
        button(frame,"Nhận Quest Marine",no(),function() invoke("StartQuest","Marine") end)

    elseif name=="Fruit" then
        button(frame,"Xem trái đang bán",no(),function() local f=invoke("GetFruits",false) if type(f)=="table" then local l={} for _,x in pairs(f) do if x.OnSale then table.insert(l,x.Name or "?") end end print("[Xnhau] Trái đang bán:",table.concat(l,", ")) end end)
        button(frame,"Mua Rocket",no(),function() invoke("PurchaseRawFruit","Rocket") end)

    elseif name=="UI / Color" then
        local presets={{name="Xanh Logo",c=Color3.fromRGB(45,140,255)},{name="Tím Neon",c=Color3.fromRGB(165,85,255)},{name="Hồng Glass",c=Color3.fromRGB(255,80,140)},{name="Xanh Lá",c=Color3.fromRGB(70,230,150)},{name="Vàng Gold",c=Color3.fromRGB(255,195,70)},{name="Đỏ Cam",c=Color3.fromRGB(255,105,70)},{name="Cyan Băng",c=Color3.fromRGB(75,220,255)}}
        for _,p in ipairs(presets) do button(frame,"Màu: "..p.name,no(),function() S.Theme=p.c applyTheme() end) end
        slider(frame,"Đỏ (R)",0,255,45,no(),function(v) local c=S.Theme S.Theme=Color3.fromRGB(v,math.floor(c.G*255),math.floor(c.B*255)) applyTheme() end)
        slider(frame,"Xanh lá (G)",0,255,140,no(),function(v) local c=S.Theme S.Theme=Color3.fromRGB(math.floor(c.R*255),v,math.floor(c.B*255)) applyTheme() end)
        slider(frame,"Xanh dương (B)",0,255,255,no(),function(v) local c=S.Theme S.Theme=Color3.fromRGB(math.floor(c.R*255),math.floor(c.G*255),v) applyTheme() end)
        slider(frame,"Độ trong phông kính",20,90,math.floor((1-S.GlassT)*100),no(),function(v) S.GlassT=1-(v/100) applyTheme() end)
        toggle(frame,"Kính tối (Dark Glass)","Tắt = kính sáng",false,no(),function(v) S.DarkGlass=v applyTheme() end)
        toggle(frame,"Làm mờ hậu cảnh (Blur)","Bật/tắt BlurEffect",true,no(),function(v) S.Blur=v setBlur(v) end)
    end
end

for i,def in ipairs(TabDefs) do
    local name,icon=def[1],def[2]
    local btn=Instance.new("TextButton") btn.Size=UDim2.new(1,0,0,34) btn.BackgroundColor3=T.card btn.BackgroundTransparency=0.85 btn.Text="" btn.AutoButtonColor=false btn.BorderSizePixel=0 btn.LayoutOrder=i btn.Parent=TabScroll corner(btn,7)
    local bar=Instance.new("Frame") bar.Size=UDim2.new(0,3,0.6,0) bar.Position=UDim2.new(0,2,0.2,0) bar.BackgroundColor3=T.theme bar.BorderSizePixel=0 bar.Visible=false bar.Parent=btn corner(bar,2)
    local lbl=Instance.new("TextLabel") lbl.Size=UDim2.new(1,-16,1,0) lbl.Position=UDim2.new(0,12,0,0) lbl.BackgroundTransparency=1 lbl.Text=icon.." "..name lbl.TextColor3=T.text lbl.TextSize=13 lbl.Font=Enum.Font.Gotham lbl.TextXAlignment=Enum.TextXAlignment.Left lbl.Parent=btn
    local page=Instance.new("Frame") page.Size=UDim2.new(1,0,0,0) page.BackgroundTransparency=1 page.Visible=false page.Parent=CScroll
    local pl=Instance.new("UIListLayout") pl.SortOrder=Enum.SortOrder.LayoutOrder pl.Padding=UDim.new(0,8) pl.Parent=page
    buildPage(name,page)
    Pages[name]={frame=page,btn=btn,bar=bar}
    btn.MouseButton1Click:Connect(function()
        S.ActiveTab=name
        for tn,d in pairs(Pages) do local a=(tn==name) d.frame.Visible=a d.bar.Visible=a d.btn.BackgroundTransparency=a and 0.55 or 0.85 end
    end)
    addRefresh(function() lbl.TextColor3=T.text bar.BackgroundColor3=T.theme btn.BackgroundColor3=T.card end)
end

for _,d in pairs(Pages) do d.frame.Size=UDim2.new(1,0,0,0) d.frame.AutomaticSize=Enum.AutomaticSize.Y end
Search:GetPropertyChangedSignal("Text"):Connect(function() local q=Search.Text:lower() for n,d in pairs(Pages) do d.btn.Visible=(q=="" or n:lower():find(q,1,true)~=nil) end end)

if Pages["Farm"] then
    Pages["Farm"].frame.Visible=true Pages["Farm"].bar.Visible=true Pages["Farm"].btn.BackgroundTransparency=0.55
end

-- ============================================================
-- VÒNG LẶP
-- ============================================================
RunService.RenderStepped:Connect(function()
    if S.ESPPlayers then for _,p in pairs(Players:GetPlayers()) do if p~=LP and p.Character then if not S.ESPObjects[p] then createESP(p,Color3.fromRGB(255,80,80)) end updateESP(p.Character,p,p.Name) end end end
    if S.ESPMonsters then for _,m in ipairs(getMonsters()) do local k="m_"..tostring(m.model) if not S.ESPObjects[k] then createESP(k,Color3.fromRGB(255,200,80)) end updateESP(m.model,k,m.name) end end
    if S.KillAura then local r=getRoot() if r then for _,m in ipairs(getMonsters()) do if (m.hrp.Position-r.Position).Magnitude<=S.AuraRange then attackTools() break end end end end
    if S.FastAttack then attackTools() end
end)

LP.Idled:Connect(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new()) end)

print("[Xnhau Hub] Glass Edition đã tải! Logo: rbxassetid://103851320315196")
