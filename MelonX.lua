-- MELON X — single-file build
-- Вставить в Xeno целиком и выполнить.

-- ============================================================
-- Core/Utils
-- ============================================================
local Utils = {}

function Utils.GetGuiParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

function Utils.New(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

function Utils.Corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = radius or UDim.new(0, 12)
    c.Parent = parent
    return c
end

function Utils.Stroke(parent, color, transparency, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(147, 51, 234)
    s.Transparency = transparency or 0.5
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

-- ============================================================
-- UI/Theme
-- ============================================================
local Theme = {
    Bg          = Color3.fromRGB(18, 14, 26),
    Card        = Color3.fromRGB(28, 22, 40),
    CardActive  = Color3.fromRGB(48, 32, 72),
    Border      = Color3.fromRGB(147, 51, 234),
    Accent      = Color3.fromRGB(168, 85, 247),
    AccentSoft  = Color3.fromRGB(216, 180, 254),
    Text        = Color3.fromRGB(244, 240, 255),
    Muted       = Color3.fromRGB(166, 154, 188),
    Good        = Color3.fromRGB(74, 222, 128),
    Warn        = Color3.fromRGB(250, 204, 21),
    Danger      = Color3.fromRGB(248, 113, 113),
    Font        = Enum.Font.GothamMedium,
    FontBold    = Enum.Font.GothamBold,
}

-- ============================================================
-- Core/Config
-- ============================================================
local Config = {}
Config.__index = Config

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = deepCopy(v) end
    return out
end

local function merge(base, over)
    local out = deepCopy(base)
    for k, v in pairs(over) do
        if type(v) == "table" and type(out[k]) == "table" then
            out[k] = merge(out[k], v)
        else
            out[k] = v
        end
    end
    return out
end

function Config.new(file, defaults)
    local self = setmetatable({}, Config)
    self.file = file
    self.defaults = defaults
    self.data = deepCopy(defaults)
    if isfile and readfile and isfile(file) then
        local ok, raw = pcall(readfile, file)
        if ok and raw and #raw > 0 then
            local ok2, parsed = pcall(function()
                return game:GetService("HttpService"):JSONDecode(raw)
            end)
            if ok2 and type(parsed) == "table" then
                self.data = merge(defaults, parsed)
            end
        end
    end
    return self
end

function Config:Get(key) return self.data[key] end
function Config:Set(key, value) self.data[key] = value end

function Config:Save()
    if not writefile then return false end
    local ok, json = pcall(function()
        return game:GetService("HttpService"):JSONEncode(self.data)
    end)
    if not ok then return false end
    return pcall(writefile, self.file, json)
end

-- ============================================================
-- UI/Window
-- ============================================================
local UserInputService = game:GetService("UserInputService")

local Window = {}
Window.__index = Window

function Window.new(title)
    local self = setmetatable({}, Window)
    self.Tabs = {}
    self.Connections = {}

    self.ScreenGui = Utils.New("ScreenGui", {
        Name = "MelonX_Window",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 100,
    }, Utils.GetGuiParent())

    self.Frame = Utils.New("Frame", {
        Size = UDim2.fromOffset(600, 470),
        Position = UDim2.new(0.5, -300, 0.5, -235),
        BackgroundColor3 = Theme.Bg,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
    }, self.ScreenGui)
    Utils.Corner(self.Frame, UDim.new(0, 18))
    Utils.Stroke(self.Frame, Theme.Border, 0.5, 1.5)

    self.TitleBar = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 46),
        BackgroundTransparency = 1,
    }, self.Frame)

    Utils.New("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0),
        Position = UDim2.fromOffset(20, 0),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = Theme.Text,
        TextSize = 17,
        Font = Theme.FontBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, self.TitleBar)

    local closeBtn = Utils.New("TextButton", {
        Size = UDim2.fromOffset(30, 30),
        Position = UDim2.new(1, -44, 0.5, -15),
        BackgroundColor3 = Theme.Danger,
        BackgroundTransparency = 0.15,
        Text = "×",
        TextColor3 = Theme.Text,
        TextSize = 20,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, self.TitleBar)
    Utils.Corner(closeBtn, UDim.new(0, 9))
    closeBtn.MouseButton1Click:Connect(function() self:Destroy() end)

    self.TabRow = Utils.New("Frame", {
        Size = UDim2.new(1, -40, 0, 36),
        Position = UDim2.fromOffset(20, 54),
        BackgroundTransparency = 1,
    }, self.Frame)

    self.Content = Utils.New("Frame", {
        Size = UDim2.new(1, -40, 1, -110),
        Position = UDim2.fromOffset(20, 98),
        BackgroundTransparency = 1,
    }, self.Frame)

    self:_makeDraggable()
    return self
end

function Window:_makeDraggable()
    local dragging, startPos, startMouse = false, nil, nil
    table.insert(self.Connections, self.TitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            startPos = self.Frame.Position
            startMouse = input.Position
        end
    end))
    table.insert(self.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local d = input.Position - startMouse
            self.Frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y
            )
        end
    end))
    table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))
end

function Window:Tab(name)
    local idx = #self.Tabs
    local btn = Utils.New("TextButton", {
        Size = UDim2.fromOffset(96, 32),
        Position = UDim2.fromOffset(idx * 102, 0),
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 0.15,
        Text = name,
        TextColor3 = Theme.Muted,
        TextSize = 12,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, self.TabRow)
    Utils.Corner(btn, UDim.new(0, 10))

    local page = Utils.New("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.Accent,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        Visible = false,
    }, self.Content)

    local tab = { Button = btn, Page = page, Y = 0 }
    table.insert(self.Tabs, tab)
    btn.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    if idx == 0 then self:SelectTab(tab) end
    return tab
end

function Window:SelectTab(tab)
    for _, t in ipairs(self.Tabs) do
        local on = (t == tab)
        t.Page.Visible = on
        t.Button.TextColor3 = on and Theme.Text or Theme.Muted
        t.Button.BackgroundColor3 = on and Theme.CardActive or Theme.Card
    end
end

function Window:_row(tab, h)
    local y = tab.Y
    tab.Y = tab.Y + h + 6
    return y
end

function Window:Toggle(tab, label, default, cb)
    local y = self:_row(tab, 30)
    local row = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        Position = UDim2.fromOffset(0, y),
        BackgroundTransparency = 1,
    }, tab.Page)
    Utils.New("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local state = default
    local btn = Utils.New("TextButton", {
        Size = UDim2.fromOffset(56, 24),
        Position = UDim2.new(1, -56, 0.5, -12),
        BackgroundColor3 = state and Theme.Accent or Theme.Card,
        BackgroundTransparency = state and 0.05 or 0.2,
        Text = state and "ON" or "OFF",
        TextColor3 = Theme.Text,
        TextSize = 11,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, row)
    Utils.Corner(btn, UDim.new(0, 8))
    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.Text = state and "ON" or "OFF"
        btn.BackgroundColor3 = state and Theme.Accent or Theme.Card
        btn.BackgroundTransparency = state and 0.05 or 0.2
        cb(state)
    end)
    return btn
end

function Window:Slider(tab, label, min, max, default, cb)
    local y = self:_row(tab, 48)
    local row = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        Position = UDim2.fromOffset(0, y),
        BackgroundTransparency = 1,
    }, tab.Page)
    Utils.New("TextLabel", {
        Size = UDim2.new(1, -80, 0, 18),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local valueLabel = Utils.New("TextLabel", {
        Size = UDim2.fromOffset(60, 18),
        Position = UDim2.new(1, -60, 0, 0),
        BackgroundTransparency = 1,
        Text = tostring(default),
        TextColor3 = Theme.AccentSoft,
        TextSize = 12,
        Font = Theme.FontBold,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)

    local track = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 8),
        Position = UDim2.fromOffset(0, 26),
        BackgroundColor3 = Theme.Card,
        BorderSizePixel = 0,
    }, row)
    Utils.Corner(track, UDim.new(0, 4))

    local fill = Utils.New("Frame", {
        Size = UDim2.new((default - min) / (max - min), 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
    }, track)
    Utils.Corner(fill, UDim.new(0, 4))

    local dragging = false
    local function updateFromX(x)
        local rel = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        local val = math.floor((min + (max - min) * rel) * 100 + 0.5) / 100
        fill.Size = UDim2.new(rel, 0, 1, 0)
        valueLabel.Text = tostring(val)
        cb(val)
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            updateFromX(input.Position.X)
        end
    end)
    table.insert(self.Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            updateFromX(input.Position.X)
        end
    end))
    table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))
end

function Window:Keybind(tab, label, default, cb)
    local y = self:_row(tab, 30)
    local row = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        Position = UDim2.fromOffset(0, y),
        BackgroundTransparency = 1,
    }, tab.Page)
    Utils.New("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local btn = Utils.New("TextButton", {
        Size = UDim2.fromOffset(80, 24),
        Position = UDim2.new(1, -80, 0.5, -12),
        BackgroundColor3 = Theme.CardActive,
        BackgroundTransparency = 0.15,
        Text = default,
        TextColor3 = Theme.AccentSoft,
        TextSize = 11,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, row)
    Utils.Corner(btn, UDim.new(0, 8))
    local listening = false
    btn.MouseButton1Click:Connect(function()
        listening = true
        btn.Text = "Press..."
    end)
    table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input)
        if listening and input.UserInputType == Enum.UserInputType.Keyboard then
            btn.Text = input.KeyCode.Name
            listening = false
            cb(input.KeyCode.Name)
        end
    end))
end

function Window:Button(tab, label, cb)
    local y = self:_row(tab, 32)
    local btn = Utils.New("TextButton", {
        Size = UDim2.new(1, 0, 0, 32),
        Position = UDim2.fromOffset(0, y),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.15,
        Text = label,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, tab.Page)
    Utils.Corner(btn, UDim.new(0, 10))
    btn.MouseButton1Click:Connect(cb)
end

function Window:Dropdown(tab, label, options, default, cb)
    local y = self:_row(tab, 34)
    local row = Utils.New("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        Position = UDim2.fromOffset(0, y),
        BackgroundTransparency = 1,
    }, tab.Page)
    Utils.New("TextLabel", {
        Size = UDim2.new(1, -160, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local idx = 1
    for i, opt in ipairs(options) do if opt == default then idx = i end end
    local btn = Utils.New("TextButton", {
        Size = UDim2.fromOffset(140, 26),
        Position = UDim2.new(1, -140, 0.5, -13),
        BackgroundColor3 = Theme.CardActive,
        BackgroundTransparency = 0.1,
        Text = options[idx],
        TextColor3 = Theme.AccentSoft,
        TextSize = 12,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, row)
    Utils.Corner(btn, UDim.new(0, 8))
    btn.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        btn.Text = options[idx]
        cb(options[idx])
    end)
end

function Window:Destroy()
    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    self.Connections = {}
    if self.ScreenGui then self.ScreenGui:Destroy() end
end

-- ============================================================
-- Features/ESP
-- ============================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ESP = {}
ESP.__index = ESP

function ESP.new(config)
    local self = setmetatable({}, ESP)
    self.Config = {
        enabled = false, boxes = true, health = true,
        names = true, distance = true, maxDistance = 500, teamCheck = true,
    }
    for k, v in pairs(config or {}) do self.Config[k] = v end
    self.Drawings = {}
    self.Running = false
    return self
end

function ESP:SetOption(k, v) self.Config[k] = v end
function ESP:SetEnabled(v) self.Config.enabled = v end

function ESP:_isEnemy(player)
    if not self.Config.teamCheck then return true end
    local lp = Players.LocalPlayer
    if not lp or not lp.Team then return true end
    if player.Team == nil then return true end
    return player.Team ~= lp.Team
end

function ESP:_getOrCreate(player)
    if self.Drawings[player] then return self.Drawings[player] end
    local D = self.Drawing
    local d = {}
    d.box = D.new("Square"); d.box.Thickness = 1.5
    d.box.Color = Color3.fromRGB(168, 85, 247); d.box.Filled = false; d.box.Visible = false
    d.name = D.new("Text"); d.name.Size = 14
    d.name.Color = Color3.fromRGB(244, 240, 255)
    d.name.Outline = true; d.name.OutlineColor = Color3.fromRGB(0, 0, 0); d.name.Center = true
    d.healthBg = D.new("Square"); d.healthBg.Filled = true; d.healthBg.Color = Color3.fromRGB(0, 0, 0)
    d.healthFg = D.new("Square"); d.healthFg.Filled = true; d.healthFg.Color = Color3.fromRGB(74, 222, 128)
    d.dist = D.new("Text"); d.dist.Size = 12
    d.dist.Color = Color3.fromRGB(200, 200, 200); d.dist.Outline = true; d.dist.Center = true
    self.Drawings[player] = d
    return d
end

function ESP:_hideAll(d)
    d.box.Visible = false; d.name.Visible = false
    d.healthBg.Visible = false; d.healthFg.Visible = false; d.dist.Visible = false
end

function ESP:Start()
    if self.Running then return end
    if not Drawing then
        warn("[MELON X] Drawing library недоступна")
        return
    end
    self.Running = true
    self.Drawing = Drawing

    RunService.RenderStepped:Connect(function()
        if not self.Running then return end
        local camera = Workspace.CurrentCamera
        local lp = Players.LocalPlayer
        local localChar = lp and lp.Character
        local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")

        for _, player in ipairs(Players:GetPlayers()) do
            local d = self.Drawings[player]
            local shouldDraw, distance = false, 0
            local char = player.Character
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local head = char and char:FindFirstChild("Head")

            if self.Config.enabled and player ~= lp and camera and char and humanoid
                and root and head and humanoid.Health > 0 and self:_isEnemy(player) then
                distance = localRoot and (root.Position - localRoot.Position).Magnitude or 0
                if distance <= self.Config.maxDistance then shouldDraw = true end
            end

            local screenTop, screenBottom
            if shouldDraw then
                local headPos = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
                local footPos = camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
                if headPos.Z > 0 and footPos.Z > 0 then
                    screenTop = Vector2.new(headPos.X, headPos.Y)
                    screenBottom = Vector2.new(footPos.X, footPos.Y)
                else
                    shouldDraw = false
                end
            end

            if not shouldDraw then
                if d then self:_hideAll(d) end
            else
                d = self:_getOrCreate(player)
                local height = math.abs(screenBottom.Y - screenTop.Y)
                local width = height * 0.55
                local left = screenTop.X - width / 2

                if self.Config.boxes then
                    d.box.Size = Vector2.new(width, height)
                    d.box.Position = Vector2.new(left, screenTop.Y)
                    d.box.Visible = true
                else d.box.Visible = false end

                if self.Config.health then
                    local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
                    d.healthBg.Size = Vector2.new(4, height)
                    d.healthBg.Position = Vector2.new(left - 8, screenTop.Y)
                    d.healthBg.Visible = true
                    d.healthFg.Size = Vector2.new(4, height * ratio)
                    d.healthFg.Position = Vector2.new(left - 8, screenTop.Y + height * (1 - ratio))
                    d.healthFg.Color = ratio > 0.5 and Color3.fromRGB(74, 222, 128)
                        or (ratio > 0.25 and Color3.fromRGB(250, 204, 21) or Color3.fromRGB(248, 113, 113))
                    d.healthFg.Visible = true
                else
                    d.healthBg.Visible = false; d.healthFg.Visible = false
                end

                if self.Config.names then
                    d.name.Position = Vector2.new(screenTop.X, screenTop.Y - 18)
                    d.name.Text = player.DisplayName; d.name.Visible = true
                else d.name.Visible = false end

                if self.Config.distance then
                    d.dist.Position = Vector2.new(screenTop.X, screenBottom.Y + 6)
                    d.dist.Text = string.format("%dm", math.floor(distance))
                    d.dist.Visible = true
                else d.dist.Visible = false end
            end
        end
    end)
end

-- ============================================================
-- Features/Aimbot
-- ============================================================
local Aimbot = {}
Aimbot.__index = Aimbot

function Aimbot.new(config)
    local self = setmetatable({}, Aimbot)
    self.Config = {
        enabled = false, key = "E", fov = 120, smooth = 0.25,
        visibleOnly = true, teamCheck = true,
    }
    for k, v in pairs(config or {}) do self.Config[k] = v end
    self.AimKeyDown = false
    return self
end

function Aimbot:SetOption(k, v) self.Config[k] = v end
function Aimbot:SetEnabled(v) self.Config.enabled = v end

function Aimbot:_isEnemy(player)
    if not self.Config.teamCheck then return true end
    local lp = Players.LocalPlayer
    if not lp or not lp.Team then return true end
    if player.Team == nil then return true end
    return player.Team ~= lp.Team
end

function Aimbot:_isVisible(targetChar)
    local lp = Players.LocalPlayer
    local localChar = lp and lp.Character
    if not localChar then return true end
    local cam = Workspace.CurrentCamera
    if not cam then return true end
    local head = targetChar:FindFirstChild("Head")
    if not head then return false end
    local origin = cam.CFrame.Position
    local dir = head.Position - origin
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = { localChar, targetChar }
    return Workspace:Raycast(origin, dir, rp) == nil
end

function Aimbot:_findTarget()
    local lp = Players.LocalPlayer
    local cam = Workspace.CurrentCamera
    if not lp or not cam then return nil end
    local center = cam.ViewportSize / 2
    local best, bestDist = nil, self.Config.fov

    for _, player in ipairs(Players:GetPlayers()) do
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local head = char and char:FindFirstChild("Head")
        if player ~= lp and char and hum and head and hum.Health > 0 and self:_isEnemy(player) then
            local sp = cam:WorldToViewportPoint(head.Position)
            if sp.Z > 0 then
                local dist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                local vis = (not self.Config.visibleOnly) or self:_isVisible(char)
                if dist <= self.Config.fov and vis and dist < bestDist then
                    bestDist = dist
                    best = { player = player, character = char, head = head, screenPos = Vector2.new(sp.X, sp.Y) }
                end
            end
        end
    end
    return best
end

function Aimbot:Start()
    UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode.Name == self.Config.key then self.AimKeyDown = true end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.KeyCode.Name == self.Config.key then self.AimKeyDown = false end
    end)

    RunService.RenderStepped:Connect(function()
        if not self.Config.enabled or not self.AimKeyDown then return end
        local target = self:_findTarget()
        if not target then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local delta = target.screenPos - cam.ViewportSize / 2
        local step = delta * self.Config.smooth
        if mousemoverel then mousemoverel(step.X, step.Y) end
    end)
end

-- ============================================================
-- Features/Speed
-- ============================================================
local Speed = {}
Speed.__index = Speed

function Speed.new()
    return setmetatable({ value = 16, applied = false }, Speed)
end

function Speed:Apply(value)
    self.value = value
    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = value
        self.applied = true
    end
end

function Speed:Reset()
    self:Apply(16)
    self.applied = false
end

-- ============================================================
-- Features/SilentAim
-- ============================================================
local SilentAim = {}
SilentAim.__index = SilentAim

function SilentAim.new(config)
    local self = setmetatable({}, SilentAim)
    self.Config = {
        enabled = false,
        key = "R",
        fov = 250,
        teamCheck = true,
        wallCheck = false,
        priority = "Crosshair",
        remoteNames = {},
        remotePatterns = {
            "Shoot", "Fire", "Hit", "Bullet", "Attack",
            "Damage", "Click", "Ray", "Shot", "Blaster",
        },
        logRemotes = false,
        argMode = "Auto",
    }
    for k, v in pairs(config or {}) do self.Config[k] = v end
    self.KeyDown = true
    self.OldNamecall = nil
    self.Hooked = false
    self.Stats = { calls = 0, replaced = 0, lastRemote = nil }
    return self
end

function SilentAim:SetOption(k, v) self.Config[k] = v end
function SilentAim:SetEnabled(v) self.Config.enabled = v end

function SilentAim:_isEnemy(player)
    if not self.Config.teamCheck then return true end
    local lp = Players.LocalPlayer
    if not lp or not lp.Team then return true end
    if player.Team == nil then return true end
    return player.Team ~= lp.Team
end

function SilentAim:_isVisible(targetChar)
    local lp = Players.LocalPlayer
    local localChar = lp and lp.Character
    local cam = Workspace.CurrentCamera
    if not localChar or not cam then return true end
    local head = targetChar:FindFirstChild("Head")
    if not head then return false end
    local origin = cam.CFrame.Position
    local dir = head.Position - origin
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = { localChar, targetChar }
    return Workspace:Raycast(origin, dir, rp) == nil
end

function SilentAim:FindTarget()
    local lp = Players.LocalPlayer
    local cam = Workspace.CurrentCamera
    if not lp or not cam then return nil end
    local center = cam.ViewportSize / 2
    local localChar = lp.Character
    local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")

    local best, bestScore = nil, math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local head = char and char:FindFirstChild("Head")
        if player ~= lp and char and hum and head and hum.Health > 0 and self:_isEnemy(player) then
            local sp = cam:WorldToViewportPoint(head.Position)
            if sp.Z > 0 then
                local pixelDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                local worldDist = localRoot and (head.Position - localRoot.Position).Magnitude or 0
                local score
                if self.Config.priority == "Distance" then score = worldDist
                elseif self.Config.priority == "Health" then score = hum.Health
                else score = pixelDist end

                local inFov = (self.Config.priority == "Distance")
                    or pixelDist <= self.Config.fov
                local vis = (not self.Config.wallCheck) or self:_isVisible(char)
                if inFov and vis and score < bestScore then
                    bestScore = score
                    best = { player = player, character = char, head = head }
                end
            end
        end
    end
    return best
end

function SilentAim:_matchesRemote(remote)
    local name = remote.Name
    for _, exact in ipairs(self.Config.remoteNames) do
        if name == exact then return true end
    end
    for _, pat in ipairs(self.Config.remotePatterns) do
        if string.find(name, pat, 1, true) then return true end
    end
    return false
end

function SilentAim:_modifyArgs(args, target)
    local cam = Workspace.CurrentCamera
    if not cam then return nil end
    local targetPos = target.head.Position
    local camPos = cam.CFrame.Position
    local dir = (targetPos - camPos)
    if dir.Magnitude < 0.001 then return nil end
    local dirUnit = dir.Unit
    local newArgs = table.clone(args)
    local replaced = false

    for i, v in ipairs(newArgs) do
        if self.Config.argMode == "Auto" then
            if typeof(v) == "Vector3" then
                if v.Magnitude > 5 and v.Magnitude < 10000 then
                    newArgs[i] = dirUnit * v.Magnitude
                    replaced = true
                else
                    newArgs[i] = targetPos
                    replaced = true
                end
            elseif typeof(v) == "CFrame" then
                newArgs[i] = CFrame.lookAt(v.Position, targetPos)
                replaced = true
            elseif typeof(v) == "Vector2" then
                local sp = cam:WorldToViewportPoint(targetPos)
                newArgs[i] = Vector2.new(sp.X, sp.Y)
                replaced = true
            elseif typeof(v) == "Instance" then
                if v:IsA("Model") or v:IsA("BasePart") then
                    newArgs[i] = target.character
                    replaced = true
                end
            end
        elseif self.Config.argMode == "Direction" then
            if typeof(v) == "Vector3" then
                newArgs[i] = dirUnit
                replaced = true
            end
        elseif self.Config.argMode == "Position" then
            if typeof(v) == "Vector3" or typeof(v) == "CFrame" then
                newArgs[i] = (typeof(v) == "CFrame") and CFrame.new(targetPos) or targetPos
                replaced = true
            end
        end
    end
    return newArgs, replaced
end

function SilentAim:Start()
    if self.Hooked then return end
    if not hookmetamethod or not getnamecallmethod or not newcclosure then
        warn("[MELON X] executor не даёт hookmetamethod — SilentAim не запущен")
        return
    end
    self.OldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(selfObj, ...)
        local method = getnamecallmethod()
        local args = { ... }

        if self.Config.logRemotes and (method == "FireServer" or method == "InvokeServer") then
            print(string.format("[SilentAim/log] %s:%s args=%d", selfObj.ClassName, selfObj.Name, #args))
            for i, a in ipairs(args) do
                print(string.format("   [%d] %s %s", i, typeof(a), tostring(a)))
            end
        end

        if self.Config.enabled and self.KeyDown and (method == "FireServer" or method == "InvokeServer")
            and self:_matchesRemote(selfObj) then
            self.Stats.calls += 1
            self.Stats.lastRemote = selfObj.Name
            local target = self:FindTarget()
            if target then
                local newArgs, replaced = self:_modifyArgs(args, target)
                if replaced and newArgs then
                    self.Stats.replaced += 1
                    return self.OldNamecall(selfObj, table.unpack(newArgs))
                end
            end
        end

        return self.OldNamecall(selfObj, ...)
    end))

    UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if self.Config.key == "None" or input.KeyCode.Name == self.Config.key then
            self.KeyDown = true
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if self.Config.key == "None" then return end
        if input.KeyCode.Name == self.Config.key then self.KeyDown = false end
    end)

    self.Hooked = true
end

function SilentAim:DumpRemotes()
    local RS = game:GetService("ReplicatedStorage")
    print("[SilentAim] Remotes в ReplicatedStorage:")
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then
            print(string.format("  %s  (%s)  parent=%s", d.Name, d.ClassName, d.Parent and d.Parent:GetFullName() or "?"))
        end
    end
end

function SilentAim:Stop()
    if self.OldNamecall then
        pcall(function()
            hookmetamethod(game, "__namecall", self.OldNamecall)
        end)
        self.OldNamecall = nil
        self.Hooked = false
    end
end

-- ============================================================
-- Features/Visuals
-- ============================================================
local Lighting = game:GetService("Lighting")

local Visuals = {}
Visuals.__index = Visuals

Visuals.SkyPresets = {
    None      = nil,
    Night     = { Bk = "", Dn = "", Ft = "", Lf = "", Rt = "", Up = "" },
    Space     = { Bk = "", Dn = "", Ft = "", Lf = "", Rt = "", Up = "" },
    Cyberpunk = { Bk = "", Dn = "", Ft = "", Lf = "", Rt = "", Up = "" },
}

Visuals.LightingPresets = {
    Default   = { Ambient = Color3.fromRGB(70, 70, 70), OutdoorAmbient = Color3.fromRGB(128, 128, 128),
                  Brightness = 2, ClockTime = 14, FogColor = Color3.fromRGB(192, 192, 192),
                  FogStart = 0, FogEnd = 100000 },
    Night     = { Ambient = Color3.fromRGB(20, 24, 40), OutdoorAmbient = Color3.fromRGB(35, 40, 65),
                  Brightness = 1, ClockTime = 0, FogColor = Color3.fromRGB(15, 20, 35),
                  FogStart = 50, FogEnd = 600 },
    Sunset    = { Ambient = Color3.fromRGB(120, 80, 70), OutdoorAmbient = Color3.fromRGB(200, 130, 90),
                  Brightness = 2.2, ClockTime = 18, FogColor = Color3.fromRGB(230, 150, 100),
                  FogStart = 0, FogEnd = 1200 },
    Cyberpunk = { Ambient = Color3.fromRGB(40, 10, 80), OutdoorAmbient = Color3.fromRGB(90, 30, 160),
                  Brightness = 2.5, ClockTime = 1, FogColor = Color3.fromRGB(30, 0, 60),
                  FogStart = 30, FogEnd = 500 },
    Fog       = { Ambient = Color3.fromRGB(150, 150, 150), OutdoorAmbient = Color3.fromRGB(180, 180, 180),
                  Brightness = 2, ClockTime = 12, FogColor = Color3.fromRGB(200, 200, 200),
                  FogStart = 20, FogEnd = 250 },
}

function Visuals.new()
    return setmetatable({ applied = false, saved = nil }, Visuals)
end

function Visuals:_saveOnce()
    if self.saved then return end
    self.saved = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime,
        FogColor = Lighting.FogColor,
        FogStart = Lighting.FogStart,
        FogEnd = Lighting.FogEnd,
    }
end

function Visuals:ApplySkybox(presetName)
    local preset = Visuals.SkyPresets[presetName]
    if not preset then return end
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if not sky then
        sky = Instance.new("Sky")
        sky.Parent = Lighting
    end
    sky.SkyboxBk = preset.Bk
    sky.SkyboxDn = preset.Dn
    sky.SkyboxFt = preset.Ft
    sky.SkyboxLf = preset.Lf
    sky.SkyboxRt = preset.Rt
    sky.SkyboxUp = preset.Up
end

function Visuals:ApplyLighting(presetName)
    local p = Visuals.LightingPresets[presetName]
    if not p then return end
    self:_saveOnce()
    Lighting.Ambient = p.Ambient
    Lighting.OutdoorAmbient = p.OutdoorAmbient
    Lighting.Brightness = p.Brightness
    Lighting.ClockTime = p.ClockTime
    Lighting.FogColor = p.FogColor
    Lighting.FogStart = p.FogStart
    Lighting.FogEnd = p.FogEnd
end

function Visuals:SetAtmosphere(enabled, density, haze, glare, color)
    local atm = Lighting:FindFirstChildOfClass("Atmosphere")
    if not atm then
        if not enabled then return end
        atm = Instance.new("Atmosphere")
        atm.Parent = Lighting
    end
    atm.Density = density or 0.3
    atm.Haze = haze or 1.5
    atm.Glare = glare or 0.5
    atm.Color = color or Color3.fromRGB(199, 199, 199)
    atm.Enabled = enabled ~= false
end

function Visuals:SetPost(effectClass, enabled, props)
    local e = Lighting:FindFirstChildOfClass(effectClass)
    if not e then
        if not enabled then return end
        e = Instance.new(effectClass)
        e.Parent = Lighting
    end
    if props then
        for k, v in pairs(props) do e[k] = v end
    end
    e.Enabled = enabled
    return e
end

function Visuals:SetBloom(enabled, intensity, size, threshold)
    return self:SetPost("BloomEffect", enabled, {
        Intensity = intensity or 1.2, Size = size or 24, Threshold = threshold or 1,
    })
end

function Visuals:SetColorCorrection(enabled, brightness, contrast, saturation, tint)
    return self:SetPost("ColorCorrectionEffect", enabled, {
        Brightness = brightness or 0,
        Contrast = contrast or 0,
        Saturation = saturation or 0.2,
        TintColor = tint or Color3.fromRGB(255, 255, 255),
    })
end

function Visuals:SetSunRays(enabled, intensity, spread)
    return self:SetPost("SunRaysEffect", enabled, {
        Intensity = intensity or 0.2, Spread = spread or 1,
    })
end

function Visuals:SetDoF(enabled, near, far, focus)
    return self:SetPost("DepthOfFieldEffect", enabled, {
        FarIntensity = far or 0.1, FocusDistance = focus or 20, NearIntensity = near or 0.1,
    })
end

function Visuals:SetClouds(enabled, cover, density, color)
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    local ok, clouds = pcall(function() return terrain.Clouds end)
    if not ok or not clouds then return end
    pcall(function()
        clouds.Enabled = enabled
        if cover then clouds.Cover = cover end
        if density then clouds.Density = density end
        if color then clouds.Color = color end
    end)
end

function Visuals:SetGlobalShadows(enabled)
    Lighting.GlobalShadows = enabled
end

function Visuals:Restore()
    if not self.saved then return end
    local s = self.saved
    Lighting.Ambient = s.Ambient
    Lighting.OutdoorAmbient = s.OutdoorAmbient
    Lighting.Brightness = s.Brightness
    Lighting.ClockTime = s.ClockTime
    Lighting.FogColor = s.FogColor
    Lighting.FogStart = s.FogStart
    Lighting.FogEnd = s.FogEnd
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky then sky:Destroy() end
    self.saved = nil
end

-- ============================================================
-- Features/Reducers
-- ============================================================
local Reducers = {}
Reducers.__index = Reducers

local TARGETS = {
    "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire",
    "Sparkles", "Explosion", "Decal", "Texture",
}

function Reducers.new()
    local self = setmetatable({}, Reducers)
    self.Enabled = false
    self.Saved = setmetatable({}, { __mode = "k" })
    self.Conn = nil
    return self
end

function Reducers:_hide(inst)
    if self.Saved[inst] then return end
    if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
        or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles")
        or inst:IsA("Explosion") then
        self.Saved[inst] = inst.Enabled
        inst.Enabled = false
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        self.Saved[inst] = inst.Transparency
        inst.Transparency = 1
    end
end

function Reducers:Enable()
    if self.Enabled then return end
    self.Enabled = true

    Lighting.GlobalShadows = false
    for _, cls in ipairs({ "BloomEffect", "SunRaysEffect", "DepthOfFieldEffect", "ColorCorrectionEffect" }) do
        local e = Lighting:FindFirstChildOfClass(cls)
        if e then
            self.Saved[e] = e.Enabled
            e.Enabled = false
        end
    end

    local function scan(root)
        for _, inst in ipairs(root:GetDescendants()) do
            for _, cls in ipairs(TARGETS) do
                if inst:IsA(cls) then
                    self:_hide(inst)
                    break
                end
            end
        end
    end
    pcall(scan, Workspace)

    self.Conn = Workspace.DescendantAdded:Connect(function(inst)
        if not self.Enabled then return end
        for _, cls in ipairs(TARGETS) do
            if inst:IsA(cls) then
                self:_hide(inst)
                break
            end
        end
    end)
end

function Reducers:Disable()
    if not self.Enabled then return end
    self.Enabled = false
    if self.Conn then
        self.Conn:Disconnect()
        self.Conn = nil
    end
    for inst, old in pairs(self.Saved) do
        if inst and inst.Parent then
            if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
                or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles")
                or inst:IsA("Explosion") then
                inst.Enabled = old
            elseif inst:IsA("Decal") or inst:IsA("Texture") then
                inst.Transparency = old
            elseif inst:IsA("BloomEffect") or inst:IsA("SunRaysEffect")
                or inst:IsA("DepthOfFieldEffect") or inst:IsA("ColorCorrectionEffect") then
                inst.Enabled = old
            end
        end
        self.Saved[inst] = nil
    end
    Lighting.GlobalShadows = true
end

function Reducers:Toggle(v)
    if v then self:Enable() else self:Disable() end
end

-- ============================================================
-- Features/CustomHUD
-- ============================================================
local TweenService = game:GetService("TweenService")

local HUD = {}
HUD.__index = HUD

function HUD.new(config)
    local self = setmetatable({}, HUD)
    self.Config = config or {}
    self.Connections = {}
    self.FrameAccum = 0
    self.FrameTime = 0
    self.Fps = 60

    self.Root = Utils.New("ScreenGui", {
        Name = "MelonX_HUD",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 50,
    }, Utils.GetGuiParent())

    self:_build()
    self:_bindLoop()
    return self
end

function HUD:_build()
    local lp = Players.LocalPlayer
    local dock = Utils.New("Frame", {
        Size = UDim2.fromOffset(330, 64),
        Position = UDim2.new(0, 18, 1, -84),
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 0.12,
    }, self.Root)
    Utils.Corner(dock, UDim.new(0, 14))
    Utils.Stroke(dock, Theme.Border, 0.55)

    local av = Utils.New("Frame", {
        Size = UDim2.fromOffset(42, 42),
        Position = UDim2.fromOffset(12, 11),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.15,
    }, dock)
    Utils.Corner(av, UDim.new(0, 21))
    Utils.New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = string.sub(lp.DisplayName, 1, 1):upper(),
        TextColor3 = Theme.Text,
        TextSize = 20,
        Font = Theme.FontBold,
    }, av)

    Utils.New("TextLabel", {
        Size = UDim2.fromOffset(170, 18),
        Position = UDim2.fromOffset(64, 10),
        BackgroundTransparency = 1,
        Text = lp.DisplayName,
        TextColor3 = Theme.Text,
        TextSize = 14,
        Font = Theme.FontBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, dock)

    local hpBack = Utils.New("Frame", {
        Size = UDim2.fromOffset(160, 7),
        Position = UDim2.fromOffset(64, 33),
        BackgroundColor3 = Color3.fromRGB(45, 35, 62),
        BorderSizePixel = 0,
    }, dock)
    Utils.Corner(hpBack, UDim.new(0, 4))
    self.HpFill = Utils.New("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Good,
        BorderSizePixel = 0,
    }, hpBack)
    Utils.Corner(self.HpFill, UDim.new(0, 4))

    self.HpText = Utils.New("TextLabel", {
        Size = UDim2.fromOffset(60, 16),
        Position = UDim2.fromOffset(232, 27),
        BackgroundTransparency = 1,
        Text = "100",
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Theme.Font,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, dock)

    local pill = Utils.New("Frame", {
        Size = UDim2.fromOffset(200, 22),
        Position = UDim2.new(0, 0, 1, 8),
        BackgroundColor3 = Theme.Bg,
        BackgroundTransparency = 0.15,
    }, dock)
    Utils.Corner(pill, UDim.new(0, 10))
    Utils.Stroke(pill, Theme.Border, 0.7)
    self.FpsLabel = Utils.New("TextLabel", {
        Size = UDim2.new(1, -8, 1, 0),
        Position = UDim2.fromOffset(4, 0),
        BackgroundTransparency = 1,
        Text = "MELON X • UI | 60 FPS",
        TextColor3 = Theme.Muted,
        TextSize = 11,
        Font = Theme.Font,
    }, pill)

    local badge = Utils.New("Frame", {
        Size = UDim2.fromOffset(90, 20),
        Position = UDim2.new(1, -96, 0, -26),
        BackgroundColor3 = Theme.CardActive,
        BackgroundTransparency = 0.15,
        Visible = false,
    }, dock)
    Utils.Corner(badge, UDim.new(0, 10))
    Utils.Stroke(badge, Theme.Accent, 0.4)
    Utils.New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "SILENT AIM",
        TextColor3 = Theme.AccentSoft,
        TextSize = 10,
        Font = Theme.FontBold,
    }, badge)
    self.SilentBadge = badge

    self:_bindCharacter(lp)
end

function HUD:SetSilentAimIndicator(on)
    if self.SilentBadge then self.SilentBadge.Visible = on and true or false end
end

function HUD:_bindCharacter(lp)
    local function attach(char)
        local hum = char:WaitForChild("Humanoid", 5)
        if not hum then return end
        self.Humanoid = hum
        self:_syncHealth()
        table.insert(self.Connections, hum.HealthChanged:Connect(function() self:_syncHealth() end))
    end
    if lp.Character then attach(lp.Character) end
    table.insert(self.Connections, lp.CharacterAdded:Connect(attach))
end

function HUD:_syncHealth()
    if not (self.Humanoid and self.HpFill and self.HpFill.Parent) then return end
    local ratio = math.clamp(self.Humanoid.Health / math.max(self.Humanoid.MaxHealth, 1), 0, 1)
    TweenService:Create(self.HpFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(ratio, 1) }):Play()
    self.HpFill.BackgroundColor3 = ratio > 0.5 and Theme.Good
        or (ratio > 0.25 and Theme.Warn or Theme.Danger)
    if self.HpText then self.HpText.Text = tostring(math.floor(self.Humanoid.Health + 0.5)) end
end

function HUD:_bindLoop()
    table.insert(self.Connections, RunService.RenderStepped:Connect(function(dt)
        self.FrameAccum += 1
        self.FrameTime += dt
        if self.FrameTime >= 0.5 then
            self.Fps = math.floor(self.FrameAccum / self.FrameTime + 0.5)
            self.FrameAccum = 0
            self.FrameTime = 0
            if self.FpsLabel and self.FpsLabel.Parent then
                self.FpsLabel.Text = string.format("MELON X • UI | %d FPS", self.Fps)
            end
        end
    end))
end

function HUD:Destroy()
    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    self.Connections = {}
    if self.Root then self.Root:Destroy() end
end

-- ============================================================
-- Features/CustomHotbar
-- ============================================================
local Hotbar = {}
Hotbar.__index = Hotbar

local SLOT_KEYS = {
    Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
    Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
}

function Hotbar.new(config)
    local self = setmetatable({}, Hotbar)
    self.Config = config or {}
    self.Slots = {}
    self.Connections = {}

    self.Root = Utils.New("ScreenGui", {
        Name = "MelonX_Hotbar",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 55,
    }, Utils.GetGuiParent())

    self:_build()
    self:_bindInput()
    return self
end

function Hotbar:_build()
    local dock = Utils.New("Frame", {
        Size = UDim2.fromOffset(470, 62),
        Position = UDim2.new(0.5, -235, 1, -78),
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 0.14,
    }, self.Root)
    Utils.Corner(dock, UDim.new(0, 16))
    Utils.Stroke(dock, Theme.Border, 0.55)

    for i = 1, 6 do
        local slot = Utils.New("Frame", {
            Name = "Slot" .. i,
            Size = UDim2.fromOffset(48, 48),
            Position = UDim2.fromOffset(10 + (i - 1) * 52, 7),
            BackgroundColor3 = Theme.CardActive,
            BackgroundTransparency = 0.25,
        }, dock)
        Utils.Corner(slot, UDim.new(0, 10))
        local stroke = Utils.Stroke(slot, Theme.Border, 0.75)
        Utils.New("TextLabel", {
            Size = UDim2.fromOffset(16, 14),
            Position = UDim2.fromOffset(5, 3),
            BackgroundTransparency = 1,
            Text = tostring(i),
            TextColor3 = Theme.AccentSoft,
            TextSize = 10,
            Font = Theme.FontBold,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, slot)
        self.Slots[i] = { Frame = slot, Stroke = stroke }
    end

    local ship = Utils.New("TextButton", {
        Size = UDim2.fromOffset(104, 34),
        Position = UDim2.new(1, -114, 0.5, -17),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.12,
        Text = "H  SHIPMENTS",
        TextColor3 = Theme.Text,
        TextSize = 11,
        Font = Theme.FontBold,
        AutoButtonColor = false,
    }, dock)
    Utils.Corner(ship, UDim.new(0, 10))
    ship.MouseButton1Click:Connect(function()
        if self.Config.OnShipmentsPressed then self.Config.OnShipmentsPressed() end
    end)
end

function Hotbar:SetActiveSlot(index)
    for i, s in ipairs(self.Slots) do
        local on = (i == index)
        s.Stroke.Color = on and Theme.Accent or Theme.Border
        s.Stroke.Transparency = on and 0.15 or 0.75
        s.Frame.BackgroundTransparency = on and 0.05 or 0.25
    end
end

function Hotbar:_bindInput()
    table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        for i, key in ipairs(SLOT_KEYS) do
            if input.KeyCode == key then
                self:SetActiveSlot(i)
                if self.Config.OnSlotPressed then self.Config.OnSlotPressed(i) end
                return
            end
        end
        if input.KeyCode == Enum.KeyCode.H and self.Config.OnShipmentsPressed then
            self.Config.OnShipmentsPressed()
        end
    end))
end

function Hotbar:Destroy()
    for _, c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    self.Connections = {}
    if self.Root then self.Root:Destroy() end
end

-- ============================================================
-- Инициализация
-- ============================================================
local cfg = Config.new("melonx_config.json", {
    ESP = { enabled = false, boxes = true, health = true, names = true, distance = true, maxDistance = 500, teamCheck = true },
    Aimbot = { enabled = false, key = "E", fov = 120, smooth = 0.25, visibleOnly = true, teamCheck = true },
    SilentAim = { enabled = false, key = "R", fov = 250, teamCheck = true, wallCheck = false, priority = "Crosshair" },
    Speed = { enabled = false, value = 16 },
    Visuals = { skybox = "None", lighting = "Default" },
    Reducers = { enabled = false },
})

local esp = ESP.new(cfg:Get("ESP"))
local aim = Aimbot.new(cfg:Get("Aimbot"))
local speed = Speed.new()
local silent = SilentAim.new(cfg:Get("SilentAim"))
local visuals = Visuals.new()
local reducers = Reducers.new()

esp:Start()
aim:Start()
silent:Start()

-- HUD и Hotbar — создаём ДО окна, чтобы колбэки их видели
local hud = HUD.new({})
local hotbar = Hotbar.new({
    OnShipmentsPressed = function() end,
})

local win = Window.new("MELON X")

-- TAB: Visuals (ESP)
local espTab = win:Tab("Visuals")
win:Toggle(espTab, "Enable ESP", cfg:Get("ESP").enabled, function(v) cfg:Get("ESP").enabled = v; esp:SetEnabled(v); cfg:Save() end)
win:Toggle(espTab, "Boxes", cfg:Get("ESP").boxes, function(v) esp:SetOption("boxes", v); cfg:Get("ESP").boxes = v; cfg:Save() end)
win:Toggle(espTab, "Health", cfg:Get("ESP").health, function(v) esp:SetOption("health", v); cfg:Get("ESP").health = v; cfg:Save() end)
win:Toggle(espTab, "Names", cfg:Get("ESP").names, function(v) esp:SetOption("names", v); cfg:Get("ESP").names = v; cfg:Save() end)
win:Toggle(espTab, "Distance", cfg:Get("ESP").distance, function(v) esp:SetOption("distance", v); cfg:Get("ESP").distance = v; cfg:Save() end)
win:Slider(espTab, "Max Distance", 50, 2000, cfg:Get("ESP").maxDistance, function(v) esp:SetOption("maxDistance", v); cfg:Get("ESP").maxDistance = v; cfg:Save() end)
win:Toggle(espTab, "Team Check", cfg:Get("ESP").teamCheck, function(v) esp:SetOption("teamCheck", v); cfg:Get("ESP").teamCheck = v; cfg:Save() end)

-- TAB: Combat
local combatTab = win:Tab("Combat")
win:Toggle(combatTab, "Enable Aimbot", cfg:Get("Aimbot").enabled, function(v) cfg:Get("Aimbot").enabled = v; aim:SetEnabled(v); cfg:Save() end)
win:Keybind(combatTab, "Aimbot Key", cfg:Get("Aimbot").key, function(k) aim:SetOption("key", k); cfg:Get("Aimbot").key = k; cfg:Save() end)
win:Slider(combatTab, "Aimbot FOV", 10, 500, cfg:Get("Aimbot").fov, function(v) aim:SetOption("fov", v); cfg:Get("Aimbot").fov = v; cfg:Save() end)
win:Slider(combatTab, "Aimbot Smooth", 0.05, 1, cfg:Get("Aimbot").smooth, function(v) aim:SetOption("smooth", v); cfg:Get("Aimbot").smooth = v; cfg:Save() end)
win:Toggle(combatTab, "Aimbot Visible Only", cfg:Get("Aimbot").visibleOnly, function(v) aim:SetOption("visibleOnly", v); cfg:Get("Aimbot").visibleOnly = v; cfg:Save() end)

win:Toggle(combatTab, "Enable Silent Aim", cfg:Get("SilentAim").enabled, function(v)
    cfg:Get("SilentAim").enabled = v; silent:SetEnabled(v); hud:SetSilentAimIndicator(v); cfg:Save()
end)
win:Keybind(combatTab, "Silent Aim Key", cfg:Get("SilentAim").key, function(k) silent:SetOption("key", k); cfg:Get("SilentAim").key = k; cfg:Save() end)
win:Slider(combatTab, "Silent Aim FOV", 50, 800, cfg:Get("SilentAim").fov, function(v) silent:SetOption("fov", v); cfg:Get("SilentAim").fov = v; cfg:Save() end)
win:Toggle(combatTab, "Silent Team Check", cfg:Get("SilentAim").teamCheck, function(v) silent:SetOption("teamCheck", v); cfg:Get("SilentAim").teamCheck = v; cfg:Save() end)
win:Toggle(combatTab, "Silent Wall Check", cfg:Get("SilentAim").wallCheck, function(v) silent:SetOption("wallCheck", v); cfg:Get("SilentAim").wallCheck = v; cfg:Save() end)
win:Dropdown(combatTab, "Silent Priority", { "Crosshair", "Distance", "Health" }, cfg:Get("SilentAim").priority, function(v)
    silent:SetOption("priority", v); cfg:Get("SilentAim").priority = v; cfg:Save()
end)
win:Button(combatTab, "Dump Remotes (консоль F9)", function() silent:DumpRemotes() end)
win:Button(combatTab, "Toggle Remote Log", function()
    silent.Config.logRemotes = not silent.Config.logRemotes
    print("[SilentAim] logRemotes =", silent.Config.logRemotes)
end)

-- TAB: Movement
local moveTab = win:Tab("Movement")
win:Slider(moveTab, "WalkSpeed", 16, 200, 16, function(v)
    if speed.applied then speed:Apply(v) end
end)
win:Toggle(moveTab, "Enable Speed", false, function(v)
    if v then speed:Apply(16) else speed:Reset() end
end)

-- TAB: World
local worldTab = win:Tab("World")
win:Dropdown(worldTab, "Skybox", { "None", "Night", "Space", "Cyberpunk" }, cfg:Get("Visuals").skybox, function(v)
    visuals:ApplySkybox(v); cfg:Get("Visuals").skybox = v; cfg:Save()
end)
win:Dropdown(worldTab, "Lighting", { "Default", "Night", "Sunset", "Cyberpunk", "Fog" }, cfg:Get("Visuals").lighting, function(v)
    visuals:ApplyLighting(v); cfg:Get("Visuals").lighting = v; cfg:Save()
end)
win:Toggle(worldTab, "Atmosphere", false, function(v)
    visuals:SetAtmosphere(v, 0.35, 1.5, 0.4, Color3.fromRGB(199, 199, 199))
end)
win:Toggle(worldTab, "Bloom", false, function(v)
    visuals:SetBloom(v, 1.2, 24, 1)
end)
win:Toggle(worldTab, "Color Correction", false, function(v)
    visuals:SetColorCorrection(v, 0, 0.05, 0.25, Color3.fromRGB(255, 255, 255))
end)
win:Toggle(worldTab, "Sun Rays", false, function(v)
    visuals:SetSunRays(v, 0.2, 1)
end)
win:Toggle(worldTab, "Depth of Field", false, function(v)
    visuals:SetDoF(v, 0.1, 0.1, 20)
end)
win:Toggle(worldTab, "Clouds", false, function(v)
    visuals:SetClouds(v, 0.5, 0.5, Color3.fromRGB(255, 255, 255))
end)
win:Toggle(worldTab, "Global Shadows", true, function(v)
    visuals:SetGlobalShadows(v)
end)

-- TAB: Performance
local perfTab = win:Tab("Perf")
win:Toggle(perfTab, "Enable Reducers (FPS boost)", cfg:Get("Reducers").enabled, function(v)
    reducers:Toggle(v); cfg:Get("Reducers").enabled = v; cfg:Save()
end)

-- Cleanup
_G.MelonX = _G.MelonX or {}
_G.MelonX.Cleanup = function()
    pcall(function() win:Destroy() end)
    pcall(function() hud:Destroy() end)
    pcall(function() hotbar:Destroy() end)
    pcall(function() silent:Stop() end)
    pcall(function() reducers:Disable() end)
    pcall(function() visuals:Restore() end)
    pcall(function() cfg:Save() end)
end

print("[MELON X] loaded")
