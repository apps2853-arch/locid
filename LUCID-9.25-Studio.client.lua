-- LUCID-9.24-universal.lua
-- SWILL rewrite: original LUCID-9.24 with dummy-only filters removed.
-- Targets: dummy, bot (NPC), player.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
local savedMobileLayout = {}
local profiles = {cache={}, options={}, switches={}, ranges={}, actions={}}

if old then
    for _, key in ipairs({"Launcher","Elytra","Wind","Mace"}) do
        local value = old:GetAttribute("LucidPosition"..key)
        if typeof(value) == "Vector2" then savedMobileLayout[key] = value end
    end
    for i = 1, 3 do
        local data = old:GetAttribute("Lucid98Slot"..i)
        if type(data) == "string" and #data <= 16384 then profiles.cache[i] = data end
    end
    old:Destroy()
end

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name = "DummyTriggerPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local palette = {
    glass = Color3.fromRGB(13, 15, 20),
    surface = Color3.fromRGB(32, 35, 44),
    line = Color3.fromRGB(126, 128, 145),
    text = Color3.fromRGB(239, 240, 246),
    muted = Color3.fromRGB(155, 159, 174),
    accent = Color3.fromRGB(181, 176, 255),
    accentDark = Color3.fromRGB(70, 65, 128),
    error = Color3.fromRGB(249, 126, 141),
}
local function make(class, parent, props)
    local object = Instance.new(class)
    for k, v in pairs(props or {}) do object[k] = v end
    object.Parent = parent
    return object
end
local function round(parent, radius)
    return make("UICorner", parent, {CornerRadius = UDim.new(0, radius or 5)})
end
local function glass(parent, radius, transparency)
    parent.BackgroundColor3 = palette.glass
    parent.BackgroundTransparency = transparency
    parent.BorderSizePixel = 0
    round(parent, radius)
    make("UIStroke", parent, {Color = palette.line, Transparency = 0.7, Thickness = 1})
end
local function label(parent, text, size, pos, dimensions, color, weight)
    return make("TextLabel", parent, {
        Text = text, TextSize = size, Font = weight or Enum.Font.Gotham,
        TextColor3 = color or palette.text, BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = pos, Size = dimensions,
    })
end
local function plainButton(parent, text, pos, dimensions)
    local b = make("TextButton", parent, {
        Text = text, TextSize = 12, Font = Enum.Font.GothamMedium,
        TextColor3 = palette.text, AutoButtonColor = false,
        BackgroundColor3 = palette.surface, BackgroundTransparency = 1,
        BorderSizePixel = 0, Position = pos, Size = dimensions,
    })
    round(b, 5)
    return b
end
local function hairline(parent, pos, dimensions)
    return make("Frame", parent, {
        Position = pos, Size = dimensions, BackgroundColor3 = palette.line,
        BackgroundTransparency = 0.8, BorderSizePixel = 0,
    })
end

local root = make("Frame", gui, {
    ZIndex = 2,
    Size = UDim2.fromScale(1,1), BackgroundTransparency = 1,
    BorderSizePixel = 0, Active = false,
})
local launcher = plainButton(root, "", UDim2.new(1,-12,0,13), UDim2.fromOffset(27,27))
launcher.AnchorPoint = Vector2.new(1,0)
glass(launcher, 8, 0.14)
local launcherScale = make("UIScale", launcher, {Scale = 1})
local launchIcon = label(launcher, "x", 15, UDim2.fromOffset(0,0),
    UDim2.fromScale(1,1), palette.accent, Enum.Font.GothamBold)
launchIcon.TextXAlignment = Enum.TextXAlignment.Center

local watermark = make("Frame", root, {Name="LucidRibbon", AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,49), Size=UDim2.fromOffset(161,31), BorderSizePixel=0,
    BackgroundColor3=palette.glass, BackgroundTransparency=.09})
round(watermark,7)
local watermarkScale = make("UIScale", watermark, {Scale=1})
local markText = label(watermark, "", 11, UDim2.fromOffset(101,0), UDim2.fromOffset(55,30), palette.text, Enum.Font.GothamMedium)
markText.TextXAlignment = Enum.TextXAlignment.Center

do
    local badge = {}
    profiles.badge = badge
    badge.edge = make("UIStroke", watermark, {Thickness=1, Transparency=.64, Color=palette.accent})
    local function slant(x,y,w,h,angle)
        local f = make("Frame", watermark, {AnchorPoint=Vector2.new(.5,.5), Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h), Rotation=angle, BorderSizePixel=0, BackgroundColor3=palette.accent})
        round(f,2)
        return f
    end
    badge.first = slant(14,15,5,16,24)
    badge.second = slant(22,15,5,11,24)
    badge.dot = slant(96,15,5,5,45)
    local word = label(watermark, "lucid.", 20, UDim2.fromOffset(33,-1), UDim2.fromOffset(57,31), palette.text, Enum.Font.GothamBlack)
    badge.word = make("UIGradient", word, {Rotation=8})
    local stripe = make("Frame", watermark, {Position=UDim2.new(0,7,1,-2), Size=UDim2.new(1,-14,0,2),
        BackgroundColor3=Color3.new(1,1,1), BorderSizePixel=0})
    badge.stripe = make("UIGradient", stripe, {Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.24,.04),
        NumberSequenceKeypoint.new(.7,.14), NumberSequenceKeypoint.new(1,1)})})
end

local WINDOW_W, WINDOW_H = 365, 270
local frame = make("Frame", root, {
    AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.48),
    Size = UDim2.fromOffset(WINDOW_W, WINDOW_H), ZIndex = 5,
})
glass(frame, 8, 0.10)
local panelScale = make("UIScale", frame, {Scale = 1})
local titleLabel = label(frame, "lucid.", 21, UDim2.fromOffset(11,5),
    UDim2.fromOffset(84,26), palette.text, Enum.Font.GothamBold)
local scopeLabel = label(frame, "LOADING", 9, UDim2.fromOffset(96,10),
    UDim2.fromOffset(82,17), palette.muted, Enum.Font.GothamMedium)
local close = plainButton(frame, "x", UDim2.new(1,-30,0,5), UDim2.fromOffset(23,26))
close.TextColor3 = palette.muted
close.TextSize = 15
hairline(frame, UDim2.fromOffset(0,35), UDim2.new(1,0,0,1))
hairline(frame, UDim2.fromOffset(82,36), UDim2.new(0,1,1,-36))

local combatTab = plainButton(frame, "Combat", UDim2.fromOffset(8,44), UDim2.fromOffset(66,31))
local visualTab = plainButton(frame, "Visuals", UDim2.fromOffset(8,79), UDim2.fromOffset(66,31))
local vmTab = plainButton(frame, "ViewModel", UDim2.fromOffset(8,114), UDim2.fromOffset(66,31))
vmTab.TextSize = 10
vmTab.TextXAlignment = Enum.TextXAlignment.Left
make("UIPadding", vmTab, {PaddingLeft = UDim.new(0,7)})
combatTab.TextXAlignment, visualTab.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
make("UIPadding", combatTab, {PaddingLeft = UDim.new(0,9)})
make("UIPadding", visualTab, {PaddingLeft = UDim.new(0,9)})
local combatMark = make("Frame", combatTab, {
    Position = UDim2.fromOffset(0,6), Size = UDim2.fromOffset(2,19), BorderSizePixel = 0,
    BackgroundColor3 = palette.accent,
})
round(combatMark, 2)
local visualMark = combatMark:Clone()
visualMark.Parent = visualTab
local vmMark = combatMark:Clone()
vmMark.Parent = vmTab

local combatPage = make("ScrollingFrame", frame, {
    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,355),
    ScrollBarThickness = 2, ScrollBarImageColor3 = palette.muted, ScrollingDirection = Enum.ScrollingDirection.Y,
})
local visualPage = make("ScrollingFrame", frame, {
    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), Visible = false,
    CanvasSize = UDim2.fromOffset(0,638), ScrollBarThickness = 2, ScrollBarImageColor3 = palette.muted,
    ScrollingDirection = Enum.ScrollingDirection.Y,
})
local vmPage = make("ScrollingFrame", frame, {
    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,458),
    ScrollBarThickness = 2, ScrollBarImageColor3 = palette.muted, Visible = false,
    ScrollingDirection = Enum.ScrollingDirection.Y,
})

local function createSwitch(parent, rowName, detail, y, height)
    local row = make("TextButton", parent, {
        Name = "Function:"..rowName, Text = "", AutoButtonColor = false, Active = true,
        BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,0,0,height),
    })
    label(row, rowName, 13, detail == "" and UDim2.fromOffset(2,0) or UDim2.fromOffset(2,1),
        detail == "" and UDim2.new(1,-39,1,0) or UDim2.new(1,-39,0,20),
        palette.text, Enum.Font.GothamMedium)
    local info = label(row, detail, 10, UDim2.fromOffset(2,20), UDim2.new(1,-40,0,15), palette.muted)
    info.Visible = detail ~= ""
    local track = make("Frame", row, {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-2,0.5,0),
        Size = UDim2.fromOffset(32,17), BackgroundColor3 = palette.surface, BorderSizePixel = 0,
    })
    round(track, 9)
    make("UIStroke", track, {Color = palette.line, Transparency = 0.77, Thickness = 1})
    local knob = make("Frame", track, {
        Position = UDim2.fromOffset(3,3), Size = UDim2.fromOffset(11,11),
        BackgroundColor3 = palette.muted, BorderSizePixel = 0,
    })
    round(knob, 6)
    local function paint(on, fault)
        track.BackgroundColor3 = fault and palette.error or (on and palette.accentDark or palette.surface)
        knob.BackgroundColor3 = fault and palette.error or (on and palette.accent or palette.muted)
        knob.Position = UDim2.fromOffset(on and 18 or 3, 3)
    end
    paint(false, false)
    return row, info, paint
end

local aimButton, aimStatus, paintAim = createSwitch(combatPage, "Aim assist", "Disabled", 0, 40)
hairline(combatPage, UDim2.fromOffset(2,42), UDim2.new(1,-4,0,1))
local button, status, paintTrigger = createSwitch(combatPage, "Trigger", "Loading modules...", 46, 40)
hairline(combatPage, UDim2.fromOffset(2,88), UDim2.new(1,-4,0,1))

local utility = {}
utility.renderSuffix = tostring(utility)
utility.maceButton, utility.maceStatus, utility.paintMace = createSwitch(combatPage, "Auto Mace", "Disabled", 90, 40)
hairline(combatPage, UDim2.fromOffset(2,132), UDim2.new(1,-4,0,1))
utility.totemButton, utility.totemStatus, utility.paintTotem = createSwitch(combatPage, "Auto Totem", "Disabled", 134, 40)
hairline(combatPage, UDim2.fromOffset(2,176), UDim2.new(1,-4,0,1))
utility.potionButton, utility.potionStatus, utility.paintPotion = createSwitch(combatPage, "Auto Potion", "Disabled", 178, 40)
hairline(combatPage, UDim2.fromOffset(2,220), UDim2.new(1,-4,0,1))
utility.elytraButton, utility.elytraStatus, utility.paintElytra = createSwitch(combatPage, "Elytra Swap", "Mobile / disabled", 222, 42)
utility.elytraEnabled = false
utility.mobileElytra = plainButton(root, "ELYTRA", UDim2.fromScale(0.79,0.43), UDim2.fromOffset(62,46))
utility.mobileElytra.AnchorPoint = Vector2.new(0.5,0.5)
utility.mobileElytra.Visible = false
utility.mobileElytra.ZIndex = 4
glass(utility.mobileElytra, 9, 0.13)
utility.elytraHint = label(utility.mobileElytra, "", 9, UDim2.new(0.5,-80,1,5), UDim2.fromOffset(160,20), palette.text, Enum.Font.GothamMedium)
utility.elytraHint.TextXAlignment = Enum.TextXAlignment.Center
utility.elytraHint.TextStrokeTransparency = 0.3
utility.elytraHint.ZIndex = 4
utility.elytraHint.Visible = false
utility.windButton, utility.windStatus, utility.paintWind = createSwitch(combatPage, "Wind Charge", "Mobile / disabled", 266, 42)
utility.windEnabled = false
utility.mobileWind = plainButton(root, "WIND", UDim2.fromScale(0.79,0.31), UDim2.fromOffset(62,46))
utility.mobileWind.AnchorPoint = Vector2.new(0.5,0.5)
utility.mobileWind.Visible = false
utility.mobileWind.ZIndex = 4
glass(utility.mobileWind, 9, 0.13)
utility.windHint = label(utility.mobileWind, "", 9, UDim2.new(0.5,-85,1,5), UDim2.fromOffset(170,20), palette.text, Enum.Font.GothamMedium)
utility.windHint.TextXAlignment = Enum.TextXAlignment.Center
utility.windHint.TextStrokeTransparency = 0.3
utility.windHint.ZIndex = 4
utility.windHint.Visible = false
utility.quickMaceButton, utility.quickMaceStatus, utility.paintQuickMace = createSwitch(combatPage, "Mace Swap", "Disabled", 500, 40)
utility.mobileMace = plainButton(root, "MACE / V", UDim2.fromScale(.79,.60), UDim2.fromOffset(76,43))
utility.mobileMace.AnchorPoint = Vector2.new(.5,.5)
utility.mobileMace.Visible = false
utility.mobileMace.ZIndex = 4
glass(utility.mobileMace, 9, .13)
utility.airButton, utility.airStatus, utility.paintAir = createSwitch(combatPage, "AirStuck", "Disabled", 312, 40)
utility.mobileAir = plainButton(root, "AIR / G", UDim2.fromScale(.19,.32), UDim2.fromOffset(76,43))
utility.mobileAir.AnchorPoint = Vector2.new(.5,.5)
utility.mobileAir.Visible = false
utility.mobileAir.ZIndex = 4
glass(utility.mobileAir, 9, .13)
utility.airHint = label(utility.mobileAir, "", 10, UDim2.new(.5,-90,1,3), UDim2.fromOffset(180,26), palette.text, Enum.Font.GothamMedium)
utility.airHint.TextXAlignment = Enum.TextXAlignment.Center
utility.airHint.TextWrapped = true
utility.airHint.TextStrokeTransparency = .25
utility.airHint.ZIndex = 4
utility.checkButton, utility.checkStatus, utility.paintCheck = createSwitch(combatPage, "Combat Check", "Show live status", 356, 40)
utility.layoutButton = plainButton(combatPage, "Move mobile buttons", UDim2.fromOffset(0,313), UDim2.new(1,-5,0,33))
utility.layoutButton.Name = "Option:Move mobile buttons"
utility.layoutButton.BackgroundTransparency = 0.28
utility.layoutEditing = false
utility.layoutDone = plainButton(root, "Done", UDim2.fromScale(.5,.08), UDim2.fromOffset(94,35))
utility.layoutDone.AnchorPoint = Vector2.new(.5,.5)
utility.layoutDone.Visible = false
utility.layoutDone.ZIndex = 15
glass(utility.layoutDone, 8, 0.08)
utility.layoutReset = plainButton(root, "Reset positions", UDim2.fromScale(.5,.16), UDim2.fromOffset(120,30))
utility.layoutReset.AnchorPoint = Vector2.new(.5,.5)
utility.layoutReset.Visible = false
utility.layoutReset.ZIndex = 15
glass(utility.layoutReset, 7, 0.15)

local settings = {
    theme = "Lagoon", targetSize = "Normal",
    hitEffects = false, killEffects = false, hitStyle = "Starburst", killStyle = "Ascension", impactColor = "Theme", impactDensity = "Normal",
    butterflies = false, wingColor = "Iris", swarmSize = "Normal",
    footprints = false, printColor = "Cyan", printLife = "Normal",
    constellations = false, starColor = "White", starLines = "Fine",
    weatherLevel = "Normal", rainPuddles = "Auto", wetShine = "Silk",
    weather = "Off", shader = "Off", sky = "Default", swing = "Classic",
    swordSkin = "Default", maceSkin = "Default", totemSkin = "Default", appleSkin = "Default", pearlSkin = "Default",
    appleBinding = "", pearlBinding = "", practiceBounds = false, glintColor = "Off", glintSpeed = "Normal", nameTagSize = "Compact",
    worldFog = "Off", fogColor = "Mist", waterStyle = "Off", ambientGlow = "Off", glowIntensity = "Soft",
    blockOutline = false, outlineColor = "Theme", outlineStyle = "Pulse", outlineWidth = "Normal",
    auroraSky = "Off", auroraIntensity = "Soft", wetGround = false, wetDensity = "Normal",
    worldPalette = "Off", paletteStrength = "Soft", jumpDensity = "Normal",
    placeDuration = "Normal", scanColor = "Theme", targetStyle = "Silk", targetSpeed = "Normal", dummyColor = "Theme", watermarkStyle = "FPS", hudSize = "Normal",
    elytraButtonSize = "Normal", windButtonSize = "Normal",
    aimRange = "3", triggerRange = "3",
    aspectMode = "Native", aspectWidth = "16", aspectHeight = "9",
    quickMaceEnabled = false, quickMaceMode = "Manual", elytraMacePrep = "Off",
    esp = false, worldParticles = true, worldParticleDensity = "Normal", jumpParticles = false, dummyESP = false, dummyNames = false, placeEffect = true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
profiles.defaults = table.clone(settings)
profiles.defaults.Main = table.clone(settings.Main)
profiles.defaults.Offhand = table.clone(settings.Offhand)

function utility.validCosmeticBinding(value)
    return type(value) == "string" and #value <= 512 and not value:find("[%c]")
        and (value == "" or value:match("^[ns]:") ~= nil)
end

function utility.cosmeticBinding(info, id)
    if type(info) ~= "table" then return nil end
    local prefix, value
    if type(id) == "number" and id == id and math.abs(id) <= 9007199254740991 and id % 1 == 0 then
        prefix, value = "n:", tostring(id)
    elseif type(id) == "string" and #id > 0 and #id <= 128 then
        prefix, value = "s:", id
    else return nil end
    local kind = type(info.kind) == "string" and info.kind or ""
    local model = type(info.heldModel) == "string" and info.heldModel or ""
    local token = prefix..#value..":"..value..#kind..":"..kind..#model..":"..model
    if utility.validCosmeticBinding(token) then return token end
    return nil
end

function utility.cosmeticKind(info, id)
    if type(info) ~= "table" then return nil end
    if info.kind == "sword" or info.kind == "mace" or info.kind == "totem" then return info.kind end
    for _, value in ipairs({info.kind or false, info.heldModel or false}) do
        if type(value) == "string" then
            local name = value:lower():gsub("[^%w]", "")
            if name == "goldenapple" or name == "enchantedgoldenapple" then return "apple" end
            if name == "enderpearl" then return "pearl" end
        end
    end
    local token = utility.cosmeticBinding(info, id)
    if token and settings.appleBinding ~= "" and settings.appleBinding == token then return "apple" end
    if token and settings.pearlBinding ~= "" and settings.pearlBinding == token then return "pearl" end
    return nil
end

function utility.refreshCosmeticBindings()
    if utility.appleBindButton then
        utility.appleBindButton.Text = settings.appleBinding ~= "" and "Apple bound / rebind" or "Bind held golden apple"
        utility.pearlBindButton.Text = settings.pearlBinding ~= "" and "Pearl bound / rebind" or "Bind held ender pearl"
    end
end

function utility.combatRange(key)
    local n = tonumber(settings[key])
    if not n or n < 1 or n > 9 or n ~= n then return 3 end
    return n
end

function utility.visualColor(name, now)
    if name == "Rainbow" then return Color3.fromHSV(((now or time()) * .15) % 1, .74, 1) end
    if name == "White" then return Color3.fromRGB(248, 248, 255) end
    if name == "Cyan" then return Color3.fromRGB(80, 230, 255) end
    if name == "Pink" then return Color3.fromRGB(255, 111, 200) end
    if name == "Gold" then return Color3.fromRGB(255, 206, 91) end
    return palette.accent
end

local onWorldSettingsChanged
local function cycleRow(parent, name, key, values, y, height, changed)
    local row = plainButton(parent, "", UDim2.fromOffset(0,y), UDim2.new(1,0,0,height))
    row.Name = "Option:"..name
    label(row, name, 12, UDim2.fromOffset(2,0), UDim2.new(0.47,0,1,0), palette.text, Enum.Font.GothamMedium)
    local value = label(row, tostring(settings[key]), 11, UDim2.new(0.47,0,0,0), UDim2.new(0.53,-14,1,0), palette.accent)
    profiles.options[key] = {values = values, label = value}
    value.Name = "OptionValue"
    value.TextXAlignment = Enum.TextXAlignment.Right
    local arrow = label(row, ">", 12, UDim2.new(1,-12,0,0), UDim2.fromOffset(10,height), palette.muted)
    arrow.TextXAlignment = Enum.TextXAlignment.Center
    hairline(parent, UDim2.fromOffset(2,y+height), UDim2.new(1,-4,0,1))
    row.Activated:Connect(function()
        local index = table.find(values, settings[key]) or 1
        local previous = settings[key]
        settings[key] = values[index % #values + 1]
        if changed then
            local success, accepted = pcall(changed, key)
            if not success then
                settings[key] = previous
                warn("[LUCID setting]", key, accepted)
                value.Text = "Error"
                return
            end
        end
        value.Text = tostring(settings[key])
    end)
    return value
end

function utility.aspectBars(width, height, ratio)
    if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0
        or width >= math.huge or height >= math.huge or width ~= width or height ~= height
        or type(ratio) ~= "number" or ratio <= 0 or ratio >= math.huge or ratio ~= ratio then return 0, 0 end
    local actual = width / height
    if actual > ratio then return math.clamp((1 - ratio / actual) * .5, 0, .5), 0 end
    return 0, math.clamp((1 - actual / ratio) * .5, 0, .5)
end

do
    local mask = make("Frame", gui, {Name="LucidAspectMask", Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1, BorderSizePixel=0, Active=false, ZIndex=1, Visible=false})
    local bars = {}
    for i = 1, 4 do
        bars[i] = make("Frame", mask, {BackgroundColor3=Color3.fromRGB(0,0,0),
            BorderSizePixel=0, Active=false, ZIndex=1})
    end
    function utility.updateAspect()
        local ratio = ({["4:3"] = 4/3, ["16:9"] = 16/9})[settings.aspectMode]
        if settings.aspectMode == "Custom" then
            local w, h = tonumber(settings.aspectWidth), tonumber(settings.aspectHeight)
            if w and h and w >= 1 and w <= 32 and h >= 1 and h <= 32 then ratio = w / h end
        end
        local x, y = utility.aspectBars(root.AbsoluteSize.X, root.AbsoluteSize.Y, ratio)
        bars[1].Position = UDim2.fromScale(0,0); bars[1].Size = UDim2.fromScale(x,1)
        bars[2].Position = UDim2.fromScale(1-x,0); bars[2].Size = UDim2.fromScale(x,1)
        bars[3].Position = UDim2.fromScale(0,0); bars[3].Size = UDim2.fromScale(1,y)
        bars[4].Position = UDim2.fromScale(0,1-y); bars[4].Size = UDim2.fromScale(1,y)
        mask.Visible = x > 0 or y > 0
    end
    local values = {}
    for i = 1, 32 do values[i] = tostring(i) end
    cycleRow(visualPage, "Aspect Ratio", "aspectMode", {"Native","4:3","16:9","Custom"}, 1690, 30, utility.updateAspect)
    cycleRow(visualPage, "Custom width", "aspectWidth", values, 1725, 30, utility.updateAspect)
    cycleRow(visualPage, "Custom height", "aspectHeight", values, 1760, 30, utility.updateAspect)
end

cycleRow(combatPage, "Swap input", "quickMaceMode", {"Manual","Practice click"}, 544, 30)
cycleRow(combatPage, "Mace on chest swap", "elytraMacePrep", {"Off","On"}, 578, 30)
profiles.switches.quickMaceEnabled = utility.paintQuickMace
utility.quickMaceButton.Activated:Connect(function()
    settings.quickMaceEnabled = not settings.quickMaceEnabled
    utility.paintQuickMace(settings.quickMaceEnabled, false)
    if not settings.quickMaceEnabled and utility.clearQuickMace then utility.clearQuickMace() end
    utility.quickMaceStatus.Text = settings.quickMaceEnabled and "Tap MACE / press V" or "Disabled"
end)

local function resizeMobile(key)
    local button = key == "elytraButtonSize" and utility.mobileElytra or utility.mobileWind
    local multiplier = ({Small = .85, Normal = 1, Large = 1.2})[settings[key]] or 1
    button.Size = UDim2.fromOffset(math.round(62 * multiplier), math.round(46 * multiplier))
    if utility.applyMobileLayout then task.defer(utility.applyMobileLayout) end
end

do
    local choices = {"1","1.5","2","2.5","3","3.5","4","4.5","5","5.5","6","6.5","7","7.5","8","8.5","9"}
    cycleRow(combatPage, "Aim range", "aimRange", choices, 420, 32)
    cycleRow(combatPage, "Trigger range", "triggerRange", choices, 455, 32)
end
cycleRow(combatPage, "Elytra button size", "elytraButtonSize", {"Small","Normal","Large"}, 360, 27, resizeMobile)
cycleRow(combatPage, "Wind button size", "windButtonSize", {"Small","Normal","Large"}, 390, 27, resizeMobile)

local function worldChanged(key)
    if onWorldSettingsChanged then return onWorldSettingsChanged(key) end
    settings[key] = key == "sky" and "Default" or "Off"
    return false
end

do
    local row, info, paint = createSwitch(visualPage, "World Particles", "Floating particles / theme color", 0, 38)
    utility.worldParticleInfo, utility.paintWorldParticles = info, paint
    paint(settings.worldParticles, false)
    row.Activated:Connect(function()
        settings.worldParticles = not settings.worldParticles
        paint(settings.worldParticles, false)
        info.Text = settings.worldParticles and "Floating particles / theme color" or "Disabled"
    end)
end
cycleRow(visualPage, "Particle density", "worldParticleDensity", {"Light","Normal","Dense"}, 41, 27)
cycleRow(visualPage, "Atmosphere", "weather", {"Off","Winter","Spring","Heavy Rain"}, 74, 27, worldChanged)
cycleRow(visualPage, "Shaders", "shader", {"Off","Cinematic","Vibrant","Soft","Night"}, 104, 27, worldChanged)
cycleRow(visualPage, "Sky", "sky", {"Default","Day","Sunset","Night"}, 134, 27, worldChanged)
local espButton, _, paintESP = createSwitch(visualPage, "Target ESP", "Visible practice target", 164, 27)
local wmButton, _, paintWatermark = createSwitch(visualPage, "Watermark", "", 194, 27)
local hudButton, _, paintHud = createSwitch(visualPage, "Target HUD", "", 224, 27)

do
    local function addVisualSwitch(name, key, detail, y, height)
        local row, info, paint = createSwitch(visualPage, name, detail, y, height)
        if key == "wetGround" then utility.wetInfo = info end
        profiles.switches[key] = paint
        paint(settings[key], false)
        row.Activated:Connect(function()
            settings[key] = not settings[key]
            paint(settings[key], false)
        end)
    end
    addVisualSwitch("Hit Effects", "hitEffects", "Server-confirmed target hurt", 1800, 38)
    addVisualSwitch("Kill Effects", "killEffects", "Server-confirmed target death", 1840, 38)
    cycleRow(visualPage, "Hit style", "hitStyle", {"Starburst","Crosscut","Bubbles"}, 1880, 27)
    cycleRow(visualPage, "Kill style", "killStyle", {"Ascension","Vortex","Shockwave"}, 1910, 27)
    cycleRow(visualPage, "Impact color", "impactColor", {"Theme","White","Cyan","Pink","Gold","Rainbow"}, 1940, 27)
    cycleRow(visualPage, "Impact density", "impactDensity", {"Light","Normal","Dense"}, 1970, 27)
    addVisualSwitch("Jump particles", "jumpParticles", "World space", 255, 38)
    addVisualSwitch("Dummy ESP", "dummyESP", "Visible targets", 296, 38)
    addVisualSwitch("Practice Bounds", "practiceBounds", "Hull estimate / native reach", 1650, 38)
    addVisualSwitch("Dummy NameTags", "dummyNames", "Name / health / distance", 337, 38)
    addVisualSwitch("Place Effect", "placeEffect", "Confirmed own block", 378, 38)
    addVisualSwitch("Block Outline", "blockOutline", "Selected terrain block", 640, 38)
    addVisualSwitch("Wet Ground", "wetGround", "Glossy puddles on terrain", 680, 38)
    addVisualSwitch("Butterflies", "butterflies", "Fluttering pairs of wings", 1210, 38)
    addVisualSwitch("Footprints", "footprints", "Fading steps on solid ground", 1250, 38)
    addVisualSwitch("Constellations", "constellations", "Twinkling star patterns", 1290, 38)
    local colors = {"Theme","White","Cyan","Pink","Gold","Rainbow"}
    cycleRow(visualPage, "Wing palette", "wingColor", {"Iris","Monarch","Lagoon","Sakura"}, 1370, 27)
    cycleRow(visualPage, "Swarm size", "swarmSize", {"Light","Normal","Dense"}, 1400, 27)
    cycleRow(visualPage, "Print color", "printColor", colors, 1430, 27)
    cycleRow(visualPage, "Print duration", "printLife", {"Short","Normal","Long"}, 1460, 27)
    cycleRow(visualPage, "Star color", "starColor", colors, 1490, 27)
    cycleRow(visualPage, "Star lines", "starLines", {"Fine","Bright","Off"}, 1520, 27)
    cycleRow(visualPage, "Intensity", "weatherLevel", {"Light","Normal","Rich"}, 1550, 27, worldChanged)
    cycleRow(visualPage, "Rain puddles", "rainPuddles", {"Auto","Manual"}, 1580, 27)
    cycleRow(visualPage, "Surface finish", "wetShine", {"Silk","Mirror","Dark"}, 1610, 27)
end
cycleRow(visualPage, "NameTag size", "nameTagSize", {"Compact","Tiny","Medium"}, 421, 27)
cycleRow(visualPage, "World Fog", "worldFog", {"Off","Light","Dense","Heavy"}, 452, 27, worldChanged)
cycleRow(visualPage, "Fog color", "fogColor", {"Mist","Lavender","Blue","Amber"}, 482, 27, worldChanged)
cycleRow(visualPage, "Water Style", "waterStyle", {"Off","Crystal","Ocean","Amethyst","Mint"}, 512, 27)
cycleRow(visualPage, "Ambient Glow", "ambientGlow", {"Off","Theme","Warm","Ice"}, 542, 27)
cycleRow(visualPage, "Glow intensity", "glowIntensity", {"Soft","Bright"}, 572, 27)
cycleRow(visualPage, "Outline color", "outlineColor", {"Theme","White","Cyan","Pink","Gold","Rainbow"}, 760, 27)
cycleRow(visualPage, "Outline shader", "outlineStyle", {"Pulse","Glass","Gradient","Line"}, 790, 27)
cycleRow(visualPage, "Line width", "outlineWidth", {"Thin","Normal","Thick"}, 820, 27)
cycleRow(visualPage, "Aurora Sky", "auroraSky", {"Off","Mint","Violet","Dawn"}, 850, 27)
cycleRow(visualPage, "Aurora intensity", "auroraIntensity", {"Soft","Bright"}, 880, 27)
cycleRow(visualPage, "Puddle density", "wetDensity", {"Light","Normal","Dense"}, 910, 27)
cycleRow(visualPage, "World Palette", "worldPalette", {"Off","Pastel","Twilight","Autumn","Porcelain"}, 940, 27)
cycleRow(visualPage, "Palette strength", "paletteStrength", {"Soft","Bold"}, 970, 27)
cycleRow(visualPage, "Jump density", "jumpDensity", {"Light","Normal","Dense"}, 1030, 27)
cycleRow(visualPage, "Place fade", "placeDuration", {"Fast","Normal","Slow"}, 1060, 27)
cycleRow(visualPage, "Target style", "targetStyle", {"Silk","Eclipse","Helix","Wisps","Scanner","Crystals","Lightning","Diamond"}, 1090, 27)
cycleRow(visualPage, "Effect size", "targetSize", {"Slim","Normal","Wide"}, 1650, 27)
cycleRow(visualPage, "Target speed", "targetSpeed", {"Slow","Normal","Fast"}, 1120, 27)
cycleRow(visualPage, "Target color", "scanColor", {"Theme","White","Cyan","Pink","Gold","Rainbow"}, 1090, 27)
cycleRow(visualPage, "Dummy box color", "dummyColor", {"Theme","White","Cyan","Pink","Gold","Rainbow"}, 1120, 27)
cycleRow(visualPage, "Watermark detail", "watermarkStyle", {"FPS","Clock","Logo only"}, 1150, 27)
cycleRow(visualPage, "HUD size", "hudSize", {"Small","Normal","Large"}, 1180, 27, function() if utility.refreshLayout then utility.refreshLayout() end end)
local visualStatus = label(visualPage, "Initializing visuals...", 10, UDim2.fromOffset(2,603), UDim2.new(1,-5,0,31), palette.muted)
visualStatus.Name = "PageStatus"
visualStatus.TextWrapped = true
espButton.Activated:Connect(function()
    settings.esp = not settings.esp
    paintESP(settings.esp, false)
end)

local valueLabels = {}
cycleRow(vmPage, "Edit hand", "hand", {"Main","Offhand"}, 0, 28, function()
    for _, refresh in pairs(valueLabels) do refresh() end
end)
cycleRow(vmPage, "Swing", "swing", {"Classic","Katana","Cyclone","Phantom","Executioner"}, 32, 28)

local function stepRow(parent, name, key, lo, hi, step, y, decimals)
    local row = make("Frame", parent, {
        Name = "Option:"..name, BackgroundTransparency = 1, Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,-6,0,28),
    })
    label(row, name, 12, UDim2.fromOffset(2,0), UDim2.new(0.45,0,1,0), palette.text)
    local minus = plainButton(row, "-", UDim2.new(1,-91,0,2), UDim2.fromOffset(24,24))
    local plus = plainButton(row, "+", UDim2.new(1,-26,0,2), UDim2.fromOffset(24,24))
    minus.BackgroundTransparency, plus.BackgroundTransparency = 0.35, 0.35
    local value = label(row, "", 11, UDim2.new(1,-65,0,0), UDim2.fromOffset(38,28), palette.accent)
    value.TextXAlignment = Enum.TextXAlignment.Center
    local function refresh()
        value.Text = string.format("%." .. tostring(decimals) .. "f", settings[settings.hand][key])
    end
    profiles.ranges[key] = {lo, hi, step}
    valueLabels[key] = refresh
    local function change(direction)
        local hand = settings[settings.hand]
        hand[key] = math.clamp(hand[key] + direction * step, lo, hi)
        refresh()
    end
    minus.Activated:Connect(function() change(-1) end)
    plus.Activated:Connect(function() change(1) end)
    refresh()
end
stepRow(vmPage, "Offset X", "x", -0.5, 0.5, 0.05, 64, 2)
stepRow(vmPage, "Offset Y", "y", -0.5, 0.5, 0.05, 94, 2)
stepRow(vmPage, "Offset Z", "z", -0.5, 0.5, 0.05, 124, 2)
stepRow(vmPage, "Scale", "size", 0.65, 1.5, 0.05, 154, 2)
stepRow(vmPage, "Pitch", "pitch", -90, 90, 5, 184, 0)
stepRow(vmPage, "Yaw", "yaw", -90, 90, 5, 214, 0)
stepRow(vmPage, "Roll", "roll", -180, 180, 5, 244, 0)
local resetVM = plainButton(vmPage, "Reset selected hand", UDim2.fromOffset(0,278), UDim2.new(1,-6,0,27))
resetVM.Name = "Option:Reset selected hand"
resetVM.BackgroundTransparency = 0.35
resetVM.Activated:Connect(function()
    settings[settings.hand] = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0}
    for _, refresh in pairs(valueLabels) do refresh() end
end)

local previewSwing
local previewButton = plainButton(vmPage, "Preview swing", UDim2.fromOffset(0,310), UDim2.new(1,-6,0,29))
previewButton.Name = "Option:Preview swing"
previewButton.BackgroundColor3 = palette.accentDark
previewButton.BackgroundTransparency = 0.25
cycleRow(vmPage, "Sword skin", "swordSkin", {"Default","Prism","Katana","Obsidian","Frostbite","Void Fang","Solar"}, 344, 27)
cycleRow(vmPage, "Mace skin", "maceSkin", {"Default","Astral","Ironclad","Glacier","Regal"}, 374, 27)
cycleRow(vmPage, "Totem skin", "totemSkin", {"Default","Astral","Ironclad","Glacier","Regal","Void"}, 404, 27)
do
    local themes = {"Default","Astral","Ironclad","Glacier","Regal","Void"}
    cycleRow(vmPage, "Apple skin", "appleSkin", themes, 461, 30)
    cycleRow(vmPage, "Pearl skin", "pearlSkin", themes, 493, 30)
    utility.appleBindButton = plainButton(vmPage, "Bind held golden apple", UDim2.fromOffset(0,525), UDim2.new(1,-5,0,30))
    utility.appleBindButton.Name = "Option:Bind held golden apple"
    utility.appleBindButton.BackgroundTransparency = .24
    utility.pearlBindButton = plainButton(vmPage, "Bind held ender pearl", UDim2.fromOffset(0,557), UDim2.new(1,-5,0,30))
    utility.pearlBindButton.Name = "Option:Bind held ender pearl"
    utility.pearlBindButton.BackgroundTransparency = .24
    utility.refreshCosmeticBindings()
end
cycleRow(vmPage, "Custom glint", "glintColor", {"Off","Violet","Cyan","Pink","Gold","Rainbow","Emerald","Crimson","Pearl","Aurora","Sunset"}, 374, 27)
cycleRow(vmPage, "Glint speed", "glintSpeed", {"Normal","Slow","Fast"}, 404, 27)
local vmStatus = label(vmPage, "Waiting for viewmodel", 10, UDim2.fromOffset(2,435), UDim2.new(1,-8,0,20), palette.muted)
vmStatus.Name = "PageStatus"
previewButton.Activated:Connect(function()
    if previewSwing then previewSwing() end
end)

do
    local function arrange(page, groups)
        local controls = {}
        local footer
        for _, child in ipairs(page:GetChildren()) do
            if child.Name:sub(1,9) == "Function:" or child.Name:sub(1,7) == "Option:" then
                controls[child.Name] = child
            elseif child.Name == "PageStatus" then
                footer = child
            elseif child:IsA("Frame") then
                child:Destroy()
            end
        end
        local cards = {}
        local function reflow()
            local y = 0
            for _, card in ipairs(cards) do
                local expanded = card.open
                card.content.Visible = expanded
                card.plus.Text = expanded and "-" or "+"
                card.plus.TextColor3 = expanded and palette.accent or palette.muted
                local height = 43 + (expanded and card.details + 6 or 0)
                card.frame.Position = UDim2.fromOffset(1,y)
                card.frame.Size = UDim2.new(1,-5,0,height)
                y = y + height + 5
            end
            if footer then
                footer.Position = UDim2.fromOffset(4,y)
                footer.Size = UDim2.new(1,-9,0,31)
                y = y + 35
            end
            page.CanvasSize = UDim2.fromOffset(0,y+3)
        end
        for _, group in ipairs(groups) do
            local name, optionNames, description = group[1], group[2] or {}, group[3]
            local shell = make("Frame", page, {Name="Card:"..name, BackgroundColor3=palette.surface,
                BackgroundTransparency=.43, BorderSizePixel=0, ClipsDescendants=true})
            round(shell, 7)
            local main = controls["Function:"..name]
            if main then
                controls["Function:"..name] = nil
                main.Parent = shell
                main.Position = UDim2.fromOffset(7,1)
                main.Size = UDim2.new(1,-46,0,40)
            end
            local expand = plainButton(shell, "+", UDim2.new(1,-33,0,7), UDim2.fromOffset(28,29))
            expand.Name = "Expand"
            expand.BackgroundTransparency = .45
            expand.TextSize = 17
            local content = make("Frame", shell, {Name="Settings", Position=UDim2.fromOffset(7,43),
                Size=UDim2.new(1,-14,0,0), BackgroundTransparency=1, BorderSizePixel=0, Visible=false})
            local y = 0
            if description then
                local note = label(content, description, 11, UDim2.fromOffset(2,0), UDim2.new(1,-4,0,34), palette.muted)
                note.TextWrapped = true
                note.TextTruncate = Enum.TextTruncate.None
                y = 36
            end
            local summary
            for _, option in ipairs(optionNames) do
                local key = "Option:"..option
                local row = controls[key]
                if row then
                    controls[key] = nil
                    row.Parent = content
                    row.Position = UDim2.fromOffset(0,y)
                    local h = math.max(28, row.Size.Y.Offset)
                    row.Size = UDim2.new(1,-2,0,h)
                    y = y + h + 3
                    summary = summary or row:FindFirstChild("OptionValue")
                end
            end
            content.Size = UDim2.new(1,-14,0,y)
            local card = {frame=shell, plus=expand, content=content, details=y, open=false}
            cards[#cards+1] = card
            local function toggle()
                card.open = not card.open
                reflow()
            end
            expand.Activated:Connect(toggle)
            if not main then
                local head = plainButton(shell, "", UDim2.fromOffset(7,1), UDim2.new(1,-46,0,40))
                head.Name = "SettingsHeader"
                label(head, name, 13, UDim2.fromOffset(2,3), UDim2.new(1,-5,0,19), palette.text, Enum.Font.GothamMedium)
                local subtitle = label(head, summary and summary.Text or "Settings", 10, UDim2.fromOffset(2,21),
                    UDim2.new(1,-5,0,15), palette.accent)
                if summary then
                    summary:GetPropertyChangedSignal("Text"):Connect(function() subtitle.Text = summary.Text end)
                end
                head.Activated:Connect(toggle)
            end
        end
        for key, row in pairs(controls) do
            warn("[LUCID] Ungrouped UI control", key)
            local shell = make("Frame", page, {Name="Card:"..key, BackgroundTransparency=.43,
                BackgroundColor3=palette.surface, BorderSizePixel=0, ClipsDescendants=true})
            round(shell, 7)
            local plus = plainButton(shell, "+", UDim2.new(1,-33,0,7), UDim2.fromOffset(28,29))
            label(shell, key:match(":(.*)") or key, 13, UDim2.fromOffset(8,0), UDim2.new(1,-46,0,43), palette.text)
            local h = math.max(30, row.Size.Y.Offset)
            local content = make("Frame", shell, {Position=UDim2.fromOffset(7,43), Size=UDim2.new(1,-14,0,h), BackgroundTransparency=1})
            row.Parent = content
            row.Position = UDim2.fromOffset(0,0)
            row.Size = UDim2.new(1,-2,0,h)
            local card = {frame=shell, plus=plus, content=content, details=h, open=false}
            cards[#cards+1] = card
            plus.Activated:Connect(function() card.open = not card.open; reflow() end)
        end
        reflow()
    end
    arrange(combatPage, {
        {"Aim assist", {"Aim range"}, "Visible targets. Search distance in blocks."},
        {"Trigger", {"Trigger range"}, "Search distance only. Native item reach still applies."},
        {"Auto Mace", {}, "Available; normal item rules."},
        {"Auto Totem", {}, "Utility; requires the item."},
        {"Auto Potion", {}, "Utility; requires matching potions."},
        {"Elytra Swap", {"Elytra button size", "Mace on chest swap"}, "Manual swap; optional chestplate + hotbar mace selection."},
        {"Mace Swap", {"Swap input"}, "Tap MACE / V to equip or return. Practice click prepares a mace; it does not send an attack."},
        {"Wind Charge", {"Wind button size"}, "First tap selects; next tap uses when looking down."},
        {"AirStuck", {}, "Near any valid target. Up to 3 seconds; ordinary attacks."},
        {"Combat Check", {}, "Close the menu and aim at a target to read the live status."},
        {"Mobile buttons", {"Move mobile buttons"}},
    })
    arrange(visualPage, {
        {"Butterflies", {"Wing palette", "Swarm size"}},
        {"Footprints", {"Print color", "Print duration"}},
        {"Constellations", {"Star color", "Star lines"}},
        {"Block Outline", {"Outline color", "Outline shader", "Line width"}},
        {"World Particles", {"Particle density"}},
        {"Atmosphere", {"Atmosphere", "Intensity", "Rain puddles"}, "Auto adds wet surfaces during Heavy Rain. Manual follows Wet Ground."},
        {"Shaders", {"Shaders"}}, {"Sky", {"Sky"}},
        {"Aspect Ratio", {"Aspect Ratio", "Custom width", "Custom height"}, "Centered black bars only; camera projection and input are unchanged."},
        {"World Fog", {"World Fog", "Fog color"}}, {"Water Style", {"Water Style"}},
        {"Ambient Glow", {"Ambient Glow", "Glow intensity"}},
        {"Aurora Sky", {"Aurora Sky", "Aurora intensity"}},
        {"Wet Ground", {"Puddle density", "Surface finish"}, "Also active during Heavy Rain when Rain puddles is Auto."},
        {"World Palette", {"World Palette", "Palette strength"}},
        {"Hit Effects", {"Hit style", "Impact color", "Impact density"}},
        {"Kill Effects", {"Kill style"}, "Uses shared impact color and density. Server death event; targets only."},
        {"Jump particles", {"Jump density"}}, {"Place Effect", {"Place fade"}},
        {"Target ESP", {"Target style", "Target color", "Target speed", "Effect size"}}, {"Dummy ESP", {"Dummy box color"}},
        {"Practice Bounds", {}, "Read-only movement hull estimate. Green/red shows native reach for the aimed target."},
        {"Dummy NameTags", {"NameTag size"}}, {"Watermark", {"Watermark detail"}}, {"Target HUD", {"HUD size"}},
    })
    arrange(vmPage, {
        {"ViewModel", {"Edit hand", "Offset X", "Offset Y", "Offset Z", "Scale", "Pitch", "Yaw", "Roll", "Reset selected hand"}},
        {"Swing", {"Swing", "Preview swing"}},
        {"Sword skin", {"Sword skin"}},
        {"Mace skin", {"Mace skin"}},
        {"Totem skin", {"Totem skin"}, "Main hand / offhand"},
        {"Golden apple", {"Apple skin", "Bind held golden apple"}, "If not detected, hold the apple and tap Bind."},
        {"Ender pearl", {"Pearl skin", "Bind held ender pearl"}, "If not detected, hold the pearl and tap Bind."},
        {"Custom glint", {"Custom glint", "Glint speed"}, "Pulse only"},
    })
end

profiles.tab = plainButton(frame, "Configs", UDim2.fromOffset(8,149), UDim2.fromOffset(66,31))
profiles.tab.TextXAlignment = Enum.TextXAlignment.Left
make("UIPadding", profiles.tab, {PaddingLeft = UDim.new(0,9)})
profiles.marker = combatMark:Clone()
profiles.marker.Parent = profiles.tab
profiles.page = make("ScrollingFrame", frame, {Name="Configs", BackgroundTransparency=1, BorderSizePixel=0,
    Position=UDim2.fromOffset(93,41), Size=UDim2.fromOffset(261,220), CanvasSize=UDim2.fromOffset(0,315),
    ScrollBarThickness=2, ScrollBarImageColor3=palette.muted, ScrollingDirection=Enum.ScrollingDirection.Y, Visible=false})

local function openTab(which)
    profiles.page.Visible = which == "configs"
    combatPage.Visible, visualPage.Visible, vmPage.Visible = which == "combat", which == "visual", which == "vm"
    local function paintTab(tab, marker, active)
        tab.BackgroundTransparency = active and 0.25 or 1
        tab.TextColor3 = active and palette.text or palette.muted
        marker.Visible = active
    end
    paintTab(combatTab, combatMark, which == "combat")
    paintTab(visualTab, visualMark, which == "visual")
    paintTab(vmTab, vmMark, which == "vm")
    paintTab(profiles.tab, profiles.marker, which == "configs")
end
combatTab.Activated:Connect(function() openTab("combat") end)
visualTab.Activated:Connect(function() openTab("visual") end)
vmTab.Activated:Connect(function() openTab("vm") end)
profiles.tab.Activated:Connect(function() openTab("configs") end)
openTab("combat")
-- ЧАСТЬ 2 / 11
-- Продолжение LUCID-9.24-universal.lua

local targetHud = make("Frame", root, {
    AnchorPoint = Vector2.new(0.5,0), Position = UDim2.fromScale(0.5,0.57),
    Size = UDim2.fromOffset(190,65), Visible = false,
    BackgroundColor3 = Color3.fromRGB(18,19,25), BackgroundTransparency = 0.12, BorderSizePixel = 0,
})
local targetScale = make("UIScale", targetHud, {Scale = 1})
round(targetHud, 9)
make("UIStroke", targetHud, {Color = Color3.fromRGB(111,107,134), Transparency = 0.72, Thickness = 1})
make("UIGradient", targetHud, {Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(191,191,216)), Rotation = 90})
local targetPortrait = make("Frame", targetHud, {
    Position = UDim2.fromOffset(5,5), Size = UDim2.fromOffset(55,55),
    BackgroundColor3 = Color3.fromRGB(47,43,70), BorderSizePixel = 0, ClipsDescendants = true,
})
round(targetPortrait, 7)
profiles.portraitGradient = make("UIGradient", targetPortrait, {Color = ColorSequence.new(Color3.fromRGB(189,178,255), Color3.fromRGB(80,73,137)), Rotation = 50})
local targetIcon = label(targetPortrait, "◇", 34, UDim2.fromScale(0,0), UDim2.fromScale(1,1),
    Color3.fromRGB(228,222,255), Enum.Font.GothamBold)
targetIcon.TextXAlignment = Enum.TextXAlignment.Center
local portraitView = make("ViewportFrame", targetPortrait, {
    Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Visible = false,
    Ambient = Color3.fromRGB(174,167,194), LightColor = Color3.fromRGB(255,248,255),
    LightDirection = Vector3.new(-1,-1,1),
})
local portraitCamera = make("Camera", portraitView, {FieldOfView = 33})
portraitView.CurrentCamera = portraitCamera
local portraitPart, portraitSource

local function setPortrait(target)
    local rig = target and target.highlight and target.highlight.Adornee
    if typeof(rig) ~= "Instance" then rig = target and target.model end
    local source = nil
    if typeof(rig) == "Instance" then
        local direct = rig:FindFirstChild("Head", true) or rig:FindFirstChild("head", true)
        if direct and direct:IsA("BasePart") then source = direct end
        if not source then
            for _, part in ipairs(rig:GetDescendants()) do
                if part:IsA("BasePart") and string.lower(part.Name):find("head", 1, true)
                    and part.Transparency < 1 then source = part; break end
            end
        end
    end
    if source == portraitSource and portraitPart and portraitPart.Parent then return end
    if portraitPart then portraitPart:Destroy(); portraitPart = nil end
    portraitSource = source
    portraitView.Visible = false
    targetIcon.Visible = true
    if not source or not source.Archivable then return end
    local ok, clone = pcall(function() return source:Clone() end)
    if not ok or not clone then return end
    for _, child in ipairs(clone:GetDescendants()) do
        if child.Parent and not (child:IsA("Decal") or child:IsA("Texture")
            or child:IsA("SpecialMesh") or child:IsA("SurfaceAppearance")) then
            child:Destroy()
        end
    end
    clone.Anchored = true; clone.CanCollide = false; clone.CanTouch = false; clone.CanQuery = false
    clone.CFrame = CFrame.identity; clone.LocalTransparencyModifier = 0
    local size = math.max(clone.Size.X, clone.Size.Y, clone.Size.Z)
    portraitPart = clone
    clone.Parent = portraitView
    portraitCamera.CFrame = CFrame.lookAt(Vector3.new(size * 0.4, size * 0.22, -size * 2.35), Vector3.zero)
    portraitView.Visible = true
    targetIcon.Visible = false
end

local targetName = label(targetHud, "", 15, UDim2.fromOffset(68,4), UDim2.fromOffset(114,21),
    palette.text, Enum.Font.GothamBold)
local targetHP = label(targetHud, "", 11, UDim2.fromOffset(68,25), UDim2.fromOffset(68,15),
    palette.accent, Enum.Font.GothamMedium)
local targetMeta = label(targetHud, "", 10, UDim2.fromOffset(136,25), UDim2.fromOffset(46,15),
    palette.muted, Enum.Font.GothamMedium)
targetMeta.TextXAlignment = Enum.TextXAlignment.Right
local meter = make("Frame", targetHud, {
    Position = UDim2.fromOffset(68,46), Size = UDim2.fromOffset(114,8),
    BackgroundColor3 = Color3.fromRGB(52,50,65), BorderSizePixel = 0, ClipsDescendants = true,
})
round(meter, 4)
local meterFill = make("Frame", meter, {
    Size = UDim2.fromScale(0,1), BackgroundColor3 = Color3.fromRGB(177,160,255), BorderSizePixel = 0,
})
round(meterFill, 4)
profiles.hpGradient = make("UIGradient", meterFill, {
    Color = ColorSequence.new(Color3.fromRGB(150,129,255), Color3.fromRGB(118,235,229)),
})
local meterTween
local previousFraction = -1

local function setHealthMeter(fraction)
    fraction = math.clamp(fraction, 0, 1)
    if fraction == previousFraction then return end
    previousFraction = fraction
    if meterTween then meterTween:Cancel() end
    meterFill.BackgroundColor3 = palette.error:Lerp(Color3.fromRGB(255,255,255), fraction)
    targetHP.TextColor3 = palette.error:Lerp(palette.accent, fraction)
    if fraction == 0 or not targetHud.Visible then
        meterFill.Size = UDim2.fromScale(fraction, 1)
    else
        meterTween = TweenService:Create(meterFill, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {Size = UDim2.fromScale(fraction, 1)})
        meterTween:Play()
    end
end

local watermarkOn, hudOn = true, true
local menuOpen = true
paintWatermark(true, false)
paintHud(true, false)
wmButton.Activated:Connect(function()
    watermarkOn = not watermarkOn
    watermark.Visible = watermarkOn
    markText.Text = ""
    paintWatermark(watermarkOn, false)
end)
hudButton.Activated:Connect(function()
    hudOn = not hudOn
    if not hudOn then targetHud.Visible = false end
    paintHud(hudOn, false)
end)

local blur
pcall(function()
    blur = make("BlurEffect", Lighting, {Name = "LucidPracticeMenuBlur", Size = 0, Enabled = false})
end)
local blurTween

local function setMenu(value)
    menuOpen = value
    if (value or utility.layoutEditing) and utility.releaseAir then utility.releaseAir("Paused") end
    frame.Visible = value
    utility.mobileElytra.Visible = UserInputService.TouchEnabled and (utility.layoutEditing or (utility.elytraEnabled and not value))
    utility.mobileWind.Visible = UserInputService.TouchEnabled and (utility.layoutEditing or (utility.windEnabled and not value))
    utility.mobileMace.Visible = UserInputService.TouchEnabled and (utility.layoutEditing or (settings.quickMaceEnabled and not value))
    targetHud.Visible = false
    launchIcon.Text = value and "x" or "L"
    if blur then
        if blurTween then blurTween:Cancel() end
        blur.Enabled = value
        if value then
            blur.Size = 0
            blurTween = TweenService:Create(blur, TweenInfo.new(0.14), {Size = 5})
            blurTween:Play()
        else
            blur.Size = 0
        end
    end
end
close.Activated:Connect(function() setMenu(false) end)
launcher.Activated:Connect(function() if not utility.layoutEditing then setMenu(not menuOpen) end end)

do
    local controls = {Launcher = launcher, Elytra = utility.mobileElytra, Wind = utility.mobileWind, Mace = utility.mobileMace}
    local overlays = {}
    local activeDrag = nil
    for _, button in pairs(controls) do button.AnchorPoint = Vector2.new(.5,.5) end

    local function defaultPosition(key, bounds, button)
        local wide = bounds.X > bounds.Y
        if key == "Launcher" then
            return Vector2.new(1 - (12 + button.AbsoluteSize.X / 2) / bounds.X, (13 + button.AbsoluteSize.Y / 2) / bounds.Y)
        end
        if key == "Mace" then return Vector2.new(wide and .79 or .83, wide and .61 or .57) end
        return Vector2.new(wide and .79 or .83, key == "Wind" and (wide and .31 or .25) or (wide and .46 or .41))
    end

    local function clampButton(button, point)
        local bounds = root.AbsoluteSize
        if bounds.X <= 0 or bounds.Y <= 0 then return end
        local halfX = math.min(.5, (button.AbsoluteSize.X / 2 + 4) / bounds.X)
        local halfY = math.min(.5, (button.AbsoluteSize.Y / 2 + 4) / bounds.Y)
        return Vector2.new(math.clamp(point.X, halfX, 1 - halfX), math.clamp(point.Y, halfY, 1 - halfY))
    end

    utility.applyMobileLayout = function()
        local bounds = root.AbsoluteSize
        if bounds.X <= 0 or bounds.Y <= 0 then return end
        for key, button in pairs(controls) do
            local point = clampButton(button, savedMobileLayout[key] or defaultPosition(key, bounds, button))
            if point then button.Position = UDim2.fromScale(point.X, point.Y) end
        end
    end

    for key, button in pairs(controls) do
        local name = key == "Launcher" and "L" or string.upper(key)
        local overlay = plainButton(button, name, UDim2.fromScale(0,0), UDim2.fromScale(1,1))
        overlay.ZIndex = 20; overlay.Visible = false; overlay.Active = true
        overlay.BackgroundColor3 = palette.accentDark; overlay.BackgroundTransparency = .05
        overlay.TextSize = key == "Launcher" and 13 or 11
        overlays[key] = overlay
        local controlKey, controlButton = key, button
        overlay.InputBegan:Connect(function(input)
            if not utility.layoutEditing or activeDrag then return end
            if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            activeDrag = {key = controlKey, button = controlButton, input = input,
                start = Vector2.new(input.Position.X, input.Position.Y),
                origin = controlButton.AbsolutePosition - root.AbsolutePosition + controlButton.AbsoluteSize / 2}
        end)
        if savedMobileLayout[key] then gui:SetAttribute("LucidPosition"..key, savedMobileLayout[key]) end
    end

    local move = UserInputService.InputChanged:Connect(function(input)
        local d = activeDrag
        if not d or not utility.layoutEditing then return end
        if d.input.UserInputType == Enum.UserInputType.Touch then
            if input ~= d.input then return end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        local bounds = root.AbsoluteSize
        if bounds.X <= 0 or bounds.Y <= 0 then return end
        local p = d.origin + Vector2.new(input.Position.X, input.Position.Y) - d.start
        local point = clampButton(d.button, Vector2.new(p.X / bounds.X, p.Y / bounds.Y))
        if point then
            savedMobileLayout[d.key] = point
            d.button.Position = UDim2.fromScale(point.X, point.Y)
            gui:SetAttribute("LucidPosition"..d.key, point)
        end
    end)

    local ended = UserInputService.InputEnded:Connect(function(input)
        if activeDrag and input == activeDrag.input then activeDrag = nil end
    end)

    local function setEditing(value)
        utility.layoutEditing = value
        activeDrag = nil
        for _, overlay in pairs(overlays) do overlay.Visible = value end
        utility.layoutDone.Visible = value
        utility.layoutReset.Visible = value
        utility.windHint.Visible = false
        utility.elytraHint.Visible = false
        setMenu(not value)
        utility.applyMobileLayout()
    end

    utility.layoutButton.Activated:Connect(function()
        if not UserInputService.TouchEnabled then utility.layoutButton.Text = "Mobile only"; return end
        if utility.busy then return end
        setEditing(true)
    end)
    utility.layoutDone.Activated:Connect(function() setEditing(false) end)
    utility.layoutReset.Activated:Connect(function()
        activeDrag = nil
        for key in pairs(controls) do savedMobileLayout[key] = nil; gui:SetAttribute("LucidPosition"..key, nil) end
        utility.applyMobileLayout()
    end)
    gui.Destroying:Connect(function() move:Disconnect(); ended:Disconnect(); activeDrag = nil end)
end

local dragZone = make("Frame", frame, {
    Position = UDim2.fromOffset(0,0), Size = UDim2.new(1,-35,0,34),
    BackgroundTransparency = 1, Active = true, ZIndex = 9,
})
local dragInput, dragStart, dragOrigin

local function clampPosition(x, y)
    local size, bounds = frame.AbsoluteSize, root.AbsoluteSize
    if bounds.X <= 0 or bounds.Y <= 0 then return end
    local halfX, halfY = math.min(size.X / 2 + 6, bounds.X / 2), math.min(size.Y / 2 + 6, bounds.Y / 2)
    x = math.clamp(x, halfX, bounds.X - halfX)
    y = math.clamp(y, halfY, bounds.Y - halfY)
    frame.Position = UDim2.fromScale(x / bounds.X, y / bounds.Y)
end

dragZone.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
    if dragInput then return end
    dragInput = input
    dragStart = Vector2.new(input.Position.X, input.Position.Y)
    dragOrigin = frame.AbsolutePosition - root.AbsolutePosition + frame.AbsoluteSize / 2
end)
local dragMove = UserInputService.InputChanged:Connect(function(input)
    if not dragInput then return end
    if dragInput.UserInputType == Enum.UserInputType.Touch then
        if input ~= dragInput then return end
    elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
    local pos = dragOrigin + delta
    clampPosition(pos.X, pos.Y)
end)
local dragEnd = UserInputService.InputEnded:Connect(function(input)
    if input == dragInput then dragInput, dragStart, dragOrigin = nil, nil, nil end
end)

local previousViewport
local function updateResponsive()
    local size = root.AbsoluteSize
    if size.X <= 0 or size.Y <= 0 or size == previousViewport then return end
    previousViewport = size
    utility.updateAspect()
    local wide = size.X > size.Y
    local widthLimit = size.X * (wide and 0.53 or 0.94)
    local heightLimit = size.Y * (wide and 0.73 or 0.54)
    panelScale.Scale = math.max(0.30, math.min(1, widthLimit / WINDOW_W, heightLimit / WINDOW_H))
    local hudScale = math.max(0.55, math.min(1, size.X * 0.34 / 161, size.Y * 0.13 / 31))
    launcherScale.Scale, watermarkScale.Scale = hudScale, hudScale
    watermark.Position = UDim2.new(1, -12, 0, 13 + 35 * hudScale)
    targetScale.Scale = math.max(0.45, math.min(1, size.X * 0.42 / 190, size.Y * 0.17 / 65))
        * (settings.hudSize == "Small" and .72 or settings.hudSize == "Large" and 1 or .86)
    targetHud.Position = UDim2.fromScale(0.5, wide and 0.57 or 0.60)
    if utility.applyMobileLayout then utility.applyMobileLayout() end
    clampPosition(frame.Position.X.Scale * size.X, frame.Position.Y.Scale * size.Y)
end
gui.Parent = playerGui
local function safeResponsive()
    local success, err = pcall(updateResponsive)
    if not success then
        previousViewport = nil
        if not utility.layoutWarned then warn("[LUCID Layout]", err); utility.layoutWarned = true end
    end
end
utility.refreshLayout = function() previousViewport = nil; safeResponsive() end

do
    local checking = false
    local panel = make("Frame", root, {Name = "LucidCombatCheck", Position = UDim2.fromScale(.02,.07),
        Size = UDim2.fromOffset(286,192), Visible = false, ZIndex = 12})
    glass(panel, 8, .06)
    local report = label(panel, "Combat Check", 11, UDim2.fromOffset(8,6), UDim2.new(1,-16,1,-12), palette.text, Enum.Font.GothamMedium)
    report.TextWrapped = true
    report.TextTruncate = Enum.TextTruncate.None
    report.TextYAlignment = Enum.TextYAlignment.Top
    report.ZIndex = 13
    local scale = make("UIScale", panel, {Scale = 1})
    utility.checkButton.Activated:Connect(function()
        checking = not checking
        utility.paintCheck(checking, false)
        utility.checkStatus.Text = checking and "Close menu / take screenshot" or "Show live status"
        panel.Visible = checking and not menuOpen and not utility.layoutEditing
    end)
    local elapsed = 0
    local conn = RunService.RenderStepped:Connect(function(dt)
        panel.Visible = checking and not menuOpen and not utility.layoutEditing
        if not panel.Visible then return end
        elapsed += dt
        if elapsed < .15 then return end
        elapsed = 0
        scale.Scale = math.clamp(math.min(root.AbsoluteSize.X / 305, root.AbsoluteSize.Y / 210), .55, 1)
        local extra = "Core not initialized"
        if utility.combatCheckProbe then
            local ok, result = pcall(utility.combatCheckProbe)
            extra = ok and result or ("Probe error: " .. tostring(result))
        end
        report.Text = scopeLabel.Text .. " / Combat Check\nAim: " .. aimStatus.Text .. "\nTrigger: " .. status.Text ..
            "\nAir: " .. utility.airStatus.Text .. "\n" .. extra
    end)
    gui.Destroying:Connect(function() conn:Disconnect() end)
end
safeResponsive()
local menuOk, menuError = pcall(setMenu, true)
if not menuOk then warn("[LUCID Menu]", menuError) end
local uiSizeConnection = RunService.RenderStepped:Connect(safeResponsive)

local fpsAverage, fpsElapsed = 60, 0
local fpsConnection = RunService.RenderStepped:Connect(function(dt)
    if dt > 0 then fpsAverage += (1 / dt - fpsAverage) * math.min(dt * 4, 1) end
    fpsElapsed += dt
    if fpsElapsed >= 0.15 then
        fpsElapsed = 0
        if watermarkOn then
            local mode = settings.watermarkStyle
            local compact = mode == "Logo only"
            watermark.Size = UDim2.fromOffset(compact and 94 or 161, 31)
            markText.Visible = not compact
            profiles.badge.dot.Visible = not compact
            markText.Text = mode == "Clock" and os.date("%H:%M") or string.format("%d FPS", math.floor(fpsAverage + .5))
        end
    end
end)
gui.Destroying:Connect(function()
    uiSizeConnection:Disconnect()
    fpsConnection:Disconnect()
    dragMove:Disconnect()
    dragEnd:Disconnect()
    if blurTween then blurTween:Cancel() end
    if blur then blur:Destroy() end
end)
-- ЧАСТЬ 3 / 11
-- Продолжение LUCID-9.24-universal.lua

local weatherFolder, weatherAtmosphere, weatherGrade, weatherClouds
local shaderGrade, shaderBloom, shaderRays, skyGrade
local weatherParts, weatherMoves, weatherCFrames = {}, {}, {}
local appliedWeather, appliedShader, appliedSky
local savedClockTime
local savedLight, savedAtmosphere, savedClouds
local rng = Random.new()
local weatherElapsed = 0
local weatherFX = {}

local function destroyEffect(effect)
    if effect then effect:Destroy() end
end
local function readProperties(object, values)
    local result = {}
    for key in pairs(values) do
        local ok, value = pcall(function() return object[key] end)
        if ok then result[key] = value end
    end
    return result
end
local function writeProperties(object, values)
    for key, value in pairs(values) do
        local ok, err = pcall(function() object[key] = value end)
        if not ok then warn("[LUCID Weather property]", key, err) end
    end
end
local function clearWeather()
    destroyEffect(weatherFX.bloom); destroyEffect(weatherFX.sun)
    table.clear(weatherFX)
    destroyEffect(weatherFolder)
    destroyEffect(weatherGrade)
    if weatherAtmosphere then
        if savedAtmosphere then
            if weatherAtmosphere.Parent then pcall(writeProperties, weatherAtmosphere, savedAtmosphere) end
        else
            destroyEffect(weatherAtmosphere)
        end
    end
    if weatherClouds then
        if savedClouds then
            if weatherClouds.Parent then pcall(writeProperties, weatherClouds, savedClouds) end
        else
            destroyEffect(weatherClouds)
        end
    end
    if savedLight then pcall(writeProperties, Lighting, savedLight) end
    savedLight, savedAtmosphere, savedClouds = nil, nil, nil
    weatherFolder, weatherGrade, weatherAtmosphere, weatherClouds = nil, nil, nil, nil
    table.clear(weatherParts); table.clear(weatherMoves); table.clear(weatherCFrames)
    weatherElapsed = 0
end

local weatherPresets = {
    Winter = {
        count = 138, density = 0.395, haze = 2.25, air = Color3.fromRGB(228,238,250), decay = Color3.fromRGB(169,188,216),
        tint = Color3.fromRGB(229,241,255), brightness = 0.018, saturation = -0.26, contrast = 0.06,
        ambient = Color3.fromRGB(132,148,171), outdoor = Color3.fromRGB(174,190,210), light = 1.65, exposure = 0.05,
        cover = 0.78, cloud = Color3.fromRGB(221,230,242), cloudDensity = 0.48,
    },
    Spring = {
        count = 76, density = 0.245, haze = 0.88, air = Color3.fromRGB(231,241,222), decay = Color3.fromRGB(207,227,190),
        tint = Color3.fromRGB(255,245,233), brightness = 0.016, saturation = 0.13, contrast = 0.052,
        ambient = Color3.fromRGB(116,120,105), outdoor = Color3.fromRGB(168,181,145), light = 2.5, exposure = 0.04,
        cover = 0.35, cloud = Color3.fromRGB(255,244,232), cloudDensity = 0.33,
    },
    ["Heavy Rain"] = {
        count = 185, density = 0.407, haze = 2.5, air = Color3.fromRGB(149,173,195), decay = Color3.fromRGB(90,110,139),
        tint = Color3.fromRGB(202,222,247), brightness = -0.034, saturation = -0.25, contrast = 0.095,
        ambient = Color3.fromRGB(67,82,104), outdoor = Color3.fromRGB(91,105,125), light = 1.14, exposure = -0.065,
        cover = 0.94, cloud = Color3.fromRGB(83,100,124), cloudDensity = 0.85,
    },
}
local function spawnWeatherPart(origin, mode, initial, near)
    local spread = near and 11 or 28
    local pos = origin + Vector3.new(rng:NextNumber(-spread, spread),
        initial and rng:NextNumber(-8, 22) or rng:NextNumber(13, 25),
        rng:NextNumber(-spread, spread))
    local velocity
    if mode == "Heavy Rain" then
        velocity = Vector3.new(rng:NextNumber(-11,-7), rng:NextNumber(-58,-45), rng:NextNumber(-5,-1))
    elseif mode == "Winter" then
        velocity = Vector3.new(rng:NextNumber(-3,0.5), rng:NextNumber(-6,-2.5), rng:NextNumber(-2,1.5))
    else
        velocity = Vector3.new(rng:NextNumber(-2.6,2.6), rng:NextNumber(-3.8,-1.7), rng:NextNumber(-1.5,1.5))
    end
    return pos, velocity
end

local function applyWeather(mode)
    if appliedWeather == mode and (mode == "Off" or weatherFX.level == settings.weatherLevel) then return end
    clearWeather()
    if mode == "Off" then appliedWeather = mode; return end
    local p = weatherPresets[mode]
    if not p then return end
    weatherFX.level = settings.weatherLevel
    local strength = weatherFX.level == "Rich" and 1.22 or weatherFX.level == "Light" and .65 or 1
    local count = math.round(p.count * strength)
    weatherFX.cache = {}
    weatherFX.params = RaycastParams.new()
    weatherFX.params.FilterType = Enum.RaycastFilterType.Exclude
    local lightValues = {
        Ambient = p.ambient, OutdoorAmbient = p.outdoor, Brightness = p.light,
        ExposureCompensation = p.exposure, EnvironmentDiffuseScale = mode == "Heavy Rain" and 0.6 or 0.8,
        EnvironmentSpecularScale = mode == "Heavy Rain" and 0.85 or 0.45,
    }
    savedLight = readProperties(Lighting, lightValues)
    writeProperties(Lighting, lightValues)
    local airValues = {Density = p.density * (.77 + .23 * strength), Haze = p.haze * strength, Color = p.air, Decay = p.decay,
        Glare = mode == "Spring" and 0.18 or 0, Offset = 0.08}
    weatherAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
    if weatherAtmosphere then
        savedAtmosphere = readProperties(weatherAtmosphere, airValues)
        writeProperties(weatherAtmosphere, airValues)
    else
        weatherAtmosphere = make("Atmosphere", Lighting, airValues)
        weatherAtmosphere.Name = "LucidWeatherAtmosphere"
    end
    pcall(function()
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if not terrain then return end
        local cloudValues = {Cover = p.cover, Density = p.cloudDensity, Color = p.cloud, Enabled = true}
        weatherClouds = terrain:FindFirstChildOfClass("Clouds")
        if weatherClouds then
            savedClouds = readProperties(weatherClouds, cloudValues)
            writeProperties(weatherClouds, cloudValues)
        else
            weatherClouds = make("Clouds", terrain, cloudValues)
            weatherClouds.Name = "LucidWeatherClouds"
        end
    end)
    weatherGrade = make("ColorCorrectionEffect", Lighting, {Name = "LucidWeatherGrade",
        TintColor = Color3.new(1,1,1):Lerp(p.tint, math.min(1, strength)), Brightness = p.brightness * strength,
        Saturation = p.saturation * strength, Contrast = p.contrast * strength})
    weatherFX.bloom = make("BloomEffect", Lighting, {Name = "LucidAirBloom", Threshold = 1.12,
        Size = mode == "Winter" and 21 or 15, Intensity = (mode == "Heavy Rain" and .085 or .145) * strength})
    if mode ~= "Heavy Rain" then
        weatherFX.sun = make("SunRaysEffect", Lighting, {Name = "LucidSeasonRays", Spread = .79,
            Intensity = (mode == "Spring" and .058 or .022) * strength})
    end
    weatherFolder = make("Folder", workspace, {Name = "LucidLocalWeather"})
    local camera = workspace.CurrentCamera
    local origin = camera and camera.CFrame.Position or Vector3.zero
    for i = 1, count do
        local near = i <= math.floor(count * .56)
        local pos, vel = spawnWeatherPart(origin, mode, true, near)
        local size, color, shape, transparency, material
        if mode == "Heavy Rain" then
            local length = rng:NextNumber(near and .66 or 1.25, near and 1.36 or 2.2)
            local width = near and 0.035 or 0.05
            size = Vector3.new(width, length, width); color = Color3.fromRGB(171,201,232)
            shape = Enum.PartType.Block; transparency = rng:NextNumber(.43, .69); material = Enum.Material.Neon
        elseif mode == "Winter" then
            local r = rng:NextNumber(0.075, 0.19) * (near and 1 or 1.35)
            size = Vector3.new(r, r, r); color = Color3.fromRGB(242,249,255)
            shape = Enum.PartType.Ball; transparency = rng:NextNumber(.13, .42)
            material = i % 3 == 0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
        else
            local r = rng:NextNumber(0.14, 0.25)
            size = Vector3.new(.022, r, r * .61)
            color = i % 5 == 0 and Color3.fromRGB(171,209,111) or i % 3 == 0 and Color3.fromRGB(255,162,183) or Color3.fromRGB(255,223,235)
            shape = Enum.PartType.Cylinder; transparency = .085; material = Enum.Material.SmoothPlastic
        end
        local part = make("Part", weatherFolder, {Name = "WeatherParticle", Anchored = true,
            CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = size, Color = color,
            Shape = shape, Transparency = 1, Material = material, Position = pos})
        weatherParts[i] = {part = part, pos = pos, vel = vel, near = near, alpha = transparency, phase = rng:NextNumber(0, math.pi * 2)}
        weatherMoves[i] = part
    end
    appliedWeather = mode
end

local function clearShader()
    destroyEffect(shaderGrade)
    destroyEffect(shaderBloom)
    destroyEffect(shaderRays)
    shaderGrade, shaderBloom, shaderRays = nil, nil, nil
end
local function applyShader(mode)
    if appliedShader == mode then return end
    clearShader()
    if mode == "Off" then appliedShader = mode; return end
    local p = ({
        Cinematic = {tint = Color3.fromRGB(231,218,206), brightness = -0.035, contrast = 0.23, saturation = -0.12, bloom = 0.22, rays = 0.035},
        Vibrant = {tint = Color3.fromRGB(255,246,231), brightness = 0.045, contrast = 0.14, saturation = 0.32, bloom = 0.19, rays = 0.045},
        Soft = {tint = Color3.fromRGB(239,235,255), brightness = 0.025, contrast = -0.09, saturation = -0.08, bloom = 0.34, rays = 0.02},
        Night = {tint = Color3.fromRGB(175,190,255), brightness = -0.12, contrast = 0.16, saturation = -0.18, bloom = 0.16, rays = 0},
    })[mode]
    if not p then return end
    shaderGrade = make("ColorCorrectionEffect", Lighting, {
        Name = "LucidShaderGrade", TintColor = p.tint, Brightness = p.brightness,
        Contrast = p.contrast, Saturation = p.saturation,
    })
    shaderBloom = make("BloomEffect", Lighting, {
        Name = "LucidShaderBloom", Intensity = p.bloom, Size = 18, Threshold = 1.15,
    })
    shaderRays = make("SunRaysEffect", Lighting, {
        Name = "LucidShaderRays", Intensity = p.rays, Spread = 0.75,
    })
    appliedShader = mode
end

local function applySky(mode)
    if appliedSky == mode then return end
    destroyEffect(skyGrade)
    skyGrade = nil
    if mode == "Default" then
        if savedClockTime ~= nil then
            Lighting.ClockTime = savedClockTime
            savedClockTime = nil
        end
    else
        local p = ({
            Day = {time = 12.5, tint = Color3.fromRGB(255,255,255), brightness = 0.02},
            Sunset = {time = 18.0, tint = Color3.fromRGB(255,205,177), brightness = 0.015},
            Night = {time = 0.0, tint = Color3.fromRGB(178,195,255), brightness = -0.08},
        })[mode]
        if not p then return end
        if savedClockTime == nil then savedClockTime = Lighting.ClockTime end
        Lighting.ClockTime = p.time
        skyGrade = make("ColorCorrectionEffect", Lighting, {
            Name = "LucidSkyGrade", TintColor = p.tint, Brightness = p.brightness,
            Contrast = 0.02, Saturation = 0,
        })
    end
    appliedSky = mode
end

do
    local fogObject, fogOriginal
    local fogPalettes = {
        Mist = {Color3.fromRGB(217,226,233), Color3.fromRGB(161,181,196)},
        Lavender = {Color3.fromRGB(218,208,239), Color3.fromRGB(155,145,194)},
        Blue = {Color3.fromRGB(192,221,238), Color3.fromRGB(104,151,186)},
        Amber = {Color3.fromRGB(241,222,193), Color3.fromRGB(190,157,120)},
    }
    local fogStrength = {Light = {.26,.9}, Dense = {.42,2.1}, Heavy = {.56,3.3}}
    function utility.clearWorldFog()
        if fogObject then
            if fogOriginal then
                if fogObject.Parent then writeProperties(fogObject, fogOriginal) end
            else
                fogObject:Destroy()
            end
        end
        fogObject, fogOriginal = nil, nil
    end
    function utility.applyWorldFog()
        utility.clearWorldFog()
        local strength = fogStrength[settings.worldFog]
        if not strength then return end
        local colors = fogPalettes[settings.fogColor] or fogPalettes.Mist
        local values = {Density = strength[1], Haze = strength[2], Color = colors[1],
            Decay = colors[2], Offset = .04, Glare = 0}
        fogObject = Lighting:FindFirstChildOfClass("Atmosphere")
        if fogObject then
            fogOriginal = readProperties(fogObject, values)
            values.Density = math.max(values.Density, fogObject.Density)
            values.Haze = math.max(values.Haze, fogObject.Haze)
            writeProperties(fogObject, values)
        else
            fogObject = make("Atmosphere", Lighting, values)
            fogObject.Name = "LucidWorldFog"
        end
    end
end

onWorldSettingsChanged = function(key)
    local isWeather = key == "weather" or key == "weatherLevel"
    local isFog = key == "worldFog" or key == "fogColor"
    local title = isFog and "World Fog" or isWeather and "Atmosphere" or key == "shader" and "Shaders" or "Sky"
    local ok, err = pcall(function()
        if isFog then
            utility.applyWorldFog()
        elseif isWeather then
            utility.clearWorldFog()
            applyWeather(settings.weather)
            utility.applyWorldFog()
        elseif key == "shader" then
            applyShader(settings.shader)
        else
            applySky(settings.sky)
        end
    end)
    if not ok then
        warn("[LUCID " .. title .. "]", err)
        if isFog then
            pcall(utility.clearWorldFog); settings.worldFog = "Off"
        elseif isWeather then
            pcall(utility.clearWorldFog); pcall(clearWeather); appliedWeather = nil; settings.weather = "Off"
            pcall(utility.applyWorldFog)
        elseif key == "shader" then
            pcall(clearShader); appliedShader = nil; settings.shader = "Off"
        else
            pcall(destroyEffect, skyGrade); appliedSky = nil; settings.sky = "Default"
            if savedClockTime ~= nil then pcall(function() Lighting.ClockTime = savedClockTime end); savedClockTime = nil end
        end
        visualStatus.Text = title .. ": " .. tostring(err)
        visualStatus.TextColor3 = palette.error
        return false
    end
    visualStatus.Text = title .. ": " .. tostring(settings[key])
    visualStatus.TextColor3 = palette.muted
    return true
end
onWorldSettingsChanged("weather")
onWorldSettingsChanged("shader")
onWorldSettingsChanged("sky")
visualStatus.Text = "Visuals ready"

local function weatherFloor(pos, eye, now)
    local x, z = math.floor(pos.X / 4), math.floor(pos.Z / 4)
    local index = (x % 20) * 20 + z % 20
    local rec = weatherFX.cache[index]
    local valid = rec and rec.x == x and rec.z == z and math.abs(rec.y - eye.Y) < 6
    if valid and rec.expires > now then return rec.floor end
    if weatherFX.budget <= 0 then return valid and rec.floor or -math.huge end
    weatherFX.budget -= 1
    local top = Vector3.new(4 * x + 2, eye.Y + 36, 4 * z + 2)
    local hit = workspace:Raycast(top, Vector3.new(0,-52,0), weatherFX.params)
    local floor = hit and hit.Position.Y or -math.huge
    weatherFX.cache[index] = {x = x, z = z, y = eye.Y, floor = floor, expires = now + 1.6}
    return floor
end

local function animateWeather(dt)
    if #weatherParts == 0 then return end
    weatherElapsed += dt
    if weatherElapsed < 1 / 30 then return end
    local step = math.min(weatherElapsed, .1)
    weatherElapsed = 0
    local camera = workspace.CurrentCamera
    if not camera then return end
    local origin = camera.CFrame.Position
    local t = time()
    if weatherFX.camera ~= camera or weatherFX.character ~= Players.LocalPlayer.Character then
        weatherFX.camera, weatherFX.character = camera, Players.LocalPlayer.Character
        local excluded = {camera}
        if weatherFX.character then table.insert(excluded, weatherFX.character) end
        weatherFX.params.FilterDescendantsInstances = excluded
        table.clear(weatherFX.cache)
    end
    weatherFX.budget = 6
    local wind = math.sin(t * .73) + .35 * math.sin(t * 1.73)
    local rain = appliedWeather == "Heavy Rain"
    for i, particle in ipairs(weatherParts) do
        local a = particle.phase
        local gust = math.sin(t * .91 + a)
        local vel = particle.vel + Vector3.new(wind * (rain and 3.4 or 1.4), 0, wind * .55)
        particle.pos += vel * step
        local rel = particle.pos - origin
        local spread = particle.near and 14 or 32
        if rel.Y < -11 or rel.Y > 32 or math.abs(rel.X) > spread or math.abs(rel.Z) > spread then
            local moved = rel.Magnitude > spread * 2
            particle.pos, particle.vel = spawnWeatherPart(origin, appliedWeather, moved, particle.near)
            vel = particle.vel
        end
        local pos = particle.pos
        if rain then
            weatherCFrames[i] = CFrame.lookAt(pos, pos + vel) * CFrame.Angles(math.pi / 2, 0, 0)
        elseif appliedWeather == "Spring" then
            pos += Vector3.new(gust * .84, math.sin(t * 2 + a) * .24, math.cos(t * 1.3 + a) * .55)
            weatherCFrames[i] = CFrame.new(pos) * CFrame.Angles(t * 1.64 + a, .56 + gust * .73, gust * 1.36)
        else
            pos += Vector3.new(gust * .63, .16 * math.cos(t * 1.3 + a), math.cos(t + a) * .52)
            weatherCFrames[i] = CFrame.new(pos)
        end
        local gap = pos - origin
        local dist = gap.Magnitude
        local opacity = math.clamp((dist - .85) / 1.9, 0, 1) * math.clamp((spread + 6 - dist) / 8, 0, 1)
        if opacity > 0 then
            local floor = weatherFloor(pos, origin, t)
            opacity *= math.clamp((pos.Y - floor) / (rain and 1.2 or .65), 0, 1)
        end
        if not rain then opacity *= .88 + .12 * math.sin(a + 2.6 * t) end
        local alpha = 1 - opacity * (1 - particle.alpha)
        if not particle.last or math.abs(alpha - particle.last) > .025 or (alpha == 1 and particle.last ~= 1) then
            particle.part.Transparency = alpha; particle.last = alpha
        end
    end
    workspace:BulkMoveTo(weatherMoves, weatherCFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

local weatherConnection = RunService.RenderStepped:Connect(function(dt)
    if #weatherParts == 0 then return end
    local ok, err = pcall(animateWeather, dt)
    if not ok then
        warn("[LUCID Weather]", err)
        settings.weather = "Off"
        onWorldSettingsChanged("weather")
        visualStatus.Text = "Weather: " .. tostring(err)
        visualStatus.TextColor3 = palette.error
    end
end)

gui.Destroying:Connect(function()
    weatherConnection:Disconnect()
    utility.clearWorldFog()
    clearWeather()
    clearShader()
    destroyEffect(skyGrade)
    if savedClockTime ~= nil then
        pcall(function() Lighting.ClockTime = savedClockTime end)
        savedClockTime = nil
    end
end)

local ok, modules = pcall(function()
    local C = RS:WaitForChild("Client", 10):WaitForChild("Controller_5", 10)
    return {
        Combat = require(C.CombatController_5),
        Entities = require(C.EntityRenderer),
        Strength = require(C.AttackStrength),
        Movement = require(C.MovementController_5),
        Physics = require(RS.Shared.MovementPhysics),
        Properties = require(RS.Shared.PropertyValues),
        Config = require(RS.Shared.Config),
        Inventory = require(C.InventoryController_5),
        Camera = require(C.CameraController),
        Network = require(RS.Shared.Network),
        Viewmodel = require(C.ViewmodelController),
        History = require(C.InputHistoryController_5),
        Powertool = require(C.PowertoolController),
        Keybind = require(C.KeybindController),
        AimTargetingModule = C:FindFirstChild("AimTargeting"),
        MouseLock = require(C.MouseLockController),
        ControllerFolder = C,
        SharedFolder = RS.Shared,
    }
end)

if not ok then
    paintTrigger(false, true)
    paintAim(false, true)
    scopeLabel.Text = "CORE ERROR"
    status.Text = tostring(modules)
    vmStatus.Text = "Core module unavailable"
    aimStatus.Text = "Module error"
    utility.maceStatus.Text = "Module error"
    utility.totemStatus.Text = "Module error"
    utility.potionStatus.Text = "Module error"
    utility.airStatus.Text = "Module error"
    utility.windStatus.Text = "Module error"
    utility.elytraStatus.Text = "Module error"
    utility.quickMaceStatus.Text = "Module error"
    warn("[DummyTrigger]", modules)
    return
end

local M = modules

-- SWILL universal target layer
function utility.isValidTarget(entity)
    if type(entity) ~= "table" then return false end
    if entity.player and entity.player == Players.LocalPlayer then return false end
    if entity.isInvisible or entity.isHidden or entity.isVanished then return false end
    if type(M.Combat.canFight_5) == "function" then
        local ok, can = pcall(M.Combat.canFight_5, entity)
        if not ok or not can then return false end
    end
    return true
end

function utility.targetKind(entity)
    if type(entity) ~= "table" then return "unknown" end
    if entity.player then return "player" end
    if type(M.Entities.isDummy) == "function" then
        local ok, isDummy = pcall(M.Entities.isDummy, entity)
        if ok and isDummy then return "dummy" end
    end
    return "bot"
end
-- ЧАСТЬ 4 / 11
-- Продолжение LUCID-9.24-universal.lua

do
    local function bind(button, key, other, expected)
        button.Activated:Connect(function()
            local ok, err = pcall(function()
                local stack = M.Inventory.getSelectedStack()
                local info = M.Inventory.getSelectedItemInfo()
                local token = type(stack) == "table" and utility.cosmeticBinding(info, stack.itemId)
                if not token then button.Text = "Hold item first"; return end
                if settings[key] == token then settings[key] = ""; utility.refreshCosmeticBindings(); return end
                local actual = utility.cosmeticKind(info, stack.itemId)
                if (actual and actual ~= expected) or settings[other] == token then button.Text = "Different item selected"; return end
                settings[key] = token
                utility.refreshCosmeticBindings()
            end)
            if not ok then button.Text = "Binding unavailable"; warn("[LUCID Item binding]", err) end
        end)
    end
    bind(utility.appleBindButton, "appleBinding", "pearlBinding", "apple")
    bind(utility.pearlBindButton, "pearlBinding", "appleBinding", "pearl")
end

function utility.mouseInputFree()
    if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then return false end
    return M.MouseLock.isFree()
end

utility.combatCheckProbe = function()
    local function read(fn)
        local ok, value = pcall(fn)
        if not ok then return "ERR:" .. string.sub(tostring(value), 1, 38) end
        return tostring(value)
    end

    local target = read(function()
        local entity, _, hit = M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
        if not entity then return "none" end
        local kind = utility.targetKind(entity)
        if not utility.isValidTarget(entity) then return kind .. " / invalid" end
        if typeof(hit) ~= "Vector3" then return kind .. " / no hit" end
        local eye = M.Movement.getEyePosition_5()
        if typeof(eye) ~= "Vector3" then return kind .. " / eye unavailable" end
        local distance = (hit - eye).Magnitude
        if not (distance < math.huge) then return kind .. " / invalid distance" end
        local reach = M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(), hit)
        return string.format("%s %.2f blk / reach=%s / fight=%s",
            kind, distance, tostring(reach), tostring(M.Combat.canFight_5(entity)))
    end)

    local counts = read(function()
        local n = {dummy = 0, bot = 0, player = 0}
        for _, e in M.Entities.getEntityViewList_5() do
            if utility.isValidTarget(e) then
                local k = utility.targetKind(e)
                n[k] = (n[k] or 0) + 1
            end
        end
        return string.format("dummy=%d bot=%d player=%d", n.dummy, n.bot, n.player)
    end)

    return "World=" .. read(M.Physics.isWorldLoaded) .. " Input=" .. read(M.Keybind.isInputBlocked) ..
        "\nMouseFree=" .. read(M.MouseLock.isFree) .. " Touch=" .. tostring(UserInputService.TouchEnabled) ..
        " Mouse=" .. tostring(UserInputService.MouseEnabled) ..
        "\nAim=" .. settings.aimRange .. " Trigger=" .. settings.triggerRange .. " blocks" ..
        "\nTarget: " .. target .. " / list: " .. counts ..
        "\nGround=" .. read(M.Movement.isOnGround) .. " VY=" .. read(function()
            return string.format("%.3f", M.Movement.getVelocity().Y)
        end) ..
        " Charge=" .. read(function() return string.format("%.2f", M.Strength.getAttackStrengthScale(0)) end)
end

do
    local STEP_AIR = "LucidPracticeAirBeforeMovement" .. utility.renderSuffix
    local PRACTICE_RADIUS = 8
    local POSITION_TOLERANCE = 0.01
    local anchor = nil
    local deadline = 0
    local armed = false

    local function finiteVector(v)
        return typeof(v) == "Vector3" and v.Magnitude < math.huge
    end

    local function paint(message, fault)
        utility.paintAir(armed, fault == true)
        utility.airStatus.Text = message
        utility.airHint.Text = message
        utility.mobileAir.Text = anchor and "RELEASE" or "AIR / G"
        utility.mobileAir.BackgroundColor3 = anchor and palette.accentDark or palette.glass
        utility.mobileAir.TextColor3 = anchor and palette.accent or palette.text
        utility.mobileAir.Visible = armed and not menuOpen and not utility.layoutEditing
    end

    local function release(message)
        if anchor then
            local ok, err = pcall(M.Movement.setGuidePosition, nil)
            if not ok then
                warn("[LUCID AirStuck] Release failed", err)
                paint("Release failed / retry", true)
                return false
            end
            anchor = nil
            deadline = 0
        end
        paint(message or (armed and "Airborne / near target" or "Disabled"))
        return true
    end

    utility.releaseAir = release

    local function available()
        if menuOpen or utility.layoutEditing or utility.busy or M.Inventory.isOpen()
            or M.Keybind.isInputBlocked() then return false, "Paused" end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Movement.isGliding() then return false, "Unavailable" end
        local position = M.Movement.getPosition()
        if not finiteVector(position) then return false, "Invalid position" end

        local targeted, _, hit = M.Combat.getTargetedEntity_5(3)
        if targeted and finiteVector(hit) and utility.isValidTarget(targeted) then
            return true
        end

        if type(M.Entities.getEntityViewList_5) ~= "function" then return false, "Aim at target / no list" end
        local ok, entities = pcall(M.Entities.getEntityViewList_5)
        if not ok or type(entities) ~= "table" then return false, "Aim at target / list error" end
        local count = 0
        for _, entity in pairs(entities) do
            count += 1
            if count > 4096 then break end
            if type(entity) == "table" and utility.isValidTarget(entity)
                and finiteVector(entity.position)
                and (entity.position - position).Magnitude <= PRACTICE_RADIUS then
                return true
            end
        end
        return false, "Move near target"
    end

    utility.isAirHolding = function()
        if not armed or not anchor or time() >= deadline or M.Movement.isOnGround() then return false end
        local position = M.Movement.getPosition()
        local velocity = M.Movement.getVelocity()
        return finiteVector(position) and finiteVector(velocity)
            and (position - anchor).Magnitude <= POSITION_TOLERANCE and velocity.Magnitude <= 0.003
    end

    local function activate()
        if not armed then return end
        if anchor then release(); return end
        local ok, reason = available()
        if not ok then paint(reason); return end
        local position = M.Movement.getPosition()
        local velocity = M.Movement.getVelocity()
        if M.Movement.isOnGround() or not finiteVector(position) or not finiteVector(velocity)
            or math.abs(velocity.Y) <= 0.003 then paint("Jump before enabling"); return end
        if not M.Physics.isHullFree(position, M.Movement.getPose()) then
            paint("Blocked position"); return
        end
        M.Movement.setGuidePosition(position)
        anchor = position
        deadline = time() + 3
        paint("Holding / normal damage")
    end

    local function guarded(action)
        local ok, err = pcall(action)
        if not ok then
            armed = false
            release("Runtime error / see console")
            warn("[LUCID AirStuck]", err)
        end
    end

    utility.airButton.Activated:Connect(function()
        guarded(function()
            if armed then
                if release("Disabled") then armed = false; paint("Disabled") end
                return
            end
            if type(M.Movement.setGuidePosition) ~= "function" or type(M.Physics.isHullFree) ~= "function" then
                paint("Unsupported build", true); return
            end
            armed = true
            paint("Airborne / near target")
        end)
    end)

    utility.mobileAir.Activated:Connect(function() guarded(activate) end)

    local key = UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.G then guarded(activate) end
    end)

    RunService:BindToRenderStep(STEP_AIR, Enum.RenderPriority.Camera.Value, function()
        guarded(function()
            utility.mobileAir.Visible = armed and not menuOpen and not utility.layoutEditing
            if not anchor then return end
            if not armed or time() >= deadline then release(); return end
            local ok, reason = available()
            if not ok then release(reason); return end
            local position = M.Movement.getPosition()
            if M.Movement.isOnGround() or not finiteVector(position)
                or (position - anchor).Magnitude > POSITION_TOLERANCE
                or not M.Physics.isHullFree(position, M.Movement.getPose()) then
                release("Position changed / released"); return
            end
        end)
    end)

    gui.Destroying:Connect(function()
        armed = false
        release("Disabled")
        key:Disconnect()
        RunService:UnbindFromRenderStep(STEP_AIR)
        utility.releaseAir = nil
        utility.isAirHolding = nil
    end)

    paint("Disabled")
end
-- ЧАСТЬ 5 / 11
-- Продолжение LUCID-9.24-universal.lua

local enabled = false
local lastAirTime = -math.huge
utility.triggerStep = "DummyTriggerAfterMovement" .. utility.renderSuffix
local LAND_GRACE = 0.10
utility.aimStep = "DummyPracticeAimBeforeMovement" .. utility.renderSuffix
local AIM_SMOOTH = 12
local aimEnabled = false
local lookSetter = nil
local lastAimTarget = nil
utility.maceEnabled, utility.totemEnabled, utility.potionEnabled, utility.busy = false, false, false, false
utility.lastMace = -math.huge

local function resolveLookSetter()
    if not M.AimTargetingModule then return nil, "AimTargeting missing" end
    local okAim, aim = pcall(require, M.AimTargetingModule)
    if not okAim or type(aim) ~= "table" or type(aim.setLookSetter) ~= "function" then
        return nil, "Aim module unavailable"
    end
    if type(debug) ~= "table" then return nil, "Debug API unavailable" end
    if type(debug.getupvalue) == "function" then
        local got, first, second = pcall(debug.getupvalue, aim.setLookSetter, 1)
        if got then
            if type(second) == "function" then return second end
            if type(first) == "function" then return first end
        end
    end
    if type(debug.getupvalues) == "function" then
        local got, values = pcall(debug.getupvalues, aim.setLookSetter)
        if got and type(values) == "table" then
            local candidate, count = nil, 0
            for _, value in pairs(values) do
                if type(value) == "function" then candidate = value; count += 1 end
            end
            if count == 1 then return candidate end
        end
    end
    if type(aim.getLookSetter) == "function" then
        local got, fn = pcall(aim.getLookSetter)
        if got and type(fn) == "function" then return fn end
    end
    return nil, "Private setter unavailable"
end

function profiles.action(key, control, read, toggle)
    profiles.actions[key] = {read = read, toggle = toggle}
    control.Activated:Connect(toggle)
end

local function setAim(value)
    aimEnabled = false
    lastAimTarget = nil
    if value then
        local setter, reason = resolveLookSetter()
        if not setter then
            paintAim(false, true)
            aimStatus.Text = reason
            warn("[DummyAim]", reason)
            return
        end
        lookSetter = setter
        aimEnabled = true
    else
        lookSetter = nil
    end
    paintAim(aimEnabled, false)
    aimStatus.Text = aimEnabled and "Finding target" or "Aim disabled"
end

profiles.action("aim", aimButton, function() return aimEnabled == true end, function()
    setAim(not aimEnabled)
end)

local function aimTick(dt)
    lastAimTarget = nil
    if utility.busy or menuOpen or utility.layoutEditing then return "Paused / menu" end
    if M.Inventory.isOpen() or M.Keybind.isInputBlocked() then return "Input blocked" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return "Aim unavailable"
    end
    if utility.mouseInputFree() then return "Mouse unlocked" end
    if not lookSetter then return "Setter unavailable" end
    local eye = M.Movement.getEyePosition_5()
    local nearest, bestPoint, bestDistance = nil, nil, utility.combatRange("aimRange")
    for _, entity in M.Entities.getEntityViewList_5() do
        if utility.isValidTarget(entity) then
            local height = M.Physics.getPoseHeight(entity.pose) * (entity.scale or 1)
            local point = entity.position + Vector3.new(0, height * 0.55, 0)
            local delta = point - eye
            local distance = delta.Magnitude
            if distance >= 1e-6 and distance <= bestDistance
                and M.Physics.getBlockHitDistance(eye, delta.Unit, distance) == nil then
                nearest, bestPoint, bestDistance = entity, point, distance
            end
        end
    end
    if not nearest then return "No visible target" end
    lastAimTarget = nearest

    local offset = bestPoint - eye
    local horizontal = Vector3.new(offset.X, 0, offset.Z).Magnitude
    local yaw = math.atan2(-offset.X, -offset.Z)
    local pitch = math.atan2(offset.Y, horizontal)
    local currentYaw, currentPitch = M.Camera.getYaw(), M.Camera.getPitch()
    local deltaYaw = (yaw - currentYaw + math.pi) % (2 * math.pi) - math.pi
    local alpha = 1 - math.exp(-AIM_SMOOTH * math.max(dt, 0))
    lookSetter(currentYaw + deltaYaw * alpha, currentPitch + (pitch - currentPitch) * alpha)
    return utility.targetKind(nearest) .. ": " .. string.format("%.1f blocks", bestDistance)
end

RunService:BindToRenderStep(utility.aimStep, Enum.RenderPriority.Camera.Value - 1, function(dt)
    if not aimEnabled then return end
    local success, result = pcall(aimTick, dt)
    if success then
        aimStatus.Text = result
    else
        setAim(false)
        paintAim(false, true)
        aimStatus.Text = "See console"
        warn("[DummyAim]", result)
    end
end)

local function setEnabled(value)
    enabled = value
    lastAirTime = -math.huge
    paintTrigger(enabled, false)
    status.Text = enabled and "Aim at target" or "Disabled"
end

profiles.action("trigger", button, function() return enabled == true end, function()
    setEnabled(not enabled)
end)
setEnabled(false)

local function tick(maceMode)
    if utility.busy or menuOpen or utility.layoutEditing then return "Paused / menu" end
    if M.Inventory.isOpen() then return "Inventory open" end
    if M.Keybind.isInputBlocked() then return "Input blocked" end
    if utility.mouseInputFree() then return "Mouse unlocked" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return "Unavailable"
    end
    local onGround = M.Movement.isOnGround()
    if not onGround then lastAirTime = time() end
    if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool()
        or M.Combat.hasPendingSwing() then return "Busy" end

    local range = utility.combatRange("triggerRange")
    local target, _, hit = M.Combat.getTargetedEntity_5(range)
    if not target or typeof(hit) ~= "Vector3" or not utility.isValidTarget(target) then
        return "Aim at target"
    end
    local eye = M.Movement.getEyePosition_5()
    if typeof(eye) ~= "Vector3" or not ((hit - eye).Magnitude <= range + 0.0001) then
        return "Out of search range"
    end

    if M.Movement.isGliding() or M.Movement.isSprinting() then
        return "Stop sprint / glide"
    end
    local vy = M.Movement.getVelocity().Y
    local mode
    if not onGround and utility.isAirHolding and utility.isAirHolding() then
        mode = "Hover attack"
    elseif onGround and vy <= 1e-6 then
        if M.Keybind.isActionDown("jump") or time() - lastAirTime < LAND_GRACE then
            return "Waiting for next jump"
        end
        mode = "Ground attack"
    elseif not onGround
        and vy < -1e-6 and M.Movement.getFallDistance() > 0 then
        mode = "Falling attack"
    else
        return "Waiting for descent"
    end

    local item = M.Inventory.getSelectedItemInfo()
    if maceMode and (not item or item.kind ~= "mace") then return "Hold mace" end
    if mode == "Hover attack" then
        if not maceMode and item and item.kind == "sword" then
            if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
                return "Waiting for hover charge"
            end
        elseif M.Strength.getAttackStrengthScale(0) < 1 then
            return "Waiting for hover charge"
        end
    elseif maceMode then
        if time() - utility.lastMace < 0.18 then return "Attack interval" end
    elseif mode == "Falling attack" then
        if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
            return "Waiting for air charge"
        end
    elseif M.Strength.getAttackStrengthScale(0) < 1 then
        return "Waiting for ground charge"
    end
    if not M.Combat.isInItemRange(item, hit) then return "Out of item range" end
    if not M.Strength.canAttackWithItem(item, 0) then return "Attack unavailable" end

    M.Viewmodel.swing_5()
    M.Network.Fire("client_request_attack_5",
        target.id,
        hit - target.position,
        M.Entities.getLastUpdateTick(),
        target.position,
        M.Camera.getLookTurn(),
        target.fromUpdateTick)
    M.History.addAttack_5()
    M.Strength.resetAttackAndSwitchTickers()
    if maceMode then utility.lastMace = time() end
    return maceMode and ("Mace / " .. mode) or mode
end

profiles.action("mace", utility.maceButton, function() return utility.maceEnabled == true end, function()
    utility.maceEnabled = not utility.maceEnabled
    utility.lastMace = -math.huge
    utility.paintMace(utility.maceEnabled, false)
    utility.maceStatus.Text = utility.maceEnabled and "Hold mace" or "Disabled"
end)
RunService:BindToRenderStep(utility.triggerStep, Enum.RenderPriority.Camera.Value + 3, function()
    if not enabled and not utility.maceEnabled then return end
    local success, result = pcall(function()
        local item = M.Inventory.getSelectedItemInfo()
        local maceMode = utility.maceEnabled and item and item.kind == "mace"
        if utility.maceEnabled and not maceMode then utility.maceStatus.Text = "Hold mace" end
        if not enabled and not maceMode then return end
        local message = tick(maceMode)
        if maceMode then utility.maceStatus.Text = message end
        if enabled then status.Text = message end
    end)
    if not success then
        setEnabled(false)
        utility.maceEnabled = false
        utility.paintMace(false, true)
        utility.maceStatus.Text = "Runtime error: see console"
        paintTrigger(false, true)
        status.Text = "Runtime error: see console"
        warn("[DummyTrigger]", result)
    end
end) -- ЧАСТЬ 5 / 11
-- Продолжение LUCID-9.24-universal.lua

local enabled = false
local lastAirTime = -math.huge
utility.triggerStep = "DummyTriggerAfterMovement" .. utility.renderSuffix
local LAND_GRACE = 0.10
utility.aimStep = "DummyPracticeAimBeforeMovement" .. utility.renderSuffix
local AIM_SMOOTH = 12
local aimEnabled = false
local lookSetter = nil
local lastAimTarget = nil
utility.maceEnabled, utility.totemEnabled, utility.potionEnabled, utility.busy = false, false, false, false
utility.lastMace = -math.huge

local function resolveLookSetter()
    if not M.AimTargetingModule then return nil, "AimTargeting missing" end
    local okAim, aim = pcall(require, M.AimTargetingModule)
    if not okAim or type(aim) ~= "table" or type(aim.setLookSetter) ~= "function" then
        return nil, "Aim module unavailable"
    end
    if type(debug) ~= "table" then return nil, "Debug API unavailable" end
    if type(debug.getupvalue) == "function" then
        local got, first, second = pcall(debug.getupvalue, aim.setLookSetter, 1)
        if got then
            if type(second) == "function" then return second end
            if type(first) == "function" then return first end
        end
    end
    if type(debug.getupvalues) == "function" then
        local got, values = pcall(debug.getupvalues, aim.setLookSetter)
        if got and type(values) == "table" then
            local candidate, count = nil, 0
            for _, value in pairs(values) do
                if type(value) == "function" then candidate = value; count += 1 end
            end
            if count == 1 then return candidate end
        end
    end
    if type(aim.getLookSetter) == "function" then
        local got, fn = pcall(aim.getLookSetter)
        if got and type(fn) == "function" then return fn end
    end
    return nil, "Private setter unavailable"
end

function profiles.action(key, control, read, toggle)
    profiles.actions[key] = {read = read, toggle = toggle}
    control.Activated:Connect(toggle)
end

local function setAim(value)
    aimEnabled = false
    lastAimTarget = nil
    if value then
        local setter, reason = resolveLookSetter()
        if not setter then
            paintAim(false, true)
            aimStatus.Text = reason
            warn("[DummyAim]", reason)
            return
        end
        lookSetter = setter
        aimEnabled = true
    else
        lookSetter = nil
    end
    paintAim(aimEnabled, false)
    aimStatus.Text = aimEnabled and "Finding target" or "Aim disabled"
end

profiles.action("aim", aimButton, function() return aimEnabled == true end, function()
    setAim(not aimEnabled)
end)

local function aimTick(dt)
    lastAimTarget = nil
    if utility.busy or menuOpen or utility.layoutEditing then return "Paused / menu" end
    if M.Inventory.isOpen() or M.Keybind.isInputBlocked() then return "Input blocked" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return "Aim unavailable"
    end
    if utility.mouseInputFree() then return "Mouse unlocked" end
    if not lookSetter then return "Setter unavailable" end
    local eye = M.Movement.getEyePosition_5()
    local nearest, bestPoint, bestDistance = nil, nil, utility.combatRange("aimRange")
    for _, entity in M.Entities.getEntityViewList_5() do
        if utility.isValidTarget(entity) then
            local height = M.Physics.getPoseHeight(entity.pose) * (entity.scale or 1)
            local point = entity.position + Vector3.new(0, height * 0.55, 0)
            local delta = point - eye
            local distance = delta.Magnitude
            if distance >= 1e-6 and distance <= bestDistance
                and M.Physics.getBlockHitDistance(eye, delta.Unit, distance) == nil then
                nearest, bestPoint, bestDistance = entity, point, distance
            end
        end
    end
    if not nearest then return "No visible target" end
    lastAimTarget = nearest

    local offset = bestPoint - eye
    local horizontal = Vector3.new(offset.X, 0, offset.Z).Magnitude
    local yaw = math.atan2(-offset.X, -offset.Z)
    local pitch = math.atan2(offset.Y, horizontal)
    local currentYaw, currentPitch = M.Camera.getYaw(), M.Camera.getPitch()
    local deltaYaw = (yaw - currentYaw + math.pi) % (2 * math.pi) - math.pi
    local alpha = 1 - math.exp(-AIM_SMOOTH * math.max(dt, 0))
    lookSetter(currentYaw + deltaYaw * alpha, currentPitch + (pitch - currentPitch) * alpha)
    return utility.targetKind(nearest) .. ": " .. string.format("%.1f blocks", bestDistance)
end

RunService:BindToRenderStep(utility.aimStep, Enum.RenderPriority.Camera.Value - 1, function(dt)
    if not aimEnabled then return end
    local success, result = pcall(aimTick, dt)
    if success then
        aimStatus.Text = result
    else
        setAim(false)
        paintAim(false, true)
        aimStatus.Text = "See console"
        warn("[DummyAim]", result)
    end
end)

local function setEnabled(value)
    enabled = value
    lastAirTime = -math.huge
    paintTrigger(enabled, false)
    status.Text = enabled and "Aim at target" or "Disabled"
end

profiles.action("trigger", button, function() return enabled == true end, function()
    setEnabled(not enabled)
end)
setEnabled(false)

local function tick(maceMode)
    if utility.busy or menuOpen or utility.layoutEditing then return "Paused / menu" end
    if M.Inventory.isOpen() then return "Inventory open" end
    if M.Keybind.isInputBlocked() then return "Input blocked" end
    if utility.mouseInputFree() then return "Mouse unlocked" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return "Unavailable"
    end
    local onGround = M.Movement.isOnGround()
    if not onGround then lastAirTime = time() end
    if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool()
        or M.Combat.hasPendingSwing() then return "Busy" end

    local range = utility.combatRange("triggerRange")
    local target, _, hit = M.Combat.getTargetedEntity_5(range)
    if not target or typeof(hit) ~= "Vector3" or not utility.isValidTarget(target) then
        return "Aim at target"
    end
    local eye = M.Movement.getEyePosition_5()
    if typeof(eye) ~= "Vector3" or not ((hit - eye).Magnitude <= range + 0.0001) then
        return "Out of search range"
    end

    if M.Movement.isGliding() or M.Movement.isSprinting() then
        return "Stop sprint / glide"
    end
    local vy = M.Movement.getVelocity().Y
    local mode
    if not onGround and utility.isAirHolding and utility.isAirHolding() then
        mode = "Hover attack"
    elseif onGround and vy <= 1e-6 then
        if M.Keybind.isActionDown("jump") or time() - lastAirTime < LAND_GRACE then
            return "Waiting for next jump"
        end
        mode = "Ground attack"
    elseif not onGround
        and vy < -1e-6 and M.Movement.getFallDistance() > 0 then
        mode = "Falling attack"
    else
        return "Waiting for descent"
    end

    local item = M.Inventory.getSelectedItemInfo()
    if maceMode and (not item or item.kind ~= "mace") then return "Hold mace" end
    if mode == "Hover attack" then
        if not maceMode and item and item.kind == "sword" then
            if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
                return "Waiting for hover charge"
            end
        elseif M.Strength.getAttackStrengthScale(0) < 1 then
            return "Waiting for hover charge"
        end
    elseif maceMode then
        if time() - utility.lastMace < 0.18 then return "Attack interval" end
    elseif mode == "Falling attack" then
        if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
            return "Waiting for air charge"
        end
    elseif M.Strength.getAttackStrengthScale(0) < 1 then
        return "Waiting for ground charge"
    end
    if not M.Combat.isInItemRange(item, hit) then return "Out of item range" end
    if not M.Strength.canAttackWithItem(item, 0) then return "Attack unavailable" end

    M.Viewmodel.swing_5()
    M.Network.Fire("client_request_attack_5",
        target.id,
        hit - target.position,
        M.Entities.getLastUpdateTick(),
        target.position,
        M.Camera.getLookTurn(),
        target.fromUpdateTick)
    M.History.addAttack_5()
    M.Strength.resetAttackAndSwitchTickers()
    if maceMode then utility.lastMace = time() end
    return maceMode and ("Mace / " .. mode) or mode
end

profiles.action("mace", utility.maceButton, function() return utility.maceEnabled == true end, function()
    utility.maceEnabled = not utility.maceEnabled
    utility.lastMace = -math.huge
    utility.paintMace(utility.maceEnabled, false)
    utility.maceStatus.Text = utility.maceEnabled and "Hold mace" or "Disabled"
end)
RunService:BindToRenderStep(utility.triggerStep, Enum.RenderPriority.Camera.Value + 3, function()
    if not enabled and not utility.maceEnabled then return end
    local success, result = pcall(function()
        local item = M.Inventory.getSelectedItemInfo()
        local maceMode = utility.maceEnabled and item and item.kind == "mace"
        if utility.maceEnabled and not maceMode then utility.maceStatus.Text = "Hold mace" end
        if not enabled and not maceMode then return end
        local message = tick(maceMode)
        if maceMode then utility.maceStatus.Text = message end
        if enabled then status.Text = message end
    end)
    if not success then
        setEnabled(false)
        utility.maceEnabled = false
        utility.paintMace(false, true)
        utility.maceStatus.Text = "Runtime error: see console"
        paintTrigger(false, true)
        status.Text = "Runtime error: see console"
        warn("[DummyTrigger]", result)
    end
end)
-- ЧАСТЬ 6 / 11
-- Продолжение LUCID-9.24-universal.lua

do
    local UTILITY_STEP = "LucidPracticeUtilities" .. utility.renderSuffix
    local nextTotem, nextPotion = 0, 0
    local retryEffect = {speed = 0, strength = 0}
    local transaction = nil
    local potionSetter = nil
    local nativeSwap = nil
    local lastPracticeCheck, practicePresent = -math.huge, false

    local function getUV(fn, index)
        if type(fn) ~= "function" or type(debug) ~= "table" then return nil end
        if type(debug.getupvalue) == "function" then
            local ok, a, b = pcall(debug.getupvalue, fn, index)
            if ok then
                if type(b) == "table" or type(b) == "function" then return b end
                if type(a) == "table" or type(a) == "function" then return a end
            end
        end
        if type(debug.getupvalues) == "function" then
            local ok, values = pcall(debug.getupvalues, fn)
            if ok and type(values) == "table" then return values[index] end
        end
        return nil
    end

    local function readSlots()
        local slots = getUV(M.Inventory.getItemCount_5, 1)
        if type(slots) == "table" then
            for key, stack in pairs(slots) do
                if type(key) ~= "number" or type(stack) ~= "table" or type(stack.itemId) ~= "string"
                    or type(stack.count) ~= "number" then return nil end
            end
            local selected = M.Inventory.getSelectedStack()
            local actual = slots[M.Inventory.getSelectedSlot_5()]
            if selected == actual or (selected and actual and selected.itemId == actual.itemId
                and selected.count == actual.count) then return slots end
        end
        return nil
    end
    utility.readHotbarSnapshot = readSlots

    local function resolveSwap()
        local input = getUV(M.Inventory.start, 15)
        local candidate = getUV(input, 6)
        if M.InventoryRules and type(candidate) == "function" and getUV(candidate, 4) == M.InventoryRules
            and getUV(candidate, 6) == M.Network and type(getUV(candidate, 5)) == "function" then
            return candidate
        end
        return nil
    end

    local function copyStack(s)
        return s and {itemId = s.itemId, count = s.count, durability = s.durability, isCharged = s.isCharged} or nil
    end
    local function sameStack(a, b)
        if a == nil or b == nil then return a == b end
        return a.itemId == b.itemId and a.count == b.count and a.durability == b.durability
            and a.isCharged == b.isCharged
    end

    local function isPractice()
        if time() - lastPracticeCheck < 0.25 then return practicePresent end
        lastPracticeCheck = time()
        practicePresent = false
        for _, e in M.Entities.getEntityViewList_5() do
            if utility.isValidTarget(e) then practicePresent = true; break end
        end
        return practicePresent
    end

    local function available()
        return not menuOpen and not utility.layoutEditing and M.Physics.isWorldLoaded() and not M.Camera.isViewDetached()
            and not M.Entities.isLocalSpectating() and not M.Entities.isLocalVanished()
            and isPractice() and UserInputService:GetFocusedTextBox() == nil
    end

    local function ready()
        return available() and not M.Inventory.isOpen() and not M.MouseLock.isFree()
            and not M.Keybind.isInputBlocked()
    end

    local function initQuickMace()
        local restoreSlot = nil
        local function stackMatches(a, b)
            if a == nil or b == nil then return a == b end
            return a.itemId == b.itemId and a.count == b.count and a.durability == b.durability
                and a.isCharged == b.isCharged
        end
        local function isMace(stack)
            local info = stack and M.Items[stack.itemId]
            return info and info.kind == "mace" and type(stack.count) == "number"
                and stack.count > 0 and stack.count < math.huge
                and (stack.durability == nil or (type(stack.durability) == "number" and stack.durability > 0))
        end
        utility.clearQuickMace = function() restoreSlot = nil; utility.mobileMace.Text = "MACE / V" end
        local function selectSlot(i, expected)
            M.Inventory.selectSlot_5(i)
            return M.Inventory.getSelectedSlot_5() == i and stackMatches(M.Inventory.getSelectedStack(), expected)
        end
        local function quickSelect(mode)
            if menuOpen or utility.layoutEditing or utility.busy then return "Paused / menu" end
            local reason = utilityDependency({"Items"})
            if reason then return reason end
            if type(M.Inventory.selectSlot_5) ~= "function" or type(M.Inventory.getSelectedSlot_5) ~= "function"
                or type(M.Inventory.getSelectedStack) ~= "function" then return "Native hotbar unavailable" end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
                or M.Entities.isLocalVanished() or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
                or M.Movement.isUsingItem() or UserInputService:GetFocusedTextBox() ~= nil then
                return "Selection blocked"
            end
            local slots = readSlots()
            if not slots then return "Hotbar unavailable" end
            local current = M.Inventory.getSelectedSlot_5()
            if type(current) ~= "number" or current % 1 ~= 0 or current < 1 or current > 9 then return "Invalid selected slot" end
            if restoreSlot and (current ~= restoreSlot.maceSlot or not isMace(slots[current])
                or slots[current].itemId ~= restoreSlot.maceId) then restoreSlot = nil end
            if mode == "return" or (mode == "toggle" and restoreSlot) then
                local previous = restoreSlot
                restoreSlot = nil
                if not previous then return "No previous slot" end
                if not stackMatches(slots[previous.slot], previous.stack) then return "Previous slot changed" end
                return selectSlot(previous.slot, previous.stack) and "Previous slot selected" or "Return not confirmed"
            end
            if isMace(slots[current]) then return "Mace already selected" end
            for i = 1, 9 do
                if isMace(slots[i]) then
                    local desired = copyStack(slots[i])
                    local previous = copyStack(slots[current])
                    if not selectSlot(i, desired) then return "Selection not confirmed" end
                    restoreSlot = {slot = current, stack = previous, maceSlot = i, maceId = desired.itemId}
                    return "Mace selected"
                end
            end
            return "Put mace in hotbar"
        end
        utility.quickMaceSelect = function(mode)
            local ok, result = pcall(quickSelect, mode)
            if not ok then
                restoreSlot = nil
                warn("[LUCID Mace Swap]", result)
                result = "Selection error / console"
            end
            utility.quickMaceStatus.Text = result
            utility.mobileMace.Text = restoreSlot and "BACK / V" or "MACE / V"
            return result
        end
        utility.mobileMace.Activated:Connect(function()
            if settings.quickMaceEnabled then utility.quickMaceSelect("toggle") end
        end)
        local input = UserInputService.InputBegan:Connect(function(event, processed)
            if processed or not settings.quickMaceEnabled or menuOpen or utility.layoutEditing then return end
            if event.KeyCode == Enum.KeyCode.V then utility.quickMaceSelect("toggle"); return end
            if event.UserInputType ~= Enum.UserInputType.MouseButton1 or settings.quickMaceMode ~= "Practice click" then return end
            local ok, target = pcall(function()
                if utility.mouseInputFree() then return nil end
                local e, _, hit = M.Combat.getTargetedEntity_5(3)
                if e and utility.isValidTarget(e) and typeof(hit) == "Vector3"
                    and M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(), hit) then return e end
            end)
            if ok and target then utility.quickMaceSelect("equip") end
        end)
        local conn = RunService.RenderStepped:Connect(function()
            utility.mobileMace.Visible = UserInputService.TouchEnabled and (utility.layoutEditing or (settings.quickMaceEnabled and not menuOpen))
            if not settings.quickMaceEnabled and settings.elytraMacePrep ~= "On" then restoreSlot = nil end
            if restoreSlot and M.Inventory.getSelectedSlot_5() ~= restoreSlot.maceSlot then
                restoreSlot = nil
                utility.mobileMace.Text = "MACE / V"
            end
        end)
        gui.Destroying:Connect(function() input:Disconnect(); conn:Disconnect(); restoreSlot = nil end)
    end
    initQuickMace()
-- ЧАСТЬ 7 / 11
-- Продолжение LUCID-9.24-universal.lua

    local function initElytra()
        local elytraTransaction = nil
        local lastChestId = nil
        local nextElytra = 0
        local function elytraMessage(message)
            utility.elytraStatus.Text = message
            utility.elytraHint.Text = message
            utility.elytraHint.Visible = true
            utility.elytraHintUntil = time() + 3
        end
        local function finishElytra(message)
            local t = elytraTransaction
            elytraTransaction = nil
            if t then
                if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
                utility.busy = false
            end
            utility.mobileElytra.Text = "ELYTRA"
            utility.mobileElytra.BackgroundColor3 = palette.glass
            elytraMessage(message)
            nextElytra = time() + 0.3
        end
        local function chestSlot()
            for _, info in pairs(M.ArmorSlots) do
                if info.armorSlot == "chest" and type(info.inventorySlot) == "number" then return info.inventorySlot end
            end
        end
        local function isChestArmor(info)
            return info and info.armor and info.armor.slot == "chest" and info.kind ~= "glider"
        end
        local function startElytra()
            if not utility.elytraEnabled or not UserInputService.TouchEnabled or menuOpen or utility.layoutEditing then return end
            if utility.busy or time() < nextElytra then elytraMessage("Wait for inventory"); return end
            local reason = utilityDependency({"Items", "InventoryRules", "ArmorSlots"})
            if reason then elytraMessage(reason); return end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
                or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
                or UserInputService:GetFocusedTextBox() ~= nil or M.Movement.isUsingItem() then
                elytraMessage("Close game menus / stop use"); return
            end
            local chest = chestSlot()
            local slots = readSlots()
            if not chest or not slots then elytraMessage("Inventory unavailable"); return end
            local worn = slots[chest]
            local wornId = M.Inventory.getWornItemId("chest")
            if (worn and worn.itemId or nil) ~= wornId then elytraMessage("Inventory changed"); return end
            local wornInfo = worn and M.Items[worn.itemId]
            local equipArmor = wornInfo and wornInfo.kind == "glider"
            if not equipArmor and wornInfo and not isChestArmor(wornInfo) then
                elytraMessage("Chest item not supported"); return
            end
            local source, best
            for i = 1, 36 do
                local stack = slots[i]
                local info = stack and M.Items[stack.itemId]
                if info and stack.count == 1 and (stack.durability == nil or stack.durability > 0)
                    and ((equipArmor and isChestArmor(info)) or (not equipArmor and info.kind == "glider")) then
                    local score = (i <= 9 and 5 or 0) + (stack.durability or 0) * 0.0001
                    if equipArmor then
                        score = score + (info.armor.defense or 0) * 100 + (info.armor.toughness or 0) * 10
                        if stack.itemId == lastChestId then score = score + 10000 end
                    end
                    if best == nil or score > best then source, best = i, score end
                end
            end
            if not source then elytraMessage(equipArmor and "No chestplate" or "No Elytra"); return end
            nativeSwap = nativeSwap or resolveSwap()
            if not nativeSwap then elytraMessage("Native inventory swap unavailable"); return end
            local hotbar = source
            if source > 9 then
                hotbar = nil
                for i = 1, 9 do if not slots[i] then hotbar = i; break end end
                hotbar = hotbar or M.Inventory.getSelectedSlot_5()
            end
            elytraTransaction = {source = source, chest = chest, hotbar = hotbar, desired = copyStack(slots[source]),
                worn = copyStack(worn), displaced = copyStack(slots[hotbar]), equipArmor = equipArmor,
                deadline = time() + 0.9, opened = false}
            utility.busy = true
            utility.mobileElytra.Text = "WAIT"
            utility.mobileElytra.BackgroundColor3 = palette.accentDark
            elytraMessage("Swapping equipment")
            M.Keybind.pressAction_5("openInventory")
        end
        local function elytraTick()
            local t = elytraTransaction
            if not t then return end
            if M.Inventory.isOpen() then t.opened = true end
            if not utility.elytraEnabled or menuOpen or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then finishElytra("Cancelled"); return end
            if not M.Inventory.isOpen() then
                if time() > t.deadline then finishElytra("Inventory did not open") end
                return
            end
            t.opened = true
            local slots = readSlots()
            if not slots or not sameStack(slots[t.source], t.desired)
                or not sameStack(slots[t.chest], t.worn) or not sameStack(slots[t.hotbar], t.displaced) then
                finishElytra("Inventory changed"); return
            end
            if t.source ~= t.hotbar then
                nativeSwap({inventorySlot = t.source}, t.hotbar)
                slots = readSlots()
                if not slots or not sameStack(slots[t.hotbar], t.desired) or not sameStack(slots[t.source], t.displaced) then
                    finishElytra("Hotbar swap rejected"); return
                end
            end
            nativeSwap({inventorySlot = t.chest}, t.hotbar)
            slots = readSlots()
            local moved = slots and sameStack(slots[t.chest], t.desired) and sameStack(slots[t.hotbar], t.worn)
            if t.source ~= t.hotbar and slots and sameStack(slots[t.source], t.displaced)
                and (moved or sameStack(slots[t.hotbar], t.desired)) then
                nativeSwap({inventorySlot = t.source}, t.hotbar)
                local after = readSlots()
                if not after or not sameStack(after[t.hotbar], t.displaced) then
                    finishElytra(moved and "Equipped / check hotbar" or "Check hotbar")
                    return
                end
            end
            if moved then
                if not t.equipArmor then lastChestId = t.worn and t.worn.itemId or nil end
                local message = t.equipArmor and "Chestplate selected" or "Elytra selected"
                finishElytra(message)
                if settings.elytraMacePrep == "On" and utility.quickMaceSelect then
                    local result = utility.quickMaceSelect(t.equipArmor and "equip" or "return")
                    elytraMessage(message .. " / " .. result)
                end
            else finishElytra("Equipment swap rejected") end
        end
        profiles.action("elytra", utility.elytraButton, function() return utility.elytraEnabled == true end, function()
            if not UserInputService.TouchEnabled then
                utility.elytraStatus.Text = "Mobile only"; return
            end
            utility.elytraEnabled = not utility.elytraEnabled
            if not utility.elytraEnabled and elytraTransaction then finishElytra("Disabled") end
            utility.paintElytra(utility.elytraEnabled, false)
            utility.mobileElytra.Visible = UserInputService.TouchEnabled and (utility.layoutEditing or (utility.elytraEnabled and not menuOpen))
            utility.elytraStatus.Text = utility.elytraEnabled and "Tap ELYTRA to swap" or "Disabled"
        end)
        utility.mobileElytra.Activated:Connect(function()
            local ok, err = pcall(startElytra)
            if not ok then
                if elytraTransaction then pcall(finishElytra, "Runtime error") end
                warn("[LUCID Elytra]", err)
            end
        end)
        local connection = RunService.RenderStepped:Connect(function()
            if utility.elytraHintUntil and time() >= utility.elytraHintUntil then utility.elytraHint.Visible = false end
            if elytraTransaction then
                local ok, err = pcall(elytraTick)
                if not ok then
                    pcall(finishElytra, "Runtime error")
                    elytraTransaction = nil; utility.busy = false
                    warn("[LUCID Elytra]", err)
                end
            end
        end)
        gui.Destroying:Connect(function()
            connection:Disconnect()
            utility.elytraEnabled = false
            if elytraTransaction then pcall(finishElytra, "Disabled") end
        end)
    end
    initElytra()

    local function totemTick()
        if time() < nextTotem then return end
        nextTotem = time() + 0.16
        if not ready() then utility.totemStatus.Text = "Paused / practice only"; return end
        local held = M.Inventory.getOffhandStack_5()
        local item = held and M.Items[held.itemId]
        if item and item.kind == "totem" then utility.totemStatus.Text = "Equipped"; return end
        if not M.Inventory.getOffhandTotemSlot() then utility.totemStatus.Text = "No available totem"; return end
        nextTotem = time() + 0.65
        local moved = M.Inventory.bringTotemToOffhand()
        utility.totemStatus.Text = moved and "Equipping..." or "Waiting for inventory"
    end

    local function effectRemaining(effects, id)
        local effect = effects[id]
        return effect and effect.durationTicks / M.Potions.TICKS_PER_SECOND or 0
    end

    local function choosePotion(slots)
        local effects = M.Effects.getEffectLookup()
        local needSpeed = effectRemaining(effects, "speed") <= 5
        local needStrength = effectRemaining(effects, "strength") <= 5
        if not needSpeed and not needStrength then
            return nil, string.format("Speed %ds / Strength %ds", math.floor(effectRemaining(effects, "speed")),
                math.floor(effectRemaining(effects, "strength")))
        end
        if not slots then return nil, "Inventory snapshot unavailable" end
        local winner, best = nil, -math.huge
        for slot, stack in pairs(slots) do
            if slot >= 1 and slot <= 36 and stack.count > 0 then
                local info = M.Items[stack.itemId]
                local potion = info and info.kind == "splashPotion" and M.Potions.getPotionInfo(info.potionId)
                if potion and not M.Cooldowns.isCoolingDown(stack.itemId) then
                    local effect = potion.effectList and potion.effectList[1]
                    local id = effect and effect.effectId
                    if ((id == "speed" and needSpeed) or (id == "strength" and needStrength))
                        and time() >= (retryEffect[id] or 0) then
                        local active = effects[id]
                        local score = (active and 0 or 1000) + (effect.amplifier or 0) * 100
                            + (slot <= 9 and 20 or 0) + (M.Potions.getDurationTicks(effect, true) or 0) / 10000
                        if score > best then
                            best = score
                            winner = {source = slot, id = stack.itemId, effect = id, count = stack.count,
                                sourceStack = copyStack(stack)}
                        end
                    end
                end
            end
        end
        if not winner then
            if (needSpeed and time() < retryEffect.speed) or (needStrength and time() < retryEffect.strength) then
                return nil, "Waiting for effect update"
            end
            return nil, "No Speed / Strength splash"
        end
        return winner
    end

    local function restoreLook(t)
        if t and t.rotated then
            t.rotated = false
            if potionSetter and not M.Camera.isViewDetached() then potionSetter(t.yaw, t.pitch) end
        end
    end

    local function restoreSelection(t)
        if t and t.selected and M.Inventory.getSelectedSlot_5() == t.hotbar and not M.Inventory.isOpen() then
            M.Inventory.selectSlot_5(t.original)
        end
        if t then t.selected = false end
    end

    local function endTransaction(t, message)
        if t then
            restoreLook(t)
            if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
            restoreSelection(t)
        end
        transaction = nil
        utility.busy = false
        nextPotion = time() + ((t and t.firedAt) and 0.45 or 1.6)
        utility.potionStatus.Text = utility.potionEnabled and message or "Disabled"
    end

    local function canRestore(t, slots)
        local current = slots and slots[t.hotbar]
        local source = slots and slots[t.source]
        return slots and sameStack(source, t.displaced)
            and (not current or (current.itemId == t.id and current.count <= t.count))
    end

    local function beginRestore(t, message)
        restoreLook(t)
        t.message = message
        if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
        t.opened = false
        restoreSelection(t)
        if not t.swapped then endTransaction(t, message); return end
        if not canRestore(t, readSlots()) then endTransaction(t, message .. " / slot changed"); return end
        if M.Inventory.isOpen() or M.MouseLock.isFree() or M.Camera.isViewDetached()
            or M.Keybind.isInputBlocked() then
            endTransaction(t, message .. " / item left in hotbar"); return
        end
        t.stage = "restore-open"
        t.deadline = time() + 0.8
        M.Keybind.pressAction_5("openInventory")
    end

    local function startTransaction(t, slots)
        t.original = M.Inventory.getSelectedSlot_5()
        t.hotbar = t.source
        t.swapped = false
        t.opened = false
        t.stage = "select"
        if t.source > 9 then
            nativeSwap = nativeSwap or resolveSwap()
            if not nativeSwap then return false, "Inventory swap unavailable" end
            local hotbar
            for i = 1, 9 do if not slots[i] then hotbar = i; break end end
            hotbar = hotbar or t.original
            t.hotbar = hotbar
            t.displaced = copyStack(slots[hotbar])
            t.stage = "open"
            t.deadline = time() + 0.8
        end
        transaction = t
        utility.busy = true
        utility.potionStatus.Text = "Preparing " .. t.effect
        if t.stage == "open" then M.Keybind.pressAction_5("openInventory") end
        return true
    end

    local function offhandAllowsPotion()
        local held = M.Inventory.getOffhandStack_5()
        local info = held and M.Items[held.itemId]
        return not info or not M.ItemUse.hasUse(info)
    end

    local function potionTick()
        local now = time()
        local t = transaction
        if not t then
            if not utility.potionEnabled or utility.busy or now < nextPotion then return end
            nextPotion = now + 0.20
            if not ready() then utility.potionStatus.Text = "Paused / practice only"; return end
            if not M.Movement.isOnGround() or M.Movement.isUsingItem() or M.Movement.isGliding()
                or M.Keybind.isActionDown("useItem") or M.Combat.hasPendingSwing()
                or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then
                utility.potionStatus.Text = "Waiting for safe throw"; return
            end
            if not offhandAllowsPotion() then utility.potionStatus.Text = "Free usable offhand first"; return end
            local slots = readSlots()
            local chosen, message = choosePotion(slots)
            if not chosen then utility.potionStatus.Text = message; return end
            local started, reason = startTransaction(chosen, slots)
            if not started then utility.potionStatus.Text = reason; nextPotion = now + 1.5 end
            return
        end
        if t.stage == "restore-open" then
            if M.Inventory.isOpen() then
                t.opened = true
                if canRestore(t, readSlots()) then
                    nativeSwap({inventorySlot = t.source}, t.hotbar)
                    M.Inventory.close(); t.opened = false
                    endTransaction(t, t.message)
                else
                    endTransaction(t, t.message .. " / slot changed")
                end
            elseif now > t.deadline then endTransaction(t, t.message .. " / item left in hotbar") end
            return
        end
        if not utility.potionEnabled or not available() then beginRestore(t, "Cancelled"); return end
        if t.stage == "open" then
            if M.Inventory.isOpen() then
                t.opened = true
                local slots = readSlots()
                if not slots or not sameStack(slots[t.source], t.sourceStack)
                    or not sameStack(slots[t.hotbar], t.displaced) then endTransaction(t, "Inventory changed"); return end
                nativeSwap({inventorySlot = t.source}, t.hotbar)
                local after = readSlots()
                t.swapped = after and sameStack(after[t.hotbar], t.sourceStack)
                    and sameStack(after[t.source], t.displaced) or false
                M.Inventory.close(); t.opened = false
                if not t.swapped then endTransaction(t, "Swap rejected"); return end
                t.stage = "select"
                t.deadline = now + 0.7
            elseif now > t.deadline then endTransaction(t, "Inventory did not open") end
            return
        end
        if M.Inventory.isOpen() then beginRestore(t, "Inventory opened"); return end
        if not ready() then beginRestore(t, "Input unavailable"); return end
        if t.stage == "select" then
            local slots = readSlots()
            if not slots or not slots[t.hotbar] or slots[t.hotbar].itemId ~= t.id then
                beginRestore(t, "Potion moved"); return
            end
            M.Inventory.selectSlot_5(t.hotbar)
            t.selected = true
            t.stage = "aim"
            t.yaw, t.pitch = M.Camera.getYaw(), M.Camera.getPitch()
            t.rotated = true
            t.aimAt = now
            potionSetter(t.yaw, -math.rad(89))
            return
        end
        if t.stage == "aim" then
            local selected = M.Inventory.getSelectedStack()
            if M.Inventory.getSelectedSlot_5() ~= t.hotbar or not selected or selected.itemId ~= t.id then
                beginRestore(t, "Slot changed"); return
            end
            if not M.Movement.isOnGround() or M.Movement.isUsingItem() then beginRestore(t, "Movement changed"); return end
            potionSetter(t.yaw, -math.rad(89))
            if now - t.aimAt < math.max(0.10, 2 / M.Properties.getTickRate()) then return end
            if M.Movement.getLookVector().Y > -0.92 or M.Keybind.isActionBlocked("useItem") then
                if now - t.aimAt > 0.6 then beginRestore(t, "Cannot aim down") end
                return
            end
            if not offhandAllowsPotion() or M.Cooldowns.isCoolingDown(t.id)
                or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then
                beginRestore(t, "Use blocked"); return
            end
            t.stage = "confirm"
            t.firedAt = now
            retryEffect[t.effect] = now + 4
            t.deadline = now + 1.2
            utility.potionStatus.Text = "Throwing " .. t.effect
            M.Keybind.pressAction_5("useItem")
            return
        end
        if t.stage == "confirm" then
            if now - t.firedAt < 0.15 then
                if M.Inventory.getSelectedSlot_5() == t.hotbar then potionSetter(t.yaw, -math.rad(89)) end
                return
            end
            restoreLook(t)
            local slots = readSlots()
            local current = slots and slots[t.hotbar]
            if slots and (not current or current.itemId ~= t.id or current.count < t.count) then
                beginRestore(t, "Used " .. t.effect); return
            end
            if now > t.deadline then beginRestore(t, "Waiting for server"); return end
        end
    end

    profiles.action("totem", utility.totemButton, function() return utility.totemEnabled == true end, function()
        if not utility.totemEnabled then
            local reason = utilityDependency({"Items"})
            if reason then utility.totemStatus.Text = reason; utility.paintTotem(false, true); return end
        end
        utility.totemEnabled = not utility.totemEnabled
        nextTotem = 0
        utility.paintTotem(utility.totemEnabled, false)
        utility.totemStatus.Text = utility.totemEnabled and "Checking inventory" or "Disabled"
    end)

    profiles.action("potion", utility.potionButton, function() return utility.potionEnabled == true end, function()
        if utility.potionEnabled then
            utility.potionEnabled = false
        else
            local reason = utilityDependency({"Items", "ItemUse", "Cooldowns", "Effects", "Potions", "PvpArea"})
            if reason then utility.potionStatus.Text = reason; utility.paintPotion(false, true); return end
            if type(M.Keybind.pressAction_5) ~= "function" then
                utility.paintPotion(false, true); utility.potionStatus.Text = "Native use unavailable"; return
            end
            potionSetter = resolveLookSetter()
            if not potionSetter or not readSlots() then
                utility.paintPotion(false, true); utility.potionStatus.Text = "Camera / inventory unavailable"; return
            end
            utility.potionEnabled = true
        end
        nextPotion = 0
        utility.paintPotion(utility.potionEnabled, false)
        utility.potionStatus.Text = utility.potionEnabled and "Checking effects" or "Disabled"
    end)

    RunService:BindToRenderStep(UTILITY_STEP, Enum.RenderPriority.Camera.Value + 4, function()
        if utility.totemEnabled and not utility.busy then
            local ok, err = pcall(totemTick)
            if not ok then
                utility.totemEnabled = false; utility.paintTotem(false, true)
                utility.totemStatus.Text = "Runtime error: see console"; warn("[Lucid Totem]", err)
            end
        end
        if utility.potionEnabled or transaction then
            local ok, err = pcall(potionTick)
            if not ok then
                utility.potionEnabled = false
                if transaction then pcall(endTransaction, transaction, "Runtime error") end
                transaction = nil; utility.busy = false
                utility.paintPotion(false, true); utility.potionStatus.Text = "Runtime error: see console"
                warn("[Lucid Potion]", err)
            end
        end
    end)

    gui.Destroying:Connect(function()
        utility.totemEnabled = false; utility.potionEnabled = false; utility.maceEnabled = false
        RunService:UnbindFromRenderStep(UTILITY_STEP)
        if transaction then pcall(endTransaction, transaction, "Disabled") end
    end)
end
-- ЧАСТЬ 8 / 11
-- Продолжение LUCID-9.24-universal.lua

do
    local nextTap = 0
    local hideAt = 0
    local pending = nil
    local function windMessage(s)
        utility.windStatus.Text = s
        utility.windHint.Text = s
        utility.windHint.Visible = utility.windEnabled and not utility.layoutEditing
        hideAt = time() + 2.5
    end
    local function handleWind()
        if not utility.windEnabled or menuOpen or utility.layoutEditing or not UserInputService.TouchEnabled then return end
        if utility.busy or time() < nextTap or pending then return end
        local reason = utilityDependency({"Items", "ItemUse", "Cooldowns", "PvpArea"})
        if reason then windMessage(reason); return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
            or M.Entities.isLocalVanished() or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
            or M.Keybind.isActionBlocked("useItem") or M.Keybind.isActionDown("useItem")
            or M.Movement.isUsingItem() or UserInputService:GetFocusedTextBox() ~= nil then windMessage("Use unavailable"); return end
        local stack = M.Inventory.getSelectedStack()
        local info = stack and M.Items[stack.itemId]
        if not info or info.kind ~= "windCharge" or stack.count <= 0 then
            local slots = utility.readHotbarSnapshot and utility.readHotbarSnapshot()
            if not slots then windMessage("Choose Wind Orb manually"); return end
            for i = 1, 9 do
                local candidate = slots[i]
                local item = candidate and M.Items[candidate.itemId]
                if item and item.kind == "windCharge" and candidate.count > 0 then
                    nextTap = time() + .15
                    M.Inventory.selectSlot_5(i)
                    windMessage(M.Inventory.getSelectedSlot_5() == i and "Wind Orb selected / tap again" or "Selecting Wind Orb / tap again")
                    return
                end
            end
            windMessage("Put Wind Orb in hotbar"); return
        end
        if not M.ItemUse.hasUse(info) then windMessage("Native use unavailable"); return end
        if M.Cooldowns.isCoolingDown(stack.itemId) then windMessage("Wind Orb cooling down"); return end
        if M.Movement.getLookVector().Y > -.65 then windMessage("Look down first"); return end
        if not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then windMessage("Use disabled in this area"); return end
        nextTap = time() + .25
        pending = {id = stack.itemId, count = stack.count, slot = M.Inventory.getSelectedSlot_5(), expires = time() + .8}
        windMessage("Using Wind Orb")
        M.Keybind.pressAction_5("useItem")
    end
    profiles.action("wind", utility.windButton, function() return utility.windEnabled == true end, function()
        if not UserInputService.TouchEnabled then utility.windStatus.Text = "Mobile only"; return end
        utility.windEnabled = not utility.windEnabled
        if not utility.windEnabled then pending = nil; utility.windHint.Visible = false end
        utility.paintWind(utility.windEnabled, false)
        utility.mobileWind.Visible = utility.layoutEditing or (utility.windEnabled and not menuOpen)
        utility.windStatus.Text = utility.windEnabled and "Tap to equip / tap to use" or "Disabled"
    end)
    utility.mobileWind.Activated:Connect(function()
        local ok, err = pcall(handleWind)
        if not ok then pending = nil; windMessage("Use error / console"); warn("[LUCID Wind]", err) end
    end)
    local conn = RunService.RenderStepped:Connect(function()
        if time() >= hideAt then utility.windHint.Visible = false end
        if not pending then return end
        local ok, err = pcall(function()
            local stack = M.Inventory.getSelectedStack()
            if M.Inventory.getSelectedSlot_5() ~= pending.slot then
                pending = nil; windMessage("Slot changed")
            elseif not stack or stack.itemId ~= pending.id or stack.count < pending.count then
                pending = nil; windMessage("Item count changed")
            elseif M.Cooldowns.isCoolingDown(pending.id) then
                pending = nil; windMessage("Native cooldown started")
            elseif time() > pending.expires then
                pending = nil; windMessage("Use not observed")
            end
        end)
        if not ok then pending = nil; windMessage("Use error / console"); warn("[LUCID Wind]", err) end
    end)
    gui.Destroying:Connect(function() conn:Disconnect(); pending = nil end)
end

do
    local function initCosmeticViewmodel()
        local RESTORE_STEP = "LucidRestoreViewmodel" .. utility.renderSuffix
        local RENDER_STEP = "LucidRenderViewmodel" .. utility.renderSuffix
        local savedParts = {}
        local groupHand = setmetatable({}, {__mode = "k"})
        local warned = false
        local previewRequest = false
        local previewStart = 0
        local previewHand = "Main"
        local restoreCosmeticAppearance = function() end
        local transforms = require(RS.Client.Controller_5.HeldItemTransforms)
        local originalPose = transforms.getFirstPersonPose
        local swingTracks = {
            Katana = {
                {0,0,0,0,0,0,0},{.17,.13,.09,.08,12,-30,-24},
                {.30,.18,.12,.02,6,-43,-35},{.43,-.30,.04,-.22,-18,54,42},
                {.59,-.22,-.07,-.12,-10,32,28},{.82,.025,.025,.015,3,-4,-3},{1,0,0,0,0,0,0}},
            Cyclone = {
                {0,0,0,0,0,0,0},{.18,.08,-.10,.10,-12,-25,38},
                {.34,-.16,.19,-.09,34,12,95},{.50,-.24,.08,-.17,-25,42,190},
                {.70,.10,-.04,.02,-8,-10,305},{.88,.025,.02,0,2,-3,354},{1,0,0,0,0,0,360}},
            Phantom = {
                {0,0,0,0,0,0,0},{.12,-.09,.06,.12,18,18,-12},
                {.27,-.17,.10,.03,30,30,-26},{.40,.17,-.08,-.27,-42,-35,31},
                {.53,.08,.04,-.13,-14,-12,16},{.69,-.04,.06,.025,9,7,-6},{1,0,0,0,0,0,0}},
            Executioner = {
                {0,0,0,0,0,0,0},{.16,.04,.16,.12,38,-8,-10},
                {.31,-.02,.25,.06,58,-14,-18},{.44,-.11,-.19,-.23,-66,12,22},
                {.58,-.07,-.13,-.11,-35,8,13},{.76,.02,.035,.02,8,-2,-3},{1,0,0,0,0,0,0}}
        }
        local function customPose(state)
            local preset = settings.swing
            local p = state.swingProgress
            local side = state.isLeftHand and "Offhand" or "Main"
            if previewRequest and time() - previewStart >= .55 then previewRequest = false end
            if previewRequest and side == previewHand then p = math.clamp((time() - previewStart) / .55, 0, 1) end
            if preset == "Classic" or M.Camera.getSpectatedPlayer() or state.useTicks ~= nil or state.swingKind == "stab"
                or type(p) ~= "number" or p <= 0 or p >= 1 or not state.itemInfo
                or (state.itemInfo.kind ~= "sword" and state.itemInfo.kind ~= "mace" and state.itemInfo.holdStyle ~= "handheld") then
                return originalPose(state)
            end
            local idle = table.clone(state)
            idle.swingProgress = 0
            local base, scale = originalPose(idle)
            local sign = state.isLeftHand and -1 or 1
            local frames = swingTracks[preset]
            if not frames then return originalPose(state) end
            local j = 1
            while j < #frames - 1 and p > frames[j + 1][1] do j += 1 end
            local f, g = frames[j], frames[j + 1]
            local t = math.clamp((p - f[1]) / (g[1] - f[1]), 0, 1)
            local values = {}
            for k = 2, 7 do
                local prev = frames[math.max(1, j - 1)]
                local next = frames[math.min(#frames, j + 2)]
                local span = g[1] - f[1]
                local m0 = j == 1 and 0 or (g[k] - prev[k]) / (g[1] - prev[1]) * span * .65
                local m1 = j + 1 == #frames and 0 or (next[k] - f[k]) / (next[1] - f[1]) * span * .65
                local t2, t3 = t * t, t * t * t
                values[k] = (2 * t3 - 3 * t2 + 1) * f[k] + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * g[k] + (t3 - t2) * m1
            end
            local x, y, z, pitch, yaw, roll = values[2], values[3], values[4], values[5], values[6], values[7]
            local pivot = Vector3.new(sign * .56, -.52 - (state.lowering or 0) * .6, -.72)
            local delta = CFrame.new(Vector3.new(sign * x, y, z)) * CFrame.new(pivot)
                * CFrame.Angles(math.rad(pitch), math.rad(sign * yaw), math.rad(sign * roll)) * CFrame.new(-pivot)
            return delta * base, scale
        end
        local installed, installError = pcall(function() transforms.getFirstPersonPose = customPose end)
        if not installed then warn("[LUCID Swing]", installError) end
        gui.Destroying:Connect(function()
            if installed and transforms.getFirstPersonPose == customPose then transforms.getFirstPersonPose = originalPose end
        end)
        previewSwing = function()
            if not installed then vmStatus.Text = "Swing module unavailable"; return end
            if settings.swing == "Classic" then vmStatus.Text = "Choose a custom swing preset"; return end
            setMenu(false)
            previewHand = settings.hand
            previewStart = time()
            previewRequest = true
        end
        local function restore()
            restoreCosmeticAppearance()
            for part, state in pairs(savedParts) do
                if part.Parent then
                    pcall(function()
                        part.CFrame = state.cframe
                        if state.size then part.Size = state.size end
                        if state.mesh and state.mesh.Parent == part then state.mesh.Scale = state.meshScale end
                    end)
                end
            end
            table.clear(savedParts)
        end
        local function getMainModel()
            if not M.Viewmodel.getShownItemModel then return nil end
            local ok, held = pcall(M.Viewmodel.getShownItemModel)
            if ok and type(held) == "table" and typeof(held.model) == "Instance" then return held.model end
            return nil
        end
        local function gatherParts(group)
            local result = {}
            if group:IsA("BasePart") then table.insert(result, group) end
            for _, child in ipairs(group:GetDescendants()) do
                if child:IsA("BasePart") then table.insert(result, child) end
            end
            return result
        end
-- ЧАСТЬ 9 / 11
-- Продолжение LUCID-9.24-universal.lua

        local skins = {Main = {pieces = {}}, Offhand = {pieces = {}}}
        local glint = nil
        local appearanceSaved = {}
        local colors = {Violet = Color3.fromRGB(177,111,255), Cyan = Color3.fromRGB(79,237,255),
            Pink = Color3.fromRGB(255,104,181), Gold = Color3.fromRGB(255,204,92),
            Emerald = Color3.fromRGB(72,235,137), Crimson = Color3.fromRGB(255,61,73), Pearl = Color3.fromRGB(235,240,255)}

        local skinDefinitions, totemDefinitions = (function()
            local swords, totems = {}, {}
            local function c(r,g,b) return Color3.fromRGB(r,g,b) end
            local function add(list, p, s, color, material, rot, shape)
                list[#list+1] = {p, s, color, material, rot or 0, shape}
            end
            local function strip(list, x1,y1,x2,y2,z,width,depth,color,material)
                local dx,dy = x2-x1, y2-y1
                add(list, {(x1+x2)/2, (y1+y2)/2, z}, {width, math.sqrt(dx*dx+dy*dy)+.006, depth},
                    color, material, math.deg(math.atan2(-dx, dy)))
            end
            local function grip(list, base, trim, wrap, width)
                width = width or .07
                add(list, {0,-.344,0}, {width,.232,width}, base, "SmoothPlastic")
                add(list, {0,-.465,0}, {.047,width*1.65,width*1.65}, trim, "Metal", {0,0,90}, "Cylinder")
                add(list, {0,-.223,0}, {.035,width*1.55,width*1.55}, trim, "Metal", {0,0,90}, "Cylinder")
                for i = 0, 5 do
                    add(list, {0,-.433+i*.035,0}, {.011,width*1.18,width*1.18}, wrap, "Metal", {0,0,90}, "Cylinder")
                end
            end
            local function gem(list, x, y, z, size, color)
                add(list, {x,y,z}, {size,size,size*.6}, color, "Glass", {0,0,45})
                add(list, {x,y,z}, {size*.48,size*.48,size*.66}, color:Lerp(c(255,255,255), .35), "Neon", 45)
            end
            local function guard(list, w, metal, trim, stone, sweep)
                add(list, {0,-.196,0}, {w*.68,.046,.09}, metal, "Metal")
                for _, side in ipairs({-1, 1}) do
                    strip(list, side*w*.19, -.196, side*w*.51, -.196+(sweep or .045), 0, .05, .083, metal, "Metal")
                    strip(list, side*w*.19, -.174, side*w*.52, -.174+(sweep or .045), 0, .014, .091, trim, "Metal")
                    add(list, {side*w*.51, -.196+(sweep or .045), 0}, {.051,.053,.085}, trim, "Metal", 45)
                end
                for _, z in ipairs({-.051, .051}) do gem(list, 0, -.19, z, .067, stone) end
            end
            local function blade(list, profile, depth, body, edge, core, glow)
                for i = 1, #profile-1 do
                    local a, b = profile[i], profile[i+1]
                    local h = b[1] - a[1]
                    local n = math.max(1, math.ceil(h / .046))
                    for j = 0, n-1 do
                        local t = (j+.5)/n
                        local y = a[1] + h*t
                        local x = a[2] + (b[2]-a[2])*t
                        local w = a[3] + (b[3]-a[3])*t
                        add(list, {x,y,0}, {math.max(.009,w*2), h/n+.001, depth*.62}, body, "Metal")
                        if w > .022 then
                            add(list, {x,y,0}, {w*1.40, h/n+.001, depth}, core, "Metal")
                        end
                    end
                    for _, side in ipairs({-1, 1}) do
                        strip(list, a[2]+side*a[3], a[1], b[2]+side*b[3], b[1], 0, .012, depth*.68, edge, "Metal")
                        if glow then
                            for _, z in ipairs({-depth*.51, depth*.51}) do
                                strip(list, a[2]+side*a[3]*.28, a[1]+.003, b[2]+side*b[3]*.28, b[1]-.003, z, .008, .008, glow, "Neon")
                            end
                        end
                    end
                end
            end
            local p = {}; grip(p, c(26,42,59), c(156,221,240), c(72,137,171))
            guard(p, .31, c(47,94,127), c(167,235,255), c(92,237,255), .065)
            blade(p, {{-.17,0,.074},{-.075,0,.104},{.235,0,.086},{.365,0,.058},{.49,0,.004}}, .072,
                c(48,117,166), c(194,244,255), c(87,179,220), c(130,242,255))
            swords.Prism = p
            p = {}; grip(p, c(19,21,30), c(188,151,83), c(105,83,56), .065)
            add(p, {0,-.205,0}, {.048,.195,.16}, c(179,142,75), "Metal", {0,0,90}, "Cylinder")
            add(p, {0,-.186,0}, {.022,.114,.10}, c(226,199,147), "Metal", {0,0,90}, "Cylinder")
            blade(p, {{-.175,0,.054},{.08,.005,.046},{.28,.029,.039},{.405,.062,.032},{.49,.113,.003}}, .043,
                c(105,118,144), c(242,246,255), c(184,197,214))
            for _, z in ipairs({-.023, .023}) do
                for i = 0, 2 do add(p, {0,-.411+i*.055,z}, {.031,.031,.013}, c(215,176,112), "Metal", 45) end
            end
            swords.Katana = p
            p = {}; grip(p, c(23,18,33), c(113,81,158), c(71,44,114), .09)
            guard(p, .36, c(39,29,53), c(130,82,199), c(200,114,255), -.062)
            blade(p, {{-.17,0,.083},{-.08,0,.125},{.19,0,.115},{.37,0,.087},{.49,0,.004}}, .095,
                c(24,22,32), c(141,90,201), c(49,38,64), c(170,93,255))
            for _, s in ipairs({-1, 1}) do
                add(p, {s*.124,-.07,0}, {.043,.18,.073}, c(75,45,111), "Metal", s*26)
                gem(p, 0, .11, s*.052, .05, c(202,109,255))
            end
            swords.Obsidian = p
            p = {}; grip(p, c(21,46,68), c(175,223,248), c(79,142,179))
            guard(p, .29, c(87,152,187), c(216,246,255), c(130,230,255), .075)
            blade(p, {{-.17,0,.065},{-.03,0,.108},{.18,.012,.09},{.31,-.011,.065},{.49,0,.005}}, .072,
                c(94,159,201), c(220,252,255), c(164,218,237), c(203,250,255))
            for _, s in ipairs({-1, 1}) do
                add(p, {s*.11,-.04,0}, {.044,.18,.047}, c(165,232,255), "Glass", -s*31)
                add(p, {s*.079,.34,0}, {.037,.123,.039}, c(202,244,255), "Glass", s*23)
            end
            swords.Frostbite = p
            p = {}; grip(p, c(19,30,39), c(96,159,172), c(51,78,100))
            guard(p, .32, c(30,48,62), c(96,187,190), c(78,245,219), -.045)
            blade(p, {{-.17,-.03,.073},{-.04,-.055,.084},{.15,-.025,.105},{.31,.064,.082},{.43,.144,.043},{.49,.19,.003}}, .079,
                c(24,35,51), c(91,225,209), c(49,80,94), c(83,235,209))
            add(p, {-.137,-.09,0}, {.043,.19,.07}, c(74,146,158), "Metal", -32)
            add(p, {-.122,.052,0}, {.023,.13,.048}, c(102,234,212), "Neon", -24)
            swords["Void Fang"] = p
            p = {}; grip(p, c(48,34,25), c(240,190,75), c(135,91,41))
            guard(p, .35, c(159,101,28), c(255,224,132), c(255,188,65), .058)
            blade(p, {{-.17,0,.067},{-.06,0,.089},{.235,0,.073},{.37,0,.051},{.49,0,.004}}, .064,
                c(168,111,35), c(255,230,158), c(234,183,74), c(255,231,124))
            for _, z in ipairs({-.04, .04}) do
                add(p, {0,-.045,z}, {.07,.07,.02}, c(255,211,113), "Metal", 45)
                gem(p, 0, -.045, z, .043, c(255,241,168))
            end
            swords.Solar = p

            local function pedestal(list, metal, trim, core)
                for i, v in ipairs({{-.455,.035,.29,.21},{-.415,.045,.34,.25},{-.365,.045,.25,.19},{-.317,.045,.19,.16}}) do
                    add(list, {0,v[1],0}, {v[2],v[3],v[4]}, i%2==0 and trim or metal, "Metal", {0,0,90}, "Cylinder")
                end
                add(list, {0,-.265,0}, {.16,.13,.15}, metal, "Metal", 45)
                for _, z in ipairs({-.083, .083}) do gem(list, 0, -.28, z, .055, core) end
            end
            local function radial(list, a, r1, y1, r2, y2, w, d, color, material)
                local r = (r1+r2)*.5
                add(list, {math.cos(a)*r, (y1+y2)*.5, math.sin(a)*r},
                    {w, math.sqrt((r2-r1)^2+(y2-y1)^2)+.003, d}, color, material, {0,-math.deg(a),math.deg(math.atan2(-(r2-r1), y2-y1))})
            end
            local function halo(list, y, r, w, color)
                for i = 0, 11 do
                    local a = (i+.5)*math.pi/6
                    add(list, {math.cos(a)*r, y, math.sin(a)*r}, {w, w, r*2*math.tan(math.pi/12)}, color, "Metal", {0,-math.deg(a),0})
                end
            end
            p = {}; pedestal(p, c(42,72,97), c(183,225,247), c(102,238,255))
            add(p, {0,-.13,0}, {.18,.24,.14}, c(68,115,156), "Metal", 45)
            add(p, {0,.123,0}, {.29,.29,.29}, c(75,153,220), "Glass", 0, "Ball")
            add(p, {0,.123,0}, {.155,.155,.155}, c(138,246,255), "Neon", 0, "Ball")
            halo(p, .125, .195, .022, c(186,226,250)); halo(p, -.049, .137, .018, c(130,192,232))
            for i = 0, 5 do
                local a = i*math.pi/3
                radial(p, a, .1, -.17, .216, .075, .035, .043, c(116,180,210), "Metal")
                radial(p, a, .216, .075, .17, .285, .032, .035, c(206,240,255), "Metal")
                add(p, {math.cos(a)*.177, .30, math.sin(a)*.177}, {.048,.084,.048}, c(115,241,255), "Neon", {0,-math.deg(a),28})
            end
            for _, sign in ipairs({-1, 1}) do
                strip(p, sign*.08, -.22, sign*.32, .02, 0, .055, .08, c(65,118,160), "Metal")
                strip(p, sign*.32, .02, sign*.29, .25, 0, .032, .07, c(183,224,246), "Metal")
                gem(p, sign*.29, .285, 0, .064, c(96,238,255))
            end
            add(p, {0,.365,0}, {.06,.091,.06}, c(178,250,255), "Neon", 45)
            totems.Astral = p
            p = {}; pedestal(p, c(39,42,55), c(143,152,174), c(247,62,81))
            add(p, {0,-.055,0}, {.245,.32,.19}, c(53,58,75), "Metal")
            add(p, {0,.16,0}, {.22,.22,.21}, c(83,89,109), "Metal", 45)
            for _, z in ipairs({-.112, .112}) do
                add(p, {0,.05,z}, {.173,.245,.031}, c(28,30,44), "Metal", 45)
                gem(p, 0, .08, z, .112, c(248,56,74))
                for i = 1, 3 do add(p, {0,-.09-i*.036,z}, {.115-i*.021,.014,.028}, c(158,169,188), "Metal") end
            end
            for _, s in ipairs({-1, 1}) do
                add(p, {s*.235,.07,0}, {.19,.22,.22}, c(54,58,75), "Metal", s*18)
                add(p, {s*.29,.085,0}, {.096,.245,.26}, c(129,140,164), "Metal", s*18)
                add(p, {s*.19,-.135,0}, {.115,.17,.19}, c(77,83,103), "Metal", -s*13)
                for _, z in ipairs({-.141, .141}) do
                    strip(p, s*.21, -.035, s*.265, .14, z, .031, .023, c(255,66,85), "Neon")
                    for i = 0, 2 do add(p, {s*(.19+i*.04), .17, z}, {.025,.025,.023}, c(191,204,217), "Metal", 45) end
                end
            end
            add(p, {0,.333,0}, {.215,.055,.19}, c(149,161,182), "Metal")
            add(p, {0,.372,0}, {.13,.027,.12}, c(252,74,95), "Neon")
            totems.Ironclad = p
            p = {}; pedestal(p, c(61,109,145), c(185,229,248), c(182,251,255))
            add(p, {0,-.11,0}, {.21,.31,.19}, c(89,157,191), "Metal", 45)
            for i = 0, 4 do
                local a = i*math.pi*2/5
                local r = i==0 and 0 or .152
                local x, z = math.cos(a)*r, math.sin(a)*r
                local y = i==0 and .17 or .055+.025*math.sin(a)
                local h = i==0 and .39 or .27
                local w = i==0 and .165 or .106
                add(p, {x,y,z}, {w,h,w}, c(135+i*10,215+i*4,247), "Glass", {0,-math.deg(a)+45,i==0 and 0 or -22})
                add(p, {x,y+h*.49,z}, {w*.70,w*.70,w*.70}, c(220,249,255), "Glass", {0,45,45})
                add(p, {x,y,z}, {w*.26,h*.77,w*.26}, c(184,250,255), "Neon", {0,-math.deg(a)+45,i==0 and 0 or -22})
                radial(p, a, .075, -.245, .19, -.04, .04, .055, c(165,216,240), "Metal")
            end
            for _, s in ipairs({-1, 1}) do
                add(p, {s*.26,.02,0}, {.055,.23,.074}, c(157,226,252), "Glass", -s*37)
                gem(p, s*.24, .235, 0, .058, c(224,251,255))
            end
            totems.Glacier = p
            p = {}; pedestal(p, c(145,99,36), c(248,208,112), c(240,75,105))
            add(p, {0,-.075,0}, {.24,.35,.19}, c(173,123,42), "Metal", 45)
            add(p, {0,.14,0}, {.23,.25,.21}, c(239,185,69), "Metal", 45)
            for _, z in ipairs({-.12, .12}) do
                add(p, {0,.07,z}, {.17,.22,.028}, c(97,52,44), "Metal", 45)
                gem(p, 0, .07, z, .126, c(211,43,78))
            end
            for _, s in ipairs({-1, 1}) do
                for i = 0, 4 do
                    local x = .36-i*.045; local y = .145+i*.062
                    strip(p, s*.102, -.17+i*.065, s*x, y, 0, .051, .098, c(213+i*8,151+i*17,54+i*13), "Metal")
                    strip(p, s*.113, -.15+i*.065, s*x, y+.008, -.055, .011, .015, c(255,223,142), "Metal")
                    strip(p, s*.113, -.15+i*.065, s*x, y+.008, .055, .011, .015, c(255,223,142), "Metal")
                end
                gem(p, s*.23, .13, -.071, .063, c(220,48,77)); gem(p, s*.23, .13, .071, .063, c(220,48,77))
            end
            add(p, {0,.335,0}, {.18,.05,.18}, c(236,186,64), "Metal", 45)
            gem(p, 0, .414, 0, .105, c(244,68,104))
            totems.Regal = p
            p = {}; pedestal(p, c(28,27,48), c(128,86,185), c(171,93,255))
            add(p, {0,-.14,0}, {.19,.25,.16}, c(39,33,65), "Metal", 45)
            add(p, {0,.101,0}, {.255,.27,.25}, c(77,43,134), "Glass", {0,45,45})
            add(p, {0,.101,0}, {.135,.145,.135}, c(183,107,255), "Neon", {0,45,45})
            for i = 0, 5 do
                local a = i*math.pi/3+math.pi/6
                radial(p, a, .093, -.23, .225, -.02, .054, .062, c(61,42,100), "Metal")
                radial(p, a, .225, -.02, .27, .19, .045, .05, c(92,58,145), "Metal")
                radial(p, a, .27, .19, .145, .36, .038, .045, c(155,91,224), "Metal")
                local r = .252; add(p, {math.cos(a)*r, .175, math.sin(a)*r}, {.032,.094,.035}, c(196,106,255), "Neon", {0,-math.deg(a),-14})
            end
            for _, s in ipairs({-1, 1}) do gem(p, s*.15, .38, 0, .07, c(189,113,255)) end
            add(p, {0,.41,0}, {.05,.075,.05}, c(192,121,255), "Neon", 45)
            totems.Void = p
            return swords, totems
        end)()
-- ЧАСТЬ 10 / 11
-- Продолжение LUCID-9.24-universal.lua

        local maceDefinitions = (function()
            local result = {}
            local function c(r,g,b) return Color3.fromRGB(r,g,b) end
            local function add(list, p, s, color, material, rot, shape) list[#list+1] = {p, s, color, material, rot or 0, shape} end
            local function collar(list, y, w, h, color)
                add(list, {0,y,0}, {h,w,w}, color, "Metal", {0,0,90}, "Cylinder")
            end
            local function radial(list, a, r1, y1, r2, y2, w, d, color, material)
                local r = (r1+r2)/2
                add(list, {math.cos(a)*r, (y1+y2)*.5, math.sin(a)*r}, {w, math.sqrt((r2-r1)^2+(y2-y1)^2)+.003, d}, color, material, {0,-math.deg(a), math.deg(math.atan2(-(r2-r1), y2-y1))})
            end
            local function shaft(list, metal, grip, trim, core)
                add(list, {0,-.145,0}, {.068,.57,.068}, metal, "Metal")
                add(list, {0,-.33,0}, {.084,.25,.084}, grip, "SmoothPlastic")
                collar(list, -.473, .12, .038, trim); collar(list, -.443, .098, .017, metal)
                for i = 0, 5 do collar(list, -.421+i*.039, .098, .012, trim) end
                collar(list, -.192, .134, .033, trim); collar(list, -.163, .101, .022, metal)
                collar(list, .025, .121, .046, metal); collar(list, .055, .168, .026, trim)
                for _, z in ipairs({-.039, .039}) do add(list, {0,-.061,z}, {.019,.13,.014}, core, "Neon") end
            end
            local p = {}; shaft(p, c(59,82,106), c(23,33,49), c(172,219,241), c(117,239,255))
            add(p, {0,.252,0}, {.286,.286,.286}, c(69,145,204), "Glass", 0, "Ball")
            add(p, {0,.252,0}, {.165,.165,.165}, c(124,239,255), "Neon", 0, "Ball")
            for i = 0, 7 do
                local a = i*math.pi/4
                radial(p, a, .083, .061, .17, .16, .04, .045, c(119,176,208), "Metal")
                radial(p, a, .17, .16, .187, .326, .032, .045, c(182,223,246), "Metal")
                radial(p, a, .187, .326, .069, .423, .034, .041, c(159,205,234), "Metal")
                add(p, {math.cos(a)*.201, .248, math.sin(a)*.201}, {.027,.073,.026}, c(113,244,255), "Neon", {0,-math.deg(a),-7})
            end
            collar(p, .435, .145, .028, c(198,229,248)); add(p, {0,.475,0}, {.064,.078,.064}, c(164,246,255), "Neon", {0,45,45})
            result.Astral = p
            p = {}; shaft(p, c(67,72,87), c(28,27,35), c(136,148,174), c(255,66,87))
            add(p, {0,.247,0}, {.37,.22,.25}, c(47,50,67), "Metal")
            add(p, {0,.247,0}, {.28,.27,.28}, c(70,79,98), "Metal")
            add(p, {0,.247,0}, {.19,.295,.185}, c(82,91,111), "Metal")
            for _, s in ipairs({-1, 1}) do
                add(p, {s*.207,.247,0}, {.075,.271,.286}, c(104,114,135), "Metal")
                add(p, {s*.248,.247,0}, {.027,.234,.25}, c(158,168,190), "Metal")
                add(p, {s*.265,.247,0}, {.011,.185,.195}, c(68,74,92), "Metal")
                for _, z in ipairs({-.147, .147}) do
                    add(p, {s*.161,.247,z}, {.072,.166,.017}, c(135,147,172), "Metal", s*13)
                    add(p, {s*.082,.247,z}, {.032,.185,.021}, c(243,54,78), "Neon", s*25)
                    for _, y in ipairs({.173,.323}) do add(p, {s*.216,y,z}, {.025,.025,.023}, c(194,204,219), "Metal", 45) end
                end
            end
            for _, z in ipairs({-.151, .151}) do
                add(p, {0,.247,z}, {.105,.105,.024}, c(30,34,49), "Metal", 45)
                add(p, {0,.247,z}, {.063,.063,.029}, c(255,75,96), "Neon", 45)
            end
            add(p, {0,.412,0}, {.16,.038,.19}, c(129,146,173), "Metal")
            result.Ironclad = p
            p = {}; shaft(p, c(52,87,117), c(24,43,61), c(168,217,243), c(185,249,255))
            collar(p, .092, .225, .04, c(132,193,229))
            add(p, {0,.275,0}, {.195,.35,.195}, c(134,211,247), "Glass", {0,45,0})
            add(p, {0,.275,0}, {.076,.27,.076}, c(199,251,255), "Neon", {0,45,0})
            add(p, {0,.462,0}, {.121,.121,.121}, c(205,247,255), "Glass", {0,45,45})
            for i = 0, 4 do
                local a = i*math.pi*2/5; local ca,sa = math.cos(a), math.sin(a)
                local y = .226+.018*math.sin(a*2)
                radial(p, a, .081, .064, .175, .16, .045, .061, c(172,225,250), "Metal")
                add(p, {ca*.152,y,sa*.152}, {.10,.22,.105}, c(110+i*15,204+i*8,248), "Glass", {0,-math.deg(a)+45,-24})
                add(p, {ca*.19,y+.105,sa*.19}, {.073,.073,.073}, c(198,242,255), "Glass", {0,-math.deg(a)+45,45})
                radial(p, a, .152, .14, .192, .29, .017, .024, c(172,245,255), "Neon")
            end
            result.Glacier = p
            p = {}; shaft(p, c(141,98,37), c(51,30,29), c(239,194,88), c(255,190,84))
            add(p, {0,.253,0}, {.273,.273,.273}, c(151,102,31), "Metal", 0, "Ball")
            collar(p, .119, .19, .04, c(229,178,65)); collar(p, .39, .17, .033, c(244,200,94))
            for i = 0, 7 do
                local a = i*math.pi/4; local ca,sa = math.cos(a), math.sin(a)
                radial(p, a, .085, .109, .183, .196, .059, .055, c(221,168,55), "Metal")
                radial(p, a, .183, .196, .185, .304, .083, .047, c(241,195,77), "Metal")
                radial(p, a, .185, .304, .085, .398, .053, .046, c(252,212,105), "Metal")
                add(p, {ca*.216,.252,sa*.216}, {.036,.104,.041}, c(255,227,144), "Metal", {0,-math.deg(a),0})
                add(p, {ca*.211,.252,sa*.211}, {.051,.051,.051}, c(192,39,73), "Glass", {0,-math.deg(a),45})
            end
            collar(p, .433, .12, .027, c(229,177,73)); add(p, {0,.475,0}, {.081,.084,.081}, c(233,70,111), "Glass", {0,45,45})
            result.Regal = p
            return result
        end)()

        local appleDefinitions, pearlDefinitions = (function()
            local apples, pearls = {}, {}
            local rgb = Color3.fromRGB
            local palettes = {
                Astral = {rgb(181,133,57), rgb(255,215,119), rgb(101,162,200), rgb(128,244,255), rgb(35,91,117), rgb(86,181,212)},
                Ironclad = {rgb(151,103,42), rgb(224,176,77), rgb(115,127,150), rgb(255,73,91), rgb(49,54,69), rgb(86,102,124)},
                Glacier = {rgb(178,140,75), rgb(255,229,156), rgb(172,223,250), rgb(200,249,255), rgb(51,105,145), rgb(125,217,248)},
                Regal = {rgb(179,111,31), rgb(255,218,101), rgb(239,185,69), rgb(229,52,94), rgb(109,62,47), rgb(198,46,87)},
                Void = {rgb(135,99,54), rgb(226,177,106), rgb(87,68,127), rgb(194,111,255), rgb(42,27,73), rgb(114,65,161)},
            }
            local function add(list, p, s, color, material, rot, shape)
                list[#list+1] = {p, s, color, material, rot or 0, shape}
            end
            local function radial(list, a, r1, y1, r2, y2, w, d, color, material)
                local r = (r1+r2)*.5
                add(list, {math.cos(a)*r, (y1+y2)*.5, math.sin(a)*r},
                    {w, math.sqrt((r2-r1)^2+(y2-y1)^2)+.004, d}, color, material,
                    {0,-math.deg(a), math.deg(math.atan2(-(r2-r1), y2-y1))})
            end
            local function ring(list, r, y, n, w, h, color, material)
                local length = 2*r*math.sin(math.pi/n)+.005
                for i = 0, n-1 do
                    local a = (i+.5)*math.pi*2/n
                    local radius = r*math.cos(math.pi/n)
                    add(list, {math.cos(a)*radius, y, math.sin(a)*radius}, {w, h, length},
                        color, material, {0,-math.deg(a),0})
                end
            end
            for theme, p in pairs(palettes) do
                local base, gold, metal, glow, dark, glass = table.unpack(p)
                local a = {}
                add(a, {0,-.045,0}, {.60,.66,.60}, base, "Metal", 0, "Ball")
                for i = 0, 7 do
                    local angle = i*math.pi/4
                    local x, z = math.cos(angle), math.sin(angle)
                    add(a, {x*.125,-.025,z*.125}, {.44,.59,.44}, base:Lerp(gold, i%2==0 and .63 or .37), "Metal", 0, "Ball")
                    add(a, {x*.148,.175,z*.148}, {.31,.27,.31}, gold, "Metal", 0, "Ball")
                    radial(a, angle, .315, -.15, .332, .075, .025, .023, metal, "Metal")
                    radial(a, angle, .332, .075, .246, .226, .018, .018, gold, "Metal")
                    if i%2==0 then add(a, {x*.344,.04,z*.344}, {.04,.055,.04}, glow, "Glass", {0,-math.deg(angle),45}) end
                end
                add(a, {0,.253,0}, {.085,.205,.205}, dark, "Metal", {0,0,90}, "Cylinder")
                add(a, {0,.29,0}, {.027,.13,.13}, metal, "Metal", {0,0,90}, "Cylinder")
                add(a, {-.025,.36,0}, {.065,.16,.065}, dark, "Metal", {0,0,-12})
                add(a, {-.031,.44,0}, {.035,.075,.075}, gold, "Metal", {0,0,78}, "Cylinder")
                add(a, {.113,.354,.012}, {.21,.046,.09}, metal, "Metal", {0,-10,26}, "Ball")
                add(a, {.175,.396,.014}, {.14,.026,.067}, glow, "Glass", {0,-10,26}, "Ball")
                add(a, {.111,.356,.013}, {.17,.012,.02}, gold, "Metal", {0,-10,26})
                apples[theme] = a

                local e = {}
                add(e, {0,0,0}, {.67,.67,.67}, glass, "Glass", 0, "Ball")
                add(e, {0,0,0}, {.43,.43,.43}, dark, "SmoothPlastic", 0, "Ball")
                add(e, {0,0,0}, {.29,.29,.29}, glow, "Neon", 0, "Ball")
                ring(e, .365, 0, 12, .028, .052, metal, "Metal")
                ring(e, .371, .038, 12, .013, .012, gold, "Metal")
                for i = 0, 5 do
                    local angle = i*math.pi/3
                    local x, z = math.cos(angle), math.sin(angle)
                    radial(e, angle, .145, -.31, .318, -.145, .048, .045, metal, "Metal")
                    radial(e, angle, .318, .145, .145, .31, .048, .045, metal, "Metal")
                    add(e, {x*.372, 0, z*.372}, {.055,.084,.055}, dark, "Metal", {0,-math.deg(angle),0})
                    add(e, {x*.402, 0, z*.402}, {.046,.043,.046}, glow, "Neon", {0,-math.deg(angle),45})
                end
                for _, side in ipairs({-1, 1}) do
                    add(e, {0, side*.318, 0}, {.065,.20,.20}, metal, "Metal", {0,0,90}, "Cylinder")
                    add(e, {0, side*.36, 0}, {.025,.15,.15}, gold, "Metal", {0,0,90}, "Cylinder")
                    add(e, {0, side*.39, 0}, {.08,.08,.08}, glow, "Glass", {0,45,45})
                end
                pearls[theme] = e
            end
            return apples, pearls
        end)()

        local function rememberProperty(object, key, value)
            local state = appearanceSaved[object]
            if not state then state = {}; appearanceSaved[object] = state end
            if state[key] == nil then state[key] = object[key] end
            object[key] = value
        end
        local function restoreAppearance()
            for object, state in pairs(appearanceSaved) do
                if object.Parent then
                    for key, value in pairs(state) do pcall(function() object[key] = value end) end
                end
            end
            table.clear(appearanceSaved)
        end
        local function clearSkin(state)
            if state.model then state.model:Destroy() end
            state.model, state.style, state.camera, state.source, state.anchor, state.kind = nil, nil, nil, nil, nil, nil
            state.up, state.back = nil, nil
            table.clear(state.pieces)
        end
        local function clearGlint()
            if glint then glint:Destroy(); glint = nil end
        end
        local function clearCosmetics()
            restoreAppearance()
            for _, state in pairs(skins) do clearSkin(state) end
            clearGlint()
        end
        local function buildSkin(state, camera, style, source, definition, kind)
            clearSkin(state)
            local name = ({mace="LucidOriginalMace", sword="LucidOriginalSword", totem="LucidOriginalTotem",
                apple="LucidOriginalApple", pearl="LucidOriginalPearl"})[kind]
            state.model = make("Model", camera, {Name = name})
            state.style, state.camera, state.source, state.kind = style, camera, source, kind
            for _, def in ipairs(definition) do
                local part = make("Part", state.model, {Name = "CosmeticDetail", Anchored = true, CanCollide = false,
                    CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material[def[4]],
                    Color = def[3], Size = Vector3.new(.01,.01,.01), Shape = Enum.PartType[def[6] or "Block"],
                    Transparency = def[4] == "Glass" and .22 or 0})
                local x, y, z = 0, 0, 0
                if type(def[5]) == "table" then x, y, z = table.unpack(def[5]) else z = def[5] or 0 end
                state.pieces[#state.pieces+1] = {part = part, offset = Vector3.new(table.unpack(def[1])),
                    size = Vector3.new(table.unpack(def[2])), rotation = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z)),
                    baseColor = def[3]}
            end
        end
-- ЧАСТЬ 11 / 11
-- Продолжение LUCID-9.24-universal.lua

        local function heldItemFrame(state, parts, camera)
            local anchor = state.anchor
            if not anchor or not anchor.Parent or not table.find(parts, anchor) then
                local best = -1
                for _, part in ipairs(parts) do
                    local score = part.Size.X + part.Size.Y + part.Size.Z
                    if score > best then anchor, best = part, score end
                end
                state.anchor = anchor; state.up, state.back = nil, nil
            end
            if not anchor then return end
            local minimum, maximum = nil, nil
            for _, part in ipairs(parts) do
                local cf = anchor.CFrame:ToObjectSpace(part.CFrame)
                local half = part.Size/2
                local extent = cf.XVector:Abs()*half.X + cf.YVector:Abs()*half.Y + cf.ZVector:Abs()*half.Z
                local lo, hi = cf.Position - extent, cf.Position + extent
                minimum = minimum and minimum:Min(lo) or lo
                maximum = maximum and maximum:Max(hi) or hi
            end
            if not minimum then return end
            local span = maximum - minimum
            if not state.up then
                local axes = {{v=Vector3.new(1,0,0), size=span.X}, {v=Vector3.new(0,1,0), size=span.Y}, {v=Vector3.new(0,0,1), size=span.Z}}
                table.sort(axes, function(a, b) return a.size > b.size end)
                local desired = anchor.CFrame:VectorToObjectSpace(camera.CFrame.UpVector - camera.CFrame.RightVector*.55)
                if state.kind == "totem" or state.kind == "apple" or state.kind == "pearl" then
                    desired = anchor.CFrame:VectorToObjectSpace(camera.CFrame.UpVector)
                    local a, b = axes[1].v, axes[2].v
                    state.up = math.abs(a:Dot(desired)) >= math.abs(b:Dot(desired)) and a or b
                    state.up = state.up * (state.up:Dot(desired) >= 0 and 1 or -1)
                else
                    local function signed(axis) return axis * (axis:Dot(desired) >= 0 and 1 or -1) end
                    state.up = signed(axes[1].v)
                    if axes[2].size > axes[1].size*.60 then state.up = (state.up + signed(axes[2].v)).Unit end
                end
                state.back = axes[3].v
                if anchor.CFrame:VectorToWorldSpace(state.back):Dot(camera.CFrame.LookVector) > 0 then state.back = -state.back end
            end
            local right = state.up:Cross(state.back).Unit
            local length = math.clamp(state.up:Abs():Dot(span)*.88, .08, 6)
            return anchor.CFrame * CFrame.fromMatrix((minimum+maximum)/2, right, state.up, state.back), length
        end

        local function glintColor(now)
            local speed = settings.glintSpeed == "Slow" and .55 or settings.glintSpeed == "Fast" and 2 or 1
            local color = colors[settings.glintColor]
            if settings.glintColor == "Rainbow" then color = Color3.fromHSV((now*speed*.18)%1, .76, 1)
            elseif settings.glintColor == "Aurora" then color = Color3.fromRGB(62,240,194):Lerp(Color3.fromRGB(129,109,255), .5+.5*math.sin(now*speed*1.7))
            elseif settings.glintColor == "Sunset" then color = Color3.fromRGB(255,171,68):Lerp(Color3.fromRGB(238,85,155), .5+.5*math.sin(now*speed*1.7)) end
            return color, speed
        end

        local function getOffhandModel(vm, main, info, camera, kind)
            if not info or (kind ~= "totem" and kind ~= "apple" and kind ~= "pearl") then return nil end
            local function eligible(model)
                return typeof(model) == "Instance" and (model:IsA("Model") or model:IsA("BasePart"))
                    and model:IsDescendantOf(vm) and model ~= main
                    and (not main or (not main:IsDescendantOf(model) and not model:IsDescendantOf(main)))
                    and model.Name ~= "Arm" and model.Name ~= "LeftArm"
                    and not model:FindFirstChild("Arm", true) and not model:FindFirstChild("LeftArm", true)
                    and #gatherParts(model) > 0
            end
            if M.Viewmodel.getShownItemModel then
                local ok, shown = pcall(M.Viewmodel.getShownItemModel, "offhand")
                if ok and type(shown) == "table" and eligible(shown.model) and (main or kind == "totem") then
                    return shown.model
                end
            end
            local exact, unique, count = nil, nil, 0
            for _, group in ipairs(vm:GetChildren()) do
                if eligible(group) then
                    local name = string.lower(group.Name)
                    local normalized = name:gsub("[^%w]", "")
                    local matched = (kind == "totem" and name:find("totem", 1, true) ~= nil)
                        or (kind == "apple" and (normalized == "goldenapple" or normalized == "enchantedgoldenapple"))
                        or (kind == "pearl" and normalized == "enderpearl")
                    if not matched and type(info.heldModel) == "string" and info.heldModel ~= "" then
                        matched = name == string.lower(info.heldModel)
                        if not matched then matched = group:FindFirstChild(info.heldModel, true) ~= nil end
                    end
                    if matched then
                        if exact then return nil end
                        exact = group
                    end
                    if main then unique = group; count = count + 1
                    elseif not M.Inventory.getSelectedItemInfo() then
                        local parts = gatherParts(group)
                        local x = 0
                        for _, part in ipairs(parts) do x = x + camera.CFrame:PointToObjectSpace(part.Position).X end
                        if x/#parts < 0 then unique = group; count = count + 1 end
                    end
                end
            end
            return exact or (kind == "totem" and count == 1 and unique or nil)
        end

        local function renderSkin(state, source, info, camera, color, speed, now, kind)
            if not source or not info then clearSkin(state); return false, nil, {} end
            local parts = gatherParts(source)
            if #parts == 0 then clearSkin(state); return false, nil, parts end
            local style, definition
            if kind == "mace" then style = settings.maceSkin; definition = maceDefinitions[style]
            elseif kind == "sword" then style = settings.swordSkin; definition = skinDefinitions[style]
            elseif kind == "totem" then style = settings.totemSkin; definition = totemDefinitions[style]
            elseif kind == "apple" then style = settings.appleSkin; definition = appleDefinitions[style]
            elseif kind == "pearl" then style = settings.pearlSkin; definition = pearlDefinitions[style] end
            if not definition then clearSkin(state); return false, source, parts end
            if not state.model or state.style ~= style or state.kind ~= kind or state.camera ~= camera or state.source ~= source then
                buildSkin(state, camera, style, source, definition, kind)
            end
            local cf, length = heldItemFrame(state, parts, camera)
            if not cf then clearSkin(state); return false, source, parts end
            local pulse = color and (.08+.20*(.5+.5*math.sin(now*speed*3))) or 0
            for _, p in ipairs(state.pieces) do
                p.part.Size = p.size * length
                p.part.CFrame = cf * CFrame.new(p.offset * length) * p.rotation
                p.part.Color = color and p.baseColor:Lerp(color, pulse) or p.baseColor
            end
            for _, part in ipairs(parts) do rememberProperty(part, "LocalTransparencyModifier", 1) end
            for _, child in ipairs(source:GetDescendants()) do
                if child:IsA("SurfaceGui") then rememberProperty(child, "Enabled", false)
                elseif child:IsA("Decal") or child:IsA("Texture") then rememberProperty(child, "Transparency", 1) end
            end
            return true, state.model, parts
        end

        local function drawCosmetics(main, camera, vm)
            local info = M.Inventory.getSelectedItemInfo()
            local now = time()
            local color, speed = glintColor(now)
            local mainId
            if settings.appleSkin ~= "Default" or settings.pearlSkin ~= "Default" then
                if type(M.Inventory.getSelectedStack) == "function" then
                    local ok, stack = pcall(M.Inventory.getSelectedStack)
                    if ok and type(stack) == "table" then mainId = stack.itemId end
                end
            end
            local kind = utility.cosmeticKind(info, mainId)
            local custom, target, parts = renderSkin(skins.Main, main, info, camera, color, speed, now, kind)
            local offInfo, offModel, offKind
            if (settings.totemSkin ~= "Default" or settings.appleSkin ~= "Default" or settings.pearlSkin ~= "Default")
                and M.Items and M.Inventory.getOffhandStack_5 then
                local stack = M.Inventory.getOffhandStack_5()
                offInfo = stack and M.Items[stack.itemId]
                offKind = utility.cosmeticKind(offInfo, stack and stack.itemId)
                if (offKind == "totem" and settings.totemSkin ~= "Default")
                    or (offKind == "apple" and settings.appleSkin ~= "Default")
                    or (offKind == "pearl" and settings.pearlSkin ~= "Default") then
                    offModel = getOffhandModel(vm, main, offInfo, camera, offKind)
                end
            end
            renderSkin(skins.Offhand, offModel, offInfo, camera, color, speed, now, offKind)
            local enchanted = info and (info.hasGlint == true or (type(info.enchantmentLookup) == "table" and next(info.enchantmentLookup) ~= nil))
            if target and color and (custom or enchanted) then
                if not glint or glint.Parent ~= camera then
                    clearGlint()
                    glint = make("Highlight", camera, {Name = "LucidCustomGlint", DepthMode = Enum.HighlightDepthMode.Occluded})
                end
                local pulse = .5+.5*math.sin(now*speed*3)
                glint.Adornee = target; glint.FillColor = color; glint.OutlineColor = color
                glint.FillTransparency = .82-.13*pulse; glint.OutlineTransparency = .85-.17*pulse
                if not custom then
                    for _, part in ipairs(parts) do rememberProperty(part, "Color", part.Color:Lerp(color, .1+.13*pulse)) end
                    for _, child in ipairs(main:GetDescendants()) do
                        if child:IsA("Decal") or child:IsA("Texture") then rememberProperty(child, "Color3", child.Color3:Lerp(color, .1+.13*pulse)) end
                    end
                end
            else clearGlint() end
        end

        restoreCosmeticAppearance = restoreAppearance

        local function determineHand(group, parts, main, cameraCF)
            if group.Name == "Arm" then return "Main" end
            if group.Name == "LeftArm" then return "Offhand" end
            if main and (group == main or main:IsDescendantOf(group) or group:IsDescendantOf(main)) then
                groupHand[group] = "Main"
                return "Main"
            end
            if main then groupHand[group] = "Offhand"; return "Offhand" end
            local cached = groupHand[group]
            if cached then return cached end
            local x = 0
            for _, part in ipairs(parts) do x += cameraCF:PointToObjectSpace(part.Position).X end
            local side = x/#parts < 0 and "Offhand" or "Main"
            groupHand[group] = side
            return side
        end

        local function transformFor(side)
            local state = settings[side]
            local offset = Vector3.new(state.x, state.y, state.z)
            local rotation = CFrame.Angles(math.rad(state.pitch), math.rad(state.yaw), math.rad(state.roll))
            local active = offset ~= Vector3.zero or state.size ~= 1 or state.pitch ~= 0 or state.yaw ~= 0 or state.roll ~= 0
            return active, offset, rotation, state.size
        end

        local function render()
            if not vmPage.Visible or not menuOpen then
                local mainActive = transformFor("Main")
                local offActive = transformFor("Offhand")
                if not mainActive and not offActive and settings.swordSkin == "Default" and settings.maceSkin == "Default"
                    and settings.totemSkin == "Default" and settings.appleSkin == "Default" and settings.pearlSkin == "Default"
                    and settings.glintColor == "Off" then
                    clearCosmetics(); return
                end
            end
            local camera = workspace.CurrentCamera
            if not camera then clearCosmetics(); return end
            local vm = camera:FindFirstChild("Viewmodel")
            if not vm then
                vmStatus.Text = "Viewmodel not visible"
                clearCosmetics(); return
            end
            local main = M.Camera.getSpectatedPlayer and M.Camera.getSpectatedPlayer()
            if main then clearCosmetics(); return end
            main = getMainModel()
            if main and not main:IsDescendantOf(vm) then main = nil end
            local cameraCF = camera.CFrame
            local groups = {Main = {}, Offhand = {}}
            for _, group in ipairs(vm:GetChildren()) do
                local parts = gatherParts(group)
                if #parts > 0 then
                    local side = determineHand(group, parts, main, cameraCF)
                    for _, part in ipairs(parts) do table.insert(groups[side], part) end
                end
            end
            if not previewRequest then
                vmStatus.Text = string.format("Main: %d  /  Offhand: %d pieces", #groups.Main, #groups.Offhand)
            end
            for side, parts in pairs(groups) do
                local active, offset, rotation, scale = transformFor(side)
                if not active or #parts == 0 then continue end
                local cframes = {}
                local pivot = Vector3.zero
                for i, part in ipairs(parts) do
                    local cf = cameraCF:ToObjectSpace(part.CFrame)
                    cframes[i] = cf
                    pivot += cf.Position
                end
                pivot /= #parts
                local newPivot = cameraCF * CFrame.new(pivot + offset) * rotation
                for i, part in ipairs(parts) do
                    local state = {cframe = part.CFrame}
                    savedParts[part] = state
                    if scale ~= 1 then
                        state.size = part.Size
                        local mesh = part:FindFirstChildOfClass("SpecialMesh")
                        if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
                            state.mesh, state.meshScale = mesh, mesh.Scale
                            mesh.Scale = state.meshScale * scale
                        end
                        part.Size = state.size * scale
                    end
                    local cf = cframes[i]
                    part.CFrame = newPivot * (cf.Rotation + (cf.Position - pivot) * scale)
                end
            end
            drawCosmetics(main, camera, vm)
        end

        RunService:BindToRenderStep(RESTORE_STEP, Enum.RenderPriority.Camera.Value - 2, restore)
        RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Last.Value + 1, function()
            local ok, err = pcall(render)
            if not ok then
                restore()
                clearCosmetics()
                vmStatus.Text = "Viewmodel error: see console"
                if not warned then warned = true; warn("[LUCID ViewModel]", err) end
            else warned = false end
        end)
        gui.Destroying:Connect(function()
            RunService:UnbindFromRenderStep(RESTORE_STEP)
            RunService:UnbindFromRenderStep(RENDER_STEP)
            restore()
            clearCosmetics()
        end)
    end
    initCosmeticViewmodel()
end

-- Дальнейшие блоки: Target ESP (ribbon, renderScan), Target HUD loop, Ambient particles,
-- Dummy markers, Placement effect, Jump particles, Water style, Ambient glow,
-- Block outline, Aurora sky, World palette, Impact effects, Configs, финал.
-- Склеиваешь части 1–11 в один файл и получаешь полный LUCID-9.24-universal.lua.
