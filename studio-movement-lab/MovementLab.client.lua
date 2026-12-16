-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local folder = RS:WaitForChild("LucidMovementLab", 20)
if not folder then warn("[Movement Lab] Server script missing"); return end
local remote = folder:WaitForChild("Control", 10)
if not remote then return end
local studsPerBlock = folder:GetAttribute("StudsPerBlock") or 3

local palette = {
    bg = Color3.fromRGB(16, 19, 26),
    card = Color3.fromRGB(31, 37, 49),
    text = Color3.fromRGB(241, 243, 250),
    muted = Color3.fromRGB(159, 170, 192),
    accent = Color3.fromRGB(136, 225, 204),
    active = Color3.fromRGB(43, 101, 91),
}
local function make(class, parent, props)
    local object = Instance.new(class)
    for k, v in pairs(props) do object[k] = v end
    object.Parent = parent
    return object
end
local guiParent = player:WaitForChild("PlayerGui")
local old = guiParent:FindFirstChild("LucidLabHUD")
if old then old:Destroy() end
local gui = make("ScreenGui", guiParent, {
    Name = "LucidLabHUD", ResetOnSpawn = false, DisplayOrder = 20,
})
local function round(parent, n)
    make("UICorner", parent, {CornerRadius = UDim.new(0, n)})
end
local function label(parent, text, size, position, dimensions, color, font)
    return make("TextLabel", parent, {
        BackgroundTransparency = 1, Text = text, TextSize = size,
        Position = position, Size = dimensions, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = color or palette.text, Font = font or Enum.Font.Gotham,
    })
end
local function button(parent, text, position, dimensions, color)
    local b = make("TextButton", parent, {
        Text = text, TextColor3 = palette.text, Font = Enum.Font.GothamMedium, TextSize = 13,
        Position = position, Size = dimensions, AutoButtonColor = true,
        BackgroundColor3 = color or palette.card, BorderSizePixel = 0,
    })
    round(b, 7)
    return b
end
local panel = make("Frame", gui, {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.46, 0),
    Size = UDim2.fromOffset(298, 340), BackgroundColor3 = palette.bg,
    BackgroundTransparency = 0.08, BorderSizePixel = 0,
})
round(panel, 13)
make("UIStroke", panel, {Color = palette.muted, Thickness = 1, Transparency = 0.72})
local scale = make("UIScale", panel, {Scale = 1})
label(panel, "Movement lab", 19, UDim2.fromOffset(14, 8), UDim2.fromOffset(220, 26), palette.text, Enum.Font.GothamBold)
local close = button(panel, "×", UDim2.new(1, -46, 0, 6), UDim2.fromOffset(38, 34))
local launcher = button(gui, "LAB", UDim2.new(1, -80, 0.3, 0), UDim2.fromOffset(64, 44), palette.active)
launcher.Visible = false
close.Activated:Connect(function() panel.Visible = false; launcher.Visible = true end)
launcher.Activated:Connect(function() panel.Visible = true; launcher.Visible = false end)

local speed = label(panel, "-- BPS", 28, UDim2.fromOffset(14, 38), UDim2.fromOffset(268, 38), palette.accent, Enum.Font.GothamBold)
local allowed = label(panel, "Allowed: -- BPS", 12, UDim2.fromOffset(14, 76), UDim2.fromOffset(268, 18), palette.muted)
local status = label(panel, "Move to the test track", 12, UDim2.fromOffset(14, 96), UDim2.fromOffset(268, 18), palette.muted)
local rows = {}
local function row(name, bpsName, y)
    local frame = make("Frame", panel, {
        Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(274, 47),
        BackgroundColor3 = palette.card, BorderSizePixel = 0,
    })
    round(frame, 8)
    local toggle = button(frame, name .. " OFF", UDim2.fromOffset(6, 4), UDim2.fromOffset(102, 39))
    local value = label(frame, "-- BPS", 11, UDim2.fromOffset(152, 0), UDim2.fromOffset(62, 47), palette.text, Enum.Font.GothamMedium)
    value.TextXAlignment = Enum.TextXAlignment.Center
    local down = button(frame, "−", UDim2.fromOffset(114, 4), UDim2.fromOffset(37, 39), palette.bg)
    local up = button(frame, "+", UDim2.fromOffset(228, 4), UDim2.fromOffset(39, 39), palette.bg)
    toggle.Activated:Connect(function()
        remote:FireServer("toggle", name, player:GetAttribute("Lab" .. name) ~= true)
    end)
    local function step(delta)
        local v = player:GetAttribute("Lab" .. bpsName)
        if type(v) == "number" then remote:FireServer("bps", bpsName, v + delta) end
    end
    down.Activated:Connect(function() step(-0.5) end)
    up.Activated:Connect(function() step(0.5) end)
    rows[#rows + 1] = {name = name, attr = bpsName, toggle = toggle, value = value}
end
row("NoWeb", "WebBPS", 120)
row("NoSlow", "EatBPS", 172)
row("Speed", "SpeedBPS", 224)
local eat = button(panel, "Eat (test)", UDim2.fromOffset(12, 283), UDim2.fromOffset(178, 45), palette.active)
local reset = button(panel, "Reset", UDim2.fromOffset(198, 283), UDim2.fromOffset(88, 45))
eat.Activated:Connect(function() remote:FireServer("eat") end)
reset.Activated:Connect(function() remote:FireServer("reset") end)

local previousViewport
local previousPosition, previousRoot, elapsed, measured = nil, nil, 0, 0
local render = RunService.RenderStepped:Connect(function(dt)
    local camera = workspace.CurrentCamera
    if camera and previousViewport ~= camera.ViewportSize then
        previousViewport = camera.ViewportSize
        scale.Scale = math.max(0.65, math.min(1, (previousViewport.X - 28) / 298, previousViewport.Y * 0.85 / 340))
    end
    elapsed = elapsed + dt
    if elapsed < 0.2 then return end
    local interval = elapsed
    elapsed = 0
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if root and root == previousRoot and previousPosition and interval < 1 then
        local delta = root.Position - previousPosition
        local sample = math.sqrt(delta.X * delta.X + delta.Z * delta.Z) / math.max(interval, 0.001) / studsPerBlock
        measured = sample < 50 and sample or 0
    else
        measured = 0
    end
    previousRoot = root
    previousPosition = root and root.Position
    speed.Text = string.format("%.1f BPS", measured)
    allowed.Text = string.format("Allowed: %.1f BPS", player:GetAttribute("LabAllowedBPS") or 0)
    local now = workspace:GetServerTimeNow()
    local remaining = math.max(0, (player:GetAttribute("LabEatUntil") or 0) - now)
    local inArena = player:GetAttribute("LabInArena") == true
    local web = player:GetAttribute("LabInWeb") == true
    local state = inArena and (web and "Web zone" or "Clear track") or "Outside test arena"
    if remaining > 0 then state = state .. " • Eating" end
    status.Text = state
    eat.Text = remaining > 0 and string.format("Eating %.1fs", remaining) or "Eat (test)"
    for _, r in ipairs(rows) do
        local on = player:GetAttribute("Lab" .. r.name) == true
        r.toggle.Text = r.name .. (on and " ON" or " OFF")
        r.toggle.BackgroundColor3 = on and palette.active or palette.bg
        r.value.Text = string.format("%.1f BPS", player:GetAttribute("Lab" .. r.attr) or 0)
    end
end)
gui.Destroying:Connect(function() render:Disconnect() end)
