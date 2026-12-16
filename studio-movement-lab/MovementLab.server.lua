-- LUCID Movement Lab. Original, isolated Roblox Studio test arena.
-- Install as a Script in ServerScriptService of a new Baseplate project.
-- This script deliberately does nothing in a published experience.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STUDS_PER_BLOCK = 3
local BASE_BPS = 16 / STUDS_PER_BLOCK
local EAT_SECONDS = 2.4
local NAME = "LucidMovementLab"

if ReplicatedStorage:FindFirstChild(NAME) or workspace:FindFirstChild(NAME) then
    warn("[Movement Lab] An arena already exists. Run only one server script.")
    return
end

local function calculateBPS(s, inWeb, eating)
    local maximum = s.speed and s.speedBPS or BASE_BPS
    local result = maximum
    if inWeb then
        local webSpeed = s.noWeb and math.min(maximum, s.webBPS) or maximum * 0.25
        result = math.min(result, webSpeed)
    end
    if eating then
        local eatSpeed = s.noSlow and math.min(maximum, s.eatBPS) or maximum * 0.20
        result = math.min(result, eatSpeed)
    end
    return result
end

local function make(class, parent, props)
    local object = Instance.new(class)
    for k, v in pairs(props) do object[k] = v end
    object.Parent = parent
    return object
end

local arena = make("Folder", workspace, {Name = NAME})
local function floorPart(name, size, pos, color)
    return make("Part", arena, {
        Name = name, Size = size, Position = pos, Color = color,
        Material = Enum.Material.SmoothPlastic, Anchored = true,
        TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
    })
end
local center = Vector3.new(0, 20, 0)
floorPart("Practice floor", Vector3.new(94, 1, 142), center, Color3.fromRGB(28, 33, 45))
local zStart = -63
local spawnPos = center + Vector3.new(0, 5, zStart)
local spawn = make("SpawnLocation", arena, {
    Name = "LabSpawn", Anchored = true, Neutral = true, Duration = 0,
    Size = Vector3.new(8, 1, 8), Position = center + Vector3.new(0, 1, zStart),
    Color = Color3.fromRGB(106, 197, 182), Material = Enum.Material.Neon,
})

-- Two lanes: a real server-recognized slowing zone on the left,
-- a clear parallel route on the right, with distance markers.
local zone = make("Part", arena, {
    Name = "WebZone", Size = Vector3.new(40, 9, 28),
    Position = center + Vector3.new(-23, 5, 0),
    Color = Color3.fromRGB(183, 199, 215), Transparency = 0.84,
    Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
})
for i = -4, 4 do
    local x = -23 + i * 4
    local line = floorPart("Web strand X", Vector3.new(0.13, 0.08, 28),
        center + Vector3.new(x, 0.57, 0), Color3.fromRGB(160, 177, 200))
    line.CanCollide = false
    local z = i * 3
    local other = floorPart("Web strand Z", Vector3.new(40, 0.08, 0.13),
        center + Vector3.new(-23, 0.58, z), Color3.fromRGB(160, 177, 200))
    other.CanCollide = false
end

local function sign(name, position, color)
    local base = make("Part", arena, {
        Name = name, Position = position, Size = Vector3.new(1, 1, 1),
        Transparency = 1, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
    })
    local billboard = make("BillboardGui", base, {
        Size = UDim2.fromOffset(190, 36), AlwaysOnTop = true, MaxDistance = 100,
    })
    make("TextLabel", billboard, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        Text = name, TextColor3 = color, TextStrokeTransparency = 0.5,
        TextSize = 17, Font = Enum.Font.GothamBold,
    })
end
sign("WEB TEST", center + Vector3.new(-23, 10, -16), Color3.fromRGB(207, 220, 247))
sign("CLEAR TRACK", center + Vector3.new(23, 10, -16), Color3.fromRGB(106, 197, 182))
sign("START", center + Vector3.new(0, 7, zStart), Color3.fromRGB(239, 240, 246))
for z = -45, 60, 15 do
    local p = floorPart("5 block marker", Vector3.new(90, 0.07, 0.14),
        center + Vector3.new(0, 0.56, z), Color3.fromRGB(75, 86, 108))
    p.CanCollide = false
end
for _, x in ipairs({-47, 47}) do
    floorPart("Edge", Vector3.new(1, 4, 142), center + Vector3.new(x, 2, 0), Color3.fromRGB(49, 59, 80))
end
for _, z in ipairs({-71, 71}) do
    floorPart("Edge", Vector3.new(94, 4, 1), center + Vector3.new(0, 2, z), Color3.fromRGB(49, 59, 80))
end

local folder = make("Folder", ReplicatedStorage, {Name = NAME})
folder:SetAttribute("StudsPerBlock", STUDS_PER_BLOCK)
local remote = make("RemoteEvent", folder, {Name = "Control"})
local states = {}

local function inBounds(position, part)
    local p = part.CFrame:PointToObjectSpace(position)
    local half = part.Size / 2
    return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

local function defaults()
    return {
        noWeb = false, noSlow = false, speed = false,
        webBPS = 4.5, eatBPS = 5.5, speedBPS = 8,
        eatUntil = 0, nextEat = 0, lastRequest = -math.huge,
        inWeb = false, inArena = false,
    }
end

local function publish(player, s)
    player:SetAttribute("LabNoWeb", s.noWeb)
    player:SetAttribute("LabNoSlow", s.noSlow)
    player:SetAttribute("LabSpeed", s.speed)
    player:SetAttribute("LabWebBPS", s.webBPS)
    player:SetAttribute("LabEatBPS", s.eatBPS)
    player:SetAttribute("LabSpeedBPS", s.speedBPS)
    player:SetAttribute("LabEatUntil", s.eatUntil)
    player:SetAttribute("LabNextEat", s.nextEat)
    player:SetAttribute("LabInWeb", s.inWeb)
    player:SetAttribute("LabInArena", s.inArena)
end

local function join(player)
    if states[player] then return end
    local s = defaults()
    states[player] = s
    publish(player, s)
    player.RespawnLocation = spawn
    local function onCharacter(character)
        local humanoid = character:WaitForChild("Humanoid", 10)
        local root = character:WaitForChild("HumanoidRootPart", 10)
        if not humanoid or not root or player.Character ~= character or not states[player] then return end
        s.eatUntil, s.nextEat = 0, 0
        humanoid.WalkSpeed = 16
        character:PivotTo(CFrame.new(spawnPos))
        publish(player, s)
    end
    player.CharacterAdded:Connect(onCharacter)
    if player.Character then task.spawn(onCharacter, player.Character) end
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player) states[player] = nil end)
for _, player in ipairs(Players:GetPlayers()) do join(player) end

local toggles = {NoWeb = "noWeb", NoSlow = "noSlow", Speed = "speed"}
local settings = {WebBPS = "webBPS", EatBPS = "eatBPS", SpeedBPS = "speedBPS"}
remote.OnServerEvent:Connect(function(player, action, field, value)
    local s = states[player]
    if not s or type(action) ~= "string" then return end
    local now = workspace:GetServerTimeNow()
    if now - s.lastRequest < 0.075 then return end
    s.lastRequest = now
    if action == "toggle" and type(field) == "string" and toggles[field] and type(value) == "boolean" then
        s[toggles[field]] = value
    elseif action == "bps" and type(field) == "string" and settings[field] and type(value) == "number"
        and value == value and math.abs(value) < math.huge then
        local lo = field == "SpeedBPS" and 5.5 or 1
        s[settings[field]] = math.clamp(math.floor(value * 2 + 0.5) / 2, lo, 12)
    elseif action == "eat" and s.inArena and now >= s.nextEat then
        s.eatUntil = now + EAT_SECONDS
        s.nextEat = s.eatUntil + 0.4
    elseif action == "reset" then
        local new = defaults()
        new.inArena, new.inWeb = s.inArena, s.inWeb
        new.lastRequest = now
        states[player] = new
        s = new
    else
        return
    end
    publish(player, s)
end)

local accumulated = 0
RunService.Heartbeat:Connect(function(dt)
    accumulated = accumulated + dt
    if accumulated < 0.08 then return end
    accumulated = 0
    local now = workspace:GetServerTimeNow()
    for player, s in pairs(states) do
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if humanoid and root and humanoid.Health > 0 then
            local relative = root.Position - center
            local inside = math.abs(relative.X) < 47 and math.abs(relative.Z) < 71 and relative.Y >= -1 and relative.Y <= 25
            local web = inside and inBounds(root.Position, zone)
            if inside ~= s.inArena or web ~= s.inWeb then
                s.inArena, s.inWeb = inside, web
                publish(player, s)
            end
            local bps = inside and calculateBPS(s, web, now < s.eatUntil) or BASE_BPS
            local target = bps * STUDS_PER_BLOCK
            if math.abs(humanoid.WalkSpeed - target) > 0.001 then humanoid.WalkSpeed = target end
            if player:GetAttribute("LabAllowedBPS") ~= bps then player:SetAttribute("LabAllowedBPS", bps) end
        end
    end
end)
print("[Movement Lab] Studio practice arena ready.")
