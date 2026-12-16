-- Standalone practice-dummy trigger. Run after the client has initialized.
-- Practice-only aim and trigger for dummy entities; never selects player entities.
-- v8.8: passive shared-practice guide; isolated automation remains restricted.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
if old then old:Destroy() end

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
-- Floating text watermark: high contrast, no container/monogram.
local watermark=make("Frame",root,{
    AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-12,0,49),
    Size=UDim2.fromOffset(137,44),BackgroundTransparency=1,
})
local watermarkScale=make("UIScale",watermark,{Scale=1})
local wordmark=label(watermark,"LUCID",24,UDim2.fromOffset(0,0),UDim2.fromOffset(137,29),
    Color3.fromRGB(255,255,255),Enum.Font.GothamBlack)
wordmark.TextXAlignment=Enum.TextXAlignment.Right
wordmark.TextStrokeColor3=Color3.fromRGB(12,9,23)
wordmark.TextStrokeTransparency=0.55
make("UIGradient",wordmark,{Color=ColorSequence.new(Color3.fromRGB(245,245,255),Color3.fromRGB(158,143,249)),Rotation=25})
local markText=label(watermark,"-- fps",11,UDim2.fromOffset(0,29),UDim2.fromOffset(137,14),
    Color3.fromRGB(239,236,255),Enum.Font.GothamMedium)
markText.TextXAlignment=Enum.TextXAlignment.Right
markText.TextStrokeColor3=Color3.fromRGB(10,9,18)
markText.TextStrokeTransparency=0.25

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
    BackgroundTransparency = 1, BorderSizePixel=0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,496),
    ScrollBarThickness=2, ScrollBarImageColor3=palette.muted, ScrollingDirection=Enum.ScrollingDirection.Y,
})
local visualPage = make("ScrollingFrame", frame, {
    BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.fromOffset(93,41),Size=UDim2.fromOffset(261,220),Visible=false,
    CanvasSize=UDim2.fromOffset(0,458),ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,
    ScrollingDirection=Enum.ScrollingDirection.Y,
})

local vmPage = make("ScrollingFrame", frame, {
    BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(93,41),
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,370),
    ScrollBarThickness = 2, ScrollBarImageColor3 = palette.muted, Visible = false,
    ScrollingDirection = Enum.ScrollingDirection.Y,
})

local function createSwitch(parent, rowName, detail, y, height)
    local row = make("TextButton", parent, {
        Text = "", AutoButtonColor = false, Active = true,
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

local aimButton, aimStatus, paintAim = createSwitch(combatPage, "Aim assist", "Disabled", 0, 40)
hairline(combatPage, UDim2.fromOffset(2,42), UDim2.new(1,-4,0,1))
local button, status, paintTrigger = createSwitch(combatPage, "Trigger", "Loading modules...", 46, 40)
hairline(combatPage, UDim2.fromOffset(2,88), UDim2.new(1,-4,0,1))
local utility = {}
utility.maceButton, utility.maceStatus, utility.paintMace = createSwitch(combatPage, "Auto Mace", "Disabled", 90, 40)
hairline(combatPage, UDim2.fromOffset(2,132), UDim2.new(1,-4,0,1))
utility.totemButton, utility.totemStatus, utility.paintTotem = createSwitch(combatPage, "Auto Totem", "Disabled", 134, 40)
hairline(combatPage, UDim2.fromOffset(2,176), UDim2.new(1,-4,0,1))
utility.potionButton, utility.potionStatus, utility.paintPotion = createSwitch(combatPage, "Auto Potion", "Disabled", 178, 40)
hairline(combatPage, UDim2.fromOffset(2,220), UDim2.new(1,-4,0,1))
utility.spearButton, utility.spearStatus, utility.paintSpear = createSwitch(combatPage, "Auto Spear", "Disabled", 222, 42)
utility.spearEnabled=false
utility.mobileSpear=plainButton(root,"SPEAR",UDim2.fromScale(0.79,0.31),UDim2.fromOffset(62,46))
utility.mobileSpear.AnchorPoint=Vector2.new(0.5,0.5)
utility.mobileSpear.TextSize=12
utility.mobileSpear.Visible=false
utility.mobileSpear.ZIndex=4
glass(utility.mobileSpear,9,0.13)
utility.spearHint=label(utility.mobileSpear,"",9,UDim2.new(0.5,-70,1,5),UDim2.fromOffset(140,18),palette.text,Enum.Font.GothamMedium)
utility.spearHint.TextXAlignment=Enum.TextXAlignment.Center
utility.spearHint.TextStrokeTransparency=0.35
utility.spearHint.ZIndex=4
utility.spearHint.Visible=false
utility.elytraButton,utility.elytraStatus,utility.paintElytra=createSwitch(combatPage,"Elytra Swap","Mobile / disabled",268,42)
utility.elytraEnabled=false
utility.mobileElytra=plainButton(root,"ELYTRA",UDim2.fromScale(0.79,0.43),UDim2.fromOffset(62,46))
utility.mobileElytra.AnchorPoint=Vector2.new(0.5,0.5)
utility.mobileElytra.Visible=false
utility.mobileElytra.ZIndex=4
glass(utility.mobileElytra,9,0.13)
utility.elytraHint=label(utility.mobileElytra,"",9,UDim2.new(0.5,-80,1,5),UDim2.fromOffset(160,20),palette.text,Enum.Font.GothamMedium)
utility.elytraHint.TextXAlignment=Enum.TextXAlignment.Center
utility.elytraHint.TextStrokeTransparency=0.3
utility.elytraHint.ZIndex=4
utility.elytraHint.Visible=false
-- One mode at a time; each activation runs one isolated practice sequence.
utility.buildRows={}
for i,entry in ipairs({{"web","Auto Web"},{"crystal","Crystal Drill"},{"anchor","Anchor Drill"}}) do
    local row,info,paint=createSwitch(combatPage,entry[2],"Disabled",314+(i-1)*44,42)
    utility.buildRows[entry[1]]={button=row,status=info,paint=paint}
end
utility.anchorCharges=1
utility.chargeChoice=plainButton(combatPage,"Anchor charges: 1",UDim2.fromOffset(0,449),UDim2.new(1,-5,0,32))
utility.chargeChoice.Activated:Connect(function()
    utility.anchorCharges=3-utility.anchorCharges
    utility.chargeChoice.Text="Anchor charges: "..utility.anchorCharges
end)
utility.buildEnabled=false
utility.buildButton=plainButton(root,"DRILL",UDim2.fromScale(0.79,0.55),UDim2.fromOffset(62,46))
utility.buildButton.AnchorPoint=Vector2.new(0.5,0.5)
utility.buildButton.Visible=false
utility.buildButton.ZIndex=4
glass(utility.buildButton,9,0.13)
utility.buildHint=label(utility.buildButton,"",9,UDim2.new(0.5,-95,1,5),UDim2.fromOffset(190,20),palette.text,Enum.Font.GothamMedium)
utility.buildHint.TextXAlignment=Enum.TextXAlignment.Center
utility.buildHint.TextStrokeTransparency=0.3
utility.buildHint.ZIndex=4
utility.buildHint.Visible=false

local settings = {
    weather = "Off", shader = "Off", sky = "Default", swing = "Classic",
    esp = false, worldParticles=true, worldParticleDensity="Normal", jumpParticles=false, dummyESP=false, dummyNames=false, placeEffect=true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
local onWorldSettingsChanged
local function cycleRow(parent, name, key, values, y, height, changed)
    local row = plainButton(parent, "", UDim2.fromOffset(0,y), UDim2.new(1,0,0,height))
    label(row, name, 12, UDim2.fromOffset(2,0), UDim2.new(0.47,0,1,0), palette.text, Enum.Font.GothamMedium)
    local value = label(row, tostring(settings[key]), 11, UDim2.new(0.47,0,0,0), UDim2.new(0.53,-14,1,0), palette.accent)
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
local espButton, _, paintESP = createSwitch(visualPage, "Scan ring", "", 164, 27)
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
    addVisualSwitch("Place Effect","placeEffect","Confirmed own block / 0.5s",378,38)
end
local visualStatus=label(visualPage,"Initializing visuals...",10,UDim2.fromOffset(2,422),UDim2.new(1,-5,0,31),palette.muted)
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
        BackgroundTransparency = 1, Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,-6,0,28),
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
resetVM.BackgroundTransparency = 0.35
resetVM.Activated:Connect(function()
    settings[settings.hand] = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0}
    for _, refresh in pairs(valueLabels) do refresh() end
end)


local previewSwing
local previewButton=plainButton(vmPage,"Preview swing",UDim2.fromOffset(0,310),UDim2.new(1,-6,0,29))
previewButton.BackgroundColor3=palette.accentDark
previewButton.BackgroundTransparency=0.25
local vmStatus=label(vmPage,"Waiting for viewmodel",10,UDim2.fromOffset(2,344),UDim2.new(1,-8,0,20),palette.muted)
previewButton.Activated:Connect(function()
    if previewSwing then previewSwing() end
end)

local function openTab(which)
    combatPage.Visible, visualPage.Visible, vmPage.Visible = which == "combat", which == "visual", which == "vm"
    local function paintTab(tab, marker, active)
        tab.BackgroundTransparency = active and 0.25 or 1
        tab.TextColor3 = active and palette.text or palette.muted
        marker.Visible = active
    end
    paintTab(combatTab, combatMark, which == "combat")
    paintTab(visualTab, visualMark, which == "visual")
    paintTab(vmTab, vmMark, which == "vm")
end
combatTab.Activated:Connect(function() openTab("combat") end)
visualTab.Activated:Connect(function() openTab("visual") end)
vmTab.Activated:Connect(function() openTab("vm") end)
openTab("combat")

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
    utility.mobileSpear.Visible = utility.spearEnabled and not value
    utility.mobileElytra.Visible=utility.elytraEnabled and UserInputService.TouchEnabled and not value
    utility.buildButton.Visible=utility.buildEnabled and not value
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
    local hudScale = math.max(0.55, math.min(1, size.X*0.26/137, size.Y*0.14/44))
    launcherScale.Scale, watermarkScale.Scale = hudScale, hudScale
    watermark.Position = UDim2.new(1,-12,0,13+35*hudScale)
    targetScale.Scale = math.max(0.45, math.min(1, size.X*0.42/210, size.Y*0.17/69))
    targetHud.Position = UDim2.fromScale(wide and 0.63 or 0.5,wide and 0.55 or 0.60)
    utility.mobileSpear.Position = UDim2.fromScale(wide and 0.79 or 0.83,wide and 0.31 or 0.25)
    utility.mobileElytra.Position=UDim2.fromScale(wide and 0.79 or 0.83,wide and 0.46 or 0.41)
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
        if watermarkOn then markText.Text=string.format("%d fps",math.floor(fpsAverage+0.5)) end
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
onWorldSettingsChanged = function(key)
    local apply=key=="weather" and applyWeather or key=="shader" and applyShader or applySky
    local title=key=="weather" and "Atmosphere" or key=="shader" and "Shaders" or "Sky"
    local ok,err=pcall(apply,settings[key])
    if not ok then
        warn("[LUCID "..title.."]",err)
        if key=="weather" then
            pcall(clearWeather);appliedWeather=nil;settings.weather="Off"
        elseif key=="shader" then
            pcall(clearShader);appliedShader=nil;settings.shader="Off"
        else
            pcall(destroyEffect,skyGrade);skyGrade=nil;appliedSky=nil;settings.sky="Default"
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
        ControllerFolder=C,
        SharedFolder=RS.Shared
    }
end)

if not ok then
    paintTrigger(false, true)
    paintAim(false, true)
    scopeLabel.Text="CORE ERROR"
    status.Text = tostring(modules)
    vmStatus.Text="Core module unavailable"
    aimStatus.Text = "Module error"
    utility.maceStatus.Text = "Module error"
    utility.totemStatus.Text = "Module error"
    utility.potionStatus.Text = "Module error"
    utility.spearStatus.Text = "Module error"
    utility.elytraStatus.Text = "Module error"
    warn("[DummyTrigger]", modules)
    return
end

local M = modules
-- A missing new utility dependency must never suppress the original menu,
-- camera, trigger, target HUD, or unrelated settings.
utility.moduleErrors={}
for key,spec in pairs({
    Items={M.SharedFolder,"ItemLookup"}, ItemUse={M.ControllerFolder,"ItemUseController"},
    Cooldowns={M.ControllerFolder,"ItemCooldowns"}, Effects={M.ControllerFolder,"ActiveEffects"},
    Potions={M.SharedFolder,"PotionEffects"}, InventoryRules={M.SharedFolder,"InventoryRules"},
    PvpArea={M.SharedFolder,"PvpArea"}, ArmorSlots={M.SharedFolder,"ArmorSlots"},
    Placement={M.SharedFolder,"BlockPlacement"}, Build={M.ControllerFolder,"BuildController"},
    CrystalRules={M.SharedFolder,"CrystalRules"}, CrystalRenderer={M.ControllerFolder,"CrystalRenderer"},
    Anchors={M.SharedFolder,"RespawnAnchors"}, RayMath={M.SharedFolder,"RayMath"},
}) do
    task.spawn(function()
        local ok,result=pcall(function()
            local module=spec[1]:FindFirstChild(spec[2])
            if not module then error("Missing "..spec[2]) end
            return require(module)
        end)
        if ok and type(result)=="table" then M[key]=result
        else utility.moduleErrors[key]=tostring(result);warn("[LUCID Optional "..key.."]",result) end
    end)
end
local function utilityDependency(names)
    for _,key in ipairs(names) do
        if not M[key] then
            return utility.moduleErrors[key] and ("Unavailable: "..key) or ("Loading: "..key)
        end
    end
    return nil
end
local enabled = false
local lastAirTime = -math.huge
local STEP = "DummyTriggerAfterMovement"
local LAND_GRACE = 0.10
local AIM_STEP = "DummyPracticeAimBeforeMovement"
local AIM_RANGE = 3
local AIM_SMOOTH = 12
local aimEnabled = false
local lookSetter = nil
local lastAimTarget = nil
utility.maceEnabled,utility.totemEnabled,utility.potionEnabled,utility.busy=false,false,false,false
utility.lastMace=-math.huge

-- The supplied AimTargeting.setLookSetter closure has exactly one upvalue.
-- It is the look setter handed over during normal CameraController.init.
-- Different executors may expose different debug return shapes; fail closed
-- if a callable value cannot be recovered.
local function resolveLookSetter()
    if not M.AimTargetingModule then
        return nil, "AimTargeting missing"
    end
    local okAim, aim = pcall(require, M.AimTargetingModule)
    if not okAim or type(aim) ~= "table" or type(aim.setLookSetter) ~= "function" then
        return nil, "Aim module unavailable"
    end
    if type(debug) ~= "table" then
        return nil, "Debug API unavailable"
    end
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
                if type(value) == "function" then
                    candidate = value
                    count += 1
                end
            end
            if count == 1 then return candidate end
        end
    end
    return nil, "Private setter unavailable"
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
    aimStatus.Text = aimEnabled and "Finding dummy" or "Aim disabled"
end

aimButton.Activated:Connect(function()
    setAim(not aimEnabled)
end)

local function aimTick(dt)
    lastAimTarget = nil
    if utility.busy or menuOpen or M.Inventory.isOpen() then return "Paused" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
        or M.MouseLock.isFree() then
        return "Aim unavailable"
    end
    local eye = M.Movement.getEyePosition_5()
    local nearest, bestPoint, bestDistance = nil, nil, AIM_RANGE
    for _, entity in M.Entities.getEntityViewList_5() do
        if not entity.player and M.Entities.isDummy(entity)
            and M.Combat.canFight_5(entity)
            and not entity.isInvisible and not entity.isHidden
            and not entity.isVanished then
            local height = M.Physics.getPoseHeight(entity.pose) * (entity.scale or 1)
            local point = entity.position + Vector3.new(0, height * 0.55, 0)
            local delta = point - eye
            local distance = delta.Magnitude
            -- No angle filter: full sphere, including targets behind the camera.
            if distance >= 1e-6 and distance <= bestDistance
                and M.Physics.getBlockHitDistance(eye, delta.Unit, distance) == nil then
                nearest, bestPoint, bestDistance = entity, point, distance
            end
        end
    end
    if not nearest then return "No visible dummy" end
    lastAimTarget = nearest

    local offset = bestPoint - eye
    local horizontal = Vector3.new(offset.X, 0, offset.Z).Magnitude
    local yaw = math.atan2(-offset.X, -offset.Z)
    local pitch = math.atan2(offset.Y, horizontal)
    local currentYaw, currentPitch = M.Camera.getYaw(), M.Camera.getPitch()
    local deltaYaw = (yaw - currentYaw + math.pi) % (2 * math.pi) - math.pi
    local alpha = 1 - math.exp(-AIM_SMOOTH * math.max(dt, 0))
    lookSetter(currentYaw + deltaYaw * alpha, currentPitch + (pitch - currentPitch) * alpha)
    return "Torso: " .. string.format("%.1f blocks", bestDistance)
end

RunService:BindToRenderStep(AIM_STEP, Enum.RenderPriority.Camera.Value - 1, function(dt)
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
    status.Text = enabled and "Aim at training dummy" or "Disabled"
end

button.Activated:Connect(function()
    setEnabled(not enabled)
end)
setEnabled(false)

local function tick(maceMode)
    if utility.busy or menuOpen or M.Inventory.isOpen() or M.MouseLock.isFree()
        or M.Keybind.isInputBlocked() then return "Paused" end
    if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
        or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
        return "Unavailable"
    end
    local onGround = M.Movement.isOnGround()
    if not onGround then lastAirTime = time() end
    if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool()
        or M.Combat.hasPendingSwing() then return "Busy" end

    local target, _, hit = M.Combat.getTargetedEntity_5(3)
    if not target or not hit or target.player
        or not M.Entities.isDummy(target) or not M.Combat.canFight_5(target)
        or target.isInvisible or target.isHidden or target.isVanished then
        return "Aim at training dummy"
    end

    if M.Movement.isGliding() or M.Movement.isSprinting() then
        return "Stop sprint / glide"
    end
    local vy = M.Movement.getVelocity().Y
    local mode
    if onGround and vy <= 1e-6 then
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

    if maceMode then
        -- Only skip the extra full-charge wait in our training trigger.
        -- The native attack eligibility, range and server checks remain unchanged.
        if time()-utility.lastMace < 0.18 then return "Attack interval" end
    elseif mode == "Falling attack" then
        if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
            return "Waiting for air charge"
        end
    elseif M.Strength.getAttackStrengthScale(0) < 1 then
        return "Waiting for ground charge"
    end
    local item = M.Inventory.getSelectedItemInfo()
    if maceMode and (not item or item.kind ~= "mace") then return "Hold mace" end
    if not M.Combat.isInItemRange(item, hit)
        or not M.Strength.canAttackWithItem(item, 0) then
        return "Out of item range"
    end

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
    if maceMode then utility.lastMace=time() end
    return maceMode and ("Mace / "..mode) or mode
end

utility.maceButton.Activated:Connect(function()
    utility.maceEnabled=not utility.maceEnabled
    utility.lastMace=-math.huge
    utility.paintMace(utility.maceEnabled,false)
    utility.maceStatus.Text=utility.maceEnabled and "Hold mace" or "Disabled"
end)
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 3, function()
    if not enabled and not utility.maceEnabled then return end
    local success, result = pcall(function()
        local item=M.Inventory.getSelectedItemInfo()
        local maceMode=utility.maceEnabled and item and item.kind=="mace"
        if utility.maceEnabled and not maceMode then utility.maceStatus.Text="Hold mace" end
        if not enabled and not maceMode then return end
        local message=tick(maceMode)
        if maceMode then utility.maceStatus.Text=message end
        if enabled then status.Text=message end
    end)
    if not success then
        setEnabled(false)
        utility.maceEnabled=false
        utility.paintMace(false,true)
        utility.maceStatus.Text="Runtime error: see console"
        paintTrigger(false, true)
        status.Text = "Runtime error: see console"
        warn("[DummyTrigger]", result)
    end
end)

-- Utilities use the game's own inventory/effect/input methods. No new attack,
-- throw, slot or inventory packets are constructed by these utilities.
do
    local UTILITY_STEP="LucidPracticeUtilities"
    local nextTotem,nextPotion=0,0
    local retryEffect={speed=0,strength=0}
    local transaction=nil
    local spearTransaction=nil
    local potionSetter=nil
    local nativeSwap=nil
    local lastPracticeCheck,practicePresent=-math.huge,false
    local function getUV(fn,index)
        if type(fn)~="function" or type(debug)~="table" then return nil end
        if type(debug.getupvalue)=="function" then
            local ok,a,b=pcall(debug.getupvalue,fn,index)
            if ok then
                if type(b)=="table" or type(b)=="function" then return b end
                if type(a)=="table" or type(a)=="function" then return a end
            end
        end
        if type(debug.getupvalues)=="function" then
            local ok,values=pcall(debug.getupvalues,fn)
            if ok and type(values)=="table" then return values[index] end
        end
        return nil
    end
    local function readSlots()
        -- getItemCount_5 has one upvalue: the current client slot lookup.
        -- Read only; all mutations are performed by inventory controller.
        local slots=getUV(M.Inventory.getItemCount_5,1)
        if type(slots)=="table" then
            for key,stack in pairs(slots) do
                if type(key)~="number" or type(stack)~="table" or type(stack.itemId)~="string"
                    or type(stack.count)~="number" then return nil end
            end
            local selected=M.Inventory.getSelectedStack()
            local actual=slots[M.Inventory.getSelectedSlot_5()]
            if selected==actual or (selected and actual and selected.itemId==actual.itemId
                and selected.count==actual.count) then return slots end
        end
        return nil
    end
    local function resolveSwap()
        -- Exact closure chain in the provided InventoryController_5 build.
        -- Validate module identities instead of treating arbitrary closures as setters.
        local input=getUV(M.Inventory.start,15)
        local candidate=getUV(input,6)
        if M.InventoryRules and type(candidate)=="function" and getUV(candidate,4)==M.InventoryRules
            and getUV(candidate,6)==M.Network and type(getUV(candidate,5))=="function" then
            return candidate
        end
        return nil
    end
    local function copyStack(s)
        return s and {itemId=s.itemId,count=s.count,durability=s.durability,isCharged=s.isCharged} or nil
    end
    local function sameStack(a,b)
        if a==nil or b==nil then return a==b end
        return a.itemId==b.itemId and a.count==b.count and a.durability==b.durability
            and a.isCharged==b.isCharged
    end
    local function isPractice()
        if time()-lastPracticeCheck<0.25 then return practicePresent end
        lastPracticeCheck=time()
        practicePresent=false
        for _,e in M.Entities.getEntityViewList_5() do
            if not e.player and M.Entities.isDummy(e) then practicePresent=true;break end
        end
        return practicePresent
    end
    local function available()
        return not menuOpen and M.Physics.isWorldLoaded() and not M.Camera.isViewDetached()
            and not M.Entities.isLocalSpectating() and not M.Entities.isLocalVanished()
            and isPractice() and UserInputService:GetFocusedTextBox()==nil
    end
    local function ready()
        return available() and not M.Inventory.isOpen() and not M.MouseLock.isFree()
            and not M.Keybind.isInputBlocked()
    end
    -- Spear uses its normal keybind/override. Shared practice servers may
    -- contain other players far away; do not reject the entire entity list.
    -- Still require a nearby practice dummy and refuse when another entity
    -- could be touched by the spear (generous margin, no packet changes).
    local function spearReadyReason()
        if menuOpen then return "Close LUCID menu" end
        if not M.Physics.isWorldLoaded() then return "World loading" end
        if M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
            return "Camera unavailable"
        end
        if M.Inventory.isOpen() then return "Close inventory" end
        if UserInputService:GetFocusedTextBox()~=nil or M.Keybind.isInputBlocked() then return "Input blocked" end
        if M.MouseLock.isFree() and not UserInputService.TouchEnabled then return "Close game menu" end
        local localId=M.Entities.getLocalEntityId()
        local position=M.Movement.getPosition()
        local dummy=false
        for _,e in M.Entities.getEntityViewList_5() do
            if e.id~=localId and e.player~=Players.LocalPlayer then
                local isDummy=not e.player and M.Entities.isDummy(e)
                if typeof(e.position)~="Vector3" then
                    if e.player or (not isDummy and M.Combat.canFight_5(e)) then return "Entity position unavailable" end
                else
                    local distance=(e.position-position).Magnitude
                    if isDummy and type(e.health)=="number" and e.health>0 and not e.isHidden and not e.isVanished
                        and not e.isInvisible and distance<=12 then
                        dummy=true
                    elseif not isDummy and (e.player or M.Combat.canFight_5(e))
                        and distance<=7+math.max(0,tonumber(e.scale) or 1) then
                        return "Other entity too close"
                    end
                end
            end
        end
        if not dummy then return "No nearby practice dummy" end
        return nil
    end
    local function spearMessage(message)
        utility.spearStatus.Text=message
        utility.spearHint.Text=message
        utility.spearHint.Visible=utility.spearEnabled
        utility.spearHintUntil=time()+2.3
    end
    local function nativeSpearAction()
        local keybinds=M.Config.keybinds
        if type(keybinds)=="table" and type(keybinds.attack)=="table"
            and type(M.Keybind.pressAction_5)=="function" then return "attack" end
        return nil
    end
    local function spearInfo(stack)
        local info=stack and M.Items[stack.itemId]
        local level=info and info.enchantmentLookup and info.enchantmentLookup.lunge
        if info and info.kind=="spear" and info.spear and type(level)=="number" and level>=1 then
            return info,level
        end
        return nil
    end
    local function finishSpear(message)
        local t=spearTransaction
        spearTransaction=nil
        utility.busy=false
        if t and t.swapped and M.Inventory.getSelectedSlot_5()==t.slot and not M.Inventory.isOpen()
            and not M.Camera.isViewDetached() then
            M.Inventory.selectSlot_5(t.original)
        end
        utility.mobileSpear.Text="SPEAR"
        utility.mobileSpear.BackgroundColor3=palette.glass
        spearMessage(utility.spearEnabled and message or "Disabled")
    end
    local function startSpear()
        if not utility.spearEnabled or menuOpen then return end
        if utility.busy or spearTransaction then spearMessage("Busy");return end
        local reason=utilityDependency({"Items","PvpArea"})
        if reason then spearMessage(reason);return end
        local attack=nativeSpearAction()
        if not attack then spearMessage("Attack bind unavailable");return end
        local practiceReason=spearReadyReason()
        if practiceReason then spearMessage(practiceReason);return end
        if M.Keybind.isActionBlocked(attack) or M.Keybind.isActionDown(attack)
            or M.Keybind.isActionDown("useItem") or M.Movement.isUsingItem()
            or M.Combat.hasPendingSwing() or M.Powertool.isHoldingPowertool()
            or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then
            spearMessage("Wait for attack");return
        end
        local slots=readSlots()
        if not slots then spearMessage("Hotbar unavailable");return end
        local original=M.Inventory.getSelectedSlot_5()
        local bestSlot,bestLevel,bestId=nil,-1,nil
        for i=1,9 do
            local stack=slots[i]
            local info,level=spearInfo(stack)
            if info and stack.count>0 and (level>bestLevel or level==bestLevel and i==original) then
                bestSlot,bestLevel,bestId=i,level,stack.itemId
            end
        end
        if not bestSlot then spearMessage("Lunge spear in hotbar needed");return end
        spearTransaction={original=original,slot=bestSlot,id=bestId,attack=attack,swapped=bestSlot~=original,
            stage="charge",started=time(),deadline=time()+3.0}
        utility.busy=true
        utility.mobileSpear.Text="WAIT"
        utility.mobileSpear.BackgroundColor3=palette.accentDark
        spearMessage("Selecting spear")
        if bestSlot~=original then M.Inventory.selectSlot_5(bestSlot) end
    end
    local function spearTick()
        local t=spearTransaction
        if not t then return end
        if not utility.spearEnabled then finishSpear("Disabled");return end
        if t.stage=="charge" then
            local practiceReason=spearReadyReason()
            if practiceReason then finishSpear(practiceReason);return end
        end
        if M.Inventory.getSelectedSlot_5()~=t.slot then
            finishSpear("Slot changed");return
        end
        local now=time()
        if t.stage=="charge" then
            if now>t.deadline then finishSpear("Charge timed out");return end
            local stack=M.Inventory.getSelectedStack()
            local info=spearInfo(stack)
            if not info or stack.itemId~=t.id then finishSpear("Spear changed");return end
            if not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition())
                or M.Keybind.isActionBlocked(t.attack) or M.Keybind.isActionDown(t.attack)
                or M.Keybind.isActionDown("useItem") or M.Movement.isUsingItem() then
                finishSpear("Attack unavailable");return
            end
            local rate=M.Properties.getTickRate()
            if now-t.started<2/math.max(rate,1) or M.Combat.hasPendingSwing()
                or not M.Strength.canAttackWithItem(info,0) then
                utility.spearStatus.Text="Waiting for charge";return
            end
            t.stage="jab"
            t.deadline=now+0.65
            t.firedAt=now
            t.previousSwing=M.Viewmodel.getSwingStartTime()
            M.Keybind.pressAction_5(t.attack)
            spearMessage("Native jab")
        elseif t.stage=="jab" then
            local swing=M.Viewmodel.getSwingStartTime()
            if swing and swing~=t.previousSwing and not M.Combat.hasPendingSwing()
                and now-t.firedAt>=1/math.max(M.Properties.getTickRate(),1) then
                finishSpear("Jab / slot restored")
            elseif now>=t.deadline then
                finishSpear("Jab not confirmed")
            end
        end
    end
    utility.spearButton.Activated:Connect(function()
        if utility.spearEnabled then
            utility.spearEnabled=false
            if spearTransaction then
                local ok=pcall(finishSpear,"Disabled")
                if not ok then spearTransaction=nil;utility.busy=false end
            end
        else
            local reason=utilityDependency({"Items","PvpArea"})
            if reason or not nativeSpearAction() then
                utility.paintSpear(false,true)
                utility.spearStatus.Text=reason or "Attack bind unavailable";return
            end
            utility.spearEnabled=true
        end
        utility.paintSpear(utility.spearEnabled,false)
        utility.mobileSpear.Visible=utility.spearEnabled and not menuOpen
        utility.spearHint.Visible=false
        utility.spearStatus.Text=utility.spearEnabled and "Tap SPEAR in practice" or "Disabled"
    end)
    utility.mobileSpear.Activated:Connect(function()
        local good,err=pcall(startSpear)
        if not good then
            if spearTransaction then pcall(finishSpear,"Runtime error") end
            utility.spearStatus.Text="Runtime error: see console"
            warn("[LUCID Spear]",err)
        end
    end)
    -- Isolated, one-button practice drill: no direct remotes and no repeated aura.
    -- Every action uses the regular input handlers and waits for replicated state.
    local function initPracticeBuild()
        local modes={"web","crystal","anchor"}
        local mode=nil
        local transaction=nil
        local guide=nil
        local hintUntil=0
        local stepName="LucidIsolatedBuildDrill"
        local up=Vector3.new(0,1,0)
        local sides={up,Vector3.new(1,0,0),Vector3.new(-1,0,0),Vector3.new(0,0,1),Vector3.new(0,0,-1),-up}
        local deps={"Items","ItemUse","PvpArea","Placement","Build","CrystalRules","CrystalRenderer","Anchors","RayMath"}
        local function message(s)
            if mode then utility.buildRows[mode].status.Text=s end
            utility.buildHint.Text=s
            utility.buildHint.Visible=true
            hintUntil=time()+3
        end
        local function activeDummy(e)
            return e and not e.player and M.Entities.isDummy(e) and typeof(e.position)=="Vector3"
                and type(e.health)=="number" and e.health>0 and not e.isHidden and not e.isInvisible and not e.isVanished
        end
        local function guard(t,finalWait)
            -- A dummy alone in a shared server is not proof of isolation.
            local humans=Players:GetPlayers()
            if #humans~=1 or humans[1]~=Players.LocalPlayer then return "Solo automation / "..#humans.." players" end
            if menuOpen or M.Inventory.isOpen() then return "Close menu / inventory" end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
                or M.Entities.isLocalVanished() then return "World / camera unavailable" end
            if UserInputService:GetFocusedTextBox() or M.Keybind.isInputBlocked()
                or M.Keybind.isActionBlocked("useItem") or M.Keybind.isActionBlocked("attack") then return "Input blocked" end
            if M.MouseLock.isFree() and not UserInputService.TouchEnabled then return "Close game menu" end
            if not M.Config.building.canPlaceBlocks or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then return "Building / combat disabled" end
            if M.Powertool.isHoldingPowertool() or M.Movement.isUsingItem() then return "Hands busy" end
            if not (t and t.held) and (M.Keybind.isActionDown("useItem") or M.Keybind.isActionDown("attack")) then return "Release use / attack" end
            local localId=M.Entities.getLocalEntityId()
            for _,e in M.Entities.getEntityViewList_5() do
                if e.id~=localId and e.player~=Players.LocalPlayer
                    and (e.player or (not M.Entities.isDummy(e) and M.Combat.canFight_5(e))) then return "Other entity present" end
            end
            if t and not finalWait then
                local e=M.Entities.getEntityView(t.dummyId)
                if not activeDummy(e) or (e.position-t.dummyPosition).Magnitude>0.75 then return "Dummy moved / unavailable" end
            end
            return nil
        end
        local function selectedId()
            local s=M.Inventory.getSelectedStack()
            return s and s.itemId or nil
        end
        local function offhandId()
            local s=M.Inventory.getHandStack_5("offhand")
            return s and s.itemId or nil
        end
        local function release(t)
            if t and t.held then
                t.held=false
                M.Keybind.setActionHeld("useItem",false)
            end
        end
        local function finish(s)
            local t=transaction
            transaction=nil
            if t then
                pcall(release,t)
                utility.busy=false
                pcall(function()
                    if not M.Inventory.isOpen() and M.Inventory.getSelectedSlot_5()==t.slot then
                        M.Inventory.selectSlot_5(t.original)
                    end
                    -- Do not overwrite a view that the operator moved during the drill.
                    if t.direction and not M.Camera.isViewDetached() and M.Movement.getLookVector():Dot(t.direction)>0.995 then
                        t.setter(t.yaw,t.pitch)
                    end
                end)
            end
            utility.buildButton.Text=#Players:GetPlayers()>1 and "GUIDE" or "DRILL"
            utility.buildButton.BackgroundColor3=palette.glass
            message(s)
        end
        local function hotbar(slots,id,count)
            for i=1,9 do
                local s=slots[i]
                if s and s.itemId==id and s.count>=count then return i end
            end
        end
        local function neutralSlot(slots)
            for i=1,9 do if not slots[i] then return i end end
            for i=1,9 do
                local s=slots[i];local info=s and M.Items[s.itemId]
                if info and (info.kind=="sword" or info.kind=="axe" or info.kind=="mace" or info.kind=="plain")
                    and not M.ItemUse.hasUse(info) then return i end
            end
        end
        local function select(t,slot,id)
            t.slot,t.itemId=slot,id
            if M.Inventory.getSelectedSlot_5()~=slot then M.Inventory.selectSlot_5(slot) end
        end
        local function realBlock(cell,id)
            local model=M.Placement.getPlacedBlockAt(cell)
            if model and model.Parent and model.Parent.Name==M.Config.building.blocksFolderName
                and M.Placement.getBlockItemId(model)==id then return model end
        end
        local function directionTo(point,reach)
            local d=point-M.Movement.getEyePosition_5()
            if d.Magnitude>0.001 and d.Magnitude<=reach then return d.Unit end
        end
        local function placementDirection(cell,id)
            local p=M.Placement
            if not p.isCellInBuildArea(cell) or not p.isCellEmpty(cell) or not p.isCellSupported(cell) then return nil end
            local eye=M.Movement.getEyePosition_5()
            local reach=M.Config.building.reach
            local center=p.getCellCorner(cell)+Vector3.new(0.5,0.5,0.5)
            for _,normal in ipairs(sides) do
                local dir=directionTo(center-normal*0.52,reach)
                if dir then
                    local hit=p.raycastTarget(eye,dir,reach)
                    if hit and p.getWorldFolder(hit.part) and p.getTargetCell(hit,id,false)==cell then return dir end
                end
            end
        end
        local function aim(t,dir)
            t.direction=dir
            t.setter(math.atan2(-dir.X,-dir.Z),math.atan2(dir.Y,Vector3.new(dir.X,0,dir.Z).Magnitude))
        end
        local function nativeHit()
            return M.Build.getTargetedBlock()
        end
        local function onBlock(cell,id)
            local hit=nativeHit()
            if not hit then return false end
            local model=M.Placement.getBlockInstance(hit.part)
            return M.Placement.getBlockCell(model)==cell and M.Placement.getBlockItemId(model)==id
        end
        local function prepare(t,stage,slot,id,dir)
            if not dir then finish("No legal aim");return false end
            select(t,slot,id)
            aim(t,dir)
            t.stage=stage;t.earliest=time()+0.12;t.deadline=time()+1.5
            return true
        end
        local function aimMatches(t)
            return M.Movement.getLookVector():Dot(t.direction)>0.998
        end
        local function findCrystal(t)
            local pos=M.CrystalRules.getCrystalPosition(t.cell+up)
            for _,c in M.CrystalRenderer.getCrystalList() do
                if not t.oldCrystals[c.id] and (c.position-pos).Magnitude<0.05 then return c end
            end
        end
        local function crystalHit(t)
            local eye=M.Movement.getEyePosition_5()
            local dir=M.Movement.getLookVector()
            local reach=M.Combat.getReach()
            if M.Combat.getTargetedEntity_5() then return false end
            local nearest,dist
            for _,c in M.CrystalRenderer.getCrystalList() do
                local d=M.RayMath.getRayBoxDistance(eye,dir,c.boxMin,c.boxMax,reach)
                if d and (not dist or d<dist) then nearest,dist=c.id,d end
            end
            if nearest~=t.crystalId or not dist then return false end
            local blockDistance=M.Physics.getBlockHitDistance(eye,dir,dist)
            return blockDistance==nil or blockDistance>=dist
        end
        local function mark(cell)
            if utility.flashPracticeCell then utility.flashPracticeCell(cell) end
        end
        -- Shared-server guide is observational only: no hotbar selection, camera
        -- modification, simulated input, remote events or attack calls.
        local function guideMessage(s)
            message(s)
            hintUntil=math.huge
        end
        local function finishGuide(s)
            if not guide then return end
            guide=nil;utility.guideActive=false;utility.busy=false
            utility.buildButton.Text=#Players:GetPlayers()>1 and "GUIDE" or "DRILL"
            utility.buildButton.BackgroundColor3=palette.glass
            message(s)
        end
        local function guideReady()
            if menuOpen or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then return false end
            return true
        end
        local function startGuide()
            if not guideReady() or M.Inventory.isOpen() then message("Close menus / load world");return end
            local e=M.Combat.getTargetedEntity_5(math.min(3,M.Combat.getReach()))
            if not activeDummy(e) then message("Aim at a nearby dummy");return end
            guide={mode=mode,dummyId=e.id,stage="base",deadline=time()+60,
                baseId=mode=="web" and "cobweb" or mode=="crystal" and "obsidian" or M.Anchors.BLOCK_NAME,
                desiredCharge=utility.anchorCharges,oldCrystals={}}
            utility.guideActive=true;utility.busy=true
            utility.buildButton.Text="STOP"
            utility.buildButton.BackgroundColor3=palette.accentDark
            guideMessage("Manual: place "..guide.baseId)
        end
        local function guidePlacement(cell,id)
            local g=guide
            if not g or g.stage~="base" or id~=g.baseId or not guideReady() then return end
            local e=M.Entities.getEntityView(g.dummyId)
            if not activeDummy(e) then return end
            local center=M.Placement.getCellCorner(cell)+Vector3.new(.5,.5,.5)
            if (e.position-center).Magnitude>2.5 or (M.Movement.getEyePosition_5()-center).Magnitude>M.Config.building.reach+0.5 then return end
            g.cell=cell;g.deadline=time()+60
            if g.mode=="web" then finishGuide("Web observed");return end
            if g.mode=="crystal" then
                for _,c in M.CrystalRenderer.getCrystalList() do g.oldCrystals[c.id]=true end
                g.stage="crystal"
                guideMessage("Manual: place crystal")
            else
                g.stage="charge";g.lastCharge=0
                guideMessage("Manual: charge anchor")
            end
        end
        utility.onGuidePlacement=function(cell,id)
            local ok,err=pcall(guidePlacement,cell,id)
            if not ok then finishGuide("Guide error / console");warn("[LUCID Guide]",err) end
        end
        local function guideTick()
            local g=guide
            if not g then return end
            if not guideReady() then finishGuide("Guide cancelled");return end
            if time()>g.deadline then finishGuide("Guide timed out");return end
            if g.stage=="base" then
                if not activeDummy(M.Entities.getEntityView(g.dummyId)) then finishGuide("Dummy unavailable") end
                return
            end
            local center=M.Placement.getCellCorner(g.cell)+Vector3.new(.5,.5,.5)
            if (M.Movement.getEyePosition_5()-center).Magnitude>M.Config.building.reach+1 then finishGuide("Moved away from drill");return end
            if g.stage=="crystal" then
                local c=findCrystal(g)
                if c then
                    g.crystalId=c.id;g.stage="crystalRemoved";g.deadline=time()+60
                    mark(g.cell+up)
                    guideMessage("Crystal observed / manual finish")
                end
            elseif g.stage=="crystalRemoved" then
                for _,c in M.CrystalRenderer.getCrystalList() do if c.id==g.crystalId then return end end
                finishGuide("Crystal removed / observed")
            elseif g.stage=="charge" or g.stage=="anchorRemoved" then
                local model=realBlock(g.cell,g.baseId)
                if not model then
                    finishGuide(g.stage=="anchorRemoved" and "Anchor removed / observed" or "Anchor disappeared")
                    return
                end
                local charge=M.Anchors.getCharge(M.Placement.getBlockState(model).propertyLookup)
                if charge~=g.lastCharge then
                    if charge>g.lastCharge then mark(g.cell) end
                    g.lastCharge=charge
                end
                if g.stage=="charge" then
                    if charge>=g.desiredCharge then
                        g.stage="anchorRemoved";g.deadline=time()+60
                        guideMessage("Charge observed / manual finish")
                    else guideMessage("Manual charge: "..charge.."/"..g.desiredCharge) end
                end
            end
        end
        local function start()
            if not mode or menuOpen then return end
            if transaction then finish("Cancelled");return end
            if guide then finishGuide("Guide cancelled");return end
            if utility.busy then message("Busy");return end
            if #Players:GetPlayers()>1 then
                local guideDeps=mode=="web" and {"Placement"} or mode=="crystal" and {"Placement","CrystalRules","CrystalRenderer"} or {"Placement","Anchors"}
                local err=utilityDependency(guideDeps)
                if err then message(err);return end
                startGuide();return
            end
            local err=utilityDependency(deps)
            if err then message(err);return end
            local bad=guard()
            if bad then message(bad);return end
            if M.Movement.getPose()=="crouching" then message("Stand up");return end
            local dummy=M.Combat.getTargetedEntity_5(math.min(3,M.Combat.getReach()))
            if not activeDummy(dummy) or not M.Combat.canFight_5(dummy) then message("Aim at nearby dummy");return end
            local other=offhandId()
            if other and (not M.Items[other] or M.ItemUse.hasUse(M.Items[other])) then message("Free usable offhand");return end
            local slots=readSlots()
            local setter=resolveLookSetter()
            if not slots or not setter then message("Inventory / camera unavailable");return end
            local id=mode=="web" and "cobweb" or mode=="crystal" and "obsidian" or M.Anchors.BLOCK_NAME
            local slot=hotbar(slots,id,1)
            local nextId=mode=="crystal" and "end_crystal" or M.Anchors.FUEL_ITEM_ID
            local nextSlot=mode~="web" and hotbar(slots,nextId,mode=="anchor" and utility.anchorCharges or 1)
            local neutral=mode~="web" and neutralSlot(slots)
            if not slot or (mode~="web" and (not nextSlot or not neutral)) then message("Need "..id.." / supplies in hotbar");return end
            local feet=M.Placement.getCellAt(dummy.position+Vector3.new(0,0.1,0))
            local cell,dir=nil,nil
            if mode=="web" then
                cell=feet;dir=placementDirection(cell,id)
            else
                for i=2,5 do
                    local test=feet+sides[i]
                    local d=placementDirection(test,id)
                    if d and (mode~="crystal" or M.CrystalRules.isCellAir(test+up)) then cell,dir=test,d;break end
                end
            end
            if not dir then message("No reachable placement face");return end
            local t={dummyId=dummy.id,dummyPosition=dummy.position,mode=mode,cell=cell,baseId=id,
                slot=slot,itemId=id,nextSlot=nextSlot,nextId=nextId,neutral=neutral,
                neutralId=neutral and slots[neutral] and slots[neutral].itemId,
                original=M.Inventory.getSelectedSlot_5(),setter=setter,yaw=M.Camera.getYaw(),pitch=M.Camera.getPitch(),
                desiredCharge=utility.anchorCharges,oldCrystals={},offhand=other}
            if mode=="crystal" then
                local pos=M.CrystalRules.getCrystalPosition(cell+up)
                for _,c in M.CrystalRenderer.getCrystalList() do
                    if (c.position-pos).Magnitude<2 then message("Existing crystal nearby");return end
                    t.oldCrystals[c.id]=true
                end
            end
            transaction=t;utility.busy=true
            utility.buildButton.Text="STOP";utility.buildButton.BackgroundColor3=palette.accentDark
            prepare(t,"place",slot,id,dir)
            message("Placing "..id)
        end
        local function tick()
            local t=transaction
            if not t then return end
            release(t) -- exactly one native render interval of held use
            local finalWait=t.stage=="waitBlast" or t.stage=="waitBreak"
            local bad=guard(t,finalWait)
            if bad then finish(bad);return end
            if M.Inventory.getSelectedSlot_5()~=t.slot then finish("Slot changed");return end
            if offhandId()~=t.offhand then finish("Offhand changed");return end
            if time()>t.deadline then finish("Not confirmed: "..t.stage);return end
            local stage=t.stage
            if stage=="waitBase" then
                if not realBlock(t.cell,t.baseId) then return end
                if t.mode=="web" then finish("Web confirmed");return end
                local point=M.Placement.getCellCorner(t.cell)+Vector3.new(0.5,0.98,0.5)
                local dir=directionTo(point,M.Config.building.reach)
                if not prepare(t,t.mode=="crystal" and "crystal" or "charge",t.nextSlot,t.nextId,dir) then return end
                message(t.mode=="crystal" and "Placing crystal" or "Charging anchor")
                return
            elseif stage=="waitCrystal" then
                local c=findCrystal(t)
                if not c then return end
                t.crystalId=c.id;mark(t.cell+up)
                local dir=directionTo(c.position+Vector3.new(0,1,0),M.Combat.getReach())
                if prepare(t,"hitCrystal",t.neutral,t.neutralId,dir) then message("Crystal confirmed") end
                return
            elseif stage=="waitCharge" then
                local model=realBlock(t.cell,t.baseId)
                if not model then finish("Anchor disappeared");return end
                local charge=M.Anchors.getCharge(M.Placement.getBlockState(model).propertyLookup)
                if charge~=t.previousCharge+1 then return end
                mark(t.cell)
                local dir=directionTo(M.Placement.getCellCorner(t.cell)+Vector3.new(0.5,0.98,0.5),M.Config.building.reach)
                if charge>=t.desiredCharge then
                    if prepare(t,"blast",t.neutral,t.neutralId,dir) then message("Charge confirmed") end
                else
                    if prepare(t,"charge",t.nextSlot,t.nextId,dir) then message("Second charge") end
                end
                return
            elseif stage=="waitBlast" then
                if not realBlock(t.cell,t.baseId) then finish("Anchor removed / confirmed") end
                return
            elseif stage=="waitBreak" then
                for _,c in M.CrystalRenderer.getCrystalList() do if c.id==t.crystalId then return end end
                finish("Crystal removed / confirmed");return
            end
            if time()<t.earliest then return end
            if selectedId()~=t.itemId or not aimMatches(t) then return end
            if M.Movement.getPose()=="crouching" or M.Combat.hasPendingSwing() then return end
            if stage=="place" then
                local hit=nativeHit()
                if not hit or not M.Placement.isCellEmpty(t.cell) or not M.Placement.isCellInBuildArea(t.cell)
                    or M.Placement.getTargetCell(hit,t.baseId,false)~=t.cell or M.ItemUse.doesBlockTakeUse("main") then return end
                t.stage="waitBase";t.deadline=time()+2
                t.held=true;M.Keybind.setActionHeld("useItem",true)
            elseif stage=="crystal" then
                if not realBlock(t.cell,t.baseId) or not onBlock(t.cell,t.baseId)
                    or not M.CrystalRules.isCellAir(t.cell+up) then return end
                local cell=M.CrystalRules.getClickedBaseCell(M.Movement.getEyePosition_5(),M.Movement.getLookVector(),M.Config.building.reach)
                if cell~=t.cell then return end
                t.stage="waitCrystal";t.deadline=time()+2
                M.Keybind.pressAction_5("useItem")
            elseif stage=="charge" or stage=="blast" then
                local model=realBlock(t.cell,t.baseId)
                if not model or not onBlock(t.cell,t.baseId) then return end
                local charge=M.Anchors.getCharge(M.Placement.getBlockState(model).propertyLookup)
                local expected=stage=="charge" and "charge" or "explode"
                if (stage=="charge" and charge>=t.desiredCharge) or (stage=="blast" and charge~=t.desiredCharge)
                    or M.Anchors.getUse(charge,"main",t.itemId,offhandId())~=expected then finish("Anchor state changed");return end
                t.previousCharge=charge;t.stage=stage=="charge" and "waitCharge" or "waitBlast";t.deadline=time()+2
                M.Keybind.pressAction_5("useItem")
            elseif stage=="hitCrystal" then
                if not crystalHit(t) or not M.Strength.canAttackWithItem(M.Inventory.getSelectedItemInfo(),0) then return end
                t.stage="waitBreak";t.deadline=time()+2
                M.Keybind.pressAction_5("attack")
            end
        end
        for _,name in ipairs(modes) do
            local row=utility.buildRows[name]
            row.button.Activated:Connect(function()
                if transaction then finish("Cancelled") end
                if guide then finishGuide("Guide cancelled") end
                if mode==name then mode=nil else mode=name end
                utility.buildEnabled=mode~=nil
                for _,key in ipairs(modes) do
                    local r=utility.buildRows[key];r.paint(key==mode,false)
                    r.status.Text=key==mode and (#Players:GetPlayers()>1 and "Shared: manual guide" or "Aim at dummy / tap DRILL") or "Disabled"
                end
                utility.buildButton.Text=#Players:GetPlayers()>1 and "GUIDE" or "DRILL"
                utility.buildButton.Visible=utility.buildEnabled and not menuOpen
                utility.buildHint.Visible=false
            end)
        end
        utility.buildButton.Activated:Connect(function()
            local ok,err=pcall(start)
            if not ok then
                if guide then finishGuide("Guide error / console") else finish("Error / see console") end
                warn("[LUCID Drill]",err)
            end
        end)
        RunService:BindToRenderStep(stepName,Enum.RenderPriority.Camera.Value+3,function()
            if time()>=hintUntil then utility.buildHint.Visible=false end
            if guide then
                local ok,err=pcall(guideTick)
                if not ok then finishGuide("Guide error / console");warn("[LUCID Guide]",err) end
            elseif transaction then
                local ok,err=pcall(tick)
                if not ok then finish("Error / see console");warn("[LUCID Drill]",err) end
            end
        end)
        gui.Destroying:Connect(function()
            RunService:UnbindFromRenderStep(stepName)
            utility.onGuidePlacement=nil
            if guide then pcall(finishGuide,"Disabled") end
            if transaction then pcall(finish,"Disabled") end
        end)
    end
    initPracticeBuild()
    -- User-initiated chest equipment swap. Use the native inventory window's
    -- hotbar swap behavior; do not construct remote packets or bypass rules.
    local function initElytra()
    local elytraTransaction=nil
    local lastChestId=nil
    local nextElytra=0
    local function elytraMessage(message)
        utility.elytraStatus.Text=message
        utility.elytraHint.Text=message
        utility.elytraHint.Visible=true
        utility.elytraHintUntil=time()+3
    end
    local function finishElytra(message)
        local t=elytraTransaction
        elytraTransaction=nil
        if t then
            if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
            utility.busy=false
        end
        utility.mobileElytra.Text="ELYTRA"
        utility.mobileElytra.BackgroundColor3=palette.glass
        elytraMessage(message)
        nextElytra=time()+0.3
    end
    local function chestSlot()
        for _,info in pairs(M.ArmorSlots) do
            if info.armorSlot=="chest" and type(info.inventorySlot)=="number" then return info.inventorySlot end
        end
    end
    local function isChestArmor(info)
        return info and info.armor and info.armor.slot=="chest" and info.kind~="glider"
    end
    local function startElytra()
        if not utility.elytraEnabled or not UserInputService.TouchEnabled or menuOpen then return end
        if utility.busy or time()<nextElytra then elytraMessage("Wait for inventory");return end
        local reason=utilityDependency({"Items","InventoryRules","ArmorSlots"})
        if reason then elytraMessage(reason);return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
            or UserInputService:GetFocusedTextBox()~=nil or M.Movement.isUsingItem() then
            elytraMessage("Close game menus / stop use");return
        end
        local chest=chestSlot()
        local slots=readSlots()
        if not chest or not slots then elytraMessage("Inventory unavailable");return end
        local worn=slots[chest]
        local wornId=M.Inventory.getWornItemId("chest")
        if (worn and worn.itemId or nil)~=wornId then elytraMessage("Inventory changed");return end
        local wornInfo=worn and M.Items[worn.itemId]
        local equipArmor=wornInfo and wornInfo.kind=="glider"
        if not equipArmor and wornInfo and not isChestArmor(wornInfo) then
            elytraMessage("Chest item not supported");return
        end
        local source,best
        for i=1,36 do
            local stack=slots[i]
            local info=stack and M.Items[stack.itemId]
            if info and stack.count==1 and (stack.durability==nil or stack.durability>0)
                and ((equipArmor and isChestArmor(info)) or (not equipArmor and info.kind=="glider")) then
                local score=(i<=9 and 5 or 0)+(stack.durability or 0)*0.0001
                if equipArmor then
                    score=score+(info.armor.defense or 0)*100+(info.armor.toughness or 0)*10
                    if stack.itemId==lastChestId then score=score+10000 end
                end
                if best==nil or score>best then source,best=i,score end
            end
        end
        if not source then elytraMessage(equipArmor and "No chestplate" or "No Elytra");return end
        nativeSwap=nativeSwap or resolveSwap()
        if not nativeSwap then elytraMessage("Native inventory swap unavailable");return end
        local hotbar=source
        if source>9 then
            hotbar=nil
            for i=1,9 do if not slots[i] then hotbar=i;break end end
            hotbar=hotbar or M.Inventory.getSelectedSlot_5()
        end
        elytraTransaction={source=source,chest=chest,hotbar=hotbar,desired=copyStack(slots[source]),
            worn=copyStack(worn),displaced=copyStack(slots[hotbar]),equipArmor=equipArmor,
            deadline=time()+0.9,opened=false}
        utility.busy=true
        utility.mobileElytra.Text="WAIT"
        utility.mobileElytra.BackgroundColor3=palette.accentDark
        elytraMessage("Swapping equipment")
        M.Keybind.pressAction_5("openInventory")
    end
    local function elytraTick()
        local t=elytraTransaction
        if not t then return end
        if M.Inventory.isOpen() then t.opened=true end
        if not utility.elytraEnabled or menuOpen or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then finishElytra("Cancelled");return end
        if not M.Inventory.isOpen() then
            if time()>t.deadline then finishElytra("Inventory did not open") end
            return
        end
        t.opened=true
        local slots=readSlots()
        if not slots or not sameStack(slots[t.source],t.desired)
            or not sameStack(slots[t.chest],t.worn) or not sameStack(slots[t.hotbar],t.displaced) then
            finishElytra("Inventory changed");return
        end
        -- If the item is in the main inventory, move it via an ordinary hotbar
        -- swap. Then swap the chest slot with that hotbar slot (the same
        -- interaction as hovering chest armor and pressing its hotbar key).
        if t.source~=t.hotbar then
            nativeSwap({inventorySlot=t.source},t.hotbar)
            slots=readSlots()
            if not slots or not sameStack(slots[t.hotbar],t.desired) or not sameStack(slots[t.source],t.displaced) then
                finishElytra("Hotbar swap rejected");return
            end
        end
        nativeSwap({inventorySlot=t.chest},t.hotbar)
        slots=readSlots()
        local moved=slots and sameStack(slots[t.chest],t.desired) and sameStack(slots[t.hotbar],t.worn)
        -- Restore the temporary hotbar slot, keeping the removed chest item
        -- where the previous equipment came from. Never overwrite changed slots.
        if t.source~=t.hotbar and slots and sameStack(slots[t.source],t.displaced)
            and (moved or sameStack(slots[t.hotbar],t.desired)) then
            nativeSwap({inventorySlot=t.source},t.hotbar)
            local after=readSlots()
            if not after or not sameStack(after[t.hotbar],t.displaced) then
                finishElytra(moved and "Equipped / check hotbar" or "Check hotbar")
                return
            end
        end
        if moved then
            if not t.equipArmor then lastChestId=t.worn and t.worn.itemId or nil end
            finishElytra(t.equipArmor and "Chestplate selected" or "Elytra selected")
        else finishElytra("Equipment swap rejected") end
    end
    utility.elytraButton.Activated:Connect(function()
        if not UserInputService.TouchEnabled then
            utility.elytraStatus.Text="Mobile only";return
        end
        utility.elytraEnabled=not utility.elytraEnabled
        if not utility.elytraEnabled and elytraTransaction then finishElytra("Disabled") end
        utility.paintElytra(utility.elytraEnabled,false)
        utility.mobileElytra.Visible=utility.elytraEnabled and not menuOpen
        utility.elytraStatus.Text=utility.elytraEnabled and "Tap ELYTRA to swap" or "Disabled"
    end)
    utility.mobileElytra.Activated:Connect(function()
        local ok,err=pcall(startElytra)
        if not ok then
            if elytraTransaction then pcall(finishElytra,"Runtime error") end
            warn("[LUCID Elytra]",err)
        end
    end)
    local connection=RunService.RenderStepped:Connect(function()
        if utility.elytraHintUntil and time()>=utility.elytraHintUntil then utility.elytraHint.Visible=false end
        if elytraTransaction then
            local ok,err=pcall(elytraTick)
            if not ok then
                pcall(finishElytra,"Runtime error")
                elytraTransaction=nil;utility.busy=false
                warn("[LUCID Elytra]",err)
            end
        end
    end)
    gui.Destroying:Connect(function()
        connection:Disconnect()
        utility.elytraEnabled=false
        if elytraTransaction then pcall(finishElytra,"Disabled") end
    end)
    end
    initElytra()
    local function totemTick()
        if time()<nextTotem then return end
        nextTotem=time()+0.16
        if not ready() then utility.totemStatus.Text="Paused / practice only";return end
        local held=M.Inventory.getOffhandStack_5()
        local item=held and M.Items[held.itemId]
        if item and item.kind=="totem" then utility.totemStatus.Text="Equipped";return end
        if not M.Inventory.getOffhandTotemSlot() then utility.totemStatus.Text="No available totem";return end
        nextTotem=time()+0.65
        local moved=M.Inventory.bringTotemToOffhand()
        utility.totemStatus.Text=moved and "Equipping..." or "Waiting for inventory"
    end
    local function effectRemaining(effects,id)
        local effect=effects[id]
        return effect and effect.durationTicks/M.Potions.TICKS_PER_SECOND or 0
    end
    local function choosePotion(slots)
        local effects=M.Effects.getEffectLookup()
        local needSpeed=effectRemaining(effects,"speed")<=5
        local needStrength=effectRemaining(effects,"strength")<=5
        if not needSpeed and not needStrength then
            return nil,string.format("Speed %ds / Strength %ds",math.floor(effectRemaining(effects,"speed")),
                math.floor(effectRemaining(effects,"strength")))
        end
        if not slots then return nil,"Inventory snapshot unavailable" end
        local winner,best=nil,-math.huge
        for slot,stack in pairs(slots) do
            -- First 36 are normal inventory slots. Offhand/armor stay untouched.
            if slot>=1 and slot<=36 and stack.count>0 then
                local info=M.Items[stack.itemId]
                local potion=info and info.kind=="splashPotion" and M.Potions.getPotionInfo(info.potionId)
                if potion and not M.Cooldowns.isCoolingDown(stack.itemId) then
                    local effect=potion.effectList and potion.effectList[1]
                    local id=effect and effect.effectId
                    if ((id=="speed" and needSpeed) or (id=="strength" and needStrength))
                        and time()>=(retryEffect[id] or 0) then
                        local active=effects[id]
                        -- Prefer a missing buff, then higher amplifier, then hotbar.
                        local score=(active and 0 or 1000)+(effect.amplifier or 0)*100
                            +(slot<=9 and 20 or 0)+(M.Potions.getDurationTicks(effect,true) or 0)/10000
                        if score>best then
                            best=score
                            winner={source=slot,id=stack.itemId,effect=id,count=stack.count,
                                sourceStack=copyStack(stack)}
                        end
                    end
                end
            end
        end
        if not winner then
            if (needSpeed and time()<retryEffect.speed) or (needStrength and time()<retryEffect.strength) then
                return nil,"Waiting for effect update"
            end
            return nil,"No Speed / Strength splash"
        end
        return winner
    end
    local function restoreLook(t)
        if t and t.rotated then
            t.rotated=false
            if potionSetter and not M.Camera.isViewDetached() then potionSetter(t.yaw,t.pitch) end
        end
    end
    local function restoreSelection(t)
        if t and t.selected and M.Inventory.getSelectedSlot_5()==t.hotbar and not M.Inventory.isOpen() then
            M.Inventory.selectSlot_5(t.original)
        end
        if t then t.selected=false end
    end
    local function endTransaction(t,message)
        if t then
            restoreLook(t)
            if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
            restoreSelection(t)
        end
        transaction=nil
        utility.busy=false
        nextPotion=time()+((t and t.firedAt) and 0.45 or 1.6)
        utility.potionStatus.Text=utility.potionEnabled and message or "Disabled"
    end
    local function canRestore(t,slots)
        local current=slots and slots[t.hotbar]
        local source=slots and slots[t.source]
        return slots and sameStack(source,t.displaced)
            and (not current or (current.itemId==t.id and current.count<=t.count))
    end
    local function beginRestore(t,message)
        restoreLook(t)
        t.message=message
        if t.opened and M.Inventory.isOpen() then M.Inventory.close() end
        t.opened=false
        restoreSelection(t)
        if not t.swapped then endTransaction(t,message);return end
        if not canRestore(t,readSlots()) then endTransaction(t,message.." / slot changed");return end
        if M.Inventory.isOpen() or M.MouseLock.isFree() or M.Camera.isViewDetached()
            or M.Keybind.isInputBlocked() then
            endTransaction(t,message.." / item left in hotbar");return
        end
        t.stage="restore-open"
        t.deadline=time()+0.8
        M.Keybind.pressAction_5("openInventory")
    end
    local function startTransaction(t,slots)
        t.original=M.Inventory.getSelectedSlot_5()
        t.hotbar=t.source
        t.swapped=false
        t.opened=false
        t.stage="select"
        if t.source>9 then
            nativeSwap=nativeSwap or resolveSwap()
            if not nativeSwap then return false,"Inventory swap unavailable" end
            local hotbar
            for i=1,9 do if not slots[i] then hotbar=i;break end end
            -- Prefer a non-selected slot; if full, temporarily use the selected slot.
            hotbar=hotbar or t.original
            t.hotbar=hotbar
            t.displaced=copyStack(slots[hotbar])
            t.stage="open"
            t.deadline=time()+0.8
        end
        transaction=t
        utility.busy=true
        utility.potionStatus.Text="Preparing "..t.effect
        if t.stage=="open" then M.Keybind.pressAction_5("openInventory") end
        return true
    end
    local function offhandAllowsPotion()
        -- The native use action can process both hands. Never trigger a second
        -- usable offhand item incidentally (e.g. pearl, shield, food or potion).
        local held=M.Inventory.getOffhandStack_5()
        local info=held and M.Items[held.itemId]
        return not info or not M.ItemUse.hasUse(info)
    end
    local function potionTick()
        local now=time()
        local t=transaction
        if not t then
            if not utility.potionEnabled or utility.busy or now<nextPotion then return end
            nextPotion=now+0.20
            if not ready() then utility.potionStatus.Text="Paused / practice only";return end
            if not M.Movement.isOnGround() or M.Movement.isUsingItem() or M.Movement.isGliding()
                or M.Keybind.isActionDown("useItem") or M.Combat.hasPendingSwing()
                or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then
                utility.potionStatus.Text="Waiting for safe throw";return
            end
            if not offhandAllowsPotion() then utility.potionStatus.Text="Free usable offhand first";return end
            local slots=readSlots()
            local chosen,message=choosePotion(slots)
            if not chosen then utility.potionStatus.Text=message;return end
            local started,reason=startTransaction(chosen,slots)
            if not started then utility.potionStatus.Text=reason;nextPotion=now+1.5 end
            return
        end
        if t.stage=="restore-open" then
            if M.Inventory.isOpen() then
                t.opened=true
                if canRestore(t,readSlots()) then
                    nativeSwap({inventorySlot=t.source},t.hotbar)
                    M.Inventory.close();t.opened=false
                    endTransaction(t,t.message)
                else
                    endTransaction(t,t.message.." / slot changed")
                end
            elseif now>t.deadline then endTransaction(t,t.message.." / item left in hotbar") end
            return
        end
        if not utility.potionEnabled or not available() then beginRestore(t,"Cancelled");return end
        if t.stage=="open" then
            if M.Inventory.isOpen() then
                t.opened=true
                local slots=readSlots()
                if not slots or not sameStack(slots[t.source],t.sourceStack)
                    or not sameStack(slots[t.hotbar],t.displaced) then endTransaction(t,"Inventory changed");return end
                nativeSwap({inventorySlot=t.source},t.hotbar)
                local after=readSlots()
                t.swapped=after and sameStack(after[t.hotbar],t.sourceStack)
                    and sameStack(after[t.source],t.displaced) or false
                M.Inventory.close();t.opened=false
                if not t.swapped then endTransaction(t,"Swap rejected");return end
                t.stage="select"
                t.deadline=now+0.7
            elseif now>t.deadline then endTransaction(t,"Inventory did not open") end
            return
        end
        if M.Inventory.isOpen() then beginRestore(t,"Inventory opened");return end
        if not ready() then beginRestore(t,"Input unavailable");return end
        if t.stage=="select" then
            local slots=readSlots()
            if not slots or not slots[t.hotbar] or slots[t.hotbar].itemId~=t.id then
                beginRestore(t,"Potion moved");return
            end
            M.Inventory.selectSlot_5(t.hotbar)
            t.selected=true
            t.stage="aim"
            t.yaw,t.pitch=M.Camera.getYaw(),M.Camera.getPitch()
            t.rotated=true
            t.aimAt=now
            potionSetter(t.yaw,-math.rad(89))
            return
        end
        if t.stage=="aim" then
            local selected=M.Inventory.getSelectedStack()
            if M.Inventory.getSelectedSlot_5()~=t.hotbar or not selected or selected.itemId~=t.id then
                beginRestore(t,"Slot changed");return
            end
            if not M.Movement.isOnGround() or M.Movement.isUsingItem() then beginRestore(t,"Movement changed");return end
            potionSetter(t.yaw,-math.rad(89))
            -- Allow the normal movement/input pipeline to observe the new slot/look.
            if now-t.aimAt<math.max(0.10,2/M.Properties.getTickRate()) then return end
            if M.Movement.getLookVector().Y>-0.92 or M.Keybind.isActionBlocked("useItem") then
                if now-t.aimAt>0.6 then beginRestore(t,"Cannot aim down") end
                return
            end
            if not offhandAllowsPotion() or M.Cooldowns.isCoolingDown(t.id)
                or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then
                beginRestore(t,"Use blocked");return
            end
            t.stage="confirm"
            t.firedAt=now
            retryEffect[t.effect]=now+4
            t.deadline=now+1.2
            utility.potionStatus.Text="Throwing "..t.effect
            M.Keybind.pressAction_5("useItem")
            return
        end
        if t.stage=="confirm" then
            if now-t.firedAt<0.15 then
                if M.Inventory.getSelectedSlot_5()==t.hotbar then potionSetter(t.yaw,-math.rad(89)) end
                return
            end
            restoreLook(t)
            local slots=readSlots()
            local current=slots and slots[t.hotbar]
            if slots and (not current or current.itemId~=t.id or current.count<t.count) then
                beginRestore(t,"Used "..t.effect);return
            end
            if now>t.deadline then beginRestore(t,"Waiting for server");return end
        end
    end
    utility.totemButton.Activated:Connect(function()
        if not utility.totemEnabled then
            local reason=utilityDependency({"Items"})
            if reason then utility.totemStatus.Text=reason;utility.paintTotem(false,true);return end
        end
        utility.totemEnabled=not utility.totemEnabled
        nextTotem=0
        utility.paintTotem(utility.totemEnabled,false)
        utility.totemStatus.Text=utility.totemEnabled and "Checking inventory" or "Disabled"
    end)
    utility.potionButton.Activated:Connect(function()
        if utility.potionEnabled then
            utility.potionEnabled=false
        else
            local reason=utilityDependency({"Items","ItemUse","Cooldowns","Effects","Potions","PvpArea"})
            if reason then utility.potionStatus.Text=reason;utility.paintPotion(false,true);return end
            if type(M.Keybind.pressAction_5)~="function" then
                utility.paintPotion(false,true);utility.potionStatus.Text="Native use unavailable";return
            end
            potionSetter=resolveLookSetter()
            if not potionSetter or not readSlots() then
                utility.paintPotion(false,true);utility.potionStatus.Text="Camera / inventory unavailable";return
            end
            utility.potionEnabled=true
        end
        nextPotion=0
        utility.paintPotion(utility.potionEnabled,false)
        utility.potionStatus.Text=utility.potionEnabled and "Checking effects" or "Disabled"
    end)
    RunService:BindToRenderStep(UTILITY_STEP,Enum.RenderPriority.Camera.Value+4,function()
        if utility.spearHintUntil and time()>=utility.spearHintUntil then utility.spearHint.Visible=false end
        if spearTransaction then
            local good,err=pcall(spearTick)
            if not good then
                pcall(finishSpear,"Runtime error")
                spearTransaction=nil;utility.busy=false
                utility.spearStatus.Text="Runtime error: see console"
                warn("[LUCID Spear]",err)
            end
        end
        if utility.totemEnabled and not utility.busy then
            local ok,err=pcall(totemTick)
            if not ok then
                utility.totemEnabled=false;utility.paintTotem(false,true)
                utility.totemStatus.Text="Runtime error: see console";warn("[Lucid Totem]",err)
            end
        end
        if utility.potionEnabled or transaction then
            local ok,err=pcall(potionTick)
            if not ok then
                utility.potionEnabled=false
                if transaction then pcall(endTransaction,transaction,"Runtime error") end
                transaction=nil;utility.busy=false
                utility.paintPotion(false,true);utility.potionStatus.Text="Runtime error: see console"
                warn("[Lucid Potion]",err)
            end
        end
    end)
    gui.Destroying:Connect(function()
        utility.totemEnabled=false;utility.potionEnabled=false;utility.maceEnabled=false
        utility.spearEnabled=false
        if spearTransaction then pcall(finishSpear,"Disabled") end
        RunService:UnbindFromRenderStep(UTILITY_STEP)
        if transaction then pcall(endTransaction,transaction,"Disabled") end
    end)
end

-- Cosmetic-only postrender transforms. Work from actual visible camera descendants
-- (including both held items and bare arms), not from a single cached item table.
do
    local RESTORE_STEP="LucidRestoreViewmodel"
    local RENDER_STEP="LucidRenderViewmodel"
    local savedParts={}
    local groupHand=setmetatable({},{__mode="k"})
    local swingStart,swingUntil,swingDuration,swingHand=-math.huge,-math.huge,0.35,"Main"
    local previousNativeStart,previousProgress=nil,0
    local warned=false
    local previewRequest=false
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
            if not mainActive and not offActive then return end
        end
        local camera=workspace.CurrentCamera
        if not camera then return end
        local vm=camera:FindFirstChild("Viewmodel")
        if not vm then
            vmStatus.Text="Viewmodel not visible"
            return
        end
        local main=M.Camera.getSpectatedPlayer and M.Camera.getSpectatedPlayer()
        if main then return end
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
    end
    RunService:BindToRenderStep(RESTORE_STEP,Enum.RenderPriority.Camera.Value-2,restore)
    RunService:BindToRenderStep(RENDER_STEP,Enum.RenderPriority.Last.Value+1,function()
        local ok,err=pcall(render)
        if not ok then
            restore()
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
    end)
end

-- Local scan ring: visible practice dummy only, normal depth-tested geometry.
-- Smooth cyclic scanning follows interpolated entity position in stud units.
local hudElapsed=0
local scanFolder=make("Folder",nil,{Name="LucidPracticeScan"})
local scanParts,scanCFrames={},{}
local scanTarget,scanStart,scanRadius
local SCAN_SEGMENTS=36
for i=1,SCAN_SEGMENTS do
    local segment=make("Part",scanFolder,{
        Name="ScanArc", Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,
        Material=Enum.Material.Neon,Color=palette.accent,Transparency=0.08,
        Size=Vector3.new(0.038,0.038,0.2),
    })
    scanParts[i]=segment
end
local function setESP(target)
    if not settings.esp or not target then
        scanTarget=nil
        scanFolder.Parent=nil
        return
    end
    if scanTarget~=target then
        scanTarget=target
        scanStart=time()
    end
end
local function renderScan()
    if not settings.esp or menuOpen or not scanTarget then
        setESP(nil)
        return
    end
    local target=scanTarget
    if M.Entities.getEntityView(target.id)~=target or target.player or not M.Entities.isDummy(target)
        or target.health<=0 or target.isInvisible or target.isVanished or target.isHidden then
        setESP(nil); return
    end
    local scale=target.scale or 1
    local block=M.Config.studsPerBlock
    local height=M.Physics.getPoseHeight(target.pose)*scale*block
    local center=target.position*block
    local radius=(M.Physics.PLAYER_WIDTH*0.5*scale+0.22)*block
    local t=(time()-scanStart)*1.6
    local progress=(1-math.cos(t*math.pi))/2
    local y=center.Y+height*(0.035+0.93*progress)
    local thickness=0.046
    local length=2*radius*math.sin(math.pi/SCAN_SEGMENTS)
    for i,part in ipairs(scanParts) do
        local a=(i-1)/SCAN_SEGMENTS*math.pi*2
        local b=i/SCAN_SEGMENTS*math.pi*2
        local p0=Vector3.new(center.X+math.cos(a)*radius,y,center.Z+math.sin(a)*radius)
        local p1=Vector3.new(center.X+math.cos(b)*radius,y,center.Z+math.sin(b)*radius)
        if scanRadius~=radius then part.Size=Vector3.new(thickness,thickness,length*1.035) end
        local glow=0.5+0.5*math.sin(a-t*2)
        part.Color=palette.accent:Lerp(Color3.fromRGB(245,239,255),glow*0.65)
        part.Transparency=0.08+0.15*(1-glow)
        scanCFrames[i]=CFrame.lookAt((p0+p1)*0.5,p1)
    end
    scanRadius=radius
    if scanFolder.Parent~=workspace then scanFolder.Parent=workspace end
    workspace:BulkMoveTo(scanParts,scanCFrames,Enum.BulkMoveMode.FireCFrameChanged)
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
    local target=aimEnabled and lastAimTarget or nil
    if not target then target=M.Combat.getTargetedEntity_5(3) end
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
        local ok=pcall(renderScan)
        if not ok then setESP(nil) end
    end
end)
gui.Destroying:Connect(function()
    enabled=false
    aimEnabled=false
    lookSetter=nil
    hudConnection:Disconnect()
    scanFolder:Destroy()
    if meterTween then meterTween:Cancel() end
    RunService:UnbindFromRenderStep(AIM_STEP)
    RunService:UnbindFromRenderStep(STEP)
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
            local billboard=make("BillboardGui",p,{Adornee=p,Size=UDim2.fromOffset(146,34),
                AlwaysOnTop=false,MaxDistance=MAX_DISTANCE*block,Enabled=false})
            local panel=make("Frame",billboard,{Size=UDim2.fromScale(1,1),BorderSizePixel=0,
                BackgroundColor3=palette.glass,BackgroundTransparency=0.15})
            round(panel,5)
            make("UIStroke",panel,{Color=palette.accent,Transparency=0.35,Thickness=1})
            local name=label(panel,"Training dummy",12,UDim2.fromOffset(5,1),UDim2.new(1,-10,0,17),palette.text,Enum.Font.GothamBold)
            name.TextXAlignment=Enum.TextXAlignment.Center
            local stats=label(panel,"",10,UDim2.fromOffset(5,17),UDim2.new(1,-10,0,15),palette.accent)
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
                r.billboard.StudsOffset=Vector3.new(0,h*0.5+0.38,0)
                r.outline.Visible=settings.dummyESP
                r.billboard.Enabled=settings.dummyNames
                local name
                if typeof(e.model)=="Instance" and type(M.Config.world.nametagNameAttribute)=="string" then
                    name=e.model:GetAttribute(M.Config.world.nametagNameAttribute)
                end
                r.name.Text=type(name)=="string" and name~="" and name or "Training dummy"
                r.stats.Text=string.format("%d HP   |   %.1f blk",math.ceil(e.health),c.distance)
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
                Size=Vector3.new(block,block,block)*1.045,Transparency=0.48,AlwaysOnTop=true,ZIndex=1})
            effects[#effects+1]={anchor=anchor,box=box,started=time(),center=center}
        end
        utility.flashPracticeCell=function(cell)
            if settings.placeEffect then flash(cell) end
        end
        local function readModel(model)
            if not model:IsA("Model") then return end
            local cell=model:GetAttribute("cell")
            if typeof(cell)~="Vector3" then return end
            return cell,model.Name,model:GetAttribute("blockState")
        end
        local function remember(w,model)
            if not settings.placeEffect and not utility.guideActive then return end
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
            if utility.guideActive and utility.onGuidePlacement then utility.onGuidePlacement(cell,name) end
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
                    if (not settings.placeEffect and not utility.guideActive) or p.expires<now then w.pending[k]=nil end
                end
            end
            for i=#effects,1,-1 do
                local effect=effects[i]
                local alpha=(now-effect.started)/0.5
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
            utility.flashPracticeCell=nil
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
        local count=10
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

scopeLabel.Text="READY  8.8"
print("[LUCID 8.8] Core and visuals initialized")
