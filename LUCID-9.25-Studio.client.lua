-- LUCID-9.24-universal.lua
-- SWILL rewrite: no "dummy-only" restrictions.
-- Targets: dummy, bot (NPC), player.
-- Part 1 of 2. Concatenate with Part 2.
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
        {"Aim assist", {"Aim range"}, "Visible targets (dummy / bot / player). Search distance in blocks."},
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
-- PART 2
-- LUCID-9.24-universal.lua (continued)
-- Targets: dummy, bot (NPC), player.

-- ============================================================
-- Target HUD
-- ============================================================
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

-- ============================================================
-- Blur + menu
-- ============================================================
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

-- ============================================================
-- Mobile layout editing
-- ============================================================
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

-- ============================================================
-- Window drag
-- ============================================================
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

-- ============================================================
-- Responsive layout
-- ============================================================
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

-- ============================================================
-- Combat Check panel
-- ============================================================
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

-- ============================================================
-- FPS overlay
-- ============================================================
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

-- ============================================================
-- Weather / shaders / sky / fog
-- ============================================================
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

-- ============================================================
-- Module loading
-- ============================================================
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

-- ============================================================
-- SWILL UNIVERSAL TARGET LAYER
-- ============================================================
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

-- ============================================================
-- Cosmetic bindings
-- ============================================================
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

-- ============================================================
-- Combat Check probe (universal)
-- ============================================================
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

-- ============================================================
-- AirStuck (universal)
-- ============================================================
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
        if targeted and utility.isValidTarget(targeted) and finiteVector(hit) then
            return true
        end

        if type(M.Entities.getEntityViewList_5) ~= "function" then return false, "No list" end
        local ok, entities = pcall(M.Entities.getEntityViewList_5)
        if not ok or type(entities) ~= "table" then return false, "List error" end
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

-- ============================================================
-- Scene effects (wet ground, footprints, butterflies, constellations)
-- ============================================================
do
    local function effect(key, update, clear)
        local active, warned = false, false
        local conn = RunService.RenderStepped:Connect(function(dt)
            local on = settings[key] or (key == "wetGround" and appliedWeather == "Heavy Rain" and settings.rainPuddles == "Auto")
            if not on then
                if active then clear(); active = false end
                return
            end
            active = true
            local ok, err = pcall(update, dt)
            if ok then warned = false
            else
                clear()
                if not warned then
                    warn("[LUCID " .. key .. "]", err)
                    visualStatus.Text = key .. ": " .. tostring(err)
                    visualStatus.TextColor3 = palette.error
                    warned = true
                end
            end
        end)
        gui.Destroying:Connect(function() conn:Disconnect(); clear() end)
    end

    local function scene()
        local camera = workspace.CurrentCamera
        local b = M.Config.studsPerBlock
        if not camera or type(b) ~= "number" or not (b > 0 and b < math.huge) or not M.Physics.isWorldLoaded()
            or M.Camera.isViewDetached() then return end
        return camera, b
    end

    local function part(parent, name, material, shape)
        return make("Part", parent, {Name = name, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
            CastShadow = false, Material = material or Enum.Material.Neon, Shape = shape or Enum.PartType.Block,
            Size = Vector3.new(.04,.04,.04), Transparency = 1})
    end

    local function filter(camera)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local omit = {camera}
        local character = Players.LocalPlayer.Character
        if character then table.insert(omit, character) end
        params.FilterDescendantsInstances = omit
        params.IgnoreWater = false
        return params
    end

    local down = Vector3.new(0,-1,0)
    local function floorAt(start, depth, b, params)
        local hit = workspace:Raycast(start, down * depth, params)
        local p, n, obj
        if hit then
            if hit.Material == Enum.Material.Water then return end
            p, n, obj = hit.Position, hit.Normal, hit.Instance
        elseif type(M.Physics.raycastBlocks) == "function" then
            local ok, r = pcall(M.Physics.raycastBlocks, start / b, down, depth / b)
            if ok and r and typeof(r.position) == "Vector3" then p, n, obj = r.position * b, r.normal, r.part end
        end
        if not obj or not obj.Parent or typeof(n) ~= "Vector3" or n.Y < .985 or not p
            or not ((start - p).Magnitude <= depth + .025 * b) then return end
        if obj:IsA("Terrain") then return p, Color3.fromRGB(90,109,121), obj end
        if not obj:IsA("BasePart") or obj.Transparency >= .97 or obj.Material == Enum.Material.Water
            or obj:FindFirstAncestorOfClass("Accessory") then return end
        local model = obj:FindFirstAncestorOfClass("Model")
        if model and model:FindFirstChildOfClass("Humanoid") then return end
        if M.Blocks and type(M.Blocks.getBlockInfo) == "function" then
            local ok, info = pcall(M.Blocks.getBlockInfo, obj)
            if ok and type(info) == "table" and info.fluid then return end
        end
        return p, obj.Color, obj
    end

    do
        local folder
        local patches, offsets = {}, {}
        local function status(text)
            if utility.wetInfo and utility.wetInfo.Text ~= text then utility.wetInfo.Text = text end
        end
        local elapsed, refresh, lastCell, lastCamera, lastDensity = 0, 0, nil, nil, nil
        local function clear()
            if folder then folder:Destroy(); folder = nil end
            table.clear(patches)
            status("Glossy puddles on terrain")
            elapsed, refresh, lastCell, lastCamera, lastDensity = 0, 0, nil, nil, nil
        end
        for x = -5, 5 do
            for z = -5, 5 do
                local d = x * x + z * z
                if d <= 26 then table.insert(offsets, {x = x, z = z, d = d}) end
            end
        end
        table.sort(offsets, function(a, b) return a.d < b.d end)
        local function oval(name)
            return part(folder, name, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
        end
        local function sample(camera, b)
            local eye = camera.CFrame.Position
            local origin = eye - Vector3.new(0, b * 1.5, 0)
            local ok, pos = pcall(M.Movement.getPosition)
            if ok and typeof(pos) == "Vector3" and (pos * b - eye).Magnitude < 8 * b then origin = pos * b end
            local grid = M.Config.building and M.Config.building.gridOffset
            if typeof(grid) ~= "Vector3" then grid = Vector3.zero end
            local cell = (origin - grid) / b
            local cx, cz = math.floor(cell.X), math.floor(cell.Z)
            local density = settings.wetDensity
            local key = cx .. "/" .. cz .. "/" .. math.floor(cell.Y)
            if refresh > 0 and (lastCell == key or refresh > .52) and lastDensity == density and lastCamera == camera then return end
            lastDensity, lastCell, lastCamera = density, key, camera
            refresh = .75
            local params = filter(camera)
            local limit = density == "Dense" and 24 or density == "Light" and 8 or 16
            local count, casts = 0, 0
            local threshold = density == "Dense" and .76 or density == "Light" and .28 or .51
            for _, off in ipairs(offsets) do
                if count >= limit or casts >= 42 then break end
                local x, z = cx + off.x, cz + off.z
                local seed = math.sin(x * 12.9898 + z * 78.233) * 43758.5453 % 1
                if seed < threshold or off.d <= 1 then
                    local v = seed * 97 % 1
                    local start = Vector3.new(grid.X + (x + .5 + (v - .5) * .12) * b, origin.Y + 1.12 * b,
                        grid.Z + (z + .5 + (seed - .5) * .12) * b)
                    casts += 1
                    local p, color, obj = floorAt(start, 4.7 * b, b, params)
                    if p then
                        local r = b * (.27 + .12 * v)
                        if obj:IsA("BasePart") and not obj:IsA("Terrain") then
                            local q = obj.CFrame:PointToObjectSpace(p)
                            if obj.CFrame.UpVector.Y > .99 then
                                r = math.min(r, obj.Size.X * .5 - math.abs(q.X) - .01, obj.Size.Z * .5 - math.abs(q.Z) - .01)
                            end
                        end
                        if r > .09 * b then
                            count += 1
                            if not folder then folder = make("Folder", workspace, {Name = "LucidWetGround"}) end
                            local rec = patches[count]
                            if not rec then
                                rec = {base = oval("Pool"), lobe = oval("Inlet"), shine = oval("SkyReflect"), ripple = oval("Raindrop")}
                                patches[count] = rec
                            end
                            rec.point, rec.r, rec.seed, rec.color, rec.obj = p, r, v, color, obj
                        end
                    end
                end
            end
            for i = #patches, count + 1, -1 do
                local rec = table.remove(patches)
                rec.base:Destroy(); rec.lobe:Destroy(); rec.shine:Destroy(); rec.ripple:Destroy()
            end
        end
        local flat = CFrame.Angles(0,0,math.pi / 2)
        local function disk(o, cf, w, h, c, t, a)
            o.CFrame = cf * flat; o.Size = Vector3.new(.012, w, h); o.Color = c
            o.Transparency = t; o.Reflectance = a
        end
        local function update(dt)
            local camera, b = scene()
            if not camera then
                if lastCamera then clear() end
                status("Waiting for world")
                return
            end
            elapsed += dt; refresh -= dt
            if elapsed < 1 / 20 and lastCamera == camera then return end
            elapsed = 0
            sample(camera, b)
            if #patches == 0 then status("No flat surface nearby")
            else status((settings.wetGround and "Puddles: " or "Rain auto: ") .. #patches) end
            local t = time()
            local dark = settings.wetShine == "Dark"
            local shine = settings.wetShine == "Mirror" and .49 or dark and .14 or .29
            local sky = appliedWeather == "Heavy Rain" and Color3.fromRGB(157,192,223) or Color3.fromRGB(184,221,243)
            for _, rec in ipairs(patches) do
                if not rec.obj.Parent then
                    rec.base.Transparency = 1; rec.lobe.Transparency = 1; rec.shine.Transparency = 1; rec.ripple.Transparency = 1
                    refresh = 0
                else
                    local r, v = rec.r, rec.seed
                    local cf = CFrame.new(rec.point + Vector3.new(0, .019, 0)) * CFrame.Angles(0, v * 6.28, 0)
                    local c = rec.color:Lerp(Color3.fromRGB(24,46,71), dark and .82 or .62)
                    local pulse = .5 + .5 * math.sin(t * 1.6 + v * 12)
                    disk(rec.base, cf, r * 2, r * (1.11 + .42 * v), c, .23, shine)
                    disk(rec.lobe, cf * CFrame.new(-r * .31, .003, r * .31) * CFrame.Angles(0, .46, 0), r * 1.27, r * .87, c, .24, shine)
                    disk(rec.shine, cf * CFrame.new(r * .16, .011, -r * .27), r * (.78 + .22 * pulse), r * .112, sky, .62 + .13 * pulse, shine)
                    if appliedWeather == "Heavy Rain" then
                        local f = (t * 1.42 + v * 9) % 1
                        local w = (.05 + .71 * f) * r
                        disk(rec.ripple, cf * CFrame.new(-r * .17, .018, r * .13), w, w, sky, .56 + .44 * f, 0)
                    else rec.ripple.Transparency = 1 end
                end
            end
        end
        effect("wetGround", update, clear)
    end

    do
        local folder, last, side, travel
        local marks = {}
        local function clear()
            if folder then folder:Destroy(); folder = nil end
            table.clear(marks)
            last, side, travel = nil, 1, 0
        end
        clear()
        local function update(dt)
            local camera, b = scene()
            if not camera or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then clear(); return end
            local pos = M.Movement.getPosition()
            if typeof(pos) ~= "Vector3" or not (pos.Magnitude < math.huge) then clear(); return end
            local delta = last and pos - last
            if delta and delta.Magnitude > 6 then clear(); delta = nil end
            last = pos
            local now = time()
            if delta and M.Movement.isOnGround() then
                local flat = Vector3.new(delta.X, 0, delta.Z)
                travel += flat.Magnitude
                if travel >= .56 and flat.Magnitude > .001 then
                    travel = travel % .56
                    local dir = flat.Unit
                    local lateral = Vector3.new(-dir.Z, 0, dir.X) * (.115 * side)
                    local point, _, surface = floorAt((pos + lateral + Vector3.new(0, .42, 0)) * b, b * .84, b, filter(camera))
                    if point then
                        if not folder then folder = make("Folder", workspace, {Name = "LucidFootprints"}) end
                        local cf = CFrame.lookAt(point + Vector3.new(0, .021, 0), point + Vector3.new(0, .021, 0) + dir) * CFrame.Angles(0, .095 * side, 0)
                        local m = #marks >= 18 and table.remove(marks, 1) or {part(folder, "Toe"), part(folder, "Heel")}
                        m[1].CFrame = cf * CFrame.new(0, 0, -.049 * b); m[1].Size = Vector3.new(.122 * b, .013, .142 * b)
                        m[2].CFrame = cf * CFrame.new(0, 0, .089 * b); m[2].Size = Vector3.new(.103 * b, .013, .078 * b)
                        m.life = settings.printLife == "Short" and .9 or settings.printLife == "Long" and 3.8 or 2
                        m.start, m.surface = now, surface
                        table.insert(marks, m); side = -side
                    end
                end
            else travel = 0 end
            for i = #marks, 1, -1 do
                local m = marks[i]
                local f = (now - m.start) / m.life
                if f >= 1 or not m.surface.Parent then
                    m[1]:Destroy(); m[2]:Destroy(); table.remove(marks, i)
                else
                    local color = utility.visualColor(settings.printColor, m.start)
                    for j = 1, 2 do m[j].Color = color; m[j].Transparency = .24 + .76 * f * f end
                end
            end
        end
        effect("footprints", update, clear)
    end

    do
        local folder, previous, elapsed
        local swarm = {}
        local colors = {Iris = {Color3.fromRGB(179,135,255), Color3.fromRGB(119,217,255)},
            Lagoon = {Color3.fromRGB(65,246,201), Color3.fromRGB(34,144,220)},
            Monarch = {Color3.fromRGB(255,157,49), Color3.fromRGB(255,218,101)},
            Sakura = {Color3.fromRGB(255,141,197), Color3.fromRGB(255,211,228)}}
        local function clear()
            if folder then folder:Destroy(); folder = nil end
            folder, previous, elapsed = nil, nil, 0
            table.clear(swarm)
        end
        clear()
        local function update(dt)
            local camera, b = scene()
            if not camera then clear(); return end
            elapsed += dt
            if elapsed < 1 / 30 then return end
            elapsed = 0
            local eye = camera.CFrame.Position
            local n = settings.swarmSize == "Light" and 4 or settings.swarmSize == "Dense" and 12 or 8
            if n ~= #swarm or (previous and (eye - previous).Magnitude > 12 * b) then clear() end
            previous = eye
            if not folder then folder = make("Folder", workspace, {Name = "LucidButterflies"}) end
            local t = time()
            local pair = colors[settings.wingColor]
            for i = 1, n do
                local fly = swarm[i]
                if not fly then
                    fly = {body = part(folder, "Body", Enum.Material.SmoothPlastic)}
                    for k = 1, 4 do fly[k] = part(folder, "Wing", Enum.Material.Neon) end
                    swarm[i] = fly
                end
                if not fly.home or (fly.home - eye).Magnitude > 8 * b then
                    local a = i * 2.4 + t * .16
                    fly.home = eye + Vector3.new(math.cos(a) * (2 + i % 4), i % 5 * .43 - .67, math.sin(a) * (2 + i % 4)) * b
                end
                local a = t * (.61 + .061 * i) + i * 2.1
                local pos = fly.home + Vector3.new(math.sin(a) * 1.16, .41 * math.sin(a * 1.7), math.cos(a) * 1.16) * b
                local cf = CFrame.new(pos) * CFrame.Angles(.19 * math.cos(a * 1.7), a - math.pi * .5, .17 * math.sin(a))
                local opacity = math.clamp(((pos - eye).Magnitude / b - .55) * 1.9, 0, 1)
                fly.body.Size = Vector3.new(.026, .028, .159) * b; fly.body.CFrame = cf
                fly.body.Color = palette.glass; fly.body.Transparency = 1 - opacity
                for k = 1, 4 do
                    local sign = k <= 2 and -1 or 1
                    local fore = k % 2 == 1
                    local hinge = cf * CFrame.Angles(0, 0, sign * (.44 + .79 * math.sin(t * 17 + i * 3)))
                    local wing = fly[k]
                    wing.CFrame = hinge * CFrame.new(Vector3.new(sign * (fore and .082 or .065), 0, fore and -.046 or .051) * b)
                        * CFrame.Angles(0, sign * (fore and .43 or -.34), 0)
                    wing.Size = (fore and Vector3.new(.165, .013, .096) or Vector3.new(.116, .012, .077)) * b
                    wing.Color = pair[fore and 1 or 2]; wing.Transparency = 1 - opacity * (fore and .82 or .68)
                end
            end
        end
        effect("butterflies", update, clear)
    end

    do
        local shapes = {
            {{-26,34},{-14,23},{-2,36},{10,26},{24,41}},
            {{-26,47},{-16,42},{-8,43},{0,38},{15,42},{17,30},{3,27},{0,38}},
            {{-21,24},{-9,42},{8,47},{20,33},{0,17},{-9,42}},
            {{-24,31},{-14,40},{-3,27},{8,38},{20,30},{24,21}},
        }
        local folder
        local pieces, frames, offsets = {}, {}, {}
        local tick = 0
        local function clear()
            if folder then folder:Destroy(); folder = nil end
            table.clear(pieces); table.clear(frames); table.clear(offsets); tick = 0
        end
        local function create(cf, size, isStar)
            local p = part(folder, isStar and "Star" or "Link", Enum.Material.Neon, isStar and Enum.PartType.Ball or Enum.PartType.Block)
            p.Size = size; pieces[#pieces + 1] = p; offsets[#offsets + 1] = cf
        end
        local function build(b)
            folder = make("Folder", workspace, {Name = "LucidConstellations"})
            for k, shape in ipairs(shapes) do
                local previous
                for j, point in ipairs(shape) do
                    local a = math.rad(point[1] + (k - 1) * 90)
                    local h = math.rad(point[2])
                    local p = Vector3.new(math.sin(a) * math.cos(h), math.sin(h), -math.cos(a) * math.cos(h)) * (56 * b)
                    if previous then
                        create(CFrame.lookAt((p + previous) * .5, p), Vector3.new(.022 * b, .022 * b, (p - previous).Magnitude), false)
                    end
                    local size = b * (j % 3 == 1 and .25 or .165)
                    if k ~= 2 or j ~= #shape then create(CFrame.new(p), Vector3.new(size, size, size), true) end
                    previous = p
                end
            end
        end
        local function update(dt)
            local camera, b = scene()
            if not camera then clear(); return end
            if not folder then build(b) end
            tick += dt
            local refresh = tick >= 1 / 15 or #frames == 0
            if refresh then tick = 0 end
            local t = time()
            local color = utility.visualColor(settings.starColor, t)
            local center = CFrame.new(camera.CFrame.Position)
            for i, p in ipairs(pieces) do
                frames[i] = center * offsets[i]
                if refresh then
                    if p.Name == "Star" then
                        p.Color = color:Lerp(palette.text, .34)
                        p.Transparency = .19 + .17 * math.sin(1.7 * t + i * .83)
                    else
                        p.Color = color
                        p.Transparency = settings.starLines == "Off" and 1 or settings.starLines == "Bright" and .29 or .62
                    end
                end
            end
            workspace:BulkMoveTo(pieces, frames, Enum.BulkMoveMode.FireCFrameChanged)
        end
        effect("constellations", update, clear)
    end
end

-- ============================================================
-- Optional modules
-- ============================================================
utility.moduleErrors = {}
for key, spec in pairs({
    Items = {M.SharedFolder, "ItemLookup"}, ItemUse = {M.ControllerFolder, "ItemUseController"},
    Cooldowns = {M.ControllerFolder, "ItemCooldowns"}, Effects = {M.ControllerFolder, "ActiveEffects"},
    Potions = {M.SharedFolder, "PotionEffects"}, InventoryRules = {M.SharedFolder, "InventoryRules"},
    PvpArea = {M.SharedFolder, "PvpArea"}, ArmorSlots = {M.SharedFolder, "ArmorSlots"},
    Blocks = {M.SharedFolder, "Blocks"},
    BlockPlacement = {M.SharedFolder, "BlockPlacement"}, Build = {M.ControllerFolder, "BuildController"},
}) do
    task.spawn(function()
        local ok, result = pcall(function()
            local module = spec[1]:FindFirstChild(spec[2])
            if not module then error("Missing " .. spec[2]) end
            return require(module)
        end)
        if ok and type(result) == "table" then M[key] = result
        else utility.moduleErrors[key] = tostring(result); warn("[LUCID Optional " .. key .. "]", result) end
    end)
end

local function utilityDependency(names)
    for _, key in ipairs(names) do
        if not M[key] then
            return utility.moduleErrors[key] and ("Unavailable: " .. key) or ("Loading: " .. key)
        end
    end
    return nil
end

-- ============================================================
-- Aim / Trigger state
-- ============================================================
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

-- ============================================================
-- AIM TICK (universal)
-- ============================================================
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
    local ok, result = pcall(aimTick, dt)
    if ok then
        aimStatus.Text = result
    else
        aimStatus.Text = "Aim error"
        paintAim(false, true)
        warn("[LUCID Aim]", result)
    end
end)
gui.Destroying:Connect(function()
    RunService:UnbindFromRenderStep(utility.aimStep)
end)

-- ============================================================
-- TRIGGER (universal)
-- ============================================================
local TRIGGER_COOLDOWN = 0.05
local lastTrigger = 0

local function triggerTick(dt)
    if not enabled then return end
    if utility.busy or menuOpen or utility.layoutEditing then return end
    if M.Inventory.isOpen() or M.Keybind.isInputBlocked() then return end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return
    end
    if utility.mouseInputFree() then return end
    local now = time()
    if now - lastTrigger < TRIGGER_COOLDOWN then return end

    local entity, _, hit = M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
    if not entity or not utility.isValidTarget(entity) then
        paintTrigger(enabled, false)
        status.Text = "No target"
        return
    end
    if typeof(hit) ~= "Vector3" then
        status.Text = "No hit point"
        return
    end
    local eye = M.Movement.getEyePosition_5()
    if typeof(eye) ~= "Vector3" then return end
    local distance = (hit - eye).Magnitude
    if distance > utility.combatRange("triggerRange") then
        status.Text = string.format("%s out of range (%.1f)", utility.targetKind(entity), distance)
        return
    end
    local reach = M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(), hit)
    if not reach then
        status.Text = string.format("%s %.1f blk / out of reach", utility.targetKind(entity), distance)
        return
    end
    if not M.Combat.canFight_5(entity) then
        status.Text = "Cannot fight target"
        return
    end
    local delta = hit - eye
    if delta.Magnitude > 1e-6 and M.Physics.getBlockHitDistance(eye, delta.Unit, delta.Magnitude) ~= nil then
        status.Text = "Blocked by geometry"
        return
    end

    lastTrigger = now
    local ok, err = pcall(function()
        if type(M.Combat.attack_5) == "function" then
            M.Combat.attack_5(entity, hit)
        elseif type(M.Combat.attack) == "function" then
            M.Combat.attack(entity, hit)
        elseif type(M.Combat.swing) == "function" then
            M.Combat.swing(entity, hit)
        else
            error("No attack method on CombatController")
        end
    end)
    if ok then
        status.Text = string.format("%s %.1f blk / attack sent", utility.targetKind(entity), distance)
        paintTrigger(enabled, false)
    else
        status.Text = "Attack error: " .. tostring(err)
        paintTrigger(enabled, true)
        warn("[LUCID Trigger]", err)
    end
end

RunService:BindToRenderStep(utility.triggerStep, Enum.RenderPriority.Character.Value + 1, function(dt)
    local ok, err = pcall(triggerTick, dt)
    if not ok then
        warn("[LUCID Trigger loop]", err)
        enabled = false
        paintTrigger(false, true)
    end
end)
gui.Destroying:Connect(function()
    RunService:UnbindFromRenderStep(utility.triggerStep)
end)

profiles.action("trigger", button, function() return enabled == true end, function()
    enabled = not enabled
    if not enabled then
        paintTrigger(false, false)
        status.Text = "Disabled"
    else
        paintTrigger(true, false)
        status.Text = "Finding target"
    end
end)

-- ============================================================
-- Target HUD update loop (universal)
-- ============================================================
RunService.RenderStepped:Connect(function()
    if not hudOn then return end
    local target = lastAimTarget
    if not target then
        local entity = M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
        if entity and utility.isValidTarget(entity) then target = entity end
    end
    if not target then
        targetHud.Visible = false
        return
    end
    targetHud.Visible = true
    setPortrait(target)
    local kind = utility.targetKind(target)
    targetName.Text = (target.name or target.displayName or kind) .. " [" .. kind .. "]"
    local hp, maxHp = 100, 100
    if type(target.health) == "number" then hp = target.health end
    if type(target.maxHealth) == "number" then maxHp = target.maxHealth end
    local fraction = maxHp > 0 and hp / maxHp or 0
    targetHP.Text = string.format("%d / %d", math.floor(hp), math.floor(maxHp))
    local eye = M.Movement.getEyePosition_5()
    local distance = typeof(eye) == "Vector3" and (target.position - eye).Magnitude or 0
    targetMeta.Text = string.format("%.1f blk", distance)
    setHealthMeter(fraction)
end)
