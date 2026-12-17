-- LUCID Visuals 9.5: standalone cosmetic-only edition.
-- Reads normal client render state; no attack, aim, inventory, network or input automation.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("LucidVisualsPanel")
if old then old:Destroy() end

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name = "LucidVisualsPanel"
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

-- Full-size transparent, non-interactive layout root. Scaling is based on
-- its actual GUI units rather than camera viewport pixels.
local root = make("Frame", gui, {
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
-- Compact horizontal emblem and live frame rate, independent of game modules.
local watermark=make("Frame",root,{
    AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-12,0,49),
    Size=UDim2.fromOffset(166,32),BackgroundColor3=Color3.fromRGB(15,17,25),BackgroundTransparency=.10,BorderSizePixel=0,
})
round(watermark,7)
make("UIStroke",watermark,{Color=Color3.fromRGB(157,146,224),Transparency=.67,Thickness=1})
make("UIGradient",watermark,{Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(179,170,213)),Rotation=25})
local watermarkScale=make("UIScale",watermark,{Scale=1})
local logo=make("Frame",watermark,{Name="LucidEmblem",Position=UDim2.fromOffset(10,9),Size=UDim2.fromOffset(14,14),
    Rotation=45,BackgroundColor3=Color3.fromRGB(172,159,255),BorderSizePixel=0})
round(logo,3)
make("Frame",logo,{Position=UDim2.fromOffset(4,4),Size=UDim2.fromOffset(6,6),BackgroundColor3=Color3.fromRGB(25,27,42),BorderSizePixel=0})
local wordmark=label(watermark,"LUCID",14,UDim2.fromOffset(31,0),UDim2.fromOffset(64,32),Color3.fromRGB(244,242,255),Enum.Font.GothamBlack)
local markDivider=make("Frame",watermark,{Position=UDim2.fromOffset(96,8),Size=UDim2.fromOffset(1,16),BackgroundColor3=palette.accent,BackgroundTransparency=.65,BorderSizePixel=0})
local markText=label(watermark,"-- FPS",11,UDim2.fromOffset(104,0),UDim2.fromOffset(54,32),Color3.fromRGB(196,188,255),Enum.Font.GothamMedium)
markText.TextXAlignment=Enum.TextXAlignment.Center

-- Wider than it is tall: a floating control window, not a full-height card.
local WINDOW_W, WINDOW_H = 365, 270
local frame = make("Frame", root, {
    AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.48),
    Size = UDim2.fromOffset(WINDOW_W,WINDOW_H), ZIndex = 5,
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

local visualTab = plainButton(frame, "Visuals", UDim2.fromOffset(8,44), UDim2.fromOffset(66,31))
local vmTab = plainButton(frame, "ViewModel", UDim2.fromOffset(8,79), UDim2.fromOffset(66,31))
vmTab.TextSize=10
visualTab.TextXAlignment=Enum.TextXAlignment.Left;vmTab.TextXAlignment=Enum.TextXAlignment.Left
make("UIPadding",visualTab,{PaddingLeft=UDim.new(0,9)});make("UIPadding",vmTab,{PaddingLeft=UDim.new(0,7)})
local visualMark=make("Frame",visualTab,{Position=UDim2.fromOffset(0,6),Size=UDim2.fromOffset(2,19),BorderSizePixel=0,BackgroundColor3=palette.accent})
round(visualMark,2)
local vmMark=visualMark:Clone();vmMark.Parent=vmTab

local visualPage = make("ScrollingFrame", frame, {
    BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.fromOffset(93,41),Size=UDim2.fromOffset(261,220),Visible=false,
    CanvasSize=UDim2.fromOffset(0,638),ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,
    ScrollingDirection=Enum.ScrollingDirection.Y,
})

local vmPage = make("ScrollingFrame", frame, {
    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,458),
    ScrollBarThickness = 2, ScrollBarImageColor3 = palette.muted, Visible = false,
    ScrollingDirection = Enum.ScrollingDirection.Y,
})

local function createSwitch(parent, rowName, detail, y, height)
    local row = make("TextButton", parent, {
        Name="Function:"..rowName, Text = "", AutoButtonColor = false, Active = true,
        BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,0,0,height),
    })
    label(row, rowName, 13, detail == "" and UDim2.fromOffset(2,0) or UDim2.fromOffset(2,1), detail == "" and UDim2.new(1,-39,1,0) or UDim2.new(1,-39,0,20),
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
        knob.Position = UDim2.fromOffset(on and 18 or 3,3)
    end
    paint(false, false)
    return row, info, paint
end

local utility = {}

local settings = {
    weather = "Off", shader = "Off", sky = "Default", swing = "Classic",
    swordSkin="Default",maceSkin="Default",totemSkin="Default",glintColor="Off",glintSpeed="Normal",nameTagSize="Compact",
    worldFog="Off",fogColor="Mist",waterStyle="Off",ambientGlow="Off",glowIntensity="Soft",
    blockOutline=false,outlineColor="Theme",outlineStyle="Pulse",outlineWidth="Normal",
    auroraSky="Off",auroraIntensity="Soft",wetGround=false,wetDensity="Normal",
    worldPalette="Off",paletteStrength="Soft",jumpDensity="Normal",
    relicOrbit=false,relicColor="Theme",relicSpeed="Normal",swingEcho=false,echoLength="Normal",echoColor="Theme",
    skyLanterns=false,lanternColor="Amber",lanternDensity="Normal",filmGlow=false,filmIntensity="Soft",
    buildGrid=false,gridColor="Theme",gridDetail="Coarse",dropGuide=false,dropColor="Theme",dropRange="Near",
    placeDuration="Normal",scanColor="Theme",targetStyle="Scanner",targetSpeed="Normal",dummyColor="Theme",watermarkStyle="FPS",hudSize="Normal",
    esp = false, worldParticles=true, worldParticleDensity="Normal", jumpParticles=false, dummyESP=false, dummyNames=false, placeEffect=true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
function utility.visualColor(name,now)
    if name=="Rainbow" then return Color3.fromHSV(((now or time())*.15)%1,.74,1) end
    if name=="White" then return Color3.fromRGB(248,248,255) end
    if name=="Cyan" then return Color3.fromRGB(80,230,255) end
    if name=="Pink" then return Color3.fromRGB(255,111,200) end
    if name=="Gold" then return Color3.fromRGB(255,206,91) end
    return palette.accent
end
local onWorldSettingsChanged
local function cycleRow(parent, name, key, values, y, height, changed)
    local row = plainButton(parent, "", UDim2.fromOffset(0,y), UDim2.new(1,0,0,height))
    row.Name="Option:"..name
    label(row, name, 12, UDim2.fromOffset(2,0), UDim2.new(0.47,0,1,0), palette.text, Enum.Font.GothamMedium)
    local value = label(row, tostring(settings[key]), 11, UDim2.new(0.47,0,0,0), UDim2.new(0.53,-14,1,0), palette.accent)
    value.Name="OptionValue"
    value.TextXAlignment = Enum.TextXAlignment.Right
    local arrow = label(row, ">", 12, UDim2.new(1,-12,0,0), UDim2.fromOffset(10,height), palette.muted)
    arrow.TextXAlignment = Enum.TextXAlignment.Center
    hairline(parent, UDim2.fromOffset(2,y+height), UDim2.new(1,-4,0,1))
    row.Activated:Connect(function()
        local index = table.find(values, settings[key]) or 1
        local previous=settings[key]
        settings[key] = values[index % #values + 1]
        if changed then
            local success,accepted=pcall(changed,key)
            if not success then
                settings[key]=previous
                warn("[LUCID setting]",key,accepted)
                value.Text="Error"
                return
            end
        end
        value.Text = tostring(settings[key])
    end)
    return value
end
local function worldChanged(key)
    if onWorldSettingsChanged then return onWorldSettingsChanged(key) end
    settings[key]=key=="sky" and "Default" or "Off"
    return false
end
do
    local row,info,paint=createSwitch(visualPage,"World Particles","Floating particles / theme color",0,38)
    utility.worldParticleInfo,utility.paintWorldParticles=info,paint
    paint(settings.worldParticles,false)
    row.Activated:Connect(function()
        settings.worldParticles=not settings.worldParticles
        paint(settings.worldParticles,false)
        info.Text=settings.worldParticles and "Floating particles / theme color" or "Disabled"
    end)
end
cycleRow(visualPage,"Particle density","worldParticleDensity",{"Light","Normal","Dense"},41,27)
cycleRow(visualPage, "Atmosphere", "weather", {"Off","Winter","Spring","Heavy Rain"}, 74, 27, worldChanged)
cycleRow(visualPage, "Shaders", "shader", {"Off","Cinematic","Vibrant","Soft","Night"}, 104, 27, worldChanged)
cycleRow(visualPage, "Sky", "sky", {"Default","Day","Sunset","Night"}, 134, 27, worldChanged)
local espButton, _, paintESP = createSwitch(visualPage, "Target ESP", "Visible practice target", 164, 27)
local wmButton, _, paintWatermark = createSwitch(visualPage, "Watermark", "", 194, 27)
local hudButton, _, paintHud = createSwitch(visualPage, "Target HUD", "", 224, 27)
do
    local function addVisualSwitch(name,key,detail,y,height)
        local row,_,paint=createSwitch(visualPage,name,detail,y,height)
        paint(settings[key],false)
        row.Activated:Connect(function()
            settings[key]=not settings[key]
            paint(settings[key],false)
        end)
    end
    addVisualSwitch("Jump particles","jumpParticles","World space",255,38)
    addVisualSwitch("Dummy ESP","dummyESP","Visible practice dummies",296,38)
    addVisualSwitch("Dummy NameTags","dummyNames","Name / health / distance",337,38)
    addVisualSwitch("Place Effect","placeEffect","Confirmed own block",378,38)
    addVisualSwitch("Block Outline","blockOutline","Selected terrain block",640,38)
    addVisualSwitch("Wet Ground","wetGround","Glossy puddles on terrain",680,38)
    addVisualSwitch("Relic Orbit","relicOrbit","Custom held weapon / totem",1210,38)
    addVisualSwitch("Swing Echo","swingEcho","Custom sword / mace trail",1250,38)
    addVisualSwitch("Sky Lanterns","skyLanterns","Floating paper lanterns",1290,38)
    addVisualSwitch("Film Glow","filmGlow","Soft light bloom",1330,38)
    addVisualSwitch("Build Grid","buildGrid","Visible targeted block face",1370,38)
    addVisualSwitch("Drop Guide","dropGuide","Surface below you",1410,38)
end
cycleRow(visualPage,"NameTag size","nameTagSize",{"Compact","Tiny","Medium"},421,27)
cycleRow(visualPage,"World Fog","worldFog",{"Off","Light","Dense","Heavy"},452,27,worldChanged)
cycleRow(visualPage,"Fog color","fogColor",{"Mist","Lavender","Blue","Amber"},482,27,worldChanged)
cycleRow(visualPage,"Water Style","waterStyle",{"Off","Crystal","Ocean","Amethyst","Mint"},512,27)
cycleRow(visualPage,"Ambient Glow","ambientGlow",{"Off","Theme","Warm","Ice"},542,27)
cycleRow(visualPage,"Glow intensity","glowIntensity",{"Soft","Bright"},572,27)
cycleRow(visualPage,"Outline color","outlineColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},760,27)
cycleRow(visualPage,"Outline shader","outlineStyle",{"Pulse","Glass","Gradient","Line"},790,27)
cycleRow(visualPage,"Line width","outlineWidth",{"Thin","Normal","Thick"},820,27)
cycleRow(visualPage,"Aurora Sky","auroraSky",{"Off","Mint","Violet","Dawn"},850,27)
cycleRow(visualPage,"Aurora intensity","auroraIntensity",{"Soft","Bright"},880,27)
cycleRow(visualPage,"Puddle density","wetDensity",{"Light","Normal","Dense"},910,27)
cycleRow(visualPage,"World Palette","worldPalette",{"Off","Pastel","Twilight","Autumn","Porcelain"},940,27)
cycleRow(visualPage,"Palette strength","paletteStrength",{"Soft","Bold"},970,27)
cycleRow(visualPage,"Jump density","jumpDensity",{"Light","Normal","Dense"},1030,27)
cycleRow(visualPage,"Place fade","placeDuration",{"Fast","Normal","Slow"},1060,27)
cycleRow(visualPage,"Target style","targetStyle",{"Scanner","Crystals","Lightning","Diamond"},1090,27)
cycleRow(visualPage,"Target speed","targetSpeed",{"Slow","Normal","Fast"},1120,27)
cycleRow(visualPage,"Target color","scanColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1090,27)
cycleRow(visualPage,"Dummy box color","dummyColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1120,27)
cycleRow(visualPage,"Watermark detail","watermarkStyle",{"FPS","Logo only"},1150,27)
cycleRow(visualPage,"HUD size","hudSize",{"Small","Normal","Large"},1180,27,function() if utility.refreshLayout then utility.refreshLayout() end end)
cycleRow(visualPage,"Rune color","relicColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1450,27)
cycleRow(visualPage,"Rune speed","relicSpeed",{"Slow","Normal","Fast"},1480,27)
cycleRow(visualPage,"Echo duration","echoLength",{"Short","Normal","Long"},1510,27)
cycleRow(visualPage,"Echo color","echoColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1540,27)
cycleRow(visualPage,"Lantern color","lanternColor",{"Amber","Rose","Ice"},1570,27)
cycleRow(visualPage,"Lantern density","lanternDensity",{"Fewer","Normal"},1600,27)
cycleRow(visualPage,"Bloom intensity","filmIntensity",{"Soft","Rich"},1630,27)
cycleRow(visualPage,"Grid density","gridDetail",{"Coarse","Fine"},1660,27)
cycleRow(visualPage,"Grid color","gridColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1690,27)
cycleRow(visualPage,"Drop distance","dropRange",{"Near","Far"},1720,27)
cycleRow(visualPage,"Drop color","dropColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1750,27)
local visualStatus=label(visualPage,"Initializing visuals...",10,UDim2.fromOffset(2,603),UDim2.new(1,-5,0,31),palette.muted)
visualStatus.Name="PageStatus"
visualStatus.TextWrapped=true
espButton.Activated:Connect(function()
    settings.esp = not settings.esp
    paintESP(settings.esp, false)
end)

local valueLabels = {}
cycleRow(vmPage, "Edit hand", "hand", {"Main","Offhand"}, 0, 28, function()
    for _, refresh in pairs(valueLabels) do refresh() end
end)
cycleRow(vmPage, "Swing", "swing", {"Classic","Smooth","Slash","Spin"}, 32, 28)
local function stepRow(parent, name, key, lo, hi, step, y, decimals)
    local row = make("Frame", parent, {
        Name="Option:"..name, BackgroundTransparency = 1, Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,-6,0,28),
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
resetVM.Name="Option:Reset selected hand"
resetVM.BackgroundTransparency = 0.35
resetVM.Activated:Connect(function()
    settings[settings.hand] = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0}
    for _, refresh in pairs(valueLabels) do refresh() end
end)


local previewSwing
local previewButton=plainButton(vmPage,"Preview swing",UDim2.fromOffset(0,310),UDim2.new(1,-6,0,29))
previewButton.Name="Option:Preview swing"
previewButton.BackgroundColor3=palette.accentDark
previewButton.BackgroundTransparency=0.25
cycleRow(vmPage,"Sword skin","swordSkin",{"Default","Prism","Katana","Obsidian","Frostbite","Void Fang","Solar"},344,27)
cycleRow(vmPage,"Mace skin","maceSkin",{"Default","Astral","Ironclad","Glacier","Regal"},374,27)
cycleRow(vmPage,"Totem skin","totemSkin",{"Default","Astral","Ironclad","Glacier","Regal","Void"},404,27)
cycleRow(vmPage,"Custom glint","glintColor",{"Off","Violet","Cyan","Pink","Gold","Rainbow","Emerald","Crimson","Pearl","Aurora","Sunset"},374,27)
cycleRow(vmPage,"Glint speed","glintSpeed",{"Normal","Slow","Fast"},404,27)
local vmStatus=label(vmPage,"Waiting for viewmodel",10,UDim2.fromOffset(2,435),UDim2.new(1,-8,0,20),palette.muted)
vmStatus.Name="PageStatus"
previewButton.Activated:Connect(function()
    if previewSwing then previewSwing() end
end)

-- Compact accordion cards. Each plus is a separate touch target from the
-- existing function toggle. All real controls retain their original callbacks.
do
    local function arrange(page,groups)
        local controls={}
        local footer
        for _,child in ipairs(page:GetChildren()) do
            if child.Name:sub(1,9)=="Function:" or child.Name:sub(1,7)=="Option:" then
                controls[child.Name]=child
            elseif child.Name=="PageStatus" then footer=child
            elseif child:IsA("Frame") then child:Destroy() end
        end
        local cards={}
        local function reflow()
            local y=0
            for _,card in ipairs(cards) do
                local expanded=card.open
                card.content.Visible=expanded
                card.plus.Text=expanded and "-" or "+"
                card.plus.TextColor3=expanded and palette.accent or palette.muted
                local height=43+(expanded and card.details+6 or 0)
                card.frame.Position=UDim2.fromOffset(1,y)
                card.frame.Size=UDim2.new(1,-5,0,height)
                y=y+height+5
            end
            if footer then
                footer.Position=UDim2.fromOffset(4,y)
                footer.Size=UDim2.new(1,-9,0,31)
                y=y+35
            end
            page.CanvasSize=UDim2.fromOffset(0,y+3)
        end
        for _,group in ipairs(groups) do
            local name,optionNames,description=group[1],group[2] or {},group[3]
            local shell=make("Frame",page,{Name="Card:"..name,BackgroundColor3=palette.surface,
                BackgroundTransparency=.43,BorderSizePixel=0,ClipsDescendants=true})
            round(shell,7)
            local main=controls["Function:"..name]
            if main then
                controls["Function:"..name]=nil
                main.Parent=shell
                main.Position=UDim2.fromOffset(7,1)
                main.Size=UDim2.new(1,-46,0,40)
            end
            local expand=plainButton(shell,"+",UDim2.new(1,-33,0,7),UDim2.fromOffset(28,29))
            expand.Name="Expand";expand.BackgroundTransparency=.45;expand.TextSize=17
            local content=make("Frame",shell,{Name="Settings",Position=UDim2.fromOffset(7,43),
                Size=UDim2.new(1,-14,0,0),BackgroundTransparency=1,BorderSizePixel=0,Visible=false})
            local y=0
            if description then
                local note=label(content,description,11,UDim2.fromOffset(2,0),UDim2.new(1,-4,0,34),palette.muted)
                note.TextWrapped=true;note.TextTruncate=Enum.TextTruncate.None
                y=36
            end
            local summary
            for _,option in ipairs(optionNames) do
                local key="Option:"..option
                local row=controls[key]
                if row then
                    controls[key]=nil
                    row.Parent=content
                    row.Position=UDim2.fromOffset(0,y)
                    local h=math.max(28,row.Size.Y.Offset)
                    row.Size=UDim2.new(1,-2,0,h)
                    y=y+h+3
                    summary=summary or row:FindFirstChild("OptionValue")
                end
            end
            content.Size=UDim2.new(1,-14,0,y)
            local card={frame=shell,plus=expand,content=content,details=y,open=false}
            cards[#cards+1]=card
            local function toggle()
                card.open=not card.open
                reflow()
            end
            expand.Activated:Connect(toggle)
            if not main then
                local head=plainButton(shell,"",UDim2.fromOffset(7,1),UDim2.new(1,-46,0,40))
                head.Name="SettingsHeader"
                label(head,name,13,UDim2.fromOffset(2,3),UDim2.new(1,-5,0,19),palette.text,Enum.Font.GothamMedium)
                local subtitle=label(head,summary and summary.Text or "Settings",10,UDim2.fromOffset(2,21),
                    UDim2.new(1,-5,0,15),palette.accent)
                if summary then
                    summary:GetPropertyChangedSignal("Text"):Connect(function() subtitle.Text=summary.Text end)
                end
                head.Activated:Connect(toggle)
            end
        end
        -- A newly added control can never silently disappear when a group list
        -- is missing it. Keep remaining controls in a final expandable card.
        for key,row in pairs(controls) do
            warn("[LUCID] Ungrouped UI control",key)
            local shell=make("Frame",page,{Name="Card:"..key,BackgroundTransparency=.43,
                BackgroundColor3=palette.surface,BorderSizePixel=0,ClipsDescendants=true})
            round(shell,7)
            local plus=plainButton(shell,"+",UDim2.new(1,-33,0,7),UDim2.fromOffset(28,29))
            label(shell,key:match(":(.*)") or key,13,UDim2.fromOffset(8,0),UDim2.new(1,-46,0,43),palette.text)
            local h=math.max(30,row.Size.Y.Offset)
            local content=make("Frame",shell,{Position=UDim2.fromOffset(7,43),Size=UDim2.new(1,-14,0,h),BackgroundTransparency=1})
            row.Parent=content;row.Position=UDim2.fromOffset(0,0);row.Size=UDim2.new(1,-2,0,h)
            local card={frame=shell,plus=plus,content=content,details=h,open=false}
            cards[#cards+1]=card
            plus.Activated:Connect(function() card.open=not card.open;reflow() end)
        end
        reflow()
    end
    arrange(visualPage,{
        {"Block Outline",{"Outline color","Outline shader","Line width"}},
        {"World Particles",{"Particle density"}},
        {"Atmosphere",{"Atmosphere"}},{"Shaders",{"Shaders"}},{"Sky",{"Sky"}},
        {"World Fog",{"World Fog","Fog color"}},{"Water Style",{"Water Style"}},
        {"Ambient Glow",{"Ambient Glow","Glow intensity"}},
        {"Aurora Sky",{"Aurora Sky","Aurora intensity"}},
        {"Wet Ground",{"Puddle density"}},
        {"World Palette",{"World Palette","Palette strength"}},
        {"Relic Orbit",{"Rune color","Rune speed"},"Requires a custom weapon or totem skin."},
        {"Swing Echo",{"Echo duration","Echo color"},"Requires a custom sword or mace skin."},
        {"Sky Lanterns",{"Lantern color","Lantern density"}},
        {"Film Glow",{"Bloom intensity"}},
        {"Build Grid",{"Grid density","Grid color"}},
        {"Drop Guide",{"Drop distance","Drop color"},"Vertical distance to the surface below, not a landing prediction."},
        {"Jump particles",{"Jump density"}},{"Place Effect",{"Place fade"}},
        {"Target ESP",{"Target style","Target color","Target speed"}},{"Dummy ESP",{"Dummy box color"}},
        {"Dummy NameTags",{"NameTag size"}},{"Watermark",{"Watermark detail"}},{"Target HUD",{"HUD size"}},
    })
    arrange(vmPage,{
        {"ViewModel",{"Edit hand","Offset X","Offset Y","Offset Z","Scale","Pitch","Yaw","Roll","Reset selected hand"}},
        {"Swing",{"Swing","Preview swing"}},
        {"Sword skin",{"Sword skin"}},
        {"Mace skin",{"Mace skin"}},
        {"Totem skin",{"Totem skin"},"Main hand / offhand"},
        {"Custom glint",{"Custom glint","Glint speed"},"Pulse only"},
    })
end

local function openTab(which)
    visualPage.Visible, vmPage.Visible = which == "visual", which == "vm"
    local function paintTab(tab, marker, active)
        tab.BackgroundTransparency = active and 0.25 or 1
        tab.TextColor3 = active and palette.text or palette.muted
        marker.Visible = active
    end
    paintTab(visualTab, visualMark, which == "visual")
    paintTab(vmTab, vmMark, which == "vm")
end
visualTab.Activated:Connect(function() openTab("visual") end)
vmTab.Activated:Connect(function() openTab("vm") end)
openTab("visual")

-- Minimal portrait HUD, no circular gauge. A mini target portrait is rendered
-- directly from the visible training dummy when its head can be identified.
local targetHud=make("Frame",root,{
    AnchorPoint=Vector2.new(0.5,0),Position=UDim2.fromScale(0.62,0.54),
    Size=UDim2.fromOffset(210,69),Visible=false,
    BackgroundColor3=Color3.fromRGB(18,19,25),BackgroundTransparency=0.12,BorderSizePixel=0,
})
local targetScale=make("UIScale",targetHud,{Scale=1})
round(targetHud,9)
make("UIStroke",targetHud,{Color=Color3.fromRGB(111,107,134),Transparency=0.72,Thickness=1})
make("UIGradient",targetHud,{Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(191,191,216)),Rotation=90})
local targetPortrait=make("Frame",targetHud,{
    Position=UDim2.fromOffset(5,5),Size=UDim2.fromOffset(59,59),
    BackgroundColor3=Color3.fromRGB(47,43,70),BorderSizePixel=0,ClipsDescendants=true,
})
round(targetPortrait,7)
make("UIGradient",targetPortrait,{Color=ColorSequence.new(Color3.fromRGB(189,178,255),Color3.fromRGB(80,73,137)),Rotation=50})
local targetIcon=label(targetPortrait,"◇",34,UDim2.fromScale(0,0),UDim2.fromScale(1,1),
    Color3.fromRGB(228,222,255),Enum.Font.GothamBold)
targetIcon.TextXAlignment=Enum.TextXAlignment.Center
local portraitView=make("ViewportFrame",targetPortrait,{
    Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false,
    Ambient=Color3.fromRGB(174,167,194),LightColor=Color3.fromRGB(255,248,255),
    LightDirection=Vector3.new(-1,-1,1),
})
local portraitCamera=make("Camera",portraitView,{FieldOfView=33})
portraitView.CurrentCamera=portraitCamera
local portraitPart, portraitSource
local function setPortrait(target)
    local rig=target and target.highlight and target.highlight.Adornee
    if typeof(rig)~="Instance" then rig=target and target.model end
    local source=nil
    if typeof(rig)=="Instance" then
        local direct=rig:FindFirstChild("Head",true) or rig:FindFirstChild("head",true)
        if direct and direct:IsA("BasePart") then source=direct end
        if not source then
            for _,part in ipairs(rig:GetDescendants()) do
                if part:IsA("BasePart") and string.lower(part.Name):find("head",1,true)
                    and part.Transparency<1 then source=part; break end
            end
        end
    end
    if source==portraitSource and portraitPart and portraitPart.Parent then return end
    if portraitPart then portraitPart:Destroy(); portraitPart=nil end
    portraitSource=source
    portraitView.Visible=false
    targetIcon.Visible=true
    if not source or not source.Archivable then return end
    local ok,clone=pcall(function() return source:Clone() end)
    if not ok or not clone then return end
    -- Keep only visual descendants. No scripts, constraints, or effects.
    for _,child in ipairs(clone:GetDescendants()) do
        if child.Parent and not (child:IsA("Decal") or child:IsA("Texture")
            or child:IsA("SpecialMesh") or child:IsA("SurfaceAppearance")) then
            child:Destroy()
        end
    end
    clone.Anchored=true; clone.CanCollide=false; clone.CanTouch=false; clone.CanQuery=false
    clone.CFrame=CFrame.identity; clone.LocalTransparencyModifier=0
    local size=math.max(clone.Size.X,clone.Size.Y,clone.Size.Z)
    portraitPart=clone
    clone.Parent=portraitView
    portraitCamera.CFrame=CFrame.lookAt(Vector3.new(size*0.4,size*0.22,-size*2.35),Vector3.zero)
    portraitView.Visible=true
    targetIcon.Visible=false
end
local targetName=label(targetHud,"",15,UDim2.fromOffset(73,5),UDim2.fromOffset(128,22),
    palette.text,Enum.Font.GothamBold)
local targetHP=label(targetHud,"",11,UDim2.fromOffset(73,27),UDim2.fromOffset(79,15),
    palette.accent,Enum.Font.GothamMedium)
local targetMeta=label(targetHud,"",10,UDim2.fromOffset(150,27),UDim2.fromOffset(51,15),
    palette.muted,Enum.Font.GothamMedium)
targetMeta.TextXAlignment=Enum.TextXAlignment.Right
local meter=make("Frame",targetHud,{
    Position=UDim2.fromOffset(73,48),Size=UDim2.fromOffset(128,9),
    BackgroundColor3=Color3.fromRGB(52,50,65),BorderSizePixel=0,ClipsDescendants=true,
})
round(meter,4)
local meterFill=make("Frame",meter,{
    Size=UDim2.fromScale(0,1),BackgroundColor3=Color3.fromRGB(177,160,255),BorderSizePixel=0,
})
round(meterFill,4)
make("UIGradient",meterFill,{
    Color=ColorSequence.new(Color3.fromRGB(157,134,242),Color3.fromRGB(225,213,255)),
})
local meterTween
local previousFraction=-1
local function setHealthMeter(fraction)
    fraction=math.clamp(fraction,0,1)
    if fraction==previousFraction then return end
    previousFraction=fraction
    if meterTween then meterTween:Cancel() end
    meterFill.BackgroundColor3=palette.error:Lerp(Color3.fromRGB(255,255,255),fraction)
    targetHP.TextColor3=palette.error:Lerp(palette.accent,fraction)
    if fraction==0 or not targetHud.Visible then
        meterFill.Size=UDim2.fromScale(fraction,1)
    else
        meterTween=TweenService:Create(meterFill,TweenInfo.new(0.17,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
            {Size=UDim2.fromScale(fraction,1)})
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
    markText.Text = "-- fps"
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
    frame.Visible = value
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
launcher.Activated:Connect(function() setMenu(not menuOpen) end)

-- Drag only from the header, never from a combat toggle or game area.
local dragZone = make("Frame", frame, {
    Position = UDim2.fromOffset(0,0), Size = UDim2.new(1,-35,0,34),
    BackgroundTransparency = 1, Active = true, ZIndex = 9,
})
local dragInput, dragStart, dragOrigin
local function clampPosition(x, y)
    local size, bounds = frame.AbsoluteSize, root.AbsoluteSize
    if bounds.X <= 0 or bounds.Y <= 0 then return end
    local halfX, halfY = math.min(size.X/2+6,bounds.X/2), math.min(size.Y/2+6,bounds.Y/2)
    x = math.clamp(x, halfX, bounds.X-halfX)
    y = math.clamp(y, halfY, bounds.Y-halfY)
    frame.Position = UDim2.fromScale(x/bounds.X,y/bounds.Y)
end
dragZone.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
    if dragInput then return end
    dragInput = input
    dragStart = Vector2.new(input.Position.X,input.Position.Y)
    dragOrigin = frame.AbsolutePosition - root.AbsolutePosition + frame.AbsoluteSize/2
end)
local dragMove = UserInputService.InputChanged:Connect(function(input)
    if not dragInput then return end
    if dragInput.UserInputType == Enum.UserInputType.Touch then
        if input ~= dragInput then return end
    elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local delta = Vector2.new(input.Position.X,input.Position.Y) - dragStart
    local pos = dragOrigin + delta
    clampPosition(pos.X,pos.Y)
end)
local dragEnd = UserInputService.InputEnded:Connect(function(input)
    if input == dragInput then
        dragInput, dragStart, dragOrigin = nil, nil, nil
    end
end)

local previousViewport
local function updateResponsive()
    local size = root.AbsoluteSize
    if size.X <= 0 or size.Y <= 0 or size == previousViewport then return end
    previousViewport = size
    local wide = size.X > size.Y
    local widthLimit = size.X * (wide and 0.53 or 0.94)
    local heightLimit = size.Y * (wide and 0.73 or 0.54)
    panelScale.Scale = math.max(0.30, math.min(1, widthLimit/WINDOW_W, heightLimit/WINDOW_H))
    local hudScale = math.max(0.55, math.min(1, size.X*0.32/166, size.Y*0.14/32))
    launcherScale.Scale, watermarkScale.Scale = hudScale, hudScale
    watermark.Position = UDim2.new(1,-12,0,13+35*hudScale)
    targetScale.Scale = math.max(0.45, math.min(1, size.X*0.42/210, size.Y*0.17/69))*(settings.hudSize=="Small" and .85 or settings.hudSize=="Large" and 1.12 or 1)
    targetHud.Position = UDim2.fromScale(wide and 0.63 or 0.5,wide and 0.55 or 0.60)
    clampPosition(frame.Position.X.Scale*size.X, frame.Position.Y.Scale*size.Y)
end
gui.Parent = playerGui
local function safeResponsive()
    local success,err=pcall(updateResponsive)
    if not success then
        previousViewport=nil
        if not utility.layoutWarned then warn("[LUCID Layout]",err);utility.layoutWarned=true end
    end
end
utility.refreshLayout=function() previousViewport=nil;safeResponsive() end
safeResponsive()
local menuOk,menuError=pcall(setMenu,true)
if not menuOk then warn("[LUCID Menu]",menuError) end
local uiSizeConnection = RunService.RenderStepped:Connect(safeResponsive)
-- Performance overlay is independent of every game module.
local fpsAverage,fpsElapsed=60,0
local fpsConnection=RunService.RenderStepped:Connect(function(dt)
    if dt>0 then fpsAverage+=(1/dt-fpsAverage)*math.min(dt*4,1) end
    fpsElapsed+=dt
    if fpsElapsed>=0.15 then
        fpsElapsed=0
        if watermarkOn then
            local showFPS=settings.watermarkStyle=="FPS"
            markText.Visible=showFPS;markDivider.Visible=showFPS
            watermark.Size=UDim2.fromOffset(showFPS and 166 or 98,32)
            markText.Text=string.format("%d FPS",math.floor(fpsAverage+0.5))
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

-- Seasonal weather: local sky/air/light composition and layered particles.
-- The original Lighting and existing Atmosphere/Clouds are restored verbatim.
local weatherFolder, weatherAtmosphere, weatherGrade, weatherClouds
local shaderGrade, shaderBloom, shaderRays, skyGrade
local weatherParts, weatherMoves, weatherCFrames = {}, {}, {}
local appliedWeather, appliedShader, appliedSky
local savedClockTime
local savedLight, savedAtmosphere, savedClouds
local rng = Random.new()
local weatherElapsed = 0

local function destroyEffect(effect)
    if effect then effect:Destroy() end
end
local function readProperties(object, values)
    local result={}
    for key in pairs(values) do
        local ok,value=pcall(function() return object[key] end)
        if ok then result[key]=value end
    end
    return result
end
local function writeProperties(object, values)
    for key,value in pairs(values) do
        local ok,err=pcall(function() object[key]=value end)
        if not ok then warn("[LUCID Weather property]",key,err) end
    end
end
local function clearWeather()
    destroyEffect(weatherFolder)
    destroyEffect(weatherGrade)
    if weatherAtmosphere then
        if savedAtmosphere then
            if weatherAtmosphere.Parent then pcall(writeProperties,weatherAtmosphere,savedAtmosphere) end
        else
            destroyEffect(weatherAtmosphere)
        end
    end
    if weatherClouds then
        if savedClouds then
            if weatherClouds.Parent then pcall(writeProperties,weatherClouds,savedClouds) end
        else
            destroyEffect(weatherClouds)
        end
    end
    if savedLight then pcall(writeProperties,Lighting,savedLight) end
    savedLight,savedAtmosphere,savedClouds=nil,nil,nil
    weatherFolder,weatherGrade,weatherAtmosphere,weatherClouds=nil,nil,nil,nil
    table.clear(weatherParts); table.clear(weatherMoves); table.clear(weatherCFrames)
    weatherElapsed=0
end
local weatherPresets={
    Winter={
        count=112, density=0.36, haze=2.1, air=Color3.fromRGB(228,238,250), decay=Color3.fromRGB(169,188,216),
        tint=Color3.fromRGB(230,242,255), brightness=0.035, saturation=-0.42, contrast=0.035,
        ambient=Color3.fromRGB(132,148,171), outdoor=Color3.fromRGB(174,190,210), light=1.65, exposure=0.05,
        cover=0.78, cloud=Color3.fromRGB(221,230,242), cloudDensity=0.48,
    },
    Spring={
        count=82, density=0.20, haze=0.35, air=Color3.fromRGB(231,241,222), decay=Color3.fromRGB(207,227,190),
        tint=Color3.fromRGB(255,244,227), brightness=0.035, saturation=0.18, contrast=0.065,
        ambient=Color3.fromRGB(116,120,105), outdoor=Color3.fromRGB(168,181,145), light=2.5, exposure=0.04,
        cover=0.35, cloud=Color3.fromRGB(255,244,232), cloudDensity=0.33,
    },
    ["Heavy Rain"]={
        count=160, density=0.42, haze=2.25, air=Color3.fromRGB(149,173,195), decay=Color3.fromRGB(90,110,139),
        tint=Color3.fromRGB(186,208,235), brightness=-0.09, saturation=-0.32, contrast=0.12,
        ambient=Color3.fromRGB(67,82,104), outdoor=Color3.fromRGB(91,105,125), light=0.85, exposure=-0.12,
        cover=0.94, cloud=Color3.fromRGB(83,100,124), cloudDensity=0.85,
    },
}
local function spawnWeatherPart(origin, mode, initial, near)
    local spread=near and 11 or 28
    local pos=origin+Vector3.new(rng:NextNumber(-spread,spread),
        initial and rng:NextNumber(-8,22) or rng:NextNumber(13,25),
        rng:NextNumber(-spread,spread))
    local velocity
    if mode=="Heavy Rain" then
        velocity=Vector3.new(rng:NextNumber(-11,-7),rng:NextNumber(-58,-45),rng:NextNumber(-5,-1))
    elseif mode=="Winter" then
        velocity=Vector3.new(rng:NextNumber(-3,0.5),rng:NextNumber(-6,-2.5),rng:NextNumber(-2,1.5))
    else
        velocity=Vector3.new(rng:NextNumber(-2.6,2.6),rng:NextNumber(-3.8,-1.7),rng:NextNumber(-1.5,1.5))
    end
    return pos,velocity
end
local function applyWeather(mode)
    if appliedWeather==mode then return end
    clearWeather()
    if mode=="Off" then appliedWeather=mode; return end
    local p=weatherPresets[mode]
    if not p then return end
    local lightValues={
        Ambient=p.ambient, OutdoorAmbient=p.outdoor, Brightness=p.light,
        ExposureCompensation=p.exposure, EnvironmentDiffuseScale=mode=="Heavy Rain" and 0.6 or 0.8,
        EnvironmentSpecularScale=mode=="Heavy Rain" and 0.85 or 0.45,
    }
    savedLight=readProperties(Lighting,lightValues)
    writeProperties(Lighting,lightValues)
    local airValues={Density=p.density,Haze=p.haze,Color=p.air,Decay=p.decay,
        Glare=mode=="Spring" and 0.18 or 0,Offset=0.08}
    weatherAtmosphere=Lighting:FindFirstChildOfClass("Atmosphere")
    if weatherAtmosphere then
        savedAtmosphere=readProperties(weatherAtmosphere,airValues)
        writeProperties(weatherAtmosphere,airValues)
    else
        weatherAtmosphere=make("Atmosphere",Lighting,airValues)
        weatherAtmosphere.Name="LucidWeatherAtmosphere"
    end
    -- Clouds supplement the original skybox; if unsupported, retain atmosphere.
    pcall(function()
        local terrain=workspace:FindFirstChildOfClass("Terrain")
        if not terrain then return end
        local cloudValues={Cover=p.cover,Density=p.cloudDensity,Color=p.cloud,Enabled=true}
        weatherClouds=terrain:FindFirstChildOfClass("Clouds")
        if weatherClouds then
            savedClouds=readProperties(weatherClouds,cloudValues)
            writeProperties(weatherClouds,cloudValues)
        else
            weatherClouds=make("Clouds",terrain,cloudValues)
            weatherClouds.Name="LucidWeatherClouds"
        end
    end)
    weatherGrade=make("ColorCorrectionEffect",Lighting,{Name="LucidWeatherGrade",
        TintColor=p.tint,Brightness=p.brightness,Saturation=p.saturation,Contrast=p.contrast})
    weatherFolder=make("Folder",workspace,{Name="LucidLocalWeather"})
    local camera=workspace.CurrentCamera
    local origin=camera and camera.CFrame.Position or Vector3.zero
    for i=1,p.count do
        local near=i<=math.floor(p.count*0.56)
        local pos, vel=spawnWeatherPart(origin,mode,true,near)
        local size,color,shape,transparency,material
        if mode=="Heavy Rain" then
            local length=rng:NextNumber(0.85,1.85)
            local width=near and 0.035 or 0.05
            size=Vector3.new(width,length,width); color=Color3.fromRGB(171,201,232)
            shape=Enum.PartType.Block; transparency=rng:NextNumber(0.34,0.60); material=Enum.Material.SmoothPlastic
        elseif mode=="Winter" then
            local r=rng:NextNumber(0.075,0.19)*(near and 1 or 1.35)
            size=Vector3.new(r,r,r); color=Color3.fromRGB(242,249,255)
            shape=Enum.PartType.Ball; transparency=rng:NextNumber(0.10,0.35); material=Enum.Material.Neon
        else
            local r=rng:NextNumber(0.14,0.25)
            size=Vector3.new(r,0.035,r*0.67); color=i%3==0 and Color3.fromRGB(236,161,188) or Color3.fromRGB(255,220,229)
            shape=Enum.PartType.Ball; transparency=0.12; material=Enum.Material.SmoothPlastic
        end
        local part=make("Part",weatherFolder,{Name="WeatherParticle", Anchored=true,
            CanCollide=false,CanQuery=false,CanTouch=false,CastShadow=false,Size=size,Color=color,
            Shape=shape,Transparency=transparency,Material=material,Position=pos})
        weatherParts[i]={part=part,pos=pos,vel=vel,near=near,phase=rng:NextNumber(0,math.pi*2)}
        weatherMoves[i]=part
    end
    appliedWeather=mode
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
        Cinematic = {tint=Color3.fromRGB(231,218,206), brightness=-0.035, contrast=0.23, saturation=-0.12, bloom=0.22, rays=0.035},
        Vibrant = {tint=Color3.fromRGB(255,246,231), brightness=0.045, contrast=0.14, saturation=0.32, bloom=0.19, rays=0.045},
        Soft = {tint=Color3.fromRGB(239,235,255), brightness=0.025, contrast=-0.09, saturation=-0.08, bloom=0.34, rays=0.02},
        Night = {tint=Color3.fromRGB(175,190,255), brightness=-0.12, contrast=0.16, saturation=-0.18, bloom=0.16, rays=0},
    })[mode]
    if not p then return end
    shaderGrade = make("ColorCorrectionEffect", Lighting, {
        Name="LucidShaderGrade", TintColor=p.tint, Brightness=p.brightness,
        Contrast=p.contrast, Saturation=p.saturation,
    })
    shaderBloom = make("BloomEffect", Lighting, {
        Name="LucidShaderBloom", Intensity=p.bloom, Size=18, Threshold=1.15,
    })
    shaderRays = make("SunRaysEffect", Lighting, {
        Name="LucidShaderRays", Intensity=p.rays, Spread=0.75,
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
            Day={time=12.5,tint=Color3.fromRGB(255,255,255),brightness=0.02},
            Sunset={time=18.0,tint=Color3.fromRGB(255,205,177),brightness=0.015},
            Night={time=0.0,tint=Color3.fromRGB(178,195,255),brightness=-0.08},
        })[mode]
        if not p then return end
        if savedClockTime == nil then savedClockTime = Lighting.ClockTime end
        Lighting.ClockTime = p.time
        skyGrade = make("ColorCorrectionEffect", Lighting, {
            Name="LucidSkyGrade", TintColor=p.tint, Brightness=p.brightness,
            Contrast=0.02, Saturation=0,
        })
    end
    appliedSky = mode
end
-- Standalone atmospheric fog composes with the weather system. Restore the
-- previous Atmosphere before weather changes, then layer the chosen fog again.
do
    local fogObject,fogOriginal
    local fogPalettes={
        Mist={Color3.fromRGB(217,226,233),Color3.fromRGB(161,181,196)},
        Lavender={Color3.fromRGB(218,208,239),Color3.fromRGB(155,145,194)},
        Blue={Color3.fromRGB(192,221,238),Color3.fromRGB(104,151,186)},
        Amber={Color3.fromRGB(241,222,193),Color3.fromRGB(190,157,120)},
    }
    local fogStrength={Light={.26,.9},Dense={.42,2.1},Heavy={.56,3.3}}
    function utility.clearWorldFog()
        if fogObject then
            if fogOriginal then
                if fogObject.Parent then writeProperties(fogObject,fogOriginal) end
            else
                fogObject:Destroy()
            end
        end
        fogObject,fogOriginal=nil,nil
    end
    function utility.applyWorldFog()
        utility.clearWorldFog()
        local strength=fogStrength[settings.worldFog]
        if not strength then return end
        local colors=fogPalettes[settings.fogColor] or fogPalettes.Mist
        local values={Density=strength[1],Haze=strength[2],Color=colors[1],
            Decay=colors[2],Offset=.04,Glare=0}
        fogObject=Lighting:FindFirstChildOfClass("Atmosphere")
        if fogObject then
            fogOriginal=readProperties(fogObject,values)
            -- Keep stronger weather haze rather than weakening a rainstorm.
            values.Density=math.max(values.Density,fogObject.Density)
            values.Haze=math.max(values.Haze,fogObject.Haze)
            writeProperties(fogObject,values)
        else
            fogObject=make("Atmosphere",Lighting,values)
            fogObject.Name="LucidWorldFog"
        end
    end
end
onWorldSettingsChanged = function(key)
    local isFog=key=="worldFog" or key=="fogColor"
    local title=isFog and "World Fog" or key=="weather" and "Atmosphere" or key=="shader" and "Shaders" or "Sky"
    local ok,err=pcall(function()
        if isFog then
            utility.applyWorldFog()
        elseif key=="weather" then
            utility.clearWorldFog()
            applyWeather(settings.weather)
            utility.applyWorldFog()
        elseif key=="shader" then
            applyShader(settings.shader)
        else
            applySky(settings.sky)
        end
    end)
    if not ok then
        warn("[LUCID "..title.."]",err)
        if isFog then
            pcall(utility.clearWorldFog);settings.worldFog="Off"
        elseif key=="weather" then
            pcall(utility.clearWorldFog);pcall(clearWeather);appliedWeather=nil;settings.weather="Off"
            pcall(utility.applyWorldFog)
        elseif key=="shader" then
            pcall(clearShader);appliedShader=nil;settings.shader="Off"
        else
            pcall(destroyEffect,skyGrade);appliedSky=nil;settings.sky="Default"
            if savedClockTime~=nil then pcall(function() Lighting.ClockTime=savedClockTime end);savedClockTime=nil end
        end
        visualStatus.Text=title..": "..tostring(err)
        visualStatus.TextColor3=palette.error
        return false
    end
    visualStatus.Text=title..": "..tostring(settings[key])
    visualStatus.TextColor3=palette.muted
    return true
end
onWorldSettingsChanged("weather")
onWorldSettingsChanged("shader")
onWorldSettingsChanged("sky")
visualStatus.Text="Visuals ready"

local weatherConnection=RunService.RenderStepped:Connect(function(dt)
    if #weatherParts==0 then return end
    weatherElapsed+=dt
    if weatherElapsed<1/30 then return end
    local step=math.min(weatherElapsed,0.1)
    weatherElapsed=0
    local camera=workspace.CurrentCamera
    if not camera then return end
    local origin=camera.CFrame.Position
    local t=time()
    for i,particle in ipairs(weatherParts) do
        local gust=math.sin(t*0.8+particle.phase)
        particle.pos+=particle.vel*step
        local rel=particle.pos-origin
        local spread=particle.near and 14 or 32
        if rel.Y< -11 or rel.Y>32 or math.abs(rel.X)>spread or math.abs(rel.Z)>spread then
            particle.pos,particle.vel=spawnWeatherPart(origin,appliedWeather,false,particle.near)
        end
        local pos=particle.pos
        if appliedWeather=="Heavy Rain" then
            weatherCFrames[i]=CFrame.lookAt(pos,pos+particle.vel)*CFrame.Angles(math.pi/2,0,0)
        elseif appliedWeather=="Spring" then
            pos+=Vector3.new(gust*0.7,math.sin(t*2+particle.phase)*0.15,0)
            weatherCFrames[i]=CFrame.new(pos)*CFrame.Angles(t*1.1+particle.phase,0.4,gust)
        else
            pos+=Vector3.new(gust*0.5,0,math.cos(t+particle.phase)*0.4)
            weatherCFrames[i]=CFrame.new(pos)
        end
    end
    workspace:BulkMoveTo(weatherMoves,weatherCFrames,Enum.BulkMoveMode.FireCFrameChanged)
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

local ok, modules=pcall(function()
    local client=RS:WaitForChild("Client",10)
    local C=client and client:WaitForChild("Controller_5",10)
    local shared=RS:WaitForChild("Shared",10)
    if not C or not shared then error("Visual client modules unavailable") end
    return {
        -- Normal read-only getters only. No Network, keybind, input or aim modules.
        Combat=require(C.CombatController_5),Entities=require(C.EntityRenderer),
        Movement=require(C.MovementController_5),Physics=require(shared.MovementPhysics),
        Properties=require(shared.PropertyValues),Config=require(shared.Config),
        Inventory=require(C.InventoryController_5),Camera=require(C.CameraController),
        Viewmodel=require(C.ViewmodelController),ControllerFolder=C,SharedFolder=shared,
    }
end)
if not ok then
    scopeLabel.Text="CORE ERROR";vmStatus.Text="Visual modules unavailable";visualStatus.Text=tostring(modules)
    warn("[LUCID Visuals]",modules);return
end
local M=modules
for key,spec in pairs({Items={M.SharedFolder,"ItemLookup"},Blocks={M.SharedFolder,"Blocks"},
    BlockPlacement={M.SharedFolder,"BlockPlacement"},Build={M.ControllerFolder,"BuildController"}}) do
    task.spawn(function()
        local good,value=pcall(function()
            local module=spec[1]:FindFirstChild(spec[2]);if not module then error("Missing "..spec[2]) end
            return require(module)
        end)
        if good and type(value)=="table" then M[key]=value else warn("[LUCID Visuals "..key.."]",value) end
    end)
end

-- Cosmetic-only postrender transforms. Work from actual visible camera descendants
-- (including both held items and bare arms), not from a single cached item table.
do
    local function initCosmeticViewmodel()
    local RESTORE_STEP="LucidRestoreViewmodel"
    local RENDER_STEP="LucidRenderViewmodel"
    local savedParts={}
    local groupHand=setmetatable({},{__mode="k"})
    local swingStart,swingUntil,swingDuration,swingHand=-math.huge,-math.huge,0.35,"Main"
    local previousNativeStart,previousProgress=nil,0
    local warned=false
    local previewRequest=false
    local restoreCosmeticAppearance=function() end
    previewSwing=function()
        if settings.swing=="Classic" then
            vmStatus.Text="Choose a custom swing preset"
            return
        end
        setMenu(false)
        previewRequest=true
        swingDuration=0.48
        swingStart=time()
        swingUntil=swingStart+swingDuration
        swingHand=settings.hand
    end

    local function restore()
        restoreCosmeticAppearance()
        for part,state in pairs(savedParts) do
            if part.Parent then
                pcall(function()
                    part.CFrame=state.cframe
                    if state.size then part.Size=state.size end
                    if state.mesh and state.mesh.Parent==part then state.mesh.Scale=state.meshScale end
                end)
            end
        end
        table.clear(savedParts)
    end

    local function readSwing()
        if previewRequest and time()<swingUntil then return end
        previewRequest=false
        -- Observe the real animation timer, even if getSwing() is reset by the
        -- native renderer at its end. No simulated attacks or input events.
        local start
        if M.Viewmodel.getSwingStartTime then
            local ok,value=pcall(M.Viewmodel.getSwingStartTime)
            if ok and type(value)=="number" then start=value end
        end
        local progress,kind,hand=0,nil,nil
        if M.Viewmodel.getSwing then
            local ok,p,k,h=pcall(M.Viewmodel.getSwing)
            if ok then progress=type(p)=="number" and p or 0; kind=k; hand=h end
        elseif M.Viewmodel.getSwingProgress then
            local ok,p=pcall(M.Viewmodel.getSwingProgress)
            if ok and type(p)=="number" then progress=p end
        end
        if (start and start~=previousNativeStart) or (progress>0 and (previousProgress<=0 or progress+0.12<previousProgress)) then
            if kind~="stab" then
                local d=0.3
                if M.Viewmodel.getSwingDuration then
                    local ok,value=pcall(M.Viewmodel.getSwingDuration)
                    if ok and type(value)=="number" and value>0 then d=value end
                end
                swingDuration=math.clamp(d*1.15,0.32,0.55)
                swingStart=time()
                swingUntil=swingStart+swingDuration
                swingHand=hand=="offhand" and "Offhand" or "Main"
            end
        end
        previousNativeStart=start
        previousProgress=progress
    end

    local function getMainModel()
        if not M.Viewmodel.getShownItemModel then return nil end
        local ok,held=pcall(M.Viewmodel.getShownItemModel)
        if ok and type(held)=="table" and typeof(held.model)=="Instance" then return held.model end
        return nil
    end
    local function gatherParts(group)
        local result={}
        if group:IsA("BasePart") then table.insert(result,group) end
        for _,child in ipairs(group:GetDescendants()) do
            if child:IsA("BasePart") then table.insert(result,child) end
        end
        return result
    end
    -- Original local geometry; no external meshes or game assets are copied.
    -- It follows only verified held camera models, never a world item.
    local skins={Main={pieces={}},Offhand={pieces={}}}
    local glint=nil
    local appearanceSaved={}
    local colors={Violet=Color3.fromRGB(177,111,255),Cyan=Color3.fromRGB(79,237,255),
        Pink=Color3.fromRGB(255,104,181),Gold=Color3.fromRGB(255,204,92),
        Emerald=Color3.fromRGB(72,235,137),Crimson=Color3.fromRGB(255,61,73),Pearl=Color3.fromRGB(235,240,255)}
    -- Original layered silhouettes with wrapped grips, sculpted guards and
    -- three-dimensional metal bevels. All coordinates are normalized to the held item.
    local skinDefinitions,totemDefinitions=(function()
        local swords,totems={},{}
        local function c(r,g,b) return Color3.fromRGB(r,g,b) end
        local function add(list,p,s,color,material,rot,shape)
            list[#list+1]={p,s,color,material,rot or 0,shape}
        end
        local function strip(list,x1,y1,x2,y2,z,width,depth,color,material)
            local dx,dy=x2-x1,y2-y1
            add(list,{(x1+x2)/2,(y1+y2)/2,z},{width,math.sqrt(dx*dx+dy*dy)+.006,depth},
                color,material,math.deg(math.atan2(-dx,dy)))
        end
        local function grip(list,base,trim,wrap,width)
            width=width or .07
            add(list,{0,-.344,0},{width,.232,width},base,"SmoothPlastic")
            add(list,{0,-.465,0},{.047,width*1.65,width*1.65},trim,"Metal",{0,0,90},"Cylinder")
            add(list,{0,-.223,0},{.035,width*1.55,width*1.55},trim,"Metal",{0,0,90},"Cylinder")
            for i=0,5 do
                add(list,{0,-.433+i*.035,0},{.011,width*1.18,width*1.18},wrap,"Metal",{0,0,90},"Cylinder")
            end
        end
        local function gem(list,x,y,z,size,color)
            add(list,{x,y,z},{size,size,size*.6},color,"Glass",{0,0,45})
            add(list,{x,y,z},{size*.48,size*.48,size*.66},color:Lerp(c(255,255,255),.35),"Neon",45)
        end
        local function guard(list,w,metal,trim,stone,sweep)
            add(list,{0,-.196,0},{w*.68,.046,.09},metal,"Metal")
            for _,side in ipairs({-1,1}) do
                strip(list,side*w*.19,-.196,side*w*.51,-.196+(sweep or .045),0,.05,.083,metal,"Metal")
                strip(list,side*w*.19,-.174,side*w*.52,-.174+(sweep or .045),0,.014,.091,trim,"Metal")
                add(list,{side*w*.51,-.196+(sweep or .045),0},{.051,.053,.085},trim,"Metal",45)
            end
            for _,z in ipairs({-.051,.051}) do gem(list,0,-.19,z,.067,stone) end
        end
        -- A stepped, beveled blade profile. Thin stacked terraces give the
        -- silhouette a pronounced taper while narrow edge rails catch the light.
        local function blade(list,profile,depth,body,edge,core,glow)
            for i=1,#profile-1 do
                local a,b=profile[i],profile[i+1]
                local h=b[1]-a[1]
                local n=math.max(1,math.ceil(h/.046))
                for j=0,n-1 do
                    local t=(j+.5)/n
                    local y=a[1]+h*t
                    local x=a[2]+(b[2]-a[2])*t
                    local w=a[3]+(b[3]-a[3])*t
                    add(list,{x,y,0},{math.max(.009,w*2),h/n+.001,depth*.62},body,"Metal")
                    if w>.022 then
                        add(list,{x,y,0},{w*1.40,h/n+.001,depth},core,"Metal")
                    end
                end
                for _,side in ipairs({-1,1}) do
                    strip(list,a[2]+side*a[3],a[1],b[2]+side*b[3],b[1],0,.012,depth*.68,edge,"Metal")
                    if glow then
                        for _,z in ipairs({-depth*.51,depth*.51}) do
                            strip(list,a[2]+side*a[3]*.28,a[1]+.003,b[2]+side*b[3]*.28,b[1]-.003,z,.008,.008,glow,"Neon")
                        end
                    end
                end
            end
        end
        local p={};grip(p,c(26,42,59),c(156,221,240),c(72,137,171))
        guard(p,.31,c(47,94,127),c(167,235,255),c(92,237,255),.065)
        blade(p,{{-.17,0,.074},{-.075,0,.104},{.235,0,.086},{.365,0,.058},{.49,0,.004}},.072,
            c(48,117,166),c(194,244,255),c(87,179,220),c(130,242,255))
        swords.Prism=p
        p={};grip(p,c(19,21,30),c(188,151,83),c(105,83,56),.065)
        add(p,{0,-.205,0},{.048,.195,.16},c(179,142,75),"Metal",{0,0,90},"Cylinder")
        add(p,{0,-.186,0},{.022,.114,.10},c(226,199,147),"Metal",{0,0,90},"Cylinder")
        blade(p,{{-.175,0,.054},{.08,.005,.046},{.28,.029,.039},{.405,.062,.032},{.49,.113,.003}},.043,
            c(105,118,144),c(242,246,255),c(184,197,214))
        for _,z in ipairs({-.023,.023}) do
            for i=0,2 do add(p,{0,-.411+i*.055,z},{.031,.031,.013},c(215,176,112),"Metal",45) end
        end
        swords.Katana=p
        p={};grip(p,c(23,18,33),c(113,81,158),c(71,44,114),.09)
        guard(p,.36,c(39,29,53),c(130,82,199),c(200,114,255),-.062)
        blade(p,{{-.17,0,.083},{-.08,0,.125},{.19,0,.115},{.37,0,.087},{.49,0,.004}},.095,
            c(24,22,32),c(141,90,201),c(49,38,64),c(170,93,255))
        for _,s in ipairs({-1,1}) do
            add(p,{s*.124,-.07,0},{.043,.18,.073},c(75,45,111),"Metal",s*26)
            gem(p,0,.11,s*.052,.05,c(202,109,255))
        end
        swords.Obsidian=p
        p={};grip(p,c(21,46,68),c(175,223,248),c(79,142,179))
        guard(p,.29,c(87,152,187),c(216,246,255),c(130,230,255),.075)
        blade(p,{{-.17,0,.065},{-.03,0,.108},{.18,.012,.09},{.31,-.011,.065},{.49,0,.005}},.072,
            c(94,159,201),c(220,252,255),c(164,218,237),c(203,250,255))
        for _,s in ipairs({-1,1}) do
            add(p,{s*.11,-.04,0},{.044,.18,.047},c(165,232,255),"Glass",-s*31)
            add(p,{s*.079,.34,0},{.037,.123,.039},c(202,244,255),"Glass",s*23)
        end
        swords.Frostbite=p
        p={};grip(p,c(19,30,39),c(96,159,172),c(51,78,100))
        guard(p,.32,c(30,48,62),c(96,187,190),c(78,245,219),-.045)
        blade(p,{{-.17,-.03,.073},{-.04,-.055,.084},{.15,-.025,.105},{.31,.064,.082},{.43,.144,.043},{.49,.19,.003}},.079,
            c(24,35,51),c(91,225,209),c(49,80,94),c(83,235,209))
        add(p,{-.137,-.09,0},{.043,.19,.07},c(74,146,158),"Metal",-32)
        add(p,{-.122,.052,0},{.023,.13,.048},c(102,234,212),"Neon",-24)
        swords["Void Fang"]=p
        p={};grip(p,c(48,34,25),c(240,190,75),c(135,91,41))
        guard(p,.35,c(159,101,28),c(255,224,132),c(255,188,65),.058)
        blade(p,{{-.17,0,.067},{-.06,0,.089},{.235,0,.073},{.37,0,.051},{.49,0,.004}},.064,
            c(168,111,35),c(255,230,158),c(234,183,74),c(255,231,124))
        for _,z in ipairs({-.04,.04}) do
            add(p,{0,-.045,z},{.07,.07,.02},c(255,211,113),"Metal",45)
            gem(p,0,-.045,z,.043,c(255,241,168))
        end
        swords.Solar=p
        -- Original luxury relics: clipped metallic frames, inset cores and
        -- multi-layer fins. The previous five themes and grip size are retained.
        local function pedestal(list,metal,trim,core)
            for i,v in ipairs({{-.455,.035,.29,.21},{-.415,.045,.34,.25},{-.365,.045,.25,.19},{-.317,.045,.19,.16}}) do
                add(list,{0,v[1],0},{v[2],v[3],v[4]},i%2==0 and trim or metal,"Metal",{0,0,90},"Cylinder")
            end
            add(list,{0,-.265,0},{.16,.13,.15},metal,"Metal",45)
            for _,z in ipairs({-.083,.083}) do gem(list,0,-.28,z,.055,core) end
        end
        local function radial(list,a,r1,y1,r2,y2,w,d,color,material)
            local r=(r1+r2)*.5
            add(list,{math.cos(a)*r,(y1+y2)*.5,math.sin(a)*r},
                {w,math.sqrt((r2-r1)^2+(y2-y1)^2)+.003,d},color,material,{0,-math.deg(a),math.deg(math.atan2(-(r2-r1),y2-y1))})
        end
        local function halo(list,y,r,w,color)
            for i=0,11 do
                local a=(i+.5)*math.pi/6
                add(list,{math.cos(a)*r,y,math.sin(a)*r},{w,w,r*2*math.tan(math.pi/12)},color,"Metal",{0,-math.deg(a),0})
            end
        end
        p={};pedestal(p,c(42,72,97),c(183,225,247),c(102,238,255))
        add(p,{0,-.13,0},{.18,.24,.14},c(68,115,156),"Metal",45)
        add(p,{0,.123,0},{.29,.29,.29},c(75,153,220),"Glass",0,"Ball")
        add(p,{0,.123,0},{.155,.155,.155},c(138,246,255),"Neon",0,"Ball")
        halo(p,.125,.195,.022,c(186,226,250));halo(p,-.049,.137,.018,c(130,192,232))
        for i=0,5 do
            local a=i*math.pi/3
            radial(p,a,.1,-.17,.216,.075,.035,.043,c(116,180,210),"Metal")
            radial(p,a,.216,.075,.17,.285,.032,.035,c(206,240,255),"Metal")
            add(p,{math.cos(a)*.177,.30,math.sin(a)*.177},{.048,.084,.048},c(115,241,255),"Neon",{0,-math.deg(a),28})
        end
        for _,sign in ipairs({-1,1}) do
            strip(p,sign*.08,-.22,sign*.32,.02,0,.055,.08,c(65,118,160),"Metal")
            strip(p,sign*.32,.02,sign*.29,.25,0,.032,.07,c(183,224,246),"Metal")
            gem(p,sign*.29,.285,0,.064,c(96,238,255))
        end
        add(p,{0,.365,0},{.06,.091,.06},c(178,250,255),"Neon",45)
        totems.Astral=p
        p={};pedestal(p,c(39,42,55),c(143,152,174),c(247,62,81))
        add(p,{0,-.055,0},{.245,.32,.19},c(53,58,75),"Metal")
        add(p,{0,.16,0},{.22,.22,.21},c(83,89,109),"Metal",45)
        for _,z in ipairs({-.112,.112}) do
            add(p,{0,.05,z},{.173,.245,.031},c(28,30,44),"Metal",45)
            gem(p,0,.08,z,.112,c(248,56,74))
            for i=1,3 do add(p,{0,-.09-i*.036,z},{.115-i*.021,.014,.028},c(158,169,188),"Metal") end
        end
        for _,s in ipairs({-1,1}) do
            add(p,{s*.235,.07,0},{.19,.22,.22},c(54,58,75),"Metal",s*18)
            add(p,{s*.29,.085,0},{.096,.245,.26},c(129,140,164),"Metal",s*18)
            add(p,{s*.19,-.135,0},{.115,.17,.19},c(77,83,103),"Metal",-s*13)
            for _,z in ipairs({-.141,.141}) do
                strip(p,s*.21,-.035,s*.265,.14,z,.031,.023,c(255,66,85),"Neon")
                for i=0,2 do add(p,{s*(.19+i*.04),.17,z},{.025,.025,.023},c(191,204,217),"Metal",45) end
            end
        end
        add(p,{0,.333,0},{.215,.055,.19},c(149,161,182),"Metal")
        add(p,{0,.372,0},{.13,.027,.12},c(252,74,95),"Neon")
        totems.Ironclad=p
        p={};pedestal(p,c(61,109,145),c(185,229,248),c(182,251,255))
        add(p,{0,-.11,0},{.21,.31,.19},c(89,157,191),"Metal",45)
        for i=0,4 do
            local a=i*math.pi*2/5
            local r=i==0 and 0 or .152
            local x,z=math.cos(a)*r,math.sin(a)*r
            local y=i==0 and .17 or .055+.025*math.sin(a)
            local h=i==0 and .39 or .27
            local w=i==0 and .165 or .106
            add(p,{x,y,z},{w,h,w},c(135+i*10,215+i*4,247),"Glass",{0,-math.deg(a)+45,i==0 and 0 or -22})
            add(p,{x,y+h*.49,z},{w*.70,w*.70,w*.70},c(220,249,255),"Glass",{0,45,45})
            add(p,{x,y,z},{w*.26,h*.77,w*.26},c(184,250,255),"Neon",{0,-math.deg(a)+45,i==0 and 0 or -22})
            radial(p,a,.075,-.245,.19,-.04,.04,.055,c(165,216,240),"Metal")
        end
        for _,s in ipairs({-1,1}) do
            add(p,{s*.26,.02,0},{.055,.23,.074},c(157,226,252),"Glass",-s*37)
            gem(p,s*.24,.235,0,.058,c(224,251,255))
        end
        totems.Glacier=p
        p={};pedestal(p,c(145,99,36),c(248,208,112),c(240,75,105))
        add(p,{0,-.075,0},{.24,.35,.19},c(173,123,42),"Metal",45)
        add(p,{0,.14,0},{.23,.25,.21},c(239,185,69),"Metal",45)
        for _,z in ipairs({-.12,.12}) do
            add(p,{0,.07,z},{.17,.22,.028},c(97,52,44),"Metal",45)
            gem(p,0,.07,z,.126,c(211,43,78))
        end
        for _,s in ipairs({-1,1}) do
            for i=0,4 do
                local x=.36-i*.045;local y=.145+i*.062
                strip(p,s*.102,-.17+i*.065,s*x,y,0,.051,.098,c(213+i*8,151+i*17,54+i*13),"Metal")
                strip(p,s*.113,-.15+i*.065,s*x,y+.008,-.055,.011,.015,c(255,223,142),"Metal")
                strip(p,s*.113,-.15+i*.065,s*x,y+.008,.055,.011,.015,c(255,223,142),"Metal")
            end
            gem(p,s*.23,.13,-.071,.063,c(220,48,77));gem(p,s*.23,.13,.071,.063,c(220,48,77))
        end
        add(p,{0,.335,0},{.18,.05,.18},c(236,186,64),"Metal",45)
        gem(p,0,.414,0,.105,c(244,68,104))
        totems.Regal=p
        p={};pedestal(p,c(28,27,48),c(128,86,185),c(171,93,255))
        add(p,{0,-.14,0},{.19,.25,.16},c(39,33,65),"Metal",45)
        add(p,{0,.101,0},{.255,.27,.25},c(77,43,134),"Glass",{0,45,45})
        add(p,{0,.101,0},{.135,.145,.135},c(183,107,255),"Neon",{0,45,45})
        for i=0,5 do
            local a=i*math.pi/3+math.pi/6
            radial(p,a,.093,-.23,.225,-.02,.054,.062,c(61,42,100),"Metal")
            radial(p,a,.225,-.02,.27,.19,.045,.05,c(92,58,145),"Metal")
            radial(p,a,.27,.19,.145,.36,.038,.045,c(155,91,224),"Metal")
            local r=.252;add(p,{math.cos(a)*r,.175,math.sin(a)*r},{.032,.094,.035},c(196,106,255),"Neon",{0,-math.deg(a),-14})
        end
        for _,s in ipairs({-1,1}) do gem(p,s*.15,.38,0,.07,c(189,113,255)) end
        add(p,{0,.41,0},{.05,.075,.05},c(192,121,255),"Neon",45)
        totems.Void=p
        return swords,totems
    end)()
    -- Refined maces preserve each theme, while rebuilding the head profile
    -- with graduated collars, chamfer-like layers, and detailed radial frames.
    local maceDefinitions=(function()
        local result={}
        local function c(r,g,b) return Color3.fromRGB(r,g,b) end
        local function add(list,p,s,color,material,rot,shape) list[#list+1]={p,s,color,material,rot or 0,shape} end
        local function collar(list,y,w,h,color)
            add(list,{0,y,0},{h,w,w},color,"Metal",{0,0,90},"Cylinder")
        end
        local function radial(list,a,r1,y1,r2,y2,w,d,color,material)
            local r=(r1+r2)/2
            add(list,{math.cos(a)*r,(y1+y2)*.5,math.sin(a)*r},{w,math.sqrt((r2-r1)^2+(y2-y1)^2)+.003,d},color,material,{0,-math.deg(a),math.deg(math.atan2(-(r2-r1),y2-y1))})
        end
        local function shaft(list,metal,grip,trim,core)
            add(list,{0,-.145,0},{.068,.57,.068},metal,"Metal")
            add(list,{0,-.33,0},{.084,.25,.084},grip,"SmoothPlastic")
            collar(list,-.473,.12,.038,trim);collar(list,-.443,.098,.017,metal)
            for i=0,5 do collar(list,-.421+i*.039,.098,.012,trim) end
            collar(list,-.192,.134,.033,trim);collar(list,-.163,.101,.022,metal)
            collar(list,.025,.121,.046,metal);collar(list,.055,.168,.026,trim)
            for _,z in ipairs({-.039,.039}) do add(list,{0,-.061,z},{.019,.13,.014},core,"Neon") end
        end
        local p={};shaft(p,c(59,82,106),c(23,33,49),c(172,219,241),c(117,239,255))
        add(p,{0,.252,0},{.286,.286,.286},c(69,145,204),"Glass",0,"Ball")
        add(p,{0,.252,0},{.165,.165,.165},c(124,239,255),"Neon",0,"Ball")
        for i=0,7 do
            local a=i*math.pi/4
            radial(p,a,.083,.061,.17,.16,.04,.045,c(119,176,208),"Metal")
            radial(p,a,.17,.16,.187,.326,.032,.045,c(182,223,246),"Metal")
            radial(p,a,.187,.326,.069,.423,.034,.041,c(159,205,234),"Metal")
            add(p,{math.cos(a)*.201,.248,math.sin(a)*.201},{.027,.073,.026},c(113,244,255),"Neon",{0,-math.deg(a),-7})
        end
        collar(p,.435,.145,.028,c(198,229,248));add(p,{0,.475,0},{.064,.078,.064},c(164,246,255),"Neon",{0,45,45})
        result.Astral=p
        p={};shaft(p,c(67,72,87),c(28,27,35),c(136,148,174),c(255,66,87))
        add(p,{0,.247,0},{.37,.22,.25},c(47,50,67),"Metal")
        add(p,{0,.247,0},{.28,.27,.28},c(70,79,98),"Metal")
        add(p,{0,.247,0},{.19,.295,.185},c(82,91,111),"Metal")
        for _,s in ipairs({-1,1}) do
            add(p,{s*.207,.247,0},{.075,.271,.286},c(104,114,135),"Metal")
            add(p,{s*.248,.247,0},{.027,.234,.25},c(158,168,190),"Metal")
            add(p,{s*.265,.247,0},{.011,.185,.195},c(68,74,92),"Metal")
            for _,z in ipairs({-.147,.147}) do
                add(p,{s*.161,.247,z},{.072,.166,.017},c(135,147,172),"Metal",s*13)
                add(p,{s*.082,.247,z},{.032,.185,.021},c(243,54,78),"Neon",s*25)
                for _,y in ipairs({.173,.323}) do add(p,{s*.216,y,z},{.025,.025,.023},c(194,204,219),"Metal",45) end
            end
        end
        for _,z in ipairs({-.151,.151}) do
            add(p,{0,.247,z},{.105,.105,.024},c(30,34,49),"Metal",45)
            add(p,{0,.247,z},{.063,.063,.029},c(255,75,96),"Neon",45)
        end
        add(p,{0,.412,0},{.16,.038,.19},c(129,146,173),"Metal")
        result.Ironclad=p
        p={};shaft(p,c(52,87,117),c(24,43,61),c(168,217,243),c(185,249,255))
        collar(p,.092,.225,.04,c(132,193,229))
        add(p,{0,.275,0},{.195,.35,.195},c(134,211,247),"Glass",{0,45,0})
        add(p,{0,.275,0},{.076,.27,.076},c(199,251,255),"Neon",{0,45,0})
        add(p,{0,.462,0},{.121,.121,.121},c(205,247,255),"Glass",{0,45,45})
        for i=0,4 do
            local a=i*math.pi*2/5;local ca,sa=math.cos(a),math.sin(a)
            local y=.226+.018*math.sin(a*2)
            radial(p,a,.081,.064,.175,.16,.045,.061,c(172,225,250),"Metal")
            add(p,{ca*.152,y,sa*.152},{.10,.22,.105},c(110+i*15,204+i*8,248),"Glass",{0,-math.deg(a)+45,-24})
            add(p,{ca*.19,y+.105,sa*.19},{.073,.073,.073},c(198,242,255),"Glass",{0,-math.deg(a)+45,45})
            radial(p,a,.152,.14,.192,.29,.017,.024,c(172,245,255),"Neon")
        end
        result.Glacier=p
        p={};shaft(p,c(141,98,37),c(51,30,29),c(239,194,88),c(255,190,84))
        add(p,{0,.253,0},{.273,.273,.273},c(151,102,31),"Metal",0,"Ball")
        collar(p,.119,.19,.04,c(229,178,65));collar(p,.39,.17,.033,c(244,200,94))
        for i=0,7 do
            local a=i*math.pi/4;local ca,sa=math.cos(a),math.sin(a)
            radial(p,a,.085,.109,.183,.196,.059,.055,c(221,168,55),"Metal")
            radial(p,a,.183,.196,.185,.304,.083,.047,c(241,195,77),"Metal")
            radial(p,a,.185,.304,.085,.398,.053,.046,c(252,212,105),"Metal")
            add(p,{ca*.216,.252,sa*.216},{.036,.104,.041},c(255,227,144),"Metal",{0,-math.deg(a),0})
            add(p,{ca*.211,.252,sa*.211},{.051,.051,.051},c(192,39,73),"Glass",{0,-math.deg(a),45})
        end
        collar(p,.433,.12,.027,c(229,177,73));add(p,{0,.475,0},{.081,.084,.081},c(233,70,111),"Glass",{0,45,45})
        result.Regal=p
        return result
    end)()
    local function rememberProperty(object,key,value)
        local state=appearanceSaved[object]
        if not state then state={};appearanceSaved[object]=state end
        if state[key]==nil then state[key]=object[key] end
        object[key]=value
    end
    local function restoreAppearance()
        for object,state in pairs(appearanceSaved) do
            if object.Parent then
                for key,value in pairs(state) do pcall(function() object[key]=value end) end
            end
        end
        table.clear(appearanceSaved)
    end
    local function clearSkin(state)
        if state.model then state.model:Destroy() end
        state.model,state.style,state.camera,state.source,state.anchor,state.kind=nil,nil,nil,nil,nil,nil
        state.up,state.back=nil,nil
        state.orbit,state.orbitParts,state.echo,state.echoParts=nil,nil,nil,nil
        state.echoSamples,state.echoLast=nil,nil
        table.clear(state.pieces)
    end
    local function clearGlint()
        if glint then glint:Destroy();glint=nil end
    end
    local function clearCosmetics()
        restoreAppearance()
        for _,state in pairs(skins) do clearSkin(state) end
        clearGlint()
    end
    local function buildSkin(state,camera,style,source,definition,kind)
        clearSkin(state)
        local name=({mace="LucidOriginalMace",sword="LucidOriginalSword",totem="LucidOriginalTotem"})[kind]
        state.model=make("Model",camera,{Name=name})
        state.style,state.camera,state.source,state.kind=style,camera,source,kind
        for _,def in ipairs(definition) do
            local part=make("Part",state.model,{Name="CosmeticDetail",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
                CastShadow=false,Material=Enum.Material[def[4]],Color=def[3],Size=Vector3.new(.01,.01,.01),
                Shape=Enum.PartType[def[6] or "Block"],Transparency=def[4]=="Glass" and .22 or 0})
            local x,y,z=0,0,0
            if type(def[5])=="table" then x,y,z=table.unpack(def[5]) else z=def[5] or 0 end
            state.pieces[#state.pieces+1]={part=part,offset=Vector3.new(table.unpack(def[1])),size=Vector3.new(table.unpack(def[2])),
                rotation=CFrame.Angles(math.rad(x),math.rad(y),math.rad(z)),baseColor=def[3]}
        end
    end
    local function heldItemFrame(state,parts,camera)
        local anchor=state.anchor
        if not anchor or not anchor.Parent or not table.find(parts,anchor) then
            local best=-1
            for _,part in ipairs(parts) do
                local score=part.Size.X+part.Size.Y+part.Size.Z
                if score>best then anchor,best=part,score end
            end
            state.anchor=anchor;state.up,state.back=nil,nil
        end
        if not anchor then return end
        local minimum,maximum=nil,nil
        for _,part in ipairs(parts) do
            local cf=anchor.CFrame:ToObjectSpace(part.CFrame)
            local half=part.Size/2
            local extent=cf.XVector:Abs()*half.X+cf.YVector:Abs()*half.Y+cf.ZVector:Abs()*half.Z
            local lo,hi=cf.Position-extent,cf.Position+extent
            minimum=minimum and minimum:Min(lo) or lo
            maximum=maximum and maximum:Max(hi) or hi
        end
        if not minimum then return end
        local span=maximum-minimum
        if not state.up then
            local axes={{v=Vector3.new(1,0,0),size=span.X},{v=Vector3.new(0,1,0),size=span.Y},{v=Vector3.new(0,0,1),size=span.Z}}
            table.sort(axes,function(a,b) return a.size>b.size end)
            local desired=anchor.CFrame:VectorToObjectSpace(camera.CFrame.UpVector-camera.CFrame.RightVector*.55)
            if state.kind=="totem" then
                -- Unlike diagonal weapon sprites, a relic must stay upright.
                desired=anchor.CFrame:VectorToObjectSpace(camera.CFrame.UpVector)
                local a,b=axes[1].v,axes[2].v
                state.up=math.abs(a:Dot(desired))>=math.abs(b:Dot(desired)) and a or b
                state.up=state.up*(state.up:Dot(desired)>=0 and 1 or -1)
            else
                local function signed(axis) return axis*(axis:Dot(desired)>=0 and 1 or -1) end
                state.up=signed(axes[1].v)
                if axes[2].size>axes[1].size*.60 then state.up=(state.up+signed(axes[2].v)).Unit end
            end
            state.back=axes[3].v
            if anchor.CFrame:VectorToWorldSpace(state.back):Dot(camera.CFrame.LookVector)>0 then state.back=-state.back end
        end
        local right=state.up:Cross(state.back).Unit
        local length=math.clamp(state.up:Abs():Dot(span)*.88,.08,6)
        return anchor.CFrame*CFrame.fromMatrix((minimum+maximum)/2,right,state.up,state.back),length
    end
    local function glintColor(now)
        local speed=settings.glintSpeed=="Slow" and .55 or settings.glintSpeed=="Fast" and 2 or 1
        local color=colors[settings.glintColor]
        if settings.glintColor=="Rainbow" then color=Color3.fromHSV((now*speed*.18)%1,.76,1)
        elseif settings.glintColor=="Aurora" then color=Color3.fromRGB(62,240,194):Lerp(Color3.fromRGB(129,109,255),.5+.5*math.sin(now*speed*1.7))
        elseif settings.glintColor=="Sunset" then color=Color3.fromRGB(255,171,68):Lerp(Color3.fromRGB(238,85,155),.5+.5*math.sin(now*speed*1.7)) end
        return color,speed
    end
    local function getOffhandModel(vm,main,info,camera)
        if not info or info.kind~="totem" then return nil end
        -- Only accept an actual held model: never hide an arm or unrelated
        -- camera geometry. If the native API supplies an explicit other hand,
        -- prefer it; otherwise use the unique item sibling or a named match.
        local function eligible(model)
            return typeof(model)=="Instance" and (model:IsA("Model") or model:IsA("BasePart"))
                and model:IsDescendantOf(vm) and model~=main
                and (not main or (not main:IsDescendantOf(model) and not model:IsDescendantOf(main)))
                and model.Name~="Arm" and model.Name~="LeftArm"
                and not model:FindFirstChild("Arm",true) and not model:FindFirstChild("LeftArm",true)
                and #gatherParts(model)>0
        end
        if M.Viewmodel.getShownItemModel then
            local ok,shown=pcall(M.Viewmodel.getShownItemModel,"offhand")
            if ok and type(shown)=="table" and eligible(shown.model) then return shown.model end
        end
        local exact,unique,count=nil,nil,0
        for _,group in ipairs(vm:GetChildren()) do
            if eligible(group) then
                local name=string.lower(group.Name)
                local matched=name:find("totem",1,true)~=nil
                if not matched and info.heldModel then
                    matched=name==string.lower(info.heldModel)
                    if not matched then matched=group:FindFirstChild(info.heldModel,true)~=nil end
                end
                if matched then
                    if exact then return nil end
                    exact=group
                end
                -- The existing viewmodel uses sibling held-item models. When
                -- main is empty, do not infer a hand from an ambiguous group.
                if main then unique=group;count=count+1
                elseif not M.Inventory.getSelectedItemInfo() then
                    local parts=gatherParts(group)
                    local x=0
                    for _,part in ipairs(parts) do x=x+camera.CFrame:PointToObjectSpace(part.Position).X end
                    if x/#parts<0 then unique=group;count=count+1 end
                end
            end
        end
        return exact or (count==1 and unique or nil)
    end
    -- Optional first-person cosmetics. Local geometry follows only the
    -- already verified replacement model, and is destroyed with that model.
    local function effectPart(parent,name)
        return make("Part",parent,{Name=name,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,
            CastShadow=false,Material=Enum.Material.Neon,Transparency=1,Size=Vector3.new(.01,.01,.01)})
    end
    local function clearOrbit(state)
        if state.orbit then state.orbit:Destroy();state.orbit=nil;state.orbitParts=nil end
    end
    local function clearEcho(state)
        if state.echo then state.echo:Destroy();state.echo=nil;state.echoParts=nil end
        state.echoSamples=nil;state.echoLast=nil
    end
    local function renderRelicEffects(state,cf,length,camera,now)
        local color=utility.visualColor(settings.relicColor,now)
        if settings.relicOrbit then
            if not state.orbit then
                state.orbit=make("Folder",state.model,{Name="RuneOrbit"});state.orbitParts={}
                for i=1,12 do state.orbitParts[i]=effectPart(state.orbit,"Rune") end
            end
            local radius=(state.kind=="totem" and .42 or state.kind=="mace" and .31 or .18)*length
            local y=(state.kind=="mace" and .25 or .12)*length
            local speed=settings.relicSpeed=="Slow" and .75 or settings.relicSpeed=="Fast" and 2.4 or 1.5
            for i,part in ipairs(state.orbitParts) do
                local a=now*speed+(i-1)*math.pi/6
                local lift=math.sin(a*2)*length*.07
                local pos=Vector3.new(math.cos(a)*radius,y+lift,math.sin(a)*radius)
                part.CFrame=cf*CFrame.new(pos)*CFrame.Angles(a*.4,a,math.pi/4)
                local v=length*(i%3==0 and .032 or .017)
                part.Size=Vector3.new(v,v*(i%3==0 and 1.7 or 1),v)
                part.Color=color:Lerp(Color3.fromRGB(253,252,255),i%3==0 and .4 or 0)
                part.Transparency=i%3==0 and .12 or .37
            end
        else clearOrbit(state) end
        if not settings.swingEcho or state.kind=="totem" or state~=skins.Main then clearEcho(state);return end
        local duration=settings.echoLength=="Short" and .12 or settings.echoLength=="Long" and .34 or .22
        -- Observe the existing real/preview animation; store samples in camera
        -- space so turning the camera does not paint trails around the map.
        local active=now<swingUntil and swingHand=="Main"
        local samples=state.echoSamples or {};state.echoSamples=samples
        if active and (not state.echoLast or now-state.echoLast>=.020) then
            state.echoLast=now
            local tip=camera.CFrame:PointToObjectSpace((cf*CFrame.new(0,length*.40,0)).Position)
            if #samples==0 or (tip-samples[#samples].point).Magnitude>length*.018 then
                samples[#samples+1]={point=tip,t=now}
                if #samples>16 then table.remove(samples,1) end
            end
        end
        while #samples>0 and now-samples[1].t>=duration do table.remove(samples,1) end
        if #samples<2 then
            if state.echo then for _,p in ipairs(state.echoParts) do p.Transparency=1 end end
            if not active and #samples==0 then clearEcho(state) end
            return
        end
        if not state.echo then
            state.echo=make("Folder",state.model,{Name="SwingEcho"});state.echoParts={}
            for i=1,15 do state.echoParts[i]=effectPart(state.echo,"EchoSegment") end
        end
        local shade=utility.visualColor(settings.echoColor,now)
        for i,p in ipairs(state.echoParts) do
            local a,b=samples[i],samples[i+1]
            if a and b then
                local start,finish=camera.CFrame:PointToWorldSpace(a.point),camera.CFrame:PointToWorldSpace(b.point)
                local delta=(finish-start).Magnitude
                local age=math.clamp((now-a.t)/duration,0,1)
                if delta>length*.005 and delta<length*1.6 then
                    local w=math.max(.006,length*.033*(1-age))
                    p.Size=Vector3.new(w,w,delta);p.CFrame=CFrame.lookAt((start+finish)*.5,finish)
                    p.Color=shade:Lerp(Color3.fromRGB(255,255,255),.3*(1-age));p.Transparency=.13+.87*age
                else p.Transparency=1 end
            else p.Transparency=1 end
        end
    end
    local function renderSkin(state,source,info,camera,color,speed,now)
        if not source or not info then clearSkin(state);return false,nil,{} end
        local parts=gatherParts(source)
        if #parts==0 then clearSkin(state);return false,nil,parts end
        local style,definition
        if info.kind=="mace" then style=settings.maceSkin;definition=maceDefinitions[style]
        elseif info.kind=="sword" then style=settings.swordSkin;definition=skinDefinitions[style]
        elseif info.kind=="totem" then style=settings.totemSkin;definition=totemDefinitions[style] end
        if not definition then clearSkin(state);return false,source,parts end
        if not state.model or state.style~=style or state.kind~=info.kind or state.camera~=camera or state.source~=source then
            buildSkin(state,camera,style,source,definition,info.kind)
        end
        local cf,length=heldItemFrame(state,parts,camera)
        if not cf then clearSkin(state);return false,source,parts end
        local pulse=color and (.08+.20*(.5+.5*math.sin(now*speed*3))) or 0
        for _,p in ipairs(state.pieces) do
            p.part.Size=p.size*length
            p.part.CFrame=cf*CFrame.new(p.offset*length)*p.rotation
            p.part.Color=color and p.baseColor:Lerp(color,pulse) or p.baseColor
        end
        renderRelicEffects(state,cf,length,camera,now)
        for _,part in ipairs(parts) do rememberProperty(part,"LocalTransparencyModifier",1) end
        for _,child in ipairs(source:GetDescendants()) do
            if child:IsA("SurfaceGui") then rememberProperty(child,"Enabled",false)
            elseif child:IsA("Decal") or child:IsA("Texture") then rememberProperty(child,"Transparency",1) end
        end
        return true,state.model,parts
    end
    local function drawCosmetics(main,camera,vm)
        local info=M.Inventory.getSelectedItemInfo()
        local now=time()
        local color,speed=glintColor(now)
        local custom,target,parts=renderSkin(skins.Main,main,info,camera,color,speed,now)
        local offInfo,offModel
        if settings.totemSkin~="Default" and M.Items and M.Inventory.getOffhandStack_5 then
            local stack=M.Inventory.getOffhandStack_5()
            offInfo=stack and M.Items[stack.itemId]
            offModel=getOffhandModel(vm,main,offInfo,camera)
        end
        renderSkin(skins.Offhand,offModel,offInfo,camera,color,speed,now)
        local enchanted=info and (info.hasGlint==true or (type(info.enchantmentLookup)=="table" and next(info.enchantmentLookup)~=nil))
        if target and color and (custom or enchanted) then
            if not glint or glint.Parent~=camera then
                clearGlint()
                glint=make("Highlight",camera,{Name="LucidCustomGlint",DepthMode=Enum.HighlightDepthMode.Occluded})
            end
            local pulse=.5+.5*math.sin(now*speed*3)
            glint.Adornee=target;glint.FillColor=color;glint.OutlineColor=color
            glint.FillTransparency=.82-.13*pulse;glint.OutlineTransparency=.85-.17*pulse
            if not custom then
                for _,part in ipairs(parts) do rememberProperty(part,"Color",part.Color:Lerp(color,.1+.13*pulse)) end
                for _,child in ipairs(main:GetDescendants()) do
                    if child:IsA("Decal") or child:IsA("Texture") then rememberProperty(child,"Color3",child.Color3:Lerp(color,.1+.13*pulse)) end
                end
            end
        else clearGlint() end
    end
    restoreCosmeticAppearance=restoreAppearance
    local function determineHand(group,parts,main,cameraCF)
        if group.Name=="Arm" then return "Main" end
        if group.Name=="LeftArm" then return "Offhand" end
        if main and (group==main or main:IsDescendantOf(group) or group:IsDescendantOf(main)) then
            groupHand[group]="Main"
            return "Main"
        end
        -- Items are placed in sibling models owned by the native viewmodel.
        -- When the main model is known every other held-item group is the offhand.
        if main then
            groupHand[group]="Offhand"
            return "Offhand"
        end
        local cached=groupHand[group]
        if cached then return cached end
        local x=0
        for _,part in ipairs(parts) do
            x+=cameraCF:PointToObjectSpace(part.Position).X
        end
        local side=x/#parts<0 and "Offhand" or "Main"
        groupHand[group]=side
        return side
    end
    local function transformFor(side)
        local state=settings[side]
        local offset=Vector3.new(state.x,state.y,state.z)
        local rotation=CFrame.Angles(math.rad(state.pitch),math.rad(state.yaw),math.rad(state.roll))
        local animated=false
        if settings.swing~="Classic" and swingHand==side and time()<swingUntil then
            local p=math.clamp((time()-swingStart)/swingDuration,0,1)
            local a=math.sin(math.pi*p)
            local sign=side=="Main" and 1 or -1
            if settings.swing=="Smooth" then
                offset+=Vector3.new(-sign*0.13*a,0.07*a,-0.13*a)
                rotation*=CFrame.Angles(math.rad(-44*a),math.rad(22*sign*a),math.rad(-35*sign*a))
            elseif settings.swing=="Slash" then
                local arc=math.sin(p*math.pi)
                offset+=Vector3.new(-sign*0.22*arc,0.06*arc,-0.10*arc)
                rotation*=CFrame.Angles(math.rad(-25*arc),math.rad(62*sign*arc),math.rad(-100*sign*arc))
            elseif settings.swing=="Spin" then
                local turn=2*math.pi*p*p*(3-2*p)*sign
                rotation*=CFrame.Angles(math.rad(12*a),0,turn)
                offset+=Vector3.new(0,0.04*a,0)
            end
            animated=true
        end
        local active=animated or offset~=Vector3.zero or state.size~=1 or state.pitch~=0 or state.yaw~=0 or state.roll~=0
        return active,offset,rotation,state.size
    end
    local function render()
        readSwing()
        if not vmPage.Visible or not menuOpen then
            local mainActive=transformFor("Main")
            local offActive=transformFor("Offhand")
            if not mainActive and not offActive and settings.swordSkin=="Default" and settings.maceSkin=="Default" and settings.totemSkin=="Default" and settings.glintColor=="Off" then
                clearCosmetics();return
            end
        end
        local camera=workspace.CurrentCamera
        if not camera then clearCosmetics();return end
        local vm=camera:FindFirstChild("Viewmodel")
        if not vm then
            vmStatus.Text="Viewmodel not visible"
            clearCosmetics();return
        end
        local main=M.Camera.getSpectatedPlayer and M.Camera.getSpectatedPlayer()
        if main then clearCosmetics();return end
        main=getMainModel()
        if main and not main:IsDescendantOf(vm) then main=nil end
        local cameraCF=camera.CFrame
        local groups={Main={},Offhand={}}
        for _,group in ipairs(vm:GetChildren()) do
            local parts=gatherParts(group)
            if #parts>0 then
                local side=determineHand(group,parts,main,cameraCF)
                for _,part in ipairs(parts) do table.insert(groups[side],part) end
            end
        end
        if not previewRequest then
            vmStatus.Text=string.format("Main: %d  /  Offhand: %d pieces",#groups.Main,#groups.Offhand)
        end
        for side,parts in pairs(groups) do
            local active,offset,rotation,scale=transformFor(side)
            if not active or #parts==0 then continue end
            local cframes={}
            local pivot=Vector3.zero
            for i,part in ipairs(parts) do
                local cf=cameraCF:ToObjectSpace(part.CFrame)
                cframes[i]=cf
                pivot+=cf.Position
            end
            pivot/=#parts
            local newPivot=cameraCF*CFrame.new(pivot+offset)*rotation
            for i,part in ipairs(parts) do
                local state={cframe=part.CFrame}
                savedParts[part]=state
                if scale~=1 then
                    state.size=part.Size
                    local mesh=part:FindFirstChildOfClass("SpecialMesh")
                    if mesh and mesh.MeshType==Enum.MeshType.FileMesh then
                        state.mesh,state.meshScale=mesh,mesh.Scale
                        mesh.Scale=state.meshScale*scale
                    end
                    part.Size=state.size*scale
                end
                local cf=cframes[i]
                part.CFrame=newPivot*(cf.Rotation+(cf.Position-pivot)*scale)
            end
        end
        drawCosmetics(main,camera,vm)
    end
    RunService:BindToRenderStep(RESTORE_STEP,Enum.RenderPriority.Camera.Value-2,restore)
    RunService:BindToRenderStep(RENDER_STEP,Enum.RenderPriority.Last.Value+1,function()
        local ok,err=pcall(render)
        if not ok then
            restore()
            clearCosmetics()
            vmStatus.Text="Viewmodel error: see console"
            if not warned then warned=true; warn("[LUCID ViewModel]",err) end
        else
            warned=false
        end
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

-- Depth-tested world-space effects, on the same visible practice target as
-- before. No hitboxes, entity coordinates, targeting or attack rules are changed.
local hudElapsed=0
local scanFolder=make("Folder",nil,{Name="LucidTargetESP"})
local scanParts={}
local scanTarget,scanStyle,scanPhase=nil,nil,0
local function setESP(target)
    if not settings.esp or not target then
        scanTarget=nil;scanPhase=0
        scanFolder.Parent=nil
        return
    end
    if not scanTarget or scanTarget.id~=target.id then scanPhase=0 end
    scanTarget=target
end
local function renderScan(dt)
    if not settings.esp or menuOpen or not scanTarget then setESP(nil);return end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then setESP(nil);return end
    local target=M.Entities.getEntityView(scanTarget.id)
    if not target or target.player or not M.Entities.isDummy(target) or not M.Combat.canFight_5(target)
        or type(target.health)~="number" or target.health<=0 or target.isInvisible or target.isVanished or target.isHidden then
        setESP(nil);return
    end
    scanTarget=target
    local scale=target.scale or 1
    if scale<=0 then setESP(nil);return end
    local block=M.Config.studsPerBlock
    local height=M.Physics.getPoseHeight(target.pose)*scale*block
    local center=target.position*block
    local radius=(M.Physics.PLAYER_WIDTH*.5*scale+.22)*block
    local style=settings.targetStyle
    if scanStyle~=style then scanStyle=style;scanPhase=0 end
    local speed=({Slow=.55,Normal=1,Fast=1.8})[settings.targetSpeed] or 1
    scanPhase=scanPhase+math.clamp(dt or 0,0,.1)*speed
    local phase=scanPhase
    local base=utility.visualColor(settings.scanColor)
    local white=Color3.fromRGB(246,247,255)
    local used=0
    local function piece(cf,size,color,material,transparency)
        used=used+1
        local part=scanParts[used]
        if not part then
            part=make("Part",scanFolder,{Name="TargetEffect",Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false})
            scanParts[used]=part
        end
        part.Size=size;part.CFrame=cf;part.Color=color
        part.Material=material;part.Transparency=transparency
    end
    local function line(a,b,width,color,alpha)
        if (b-a).Magnitude<.0001 then return end
        piece(CFrame.lookAt((a+b)*.5,b),Vector3.new(width,width,(b-a).Magnitude*1.025),color,Enum.Material.Neon,alpha or .09)
    end
    if style=="Crystals" then
        local r=radius*1.19
        local size=block*scale*.13
        for i=0,4 do
            local angle=i*math.pi*2/5+phase*1.45
            local y=height*(.49+.18*math.sin(phase*2+i*1.6))
            local pos=center+Vector3.new(math.cos(angle)*r,y,math.sin(angle)*r)
            local cf=CFrame.new(pos)*CFrame.Angles(math.sin(angle)*.26,-angle+phase,math.cos(angle)*.24)
            local tint=base:Lerp(white,.13+.14*math.sin(angle*2))
            piece(cf,Vector3.new(size*.84,size*1.85,size*.84),tint,Enum.Material.Glass,.18)
            piece(cf*CFrame.new(0,size*.91,0)*CFrame.Angles(0,math.pi/4,math.pi/4),Vector3.new(size*.8,size*.8,size*.8),tint:Lerp(white,.30),Enum.Material.Glass,.15)
            piece(cf*CFrame.new(0,-size*.91,0)*CFrame.Angles(0,math.pi/4,math.pi/4),Vector3.new(size*.8,size*.8,size*.8),base,Enum.Material.Glass,.25)
            piece(cf,Vector3.new(size*.27,size*1.42,size*.27),base:Lerp(white,.45),Enum.Material.Neon,.06)
        end
    elseif style=="Lightning" then
        -- Moving segmented electrical arcs with a bright core and faint halo.
        local r=radius*1.17
        for bolt=0,2 do
            local prior
            for i=0,8 do
                local u=i/8
                local a=phase*1.8+bolt*math.pi*2/3+u*1.1
                local jitter=math.sin(i*12.7+bolt*8.2+phase*13)*.11+math.sin(i*7.9-phase*9)*.055
                local reach=r*(1+jitter)
                local point=center+Vector3.new(math.cos(a)*reach,height*(.035+u*.93),math.sin(a)*reach)
                if prior then
                    line(prior,point,.072*block,base,.68)
                    line(prior,point,.025*block,base:Lerp(white,.58),.08)
                end
                prior=point
            end
        end
    elseif style=="Diamond" then
        -- A rotating 3D octahedron, with light chasing along wireframe edges.
        local middle=center+Vector3.new(0,height*.51,0)
        local r=radius*(1.12+.05*math.sin(phase*3))
        local top=middle+Vector3.new(0,height*.52,0)
        local bottom=middle-Vector3.new(0,height*.49,0)
        local rim={}
        for i=1,4 do
            local a=(i-1)*math.pi/2+phase*.85
            rim[i]=middle+Vector3.new(math.cos(a)*r,0,math.sin(a)*r)
        end
        for i=1,4 do
            local glow=.5+.5*math.sin(phase*3-i*1.57)
            local tint=base:Lerp(white,glow*.52)
            line(top,rim[i],.025*block,tint,.08)
            line(bottom,rim[i],.025*block,tint,.12)
            line(rim[i],rim[i%4+1],.017*block,base,.22)
            piece(CFrame.new(rim[i])*CFrame.Angles(0,phase,math.pi/4),Vector3.new(1,1,1)*(.055*block),tint,Enum.Material.Neon,.07)
        end
    else
        local progress=(1-math.cos(phase*1.6*math.pi))/2
        local y=center.Y+height*(.035+.93*progress)
        for i=1,36 do
            local a=(i-1)/36*math.pi*2
            local b=i/36*math.pi*2
            local p0=Vector3.new(center.X+math.cos(a)*radius,y,center.Z+math.sin(a)*radius)
            local p1=Vector3.new(center.X+math.cos(b)*radius,y,center.Z+math.sin(b)*radius)
            local glow=.5+.5*math.sin(a-phase*3.2)
            line(p0,p1,.046,base:Lerp(white,glow*.65),.08+.15*(1-glow))
        end
    end
    for i=used+1,#scanParts do scanParts[i].Transparency=1 end
    if scanFolder.Parent~=workspace then scanFolder.Parent=workspace end
end
local function clearTarget()
    setESP(nil)
    targetHud.Visible=false
    setHealthMeter(0)
    setPortrait(nil)
end
local function showHud()
    if (not hudOn and not settings.esp) or menuOpen
        or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        clearTarget(); return
    end
    local target=M.Combat.getTargetedEntity_5(3)
    if not target or target.player or not M.Entities.isDummy(target)
        or not M.Combat.canFight_5(target) or target.isInvisible
        or target.isHidden or target.isVanished then
        clearTarget(); return
    end
    local eye=M.Movement.getEyePosition_5()
    local height=M.Physics.getPoseHeight(target.pose)*(target.scale or 1)
    local delta=target.position+Vector3.new(0,height*0.55,0)-eye
    local dist=delta.Magnitude
    if dist<1e-6 or dist>3 or M.Physics.getBlockHitDistance(eye,delta.Unit,dist)~=nil then
        clearTarget(); return
    end
    setESP(target)
    if not hudOn then targetHud.Visible=false; return end
    local name=target.model:GetAttribute(M.Config.world.nametagNameAttribute)
    if type(name)~="string" or name=="" then name="Training dummy" end
    targetName.Text=name
    local hp=math.max(0,target.health)
    local maxHp=M.Properties.values.maxhealth
    if type(maxHp)~="number" or maxHp<=0 then maxHp=M.Config.combat.maxHealth end
    targetHP.Text=string.format("%d/%d HP",math.ceil(hp),math.ceil(maxHp))
    targetMeta.Text=string.format("%.1f blk",dist)
    setPortrait(target)
    setHealthMeter(math.clamp(hp/math.max(maxHp,1),0,1))
    targetHud.Visible=true
end
local hudConnection=RunService.RenderStepped:Connect(function(dt)
    hudElapsed+=dt
    if hudElapsed>=0.10 then
        hudElapsed=0
        local good,err=pcall(showHud)
        if not good then
            clearTarget()
            if not utility.hudWarned then
                utility.hudWarned=true;warn("[LUCID Target HUD]",err)
            end
        else utility.hudWarned=false end
    end
    if scanTarget then
        local ok,err=pcall(renderScan,dt)
        if not ok then
            setESP(nil)
            if not utility.targetEffectWarned then utility.targetEffectWarned=true;warn("[LUCID Target ESP]",err) end
        else utility.targetEffectWarned=false end
    end
end)
gui.Destroying:Connect(function()
    hudConnection:Disconnect()
    scanFolder:Destroy()
    if meterTween then meterTween:Cancel() end
end)

-- Independent ambient world effect. World-space motes drift even while idle;
-- neither weather, swings, jumps nor any combat or movement hooks are needed.
do
    local function initAmbientParticles()
        local rng=Random.new()
        local density={Light=34,Normal=64,Dense=96}
        local folder
        local particles,parts,frames={},{},{}
        local elapsed=0
        local lastOrigin
        local block=M.Config.studsPerBlock
        if type(block)~="number" or block<=0 then block=3 end

        local function clear()
            if folder then folder:Destroy();folder=nil end
            table.clear(particles);table.clear(parts);table.clear(frames)
            lastOrigin=nil;elapsed=0
        end

        local function seed(p,camera,initial)
            local cf=camera.CFrame
            local angle=rng:NextNumber(-math.pi,math.pi)
            local look=cf.LookVector
            local flat=Vector3.new(look.X,0,look.Z)
            -- Half of new motes are seeded in front of the current view.
            -- After spawning, every mote stays in world space.
            if p.front and flat.Magnitude>0.001 then
                angle=math.atan2(flat.Z,flat.X)+rng:NextNumber(-1.28,1.28)
            end
            local r=p.near and rng:NextNumber(2.1,6.6) or rng:NextNumber(6.7,13.2)
            p.position=cf.Position+Vector3.new(math.cos(angle)*r,
                rng:NextNumber(-1.6,p.near and 2.8 or 5.2),math.sin(angle)*r)*block
            p.velocity=Vector3.new(rng:NextNumber(-0.25,0.25),rng:NextNumber(0.10,0.42),
                rng:NextNumber(-0.25,0.25))*block
            p.life=rng:NextNumber(5.5,10)
            p.age=initial and rng:NextNumber(0.4,p.life-1) or 0
            p.phase=rng:NextNumber(0,2*math.pi)
            p.part.CFrame=CFrame.new(p.position)
            p.part.Transparency=initial and 0.18 or 1
        end

        local function ensure(count,camera)
            if not folder then folder=make("Folder",workspace,{Name="LucidAmbientMotes"}) end
            while #particles>count do
                local p=table.remove(particles)
                p.part:Destroy();table.remove(parts);table.remove(frames)
            end
            for i=#particles+1,count do
                local near=i%3~=0
                local size=block*rng:NextNumber(0.038,0.078)*(near and 1 or 1.22)
                local part=make("Part",nil,{
                    Name="AmbientMote",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
                    CastShadow=false,Material=Enum.Material.Neon,Shape=i%4==0 and Enum.PartType.Block or Enum.PartType.Ball,
                    Size=Vector3.new(size,size,size),Color=i%5==0 and palette.text or palette.accent,
                    Transparency=1,
                })
                local p={part=part,near=near,front=i%2==0}
                seed(p,camera,true)
                part.Parent=folder
                particles[i],parts[i],frames[i]=p,part,part.CFrame
            end
        end

        local function tick(dt)
            local camera=workspace.CurrentCamera
            if not settings.worldParticles or not camera then
                if folder then clear() end
                return
            end
            elapsed=elapsed+dt
            if elapsed<1/30 then return end
            local step=math.min(elapsed,0.12)
            elapsed=0
            local origin=camera.CFrame.Position
            if lastOrigin and (origin-lastOrigin).Magnitude>block*16 then
                clear() -- no stale particles when teleporting or switching worlds
            end
            lastOrigin=origin
            local count=density[settings.worldParticleDensity] or density.Normal
            ensure(count,camera)
            for i,p in ipairs(particles) do
                p.age=p.age+step
                local offset=p.position-origin
                if p.age>=p.life or offset.Magnitude>block*15 then
                    seed(p,camera,false)
                else
                    local t=p.age
                    local drift=Vector3.new(math.sin(t*0.9+p.phase),0.18*math.sin(t*1.6+p.phase),
                        math.cos(t*0.7+p.phase))*block*0.18
                    p.position=p.position+(p.velocity+drift)*step
                end
                local fade=math.min(1,p.age/0.55,(p.life-p.age)/0.9)
                local twinkle=0.76+0.24*math.sin(p.age*2.7+p.phase)
                p.part.Transparency=1-math.clamp(fade*twinkle,0,1)*0.90
                frames[i]=CFrame.new(p.position)*CFrame.Angles(p.age*0.35,p.phase+p.age*0.6,p.phase)
            end
            workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
            utility.worldParticleInfo.Text=string.format("%d particles / theme color",count)
        end

        local conn=RunService.RenderStepped:Connect(function(dt)
            local ok,err=pcall(tick,dt)
            if not ok then
                clear()
                settings.worldParticles=false
                utility.paintWorldParticles(false,true)
                utility.worldParticleInfo.Text="Error / see console"
                warn("[LUCID Ambient Particles]",err)
            end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear() end)
    end
    local ok,err=pcall(initAmbientParticles)
    if not ok then
        settings.worldParticles=false
        utility.paintWorldParticles(false,true)
        utility.worldParticleInfo.Text="Unavailable / see console"
        warn("[LUCID Ambient Particles startup]",err)
    end
end

-- Cosmetic ESP and nametags for visible training dummies only. A local
-- geometric marker follows observed entity positions and never affects collisions.
do
    local function initDummyMarkers()
        local folder=make("Folder",workspace,{Name="LucidDummyMarkers"})
        local records={}
        local elapsed=0
        local MAX_DISTANCE=24
        local MAX_MARKERS=12
        local block=M.Config.studsPerBlock
        local function clear()
            for id,r in pairs(records) do r.part:Destroy();records[id]=nil end
        end
        local function createMarker(id)
            local p=make("Part",folder,{Name="DummyMarker",Size=Vector3.new(1,1,1),
                Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,CastShadow=false,Transparency=1})
            local outline=make("SelectionBox",p,{Adornee=p,Color3=palette.accent,SurfaceColor3=palette.accent,
                SurfaceTransparency=0.93,LineThickness=0.035,Visible=false})
            local billboard=make("BillboardGui",p,{Adornee=p,Size=UDim2.fromOffset(100,24),
                AlwaysOnTop=false,MaxDistance=MAX_DISTANCE*block,Enabled=false})
            local panel=make("Frame",billboard,{Size=UDim2.fromScale(1,1),BorderSizePixel=0,
                BackgroundColor3=palette.glass,BackgroundTransparency=0.38})
            round(panel,4)
            local name=label(panel,"Dummy",10,UDim2.fromOffset(3,0),UDim2.new(1,-6,.53,0),palette.text,Enum.Font.GothamMedium)
            name.TextXAlignment=Enum.TextXAlignment.Center
            local stats=label(panel,"",9,UDim2.new(0,3,.53,0),UDim2.new(1,-6,.47,0),palette.accent)
            stats.TextXAlignment=Enum.TextXAlignment.Center
            local record={part=p,outline=outline,billboard=billboard,name=name,stats=stats}
            records[id]=record
            return record
        end
        local function tick(dt)
            if not (settings.dummyESP or settings.dummyNames) or menuOpen
                or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                if next(records) then clear() end
                elapsed=0;return
            end
            elapsed=elapsed+dt
            if elapsed<1/24 then return end
            elapsed=0
            local eye=M.Movement.getEyePosition_5()
            local choices={}
            for _,e in pairs(M.Entities.getEntityViewList_5()) do
                if e.id~=nil and not e.player and M.Entities.isDummy(e) and typeof(e.position)=="Vector3"
                    and type(e.health)=="number" and e.health>0 and not e.isHidden and not e.isInvisible and not e.isVanished then
                    local scale=type(e.scale)=="number" and e.scale or 1
                    local h=M.Physics.getPoseHeight(e.pose)*scale
                    local center=e.position+Vector3.new(0,h*0.5,0)
                    local delta=center-eye
                    local distance=delta.Magnitude
                    if distance>0.001 and distance<=MAX_DISTANCE
                        and M.Physics.getBlockHitDistance(eye,delta.Unit,distance)==nil then
                        choices[#choices+1]={entity=e,center=center,height=h,scale=scale,distance=distance}
                    end
                end
            end
            table.sort(choices,function(a,b) return a.distance<b.distance end)
            local seen={}
            for i=1,math.min(MAX_MARKERS,#choices) do
                local c=choices[i];local e=c.entity
                seen[e.id]=true
                local r=records[e.id] or createMarker(e.id)
                local w=M.Physics.PLAYER_WIDTH*c.scale*block
                local h=c.height*block
                r.part.Size=Vector3.new(w,h,w)
                r.part.CFrame=CFrame.new(c.center*block)
                r.billboard.StudsOffsetWorldSpace=Vector3.new(0,h*0.5+0.18*block,0)
                local tagFactor=settings.nameTagSize=="Tiny" and .82 or settings.nameTagSize=="Medium" and 1.16 or 1
                local distanceFactor=math.clamp(1-c.distance/70,.76,1)
                local tagScale=tagFactor*distanceFactor
                r.billboard.Size=UDim2.fromOffset(math.floor(100*tagScale),math.floor(24*tagScale))
                r.name.TextSize=math.max(8,math.floor(10*tagScale+.5))
                r.stats.TextSize=math.max(8,math.floor(9*tagScale+.5))
                r.outline.Color3=utility.visualColor(settings.dummyColor)
                r.outline.SurfaceColor3=r.outline.Color3
                r.outline.Visible=settings.dummyESP
                r.billboard.Enabled=settings.dummyNames
                local name
                if typeof(e.model)=="Instance" and type(M.Config.world.nametagNameAttribute)=="string" then
                    name=e.model:GetAttribute(M.Config.world.nametagNameAttribute)
                end
                r.name.Text=type(name)=="string" and name~="" and name or "Dummy"
                r.stats.Text=string.format("%d HP · %.1f",math.ceil(e.health),c.distance)
            end
            for id,r in pairs(records) do
                if not seen[id] then r.part:Destroy();records[id]=nil end
            end
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function(dt)
            local ok,err=pcall(tick,dt)
            if not ok then
                clear()
                if not warned then warn("[LUCID Dummy Markers]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear();folder:Destroy() end)
    end
    local ok,err=pcall(initDummyMarkers)
    if not ok then warn("[LUCID Dummy Markers startup]",err) end
end

-- Placement feedback is passive: match this client's predicted models with
-- the actual replicated placed-block folder. Rejected requests do not flash.
do
    local function initPlacementEffect()
        local cfg=M.Config
        local block=cfg.studsPerBlock
        local folder=make("Folder",workspace,{Name="LucidPlacementEffects"})
        local worlds={}
        local effects={}
        local function key(cell)
            return string.format("%.0f:%.0f:%.0f",cell.X,cell.Y,cell.Z)
        end
        local function visibleAndNear(center)
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() then return false end
            local eye=M.Movement.getEyePosition_5()
            local delta=center/block-eye
            -- Only nearby placements; allow the new solid block itself to be
            -- the first obstruction. Never draw through unrelated walls.
            local distance=delta.Magnitude
            if distance>math.max(1,cfg.building.reach)+1 or distance<=0.001 then return false end
            local hit=M.Physics.getBlockHitDistance(eye,delta.Unit,distance)
            return hit==nil or hit>=distance-0.90
        end
        local function flash(cell)
            local center=(cell+Vector3.new(0.5,0.5,0.5))*block+cfg.building.gridOffset
            if not visibleAndNear(center) then return end
            if #effects>=24 then table.remove(effects,1).anchor:Destroy() end
            local anchor=make("Part",folder,{Name="PlacedCell",Anchored=true,CanCollide=false,
                CanTouch=false,CanQuery=false,CastShadow=false,Transparency=1,Size=Vector3.new(0.1,0.1,0.1),
                CFrame=CFrame.new(center)})
            local box=make("BoxHandleAdornment",anchor,{Adornee=anchor,Color3=palette.accent,
                Size=Vector3.new(block,block,block)*1.045,Transparency=0.48,AlwaysOnTop=false,ZIndex=0})
            effects[#effects+1]={anchor=anchor,box=box,started=time(),center=center,
                duration=settings.placeDuration=="Fast" and .3 or settings.placeDuration=="Slow" and .8 or .5}
        end
        local function readModel(model)
            if not model:IsA("Model") then return end
            local cell=model:GetAttribute("cell")
            if typeof(cell)~="Vector3" then return end
            return cell,model.Name,model:GetAttribute("blockState")
        end
        local function remember(w,model)
            if not settings.placeEffect then return end
            local cell,name,state=readModel(model)
            if not cell then return end
            local k=key(cell)
            -- Save the previous real block (stacked blocks can be restored
            -- after rejection). Exact state match avoids flashing a rollback.
            w.pending[k]={cell=cell,name=name,state=state,expires=time()+2}
        end
        local function confirm(w,model)
            local cell,name,state=readModel(model)
            if not cell then return end
            local k=key(cell)
            local p=w.pending[k]
            if not p or time()>p.expires or name~=p.name or state~=p.state then return end
            w.pending[k]=nil
            if settings.placeEffect then flash(cell) end
        end
        local function attach(w,child,includeExisting)
            local predicted=child.Name=="PredictedBlocks"
            local confirmed=child.Name==cfg.building.blocksFolderName
            if not (predicted or confirmed) or w.folders[child] then return end
            local cb=predicted and remember or confirm
            w.folders[child]=child.ChildAdded:Connect(function(model)
                local ok,err=pcall(cb,w,model)
                if not ok then warn("[LUCID Placement Effect]",err) end
            end)
            if predicted and includeExisting then
                for _,model in ipairs(child:GetChildren()) do remember(w,model) end
            end
        end
        local function detachWorld(world)
            local w=worlds[world]
            if not w then return end
            for _,conn in pairs(w.folders) do conn:Disconnect() end
            for _,conn in ipairs(w.connections) do conn:Disconnect() end
            worlds[world]=nil
        end
        local function attachWorld(world)
            if worlds[world] or not table.find(cfg.world.collisionFolderNameList,world.Name) or world:IsA("Camera") then return end
            local w={folders={},connections={},pending={}}
            worlds[world]=w
            w.connections[1]=world.ChildAdded:Connect(function(child) attach(w,child,true) end)
            w.connections[2]=world.ChildRemoved:Connect(function(child)
                local c=w.folders[child]
                if c then c:Disconnect();w.folders[child]=nil end
            end)
            for _,child in ipairs(world:GetChildren()) do attach(w,child,false) end
        end
        for _,world in ipairs(workspace:GetChildren()) do attachWorld(world) end
        local added=workspace.ChildAdded:Connect(attachWorld)
        local removed=workspace.ChildRemoved:Connect(detachWorld)
        local conn=RunService.RenderStepped:Connect(function()
            local now=time()
            for _,w in pairs(worlds) do
                for k,p in pairs(w.pending) do
                    if not settings.placeEffect or p.expires<now then w.pending[k]=nil end
                end
            end
            for i=#effects,1,-1 do
                local effect=effects[i]
                local alpha=(now-effect.started)/effect.duration
                if alpha>=1 or not settings.placeEffect or not visibleAndNear(effect.center) then
                    effect.anchor:Destroy();table.remove(effects,i)
                else
                    local size=block*1.045*math.max(0.02,1-alpha)
                    effect.box.Size=Vector3.new(size,size,size)
                    effect.box.Transparency=0.48+0.52*alpha
                end
            end
        end)
        gui.Destroying:Connect(function()
            conn:Disconnect();added:Disconnect();removed:Disconnect()
            for world in pairs(worlds) do detachWorld(world) end
            folder:Destroy()
        end)
    end
    local ok,err=pcall(initPlacementEffect)
    if not ok then warn("[LUCID Placement Effect startup]",err) end
end

-- Local-only jump particles. Ambient world particles have a separate lifecycle.
do
    local function initWorldVisuals()
    local visualsFolder=make("Folder",workspace,{Name="LucidLocalWorldVisuals"})
    local particlePool={}
    local random=Random.new()
    local MAX_PARTICLES=64
    local function emitBurst(position)
        local count=settings.jumpDensity=="Light" and 6 or settings.jumpDensity=="Dense" and 18 or 10
        local block=M.Config.studsPerBlock
        for i=1,count do
            local record
            for _,p in ipairs(particlePool) do if not p.active then record=p;break end end
            if not record then
                if #particlePool>=MAX_PARTICLES then break end
                local part=make("Part",nil,{
                    Name="LucidParticle",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
                    CastShadow=false,Material=Enum.Material.Neon,
                })
                record={part=part,active=false}
                particlePool[#particlePool+1]=record
            end
            local angle=random:NextNumber(0,math.pi*2)
            local outward=random:NextNumber(0.65,1.65)
            local y=random:NextNumber(0.5,0.95)
            local tiny=block*random:NextNumber(0.035,0.085)
            record.age=0;record.duration=random:NextNumber(0.30,0.55);record.size=tiny
            record.position=position*block+Vector3.new(math.cos(angle)*0.12,0,math.sin(angle)*0.12)*block
            record.velocity=Vector3.new(math.cos(angle)*outward,y,math.sin(angle)*outward)*block
            record.spin=random:NextNumber(-8,8)
            record.active=true
            record.part.Size=Vector3.new(tiny,tiny,tiny)
            record.part.CFrame=CFrame.new(record.position)*CFrame.Angles(angle,angle*0.5,angle)
            record.part.Color=i%4==0 and palette.text or palette.accent
            record.part.Transparency=0.05
            record.part.Parent=visualsFolder
        end
    end
    local function updateParticles(dt)
        local step=math.min(dt,0.10)
        for _,p in ipairs(particlePool) do
            if p.active then
                p.age=p.age+dt
                if p.age>=p.duration then
                    p.active=false;p.part.Parent=nil
                else
                    local f=p.age/p.duration
                    local size=p.size*(1-0.60*f)
                    p.velocity=p.velocity+Vector3.new(0,-M.Config.studsPerBlock*4*step,0)
                    p.position=p.position+p.velocity*step
                    p.part.Size=Vector3.new(size,size,size)
                    p.part.CFrame=CFrame.new(p.position)*CFrame.Angles(p.age*p.spin,p.age*4,p.age*p.spin*0.4)
                    p.part.Transparency=0.08+f*f*0.9
                end
            end
        end
    end
    local previousGround
    local warned=false
    local conn=RunService.RenderStepped:Connect(function(dt)
        local ok,err=pcall(function()
            updateParticles(dt)
            if not settings.jumpParticles or menuOpen or not M.Physics.isWorldLoaded()
                or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                previousGround=nil
                return
            end
            local onGround=M.Movement.isOnGround()
            if previousGround==true and not onGround and M.Movement.getVelocity().Y>0.02 and not M.Movement.isGliding() then
                emitBurst(M.Movement.getPosition()+Vector3.new(0,0.12,0))
            end
            previousGround=onGround
        end)
        if not ok then
            previousGround=nil
            if not warned then warn("[LUCID Jump Particles]",err);warned=true end
        else warned=false end
    end)
    gui.Destroying:Connect(function()
        conn:Disconnect()
        for _,p in ipairs(particlePool) do p.part:Destroy() end
        visualsFolder:Destroy()
    end)
    end
    local ok,err=pcall(initWorldVisuals)
    if not ok then warn("[LUCID Jump Particles startup]",err) end
end

-- Two independent world-space cosmetics. No HUD, player tracking, input
-- automation or collision changes. Water colors are restored on disable.
do
    local function initWaterStyle()
        local styles={
            Crystal=Color3.fromRGB(115,224,255),
            Ocean=Color3.fromRGB(46,111,225),
            Amethyst=Color3.fromRGB(185,126,255),
            Mint=Color3.fromRGB(105,241,192),
        }
        local records={}
        local lastMode,nextUpdate=nil,0
        local function restore(object,record)
            -- Do not overwrite a newer appearance written by the native renderer.
            pcall(function()
                if object[record.key]==record.applied then object[record.key]=record.original end
            end)
        end
        local function clear()
            for object,record in pairs(records) do restore(object,record);records[object]=nil end
        end
        local function tint(object,key,color,strength,seen)
            local current=object[key]
            local old=records[object]
            if not old or current~=old.applied then
                old={original=current,key=key};records[object]=old
            end
            local applied=old.original:Lerp(color,strength)
            if current~=applied then object[key]=applied end
            old.applied=applied;seen[object]=true
        end
        local function update()
            local mode=settings.waterStyle
            if mode~=lastMode then clear();lastMode=mode;nextUpdate=0 end
            local color=styles[mode]
            if not color then return end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then clear();return end
            if not M.Blocks or not M.Blocks.getOverlappingParts then return end
            local now=time()
            if now<nextUpdate then return end
            nextUpdate=now+.38
            local camera=workspace.CurrentCamera
            if not camera then clear();return end
            local block=M.Config.studsPerBlock
            local origin=camera.CFrame.Position
            local radius=Vector3.new(12,7,12)*block
            local candidates,unique={},{}
            for _,entry in ipairs(M.Blocks.getOverlappingParts(origin-radius,origin+radius)) do
                local part,info=entry.part,entry.info
                if info and info.fluid=="water" and part and part:IsA("BasePart") and part.Parent and not unique[part] then
                    unique[part]=true
                    candidates[#candidates+1]={part=part,distance=(part.Position-origin).Magnitude}
                end
            end
            table.sort(candidates,function(a,b) return a.distance<b.distance end)
            local seen={}
            for i=1,math.min(#candidates,96) do
                local part=candidates[i].part
                tint(part,"Color",color,.78,seen)
                for _,obj in ipairs(part:GetChildren()) do
                    if obj:IsA("Texture") or obj:IsA("Decal") then tint(obj,"Color3",color,.8,seen) end
                end
            end
            for object,record in pairs(records) do
                if not seen[object] then restore(object,record);records[object]=nil end
            end
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then
                clear()
                if not warned then warn("[LUCID Water Style]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear() end)
    end
    local ok,err=pcall(initWaterStyle)
    if not ok then warn("[LUCID Water Style startup]",err) end
end

do
    local function initAmbientGlow()
        local colors={Warm=Color3.fromRGB(255,191,120),Ice=Color3.fromRGB(127,212,255)}
        local anchor=make("Part",nil,{
            Name="LucidAmbientGlow",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
            CastShadow=false,Transparency=1,Size=Vector3.new(.1,.1,.1),
        })
        local light=make("PointLight",anchor,{Name="Glow",Enabled=false,Shadows=false,Range=12,Brightness=.7})
        local function clear()
            light.Enabled=false;anchor.Parent=nil
        end
        local function update()
            local mode=settings.ambientGlow
            if mode=="Off" or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then clear();return end
            local block=M.Config.studsPerBlock
            local bright=settings.glowIntensity=="Bright"
            local eye=M.Movement.getEyePosition_5()
            anchor.Position=(eye-Vector3.new(0,.35,0))*block
            light.Color=colors[mode] or palette.accent
            light.Brightness=bright and 1.65 or .75
            light.Range=math.clamp((bright and 6 or 4)*block,4,36)
            if not anchor.Parent then anchor.Parent=workspace end
            light.Enabled=true
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then
                clear()
                if not warned then warn("[LUCID Ambient Glow]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();anchor:Destroy() end)
    end
    local ok,err=pcall(initAmbientGlow)
    if not ok then warn("[LUCID Ambient Glow startup]",err) end
end

-- Targeted block outline. Use only the client's normal block targeting result;
-- never increase reach or acquire entities. Box surfaces and edges are depth-tested.
do
    local function initBlockOutline()
        local pool={}
        local folder=make("Folder",workspace,{Name="LucidBlockOutline"})
        local function hide()
            for _,r in ipairs(pool) do r.edge.Visible=false;r.fill.Visible=false;r.anchor.Parent=nil end
        end
        local function getRecord(i)
            if pool[i] then return pool[i] end
            local anchor=make("Part",nil,{Name="OutlineAnchor",Anchored=true,CanCollide=false,
                CanTouch=false,CanQuery=false,CastShadow=false,Transparency=1,Size=Vector3.new(.1,.1,.1)})
            local edge=make("SelectionBox",anchor,{Adornee=anchor,LineThickness=.04,
                Color3=palette.accent,SurfaceTransparency=1,Visible=false})
            local fill=make("BoxHandleAdornment",anchor,{Adornee=anchor,Size=anchor.Size,
                Color3=palette.accent,Transparency=.85,AlwaysOnTop=false,Visible=false,ZIndex=0})
            local r={anchor=anchor,edge=edge,fill=fill};pool[i]=r;return r
        end
        local function boxesFor(hit)
            local blocks=M.BlockPlacement
            local part=hit.part
            if not part or not part.Parent then return {} end
            if blocks.isPlacedPart(part) then
                local instance=blocks.getBlockInstance(part)
                local boxes=blocks.getOutlineBoxList(instance)
                if boxes and #boxes>0 then
                    local result={}
                    for i=1,math.min(#boxes,8) do
                        local b=boxes[i]
                        result[#result+1]={cf=CFrame.new((b.boxMin+b.boxMax)/2),size=b.boxMax-b.boxMin}
                    end
                    return result
                end
                local cf,size=blocks.getOutlineBox(instance)
                return cf and size and {{cf=cf,size=size}} or {}
            end
            -- Map terrain may merge many cells into one Roblox part. Outline
            -- only the cell hit, clipped to that part's actual bounds.
            local cell=blocks.getClickedCell(hit)
            if not cell then return {} end
            local size=M.Config.studsPerBlock
            local center=blocks.getCellCenter(cell)
            local half=Vector3.new(size,size,size)*.5
            local lo,hi=blocks.getPartBounds(part)
            if not lo or not hi then return {} end
            local min,max=(center-half):Max(lo),(center+half):Min(hi)
            local span=max-min
            if math.min(span.X,span.Y,span.Z)<.005 then return {} end
            return {{cf=CFrame.new((min+max)/2),size=span}}
        end
        local function update()
            if not settings.blockOutline or menuOpen or not M.Build or not M.BlockPlacement
                or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Inventory.isOpen()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then hide();return end
            local hit=M.Build.getTargetedBlock()
            if not hit then hide();return end
            local boxes=boxesFor(hit)
            local now=time()
            local color=utility.visualColor(settings.outlineColor,now)
            local mode=settings.outlineStyle
            local pulse=.5+.5*math.sin(now*4)
            local width=({Thin=.022,Normal=.042,Thick=.065})[settings.outlineWidth] or .042
            local edgeColor=mode=="Gradient" and color:Lerp(Color3.fromRGB(255,255,255),pulse*.6) or color
            for i,b in ipairs(boxes) do
                local r=getRecord(i)
                local padding=math.max(.018,width*.7)
                r.anchor.Size=b.size+Vector3.new(padding,padding,padding)
                r.anchor.CFrame=b.cf
                r.edge.Color3=edgeColor;r.edge.LineThickness=width;r.edge.Visible=true
                r.fill.Size=r.anchor.Size+Vector3.new(.006,.006,.006)
                r.fill.Color3=mode=="Gradient" and color:Lerp(edgeColor,.45) or color
                r.fill.Transparency=mode=="Pulse" and (.91-.20*pulse) or mode=="Gradient" and (.84-.12*pulse) or .79
                r.fill.Visible=mode~="Line"
                if not r.anchor.Parent then r.anchor.Parent=folder end
            end
            for i=#boxes+1,#pool do
                local r=pool[i];r.anchor.Parent=nil;r.edge.Visible=false;r.fill.Visible=false
            end
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then
                hide()
                if not warned then warn("[LUCID Block Outline]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function()
            conn:Disconnect();for _,r in ipairs(pool) do r.anchor:Destroy() end;folder:Destroy()
        end)
    end
    local ok,err=pcall(initBlockOutline)
    if not ok then warn("[LUCID Block Outline startup]",err) end
end

-- Aurora Sky: translucent ribbons of light in the actual 3D sky. No screen
-- overlay, downloaded texture, or changes to the camera or world collision.
do
    local function initAuroraSky()
        local palettes={
            Mint={Color3.fromRGB(71,243,173),Color3.fromRGB(84,150,255),Color3.fromRGB(134,255,218)},
            Violet={Color3.fromRGB(175,99,255),Color3.fromRGB(85,158,246),Color3.fromRGB(240,166,255)},
            Dawn={Color3.fromRGB(255,132,165),Color3.fromRGB(255,186,98),Color3.fromRGB(184,123,246)},
        }
        local anchor,curtains=nil,{}
        local SEGMENTS=9
        local lastMode,lastIntensity,nextUpdate=nil,nil,0
        local function clear()
            if anchor then anchor:Destroy();anchor=nil end
            curtains={};lastMode,lastIntensity=nil,nil;nextUpdate=0
        end
        local function build()
            anchor=make("Part",nil,{Name="LucidAuroraSky",Anchored=true,CanCollide=false,CanQuery=false,
                CanTouch=false,CastShadow=false,Transparency=1,Size=Vector3.new(.1,.1,.1)})
            for r=1,3 do
                local curtain={nodes={},beams={},angle=(r-1)*math.pi*2/3}
                for j=1,SEGMENTS+1 do
                    curtain.nodes[j]=make("Attachment",anchor,{Name="CurtainNode"})
                end
                for j=1,SEGMENTS do
                    curtain.beams[j]=make("Beam",anchor,{Name="AuroraRibbon",Attachment0=curtain.nodes[j],
                        Attachment1=curtain.nodes[j+1],FaceCamera=true,LightEmission=1,LightInfluence=0,
                        Segments=5,Width0=1,Width1=1})
                end
                curtains[r]=curtain
            end
        end
        local function update()
            local mode=settings.auroraSky
            local colors=palettes[mode]
            local camera=workspace.CurrentCamera
            if not colors or not camera or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then
                if anchor then clear() end
                return
            end
            local now=time()
            if now<nextUpdate and mode==lastMode and settings.auroraIntensity==lastIntensity then return end
            nextUpdate=now+1/24
            if not anchor then build() end
            local change=lastMode~=mode or lastIntensity~=settings.auroraIntensity
            lastMode,lastIntensity=mode,settings.auroraIntensity
            local block=M.Config.studsPerBlock
            anchor.CFrame=CFrame.new(camera.CFrame.Position)
            local bright=lastIntensity=="Bright"
            for r,curtain in ipairs(curtains) do
                local radial=Vector3.new(math.cos(curtain.angle),0,math.sin(curtain.angle))
                local tangent=Vector3.new(-math.sin(curtain.angle),0,math.cos(curtain.angle))
                local heights={}
                for j,node in ipairs(curtain.nodes) do
                    local t=(j-1)/SEGMENTS
                    local arc=math.sin(t*math.pi)
                    local phase=t*math.pi*2+r*.95
                    local distance=44+5*math.sin(phase+now*.17)
                    local y=22+8*arc+3*math.sin(phase*1.6+now*.23)
                    node.Position=(radial*distance+tangent*((t-.5)*68)+Vector3.new(0,y,0))*block
                    heights[j]=(.22+arc*(bright and 6.8 or 4.6)+math.abs(math.sin(phase+now*.3))*.75)*block
                end
                for j,beam in ipairs(curtain.beams) do
                    beam.Width0=heights[j];beam.Width1=heights[j+1]
                    if change then
                        local a,b=(j-1)/SEGMENTS,j/SEGMENTS
                        local c0=colors[1]:Lerp(colors[2],.5+.5*math.sin(a*math.pi*2+r))
                        local c1=colors[1]:Lerp(colors[2],.5+.5*math.sin(b*math.pi*2+r))
                        beam.Color=ColorSequence.new(c0:Lerp(colors[3],.24),c1:Lerp(colors[3],.24))
                        local alpha=bright and .27 or .48
                        local left=1-(1-alpha)*math.max(0,math.sin(a*math.pi))^.65
                        local right=1-(1-alpha)*math.max(0,math.sin(b*math.pi))^.65
                        beam.Transparency=NumberSequence.new(left,right)
                    end
                end
            end
            if not anchor.Parent then anchor.Parent=workspace end
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then
                clear();if not warned then warn("[LUCID Aurora Sky]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear() end)
    end
    local ok,err=pcall(initAuroraSky)
    if not ok then warn("[LUCID Aurora Sky startup]",err) end
end

-- Wet Ground: stable cosmetic puddles on real nearby solid top surfaces.
-- Glossy material and a second thin sheen layer, not a ray-traced reflection.
do
    local function initWetGround()
        local folder=make("Folder",workspace,{Name="LucidWetGround"})
        local pool={}
        local nextUpdate=0
        local lastDensity=nil
        local offsets={}
        for x=-4,4 do for z=-4,4 do
            if x*x+z*z<=20 then offsets[#offsets+1]={x=x,z=z,d=x*x+z*z} end
        end end
        table.sort(offsets,function(a,b)
            if a.d~=b.d then return a.d<b.d end
            if a.x~=b.x then return a.x<b.x end
            return a.z<b.z
        end)
        local function hideFrom(i)
            for k=i,#pool do
                pool[k].base.Parent=nil;pool[k].sheen.Parent=nil
            end
        end
        local function clear()
            hideFrom(1);nextUpdate=0;lastDensity=nil
        end
        local function piece(i)
            if pool[i] then return pool[i] end
            local base=make("Part",nil,{Name="WetPatch",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
                CastShadow=false,Material=Enum.Material.SmoothPlastic,Shape=Enum.PartType.Cylinder,
                Reflectance=.15,Transparency=.36,Size=Vector3.new(.02,.1,.1)})
            local sheen=make("Part",nil,{Name="WetSheen",Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,
                CastShadow=false,Material=Enum.Material.Glass,Shape=Enum.PartType.Cylinder,
                Reflectance=.24,Transparency=.71,Size=Vector3.new(.02,.1,.1)})
            local p={base=base,sheen=sheen};pool[i]=p;return p
        end
        local function update()
            if not settings.wetGround or not M.BlockPlacement or not M.Blocks or not M.Physics.isWorldLoaded()
                or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                if nextUpdate~=0 then clear() end;return
            end
            local now=time()
            if now<nextUpdate and lastDensity==settings.wetDensity then return end
            nextUpdate=now+.65;lastDensity=settings.wetDensity
            local density=settings.wetDensity
            local limit=density=="Dense" and 24 or density=="Light" and 9 or 16
            local modulus=density=="Dense" and 2 or density=="Light" and 5 or 3
            local block=M.Config.studsPerBlock
            local pos=M.Movement.getPosition()
            local originCell=M.BlockPlacement.getCellAt(pos)
            local count=0
            for _,off in ipairs(offsets) do
                if count>=limit then break end
                local cell=originCell+Vector3.new(off.x,0,off.z)
                local hash=math.abs(cell.X*73856093+cell.Z*19349663)
                if hash%modulus==0 then
                    local center=M.BlockPlacement.getCellCenter(cell)/block
                    local variation=(hash%97)/97
                    local dx=(variation-.5)*.24
                    local dz=((hash%53)/53-.5)*.24
                    local sample=Vector3.new(center.X+dx,pos.Y+1.25,center.Z+dz)
                    local hit=M.Physics.raycastBlocks(sample,Vector3.new(0,-1,0),4.5)
                    if hit and hit.part and hit.part.Parent and hit.normal.Y>.96 then
                        local info=M.Blocks.getBlockInfo(hit.part)
                        if info and not info.fluid and not M.Blocks.isInvisibleBarrier(hit.part)
                            and M.Blocks.isSolid(hit.part) then
                            local point=hit.position*block
                            local lo,hi=M.BlockPlacement.getPartBounds(hit.part)
                            -- Keep the oval fully inside both the hit surface and
                            -- its cell; do not extend patches over slab edges.
                            local room=math.min(point.X-lo.X,hi.X-point.X,point.Z-lo.Z,hi.Z-point.Z)
                            local rx=math.min(block*(.23+variation*.08),room-.02)
                            if rx>block*.09 then
                                count=count+1
                                local patch=piece(count)
                                local angle=variation*math.pi*2
                                local origin=point+Vector3.new(0,.012,0)
                                local size=rx*2
                                local cf=CFrame.new(origin)*CFrame.Angles(0,angle,math.pi/2)
                                patch.base.Color=hit.part.Color:Lerp(Color3.fromRGB(34,53,71),.58)
                                patch.base.Size=Vector3.new(.012,size,size*.71)
                                patch.base.CFrame=cf
                                patch.sheen.Color=Color3.fromRGB(139,177,200)
                                patch.sheen.Size=Vector3.new(.011,size*.73,size*.31)
                                patch.sheen.CFrame=CFrame.new(origin+Vector3.new(0,.012,0))*CFrame.Angles(0,angle,math.pi/2)
                                patch.base.Parent=folder;patch.sheen.Parent=folder
                            end
                        end
                    end
                end
            end
            hideFrom(count+1)
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then clear();if not warned then warn("[LUCID Wet Ground]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function()
            conn:Disconnect()
            for _,p in ipairs(pool) do p.base:Destroy();p.sheen:Destroy() end
            folder:Destroy()
        end)
    end
    local ok,err=pcall(initWetGround)
    if not ok then warn("[LUCID Wet Ground startup]",err) end
end

-- World Palette changes only nearby solid terrain surfaces (not entities,
-- equipment, collision, lighting, or fluids). Restore on range/setting exit.
do
    local function initWorldPalette()
        local presets={
            Pastel=Color3.fromRGB(222,198,226),Twilight=Color3.fromRGB(102,103,156),
            Autumn=Color3.fromRGB(207,133,77),Porcelain=Color3.fromRGB(223,225,230),
        }
        local saved={}
        local lastMode,lastStrength,nextUpdate=nil,nil,0
        local function restore(object,record)
            pcall(function() if object[record.key]==record.applied then object[record.key]=record.original end end)
        end
        local function clear()
            for object,record in pairs(saved) do restore(object,record);saved[object]=nil end
            nextUpdate=0
        end
        local function tint(object,key,mode,color,strength,seen)
            local current=object[key]
            local old=saved[object]
            if not old or current~=old.applied then
                old={original=current,key=key};saved[object]=old
            end
            local base=old.original
            local target=color
            if mode=="Porcelain" then
                local l=base.R*.2126+base.G*.7152+base.B*.0722
                target=Color3.new(.31+.58*l,.34+.57*l,.37+.56*l)
            elseif mode=="Pastel" then
                local l=base.R*.2126+base.G*.7152+base.B*.0722
                target=color:Lerp(Color3.new(l,l,l),.30)
            end
            object[key]=base:Lerp(target,strength)
            old.applied=object[key];seen[object]=true
        end
        local function update()
            local mode=settings.worldPalette
            local changed=mode~=lastMode or settings.paletteStrength~=lastStrength
            if changed then clear();lastMode,lastStrength=mode,settings.paletteStrength end
            local color=presets[mode]
            if not color or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or not M.Blocks or not M.Blocks.getOverlappingParts then
                if next(saved) then clear() end;return
            end
            local camera=workspace.CurrentCamera
            if not camera then clear();return end
            local now=time()
            if now<nextUpdate then return end
            nextUpdate=now+.5
            local block=M.Config.studsPerBlock
            local origin=camera.CFrame.Position
            local range=Vector3.new(14,8,14)*block
            local candidates,unique={},{}
            for _,entry in ipairs(M.Blocks.getOverlappingParts(origin-range,origin+range)) do
                local part,info=entry.part,entry.info
                if info and not info.fluid and part and part.Parent and part:IsA("BasePart")
                    and not unique[part] and not M.Blocks.isInvisibleBarrier(part) and M.Blocks.isSolid(part)
                    and part.Transparency<.99 then
                    unique[part]=true
                    candidates[#candidates+1]={part=part,distance=(part.Position-origin).Magnitude}
                end
            end
            table.sort(candidates,function(a,b) return a.distance<b.distance end)
            local seen={}
            local strength=lastStrength=="Bold" and .61 or .34
            for i=1,math.min(144,#candidates) do
                local part=candidates[i].part
                tint(part,"Color",mode,color,strength,seen)
                for _,obj in ipairs(part:GetChildren()) do
                    if obj:IsA("Texture") or obj:IsA("Decal") then tint(obj,"Color3",mode,color,strength*.75,seen) end
                end
            end
            for object,record in pairs(saved) do if not seen[object] then restore(object,record);saved[object]=nil end end
        end
        local warned=false
        local conn=RunService.RenderStepped:Connect(function()
            local ok,err=pcall(update)
            if not ok then clear();if not warned then warn("[LUCID World Palette]",err);warned=true end
            else warned=false end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear() end)
    end
    local ok,err=pcall(initWorldPalette)
    if not ok then warn("[LUCID World Palette startup]",err) end
end

-- Additional independent local visual utilities. All parts are non-queryable,
-- non-colliding and owned by this script; no game settings or input are patched.
do
    local function initExtraVisuals()
        local function available()
            return M.Physics.isWorldLoaded() and not M.Camera.isViewDetached()
                and not M.Entities.isLocalSpectating() and not M.Entities.isLocalVanished()
        end
        local function part(parent,name)
            return make("Part",parent,{Name=name,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,
                CastShadow=false,Material=Enum.Material.Neon,Transparency=1,Size=Vector3.new(.01,.01,.01)})
        end
        local function line(p,a,b,w,color,alpha)
            local d=(b-a).Magnitude
            if d<.001 then p.Transparency=1;return end
            p.Size=Vector3.new(w,w,d);p.CFrame=CFrame.lookAt((a+b)*.5,b)
            p.Color=color;p.Transparency=alpha
        end
        local folder=make("Folder",workspace,{Name="LucidExtraVisuals"})
        local sky,lanterns=nil,{}
        local function clearSky()
            if sky then sky:Destroy();sky=nil end;table.clear(lanterns)
        end
        local skyColors={Amber=Color3.fromRGB(255,187,94),Rose=Color3.fromRGB(244,135,182),Ice=Color3.fromRGB(151,221,255)}
        local function skyTick(now)
            if not settings.skyLanterns or not available() or not workspace.CurrentCamera then clearSky();return end
            if not sky then
                sky=make("Folder",folder,{Name="SkyLanterns"})
                for i=1,12 do
                    local r={body=part(sky,"Paper"),core=part(sky,"Flame"),top=part(sky,"UpperRim"),base=part(sky,"LowerRim"),corners={}}
                    r.body.Material=Enum.Material.Glass;r.top.Material=Enum.Material.SmoothPlastic;r.base.Material=Enum.Material.SmoothPlastic
                    for j=1,4 do r.corners[j]=part(sky,"Frame") end
                    lanterns[i]=r
                end
            end
            local camera=workspace.CurrentCamera
            local block=M.Config.studsPerBlock
            local origin=camera.CFrame.Position
            local tint=skyColors[settings.lanternColor] or skyColors.Amber
            local count=settings.lanternDensity=="Fewer" and 6 or 12
            for i,r in ipairs(lanterns) do
                local parts={r.body,r.core,r.top,r.base,table.unpack(r.corners)}
                if i>count then for _,p in ipairs(parts) do p.Transparency=1 end
                else
                    local a=i*2.399963+now*.026
                    local radius=(16+((i*7)%17))*block
                    local h=(6+(i*3)%11+math.sin(now*.55+i)*.7)*block
                    local cf=CFrame.new(origin+Vector3.new(math.cos(a)*radius,h,math.sin(a)*radius))*CFrame.Angles(0,i+now*.13,.045*math.sin(now+i))
                    local w=block*(.29+(i%3)*.035);local tall=w*1.25
                    r.body.Size=Vector3.new(w,tall,w);r.body.CFrame=cf;r.body.Color=tint;r.body.Transparency=.4
                    r.core.Size=Vector3.new(w*.40,tall*.54,w*.4);r.core.CFrame=cf;r.core.Color=tint:Lerp(Color3.fromRGB(255,246,209),.5);r.core.Transparency=.08+.15*(.5+.5*math.sin(now*3+i))
                    for j,p in ipairs({r.top,r.base}) do
                        p.Size=Vector3.new(w*1.035,tall*.065,w*1.035);p.CFrame=cf*CFrame.new(0,(j==1 and 1 or -1)*tall*.5,0)
                        p.Color=tint:Lerp(Color3.fromRGB(57,44,55),.55);p.Transparency=.16
                    end
                    for j,p in ipairs(r.corners) do
                        local x=j%2==0 and .49 or -.49;local z=j<=2 and .49 or -.49
                        p.Size=Vector3.new(w*.028,tall,w*.028);p.CFrame=cf*CFrame.new(w*x,0,w*z);p.Color=tint;p.Transparency=.16
                    end
                end
            end
        end
        local bloom,rays
        local function clearGlow()
            if bloom then bloom:Destroy();bloom=nil end
            if rays then rays:Destroy();rays=nil end
        end
        local function glowTick()
            if not settings.filmGlow then clearGlow();return end
            if not bloom then bloom=make("BloomEffect",Lighting,{Name="LucidFilmBloom",Enabled=true}) end
            if not rays then rays=make("SunRaysEffect",Lighting,{Name="LucidFilmRays",Enabled=true}) end
            local strong=settings.filmIntensity=="Rich"
            bloom.Intensity=strong and .48 or .22;bloom.Size=strong and 29 or 21;bloom.Threshold=strong and .88 or 1.05
            rays.Intensity=strong and .10 or .045;rays.Spread=strong and .84 or .72
        end
        local grid={}
        local function hideGrid() for _,p in ipairs(grid) do p.Transparency=1 end end
        local function gridTick(now)
            if not settings.buildGrid or menuOpen or not available() or not M.Build or not M.BlockPlacement or M.Inventory.isOpen() then hideGrid();return end
            local hit=M.Build.getTargetedBlock()
            if not hit or not hit.part or not hit.part.Parent then hideGrid();return end
            local blocks=M.BlockPlacement;local b=M.Config.studsPerBlock
            local normal=hit.normal;local abs=normal:Abs()
            local cell=blocks.getClickedCell(hit)
            if not cell or math.max(abs.X,abs.Y,abs.Z)<.98 then hideGrid();return end
            local center=blocks.getCellCenter(cell)
            local half=Vector3.new(b,b,b)*.5
            local lo,hi=blocks.getPartBounds(hit.part)
            if not lo or not hi then hideGrid();return end
            lo,hi=(center-half):Max(lo),(center+half):Min(hi)
            local hitPos=hit.position*b;local u,v,origin,uw,vw
            if abs.Y>.98 then
                u,v=Vector3.new(1,0,0),Vector3.new(0,0,1);uw,vw=hi.X-lo.X,hi.Z-lo.Z
                origin=Vector3.new((lo.X+hi.X)*.5,hitPos.Y,(lo.Z+hi.Z)*.5)
            elseif abs.X>.98 then
                u,v=Vector3.new(0,1,0),Vector3.new(0,0,1);uw,vw=hi.Y-lo.Y,hi.Z-lo.Z
                origin=Vector3.new(hitPos.X,(lo.Y+hi.Y)*.5,(lo.Z+hi.Z)*.5)
            else
                u,v=Vector3.new(1,0,0),Vector3.new(0,1,0);uw,vw=hi.X-lo.X,hi.Y-lo.Y
                origin=Vector3.new((lo.X+hi.X)*.5,(lo.Y+hi.Y)*.5,hitPos.Z)
            end
            if math.min(uw,vw)<.035 then hideGrid();return end
            origin=origin+normal*.018
            local divisions=settings.gridDetail=="Fine" and 4 or 2
            local shade=utility.visualColor(settings.gridColor,now)
            local used=0
            for i=0,divisions do
                local f=i/divisions-.5;local a=origin+u*(uw*f);local c=origin+v*(vw*f)
                for _,segment in ipairs({{a-v*vw*.5,a+v*vw*.5},{c-u*uw*.5,c+u*uw*.5}}) do
                    used=used+1;if not grid[used] then grid[used]=part(folder,"BuildGrid") end
                    line(grid[used],segment[1],segment[2],.018*b,shade,(i==0 or i==divisions) and .22 or .42)
                end
            end
            for i=used+1,#grid do grid[i].Transparency=1 end
        end
        local dropParts={};local dropAnchor,dropBillboard,dropText
        local function hideDrop()
            for _,p in ipairs(dropParts) do p.Transparency=1 end
            if dropBillboard then dropBillboard.Enabled=false end
        end
        local function dropTick(now)
            if not settings.dropGuide or menuOpen or not available() or M.Movement.isOnGround() then hideDrop();return end
            local pos=M.Movement.getPosition();local limit=settings.dropRange=="Far" and 32 or 16
            local hit=M.Physics.raycastBlocks(pos+Vector3.new(0,.015,0),Vector3.new(0,-1,0),limit)
            if not hit or not hit.part or not hit.part.Parent or hit.normal.Y<.96 then hideDrop();return end
            if not M.Blocks or not M.Blocks.isSolid(hit.part) or M.Blocks.isInvisibleBarrier(hit.part) then hideDrop();return end
            local info=M.Blocks.getBlockInfo(hit.part)
            if info and info.fluid then hideDrop();return end
            local b=M.Config.studsPerBlock;local point=hit.position*b+Vector3.new(0,.035,0)
            local distance=math.max(0,pos.Y-hit.position.Y)
            if distance<.22 then hideDrop();return end
            if not dropAnchor then
                dropAnchor=part(folder,"DropAnchor")
                dropBillboard=make("BillboardGui",dropAnchor,{Adornee=dropAnchor,AlwaysOnTop=false,Size=UDim2.fromOffset(94,24),StudsOffsetWorldSpace=Vector3.new(0,.38*b,0),MaxDistance=limit*b+10})
                dropText=label(dropBillboard,"",11,UDim2.fromScale(0,0),UDim2.fromScale(1,1),palette.text,Enum.Font.GothamMedium)
                dropText.TextXAlignment=Enum.TextXAlignment.Center;dropText.TextStrokeTransparency=.25
                for i=1,20 do dropParts[i]=part(folder,"DropMarker") end
            end
            dropBillboard.MaxDistance=limit*b+10
            local shade=distance>3 and Color3.fromRGB(255,175,95) or utility.visualColor(settings.dropColor,now)
            local r=b*.31
            for i,p in ipairs(dropParts) do
                local a=(i-1)*math.pi*2/20;local c=i*math.pi*2/20
                line(p,point+Vector3.new(math.cos(a)*r,0,math.sin(a)*r),point+Vector3.new(math.cos(c)*r,0,math.sin(c)*r),.018*b,shade,.10+.16*(.5+.5*math.sin(now*4-a*2)))
            end
            dropAnchor.CFrame=CFrame.new(point);dropText.Text=string.format("%.1f blocks",distance);dropText.TextColor3=shade
            dropBillboard.Enabled=true
        end
        local errors={};local elapsed=0
        local function safe(name,fn,cleanup,...)
            local ok,err=pcall(fn,...)
            if not ok then pcall(cleanup);if not errors[name] then errors[name]=true;warn("[LUCID "..name.."]",err) end else errors[name]=nil end
        end
        local conn=RunService.RenderStepped:Connect(function(dt)
            elapsed=elapsed+dt
            if elapsed<1/24 then return end;elapsed=0
            local now=time()
            safe("Sky Lanterns",skyTick,clearSky,now)
            safe("Film Glow",glowTick,clearGlow)
            safe("Build Grid",gridTick,hideGrid,now)
            safe("Drop Guide",dropTick,hideDrop,now)
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clearSky();clearGlow();folder:Destroy() end)
    end
    local ok,err=pcall(initExtraVisuals)
    if not ok then warn("[LUCID Extra Visuals]",err) end
end

scopeLabel.Text="VISUALS 9.5"
print("[LUCID Visuals 9.5] Cosmetic tools initialized")
