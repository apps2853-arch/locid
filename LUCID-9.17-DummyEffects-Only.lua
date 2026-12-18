-- LUCID 9.17 - Dummy Effects Only
-- Local cosmetic hit/kill effects. No attacks, remotes, targeting, or player entities.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
if not player then return end

local playerGui = player:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("LUCID_DummyEffects")
if oldGui then oldGui:Destroy() end

local oldFolder = workspace:FindFirstChild("LUCID_DummyEffectParts")
if oldFolder then oldFolder:Destroy() end

local function getEntityRenderer()
    local client = ReplicatedStorage:WaitForChild("Client", 10)
    if not client then error("Client folder not found") end
    local controllers = client:WaitForChild("Controller_5", 10)
    if not controllers then error("Controller_5 not found") end
    return require(controllers:WaitForChild("EntityRenderer", 10))
end

local ok, Entities = pcall(getEntityRenderer)
if not ok or type(Entities) ~= "table"
    or type(Entities.getEntityViewList_5) ~= "function"
    or type(Entities.isDummy) ~= "function" then
    warn("[LUCID Dummy Effects] EntityRenderer unavailable:", Entities)
    return
end

local gui = Instance.new("ScreenGui")
gui.Name = "LUCID_DummyEffects"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(250, 124)
panel.Position = UDim2.new(0.5, -125, 0.72, -62)
panel.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
panel.BackgroundTransparency = 0.08
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 9)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(145, 130, 220)
stroke.Transparency = 0.35
stroke.Parent = panel

local function makeLabel(text, y, height, size, color)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Position = UDim2.fromOffset(10, y)
    label.Size = UDim2.new(1, -20, 0, height)
    label.Font = Enum.Font.GothamMedium
    label.Text = text
    label.TextSize = size
    label.TextColor3 = color or Color3.fromRGB(240, 240, 248)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = panel
    return label
end

makeLabel("LUCID  •  DUMMY EFFECTS", 7, 20, 12, Color3.fromRGB(190, 178, 255))
local status = makeLabel("Waiting for training dummy", 29, 17, 10, Color3.fromRGB(170, 174, 190))

local function makeButton(text, x, y, width)
    local button = Instance.new("TextButton")
    button.Position = UDim2.fromOffset(x, y)
    button.Size = UDim2.fromOffset(width, 27)
    button.BackgroundColor3 = Color3.fromRGB(43, 45, 59)
    button.BorderSizePixel = 0
    button.AutoButtonColor = true
    button.Font = Enum.Font.GothamMedium
    button.TextSize = 10
    button.TextColor3 = Color3.fromRGB(245, 245, 250)
    button.Text = text
    button.Parent = panel
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 5)
    c.Parent = button
    return button
end

local attackStyles = {"Phantom Slash", "Lightning Impact", "Energy Ring", "Crimson Burst"}
local killStyles = {"Soul Explosion", "Void Collapse", "Crystal Burst", "Divine Ascension"}
local attackIndex, killIndex = 1, 1
local effectsEnabled = true

local attackButton = makeButton("HIT: " .. attackStyles[attackIndex], 10, 54, 112)
local killButton = makeButton("KILL: " .. killStyles[killIndex], 128, 54, 112)
local toggleButton = makeButton("EFFECTS: ON", 10, 88, 230)

attackButton.Activated:Connect(function()
    attackIndex = attackIndex % #attackStyles + 1
    attackButton.Text = "HIT: " .. attackStyles[attackIndex]
end)

killButton.Activated:Connect(function()
    killIndex = killIndex % #killStyles + 1
    killButton.Text = "KILL: " .. killStyles[killIndex]
end)

toggleButton.Activated:Connect(function()
    effectsEnabled = not effectsEnabled
    toggleButton.Text = effectsEnabled and "EFFECTS: ON" or "EFFECTS: OFF"
end)

local effectFolder = Instance.new("Folder")
effectFolder.Name = "LUCID_DummyEffectParts"
effectFolder.Parent = workspace

local colors = {
    ["Phantom Slash"] = Color3.fromRGB(178, 116, 255),
    ["Lightning Impact"] = Color3.fromRGB(91, 220, 255),
    ["Energy Ring"] = Color3.fromRGB(120, 160, 255),
    ["Crimson Burst"] = Color3.fromRGB(255, 72, 128),
    ["Soul Explosion"] = Color3.fromRGB(185, 112, 255),
    ["Void Collapse"] = Color3.fromRGB(112, 82, 220),
    ["Crystal Burst"] = Color3.fromRGB(100, 230, 255),
    ["Divine Ascension"] = Color3.fromRGB(255, 214, 115)
}

local function makePart(position, color, shape, size, transparency)
    local part = Instance.new("Part")
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Shape = shape
    part.Size = size
    part.Transparency = transparency or 0
    part.CFrame = CFrame.new(position)
    part.Parent = effectFolder
    Debris:AddItem(part, 2)
    return part
end

local function tweenPart(part, duration, goal, style)
    local tween = TweenService:Create(
        part,
        TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        goal
    )
    tween:Play()
end

local function burst(position, color, isKill)
    local count = isKill and 14 or 7
    local size = isKill and 0.22 or 0.13
    local distance = isKill and 3.5 or 1.9
    for i = 1, count do
        local angle = math.pi * 2 * i / count
        local direction = Vector3.new(math.cos(angle), 0.45 + ((i % 3) * 0.18), math.sin(angle)).Unit
        local start = position + Vector3.new(0, 0.8, 0)
        local part = makePart(start, color, Enum.PartType.Ball, Vector3.new(size, size, size), 0.04)
        tweenPart(part, isKill and 0.78 or 0.42, {
            Position = start + direction * distance,
            Transparency = 1,
            Size = Vector3.new(0.025, 0.025, 0.025)
        })
    end
end

local function ring(position, color, scale, duration)
    local part = makePart(position, color, Enum.PartType.Cylinder, Vector3.new(0.10, 1.1, 1.1), 0.12)
    part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
    tweenPart(part, duration, {Size = Vector3.new(0.07, scale, scale), Transparency = 1}, Enum.EasingStyle.Quart)
end

local function slash(position, color)
    local center = position + Vector3.new(0, 1.15, 0)
    local part = makePart(center, color, Enum.PartType.Block, Vector3.new(0.12, 2.4, 0.22), 0.05)
    part.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(-35))
    tweenPart(part, 0.32, {Size = Vector3.new(0.02, 3.2, 0.04), Transparency = 1}, Enum.EasingStyle.Quart)
end

local function lightning(position, color)
    for i = 1, 3 do
        local offset = Vector3.new((i - 2) * 0.45, 1.8, 0)
        local part = makePart(position + offset, color, Enum.PartType.Block, Vector3.new(0.07, 2.7, 0.07), 0.05)
        part.CFrame = CFrame.new(position + offset) * CFrame.Angles(0, 0, math.rad((i - 2) * 17))
        tweenPart(part, 0.28, {Transparency = 1, Size = Vector3.new(0.015, 3.2, 0.015)})
    end
end

local function playVisual(style, position, isKill)
    if not effectsEnabled or typeof(position) ~= "Vector3" then return end
    local color = colors[style] or Color3.fromRGB(181, 176, 255)

    if style == "Phantom Slash" then
        slash(position, color)
    elseif style == "Lightning Impact" then
        lightning(position, color)
    elseif style == "Energy Ring" then
        ring(position + Vector3.new(0, 0.15, 0), color, isKill and 5.4 or 3.8, isKill and 0.72 or 0.48)
        if isKill then burst(position, color, true) end
    elseif style == "Crimson Burst" then
        ring(position, color, isKill and 5.2 or 4.0, isKill and 0.7 or 0.42)
        burst(position, color, isKill)
    elseif style == "Void Collapse" then
        ring(position + Vector3.new(0, 1, 0), color, 3.8, 0.7)
        local orb = makePart(position + Vector3.new(0, 1, 0), color, Enum.PartType.Ball, Vector3.new(1.2, 1.2, 1.2), 0.2)
        tweenPart(orb, 0.65, {Size = Vector3.new(0.08, 0.08, 0.08), Transparency = 1}, Enum.EasingStyle.Quad)
    elseif style == "Crystal Burst" then
        burst(position, color, true)
        ring(position, color, 4.8, 0.72)
    elseif style == "Divine Ascension" then
        ring(position, color, 4.5, 0.8)
        local beam = makePart(position + Vector3.new(0, 2.2, 0), color, Enum.PartType.Block, Vector3.new(0.32, 4.4, 0.32), 0.25)
        tweenPart(beam, 0.8, {Transparency = 1, Size = Vector3.new(0.04, 5.5, 0.04)})
        burst(position, color, true)
    else
        burst(position, color, isKill)
    end
end

local function isValidDummy(entity)
    if type(entity) ~= "table" or entity.player ~= nil or entity.id == nil then return false end
    local model = entity.model
    if typeof(model) ~= "Instance" or not model:IsA("Model") or not model.Parent then return false end
    local okDummy, result = pcall(Entities.isDummy, entity)
    return okDummy and result == true
end

local function readHealth(entity)
    local value = tonumber(entity.health)
    if value then return value end
    local model = entity.model
    if model then
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if humanoid then return humanoid.Health end
    end
    return nil
end

local function readPosition(entity)
    if typeof(entity.position) == "Vector3" then return entity.position end
    local model = entity.model
    if model and model.Parent then
        local okPivot, pivot = pcall(model.GetPivot, model)
        if okPivot and pivot then return pivot.Position end
    end
    return nil
end

local previousHealth = {}
local killed = {}
local lastHitEffect = {}
local lastScan = 0
local heartbeat

heartbeat = RunService.Heartbeat:Connect(function()
    if os.clock() - lastScan < 0.08 then return end
    lastScan = os.clock()

    local okList, entities = pcall(Entities.getEntityViewList_5)
    if not okList or type(entities) ~= "table" then
        status.Text = "Entity list unavailable"
        return
    end

    local seen = {}
    local dummyCount = 0

    for _, entity in pairs(entities) do
        local okEntity, valid = pcall(isValidDummy, entity)
        if okEntity and valid then
            local health = readHealth(entity)
            local position = readPosition(entity)
            if health ~= nil and position ~= nil then
                local id = entity.id
                seen[id] = true
                dummyCount = dummyCount + 1

                local oldHealth = previousHealth[id]
                if oldHealth ~= nil then
                    if health > 0 then killed[id] = nil end

                    if health <= 0 and oldHealth > 0 and not killed[id] then
                        killed[id] = true
                        playVisual(killStyles[killIndex], position, true)
                    elseif health < oldHealth and health > 0 then
                        local now = os.clock()
                        if now - (lastHitEffect[id] or 0) >= 0.12 then
                            lastHitEffect[id] = now
                            playVisual(attackStyles[attackIndex], position, false)
                        end
                    end
                end

                previousHealth[id] = health
            end
        end
    end

    for id in pairs(previousHealth) do
        if not seen[id] then
            previousHealth[id] = nil
            killed[id] = nil
            lastHitEffect[id] = nil
        end
    end

    status.Text = dummyCount > 0 and ("Dummy detected: " .. dummyCount) or "Waiting for training dummy"
end)

gui.Destroying:Connect(function()
    if heartbeat then heartbeat:Disconnect() end
    if effectFolder then effectFolder:Destroy() end
end)

print("[LUCID Dummy Effects] Loaded. Effects are local and dummy-only.")
