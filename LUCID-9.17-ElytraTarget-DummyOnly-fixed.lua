-- Standalone practice-dummy trigger. Run after the client has initialized.
-- Practice-only aim and trigger for dummy entities; never selects player entities.
-- v9.15: local aspect framing, native hotbar Mace Swap and manual chest/mace preparation.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
local savedMobileLayout={}
local profiles={cache={},options={},switches={},ranges={},actions={}}

if old then
    for _,key in ipairs({"Launcher","Elytra","Wind","Mace"}) do
        local value=old:GetAttribute("LucidPosition"..key)
        if typeof(value)=="Vector2" then savedMobileLayout[key]=value end
    end
    for i=1,3 do
        local data=old:GetAttribute("Lucid98Slot"..i)
        if type(data)=="string" and #data<=16384 then profiles.cache[i]=data end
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

-- Full-size transparent, non-interactive layout root. Scaling is based on
-- its actual GUI units rather than camera viewport pixels.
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
-- Two slanted fins, a lowercase wordmark and a separate live readout.
local watermark=make("Frame",root,{Name="LucidRibbon",AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-12,0,49),Size=UDim2.fromOffset(161,31),BorderSizePixel=0,
    BackgroundColor3=palette.glass,BackgroundTransparency=.09})
round(watermark,7)
local watermarkScale=make("UIScale",watermark,{Scale=1})
local markText=label(watermark,"",11,UDim2.fromOffset(101,0),UDim2.fromOffset(55,30),palette.text,Enum.Font.GothamMedium)
markText.TextXAlignment=Enum.TextXAlignment.Center
do
    local badge={}
    profiles.badge=badge
    badge.edge=make("UIStroke",watermark,{Thickness=1,Transparency=.64,Color=palette.accent})
    local function slant(x,y,w,h,angle)
        local f=make("Frame",watermark,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(x,y),
            Size=UDim2.fromOffset(w,h),Rotation=angle,BorderSizePixel=0,BackgroundColor3=palette.accent})
        round(f,2)
        return f
    end
    badge.first=slant(14,15,5,16,24)
    badge.second=slant(22,15,5,11,24)
    badge.dot=slant(96,15,5,5,45)
    local word=label(watermark,"lucid.",20,UDim2.fromOffset(33,-1),UDim2.fromOffset(57,31),palette.text,Enum.Font.GothamBlack)
    badge.word=make("UIGradient",word,{Rotation=8})
    local stripe=make("Frame",watermark,{Position=UDim2.new(0,7,1,-2),Size=UDim2.new(1,-14,0,2),
        BackgroundColor3=Color3.new(1,1,1),BorderSizePixel=0})
    badge.stripe=make("UIGradient",stripe,{Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.24,.04),NumberSequenceKeypoint.new(.7,.14),NumberSequenceKeypoint.new(1,1)})})
end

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
    Size = UDim2.fromOffset(261,220), CanvasSize = UDim2.fromOffset(0,355),
    ScrollBarThickness=2, ScrollBarImageColor3=palette.muted, ScrollingDirection=Enum.ScrollingDirection.Y,
})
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

local aimButton, aimStatus, paintAim = createSwitch(combatPage, "Aim assist", "Disabled", 0, 40)
hairline(combatPage, UDim2.fromOffset(2,42), UDim2.new(1,-4,0,1))
local button, status, paintTrigger = createSwitch(combatPage, "Trigger", "Loading modules...", 46, 40)
hairline(combatPage, UDim2.fromOffset(2,88), UDim2.new(1,-4,0,1))
local utility = {}
utility.renderSuffix=tostring(utility)
utility.maceButton, utility.maceStatus, utility.paintMace = createSwitch(combatPage, "Auto Mace", "Disabled", 90, 40)
hairline(combatPage, UDim2.fromOffset(2,132), UDim2.new(1,-4,0,1))
utility.totemButton, utility.totemStatus, utility.paintTotem = createSwitch(combatPage, "Auto Totem", "Disabled", 134, 40)
hairline(combatPage, UDim2.fromOffset(2,176), UDim2.new(1,-4,0,1))
utility.potionButton, utility.potionStatus, utility.paintPotion = createSwitch(combatPage, "Auto Potion", "Disabled", 178, 40)
hairline(combatPage, UDim2.fromOffset(2,220), UDim2.new(1,-4,0,1))
utility.elytraButton,utility.elytraStatus,utility.paintElytra=createSwitch(combatPage,"Elytra Swap","Mobile / disabled",222,42)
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
utility.windButton,utility.windStatus,utility.paintWind=createSwitch(combatPage,"Wind Charge","Mobile / disabled",266,42)
utility.windEnabled=false
utility.mobileWind=plainButton(root,"WIND",UDim2.fromScale(0.79,0.31),UDim2.fromOffset(62,46))
utility.mobileWind.AnchorPoint=Vector2.new(0.5,0.5)
utility.mobileWind.Visible=false
utility.mobileWind.ZIndex=4
glass(utility.mobileWind,9,0.13)
utility.windHint=label(utility.mobileWind,"",9,UDim2.new(0.5,-85,1,5),UDim2.fromOffset(170,20),palette.text,Enum.Font.GothamMedium)
utility.windHint.TextXAlignment=Enum.TextXAlignment.Center
utility.windHint.TextStrokeTransparency=0.3
utility.windHint.ZIndex=4
utility.windHint.Visible=false
utility.quickMaceButton,utility.quickMaceStatus,utility.paintQuickMace=createSwitch(combatPage,"Mace Swap","Disabled",500,40)
utility.mobileMace=plainButton(root,"MACE / V",UDim2.fromScale(.79,.60),UDim2.fromOffset(76,43))
utility.mobileMace.AnchorPoint=Vector2.new(.5,.5)
utility.mobileMace.Visible=false
utility.mobileMace.ZIndex=4
glass(utility.mobileMace,9,.13)
utility.airButton,utility.airStatus,utility.paintAir=createSwitch(combatPage,"AirStuck","Disabled",312,40)
-- Elytra Target controls are placed below the existing combat options.
utility.elytraTargetButton,utility.elytraTargetStatus,utility.paintElytraTarget=createSwitch(combatPage,"Elytra Target","Dummy only / disabled",620,40)
utility.autoJumpButton,utility.autoJumpStatus,utility.paintAutoJump=createSwitch(combatPage,"Auto Jump","Disabled",664,40)
utility.autoFireworkButton,utility.autoFireworkStatus,utility.paintAutoFirework=createSwitch(combatPage,"Auto Firework","Disabled",708,40)
combatPage.CanvasSize=UDim2.fromOffset(0,930)
utility.mobileAir=plainButton(root,"AIR / G",UDim2.fromScale(.19,.32),UDim2.fromOffset(76,43))
utility.mobileAir.AnchorPoint=Vector2.new(.5,.5)
utility.mobileAir.Visible=false
utility.mobileAir.ZIndex=4
glass(utility.mobileAir,9,.13)
utility.airHint=label(utility.mobileAir,"",10,UDim2.new(.5,-90,1,3),UDim2.fromOffset(180,26),palette.text,Enum.Font.GothamMedium)
utility.airHint.TextXAlignment=Enum.TextXAlignment.Center
utility.airHint.TextWrapped=true
utility.airHint.TextStrokeTransparency=.25
utility.airHint.ZIndex=4
utility.checkButton,utility.checkStatus,utility.paintCheck=createSwitch(combatPage,"Combat Check","Show live status",356,40)
utility.layoutButton=plainButton(combatPage,"Move mobile buttons",UDim2.fromOffset(0,313),UDim2.new(1,-5,0,33))
utility.layoutButton.Name="Option:Move mobile buttons"
utility.layoutButton.BackgroundTransparency=0.28
utility.layoutEditing=false
utility.layoutDone=plainButton(root,"Done",UDim2.fromScale(.5,.08),UDim2.fromOffset(94,35))
utility.layoutDone.AnchorPoint=Vector2.new(.5,.5)
utility.layoutDone.Visible=false
utility.layoutDone.ZIndex=15
glass(utility.layoutDone,8,0.08)
utility.layoutReset=plainButton(root,"Reset positions",UDim2.fromScale(.5,.16),UDim2.fromOffset(120,30))
utility.layoutReset.AnchorPoint=Vector2.new(.5,.5)
utility.layoutReset.Visible=false
utility.layoutReset.ZIndex=15
glass(utility.layoutReset,7,0.15)

local settings = {
    theme="Lagoon",targetSize="Normal",
    butterflies=false,wingColor="Iris",swarmSize="Normal",
    footprints=false,printColor="Cyan",printLife="Normal",
    constellations=false,starColor="White",starLines="Fine",
    weatherLevel="Normal",rainPuddles="Auto",wetShine="Silk",
    weather = "Off", shader = "Off", sky = "Default", swing = "Classic",
    swordSkin="Default",maceSkin="Default",totemSkin="Default",appleSkin="Default",pearlSkin="Default",
    appleBinding="",pearlBinding="",practiceBounds=false,glintColor="Off",glintSpeed="Normal",nameTagSize="Compact",
    worldFog="Off",fogColor="Mist",waterStyle="Off",ambientGlow="Off",glowIntensity="Soft",
    blockOutline=false,outlineColor="Theme",outlineStyle="Pulse",outlineWidth="Normal",
    auroraSky="Off",auroraIntensity="Soft",wetGround=false,wetDensity="Normal",
    worldPalette="Off",paletteStrength="Soft",jumpDensity="Normal",
    placeDuration="Normal",scanColor="Theme",targetStyle="Silk",targetSpeed="Normal",dummyColor="Theme",watermarkStyle="FPS",hudSize="Normal",
    elytraButtonSize="Normal",windButtonSize="Normal",
    aimRange="3",triggerRange="3",
    elytraOrbitSpeed="1.5",elytraOrbitRadius="5",
    elytraAttackDelay="0.20",elytraTargetDistance="8",elytraSnapAim="On",
    aspectMode="Native",aspectWidth="16",aspectHeight="9",
    quickMaceEnabled=false,quickMaceMode="Manual",elytraMacePrep="Off",
    esp = false, worldParticles=true, worldParticleDensity="Normal", jumpParticles=false, dummyESP=false, dummyNames=false, placeEffect=true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
profiles.defaults=table.clone(settings)
profiles.defaults.Main=table.clone(settings.Main);profiles.defaults.Offhand=table.clone(settings.Offhand)
-- Item identities come from the selected stack and observed metadata only.
function utility.validCosmeticBinding(value)
    return type(value)=="string" and #value<=512 and not value:find("[%c]")
        and (value=="" or value:match("^[ns]:")~=nil)
end
function utility.cosmeticBinding(info,id)
    if type(info)~="table" then return nil end
    local prefix,value
    if type(id)=="number" and id==id and math.abs(id)<=9007199254740991 and id%1==0 then
        prefix,value="n:",tostring(id)
    elseif type(id)=="string" and #id>0 and #id<=128 then
        prefix,value="s:",id
    else return nil end
    local kind=type(info.kind)=="string" and info.kind or ""
    local model=type(info.heldModel)=="string" and info.heldModel or ""
    local token=prefix..#value..":"..value..#kind..":"..kind..#model..":"..model
    if utility.validCosmeticBinding(token) then return token end
    return nil
end
function utility.cosmeticKind(info,id)
    if type(info)~="table" then return nil end
    if info.kind=="sword" or info.kind=="mace" or info.kind=="totem" then return info.kind end
    -- Exact semantic names are accepted only when present at runtime.
    -- Generic food/projectile kinds never identify either consumable.
    for _,value in ipairs({info.kind or false,info.heldModel or false}) do
        if type(value)=="string" then
            local name=value:lower():gsub("[^%w]","")
            if name=="goldenapple" or name=="enchantedgoldenapple" then return "apple" end
            if name=="enderpearl" then return "pearl" end
        end
    end
    local token=utility.cosmeticBinding(info,id)
    if token and settings.appleBinding~="" and settings.appleBinding==token then return "apple" end
    if token and settings.pearlBinding~="" and settings.pearlBinding==token then return "pearl" end
    return nil
end
function utility.refreshCosmeticBindings()
    if utility.appleBindButton then
        utility.appleBindButton.Text=settings.appleBinding~="" and "Apple bound / rebind" or "Bind held golden apple"
        utility.pearlBindButton.Text=settings.pearlBinding~="" and "Pearl bound / rebind" or "Bind held ender pearl"
    end
end
function utility.combatRange(key)
    local n=tonumber(settings[key])
    if not n or n<1 or n>9 or n~=n then return 3 end
    return n
end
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
    profiles.options[key]={values=values,label=value}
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
-- A centered mask changes the visible frame, not Roblox's projection or resolution.
function utility.aspectBars(width,height,ratio)
    if type(width)~="number" or type(height)~="number" or width<=0 or height<=0
        or width>=math.huge or height>=math.huge or width~=width or height~=height
        or type(ratio)~="number" or ratio<=0 or ratio>=math.huge or ratio~=ratio then return 0,0 end
    local actual=width/height
    if actual>ratio then return math.clamp((1-ratio/actual)*.5,0,.5),0 end
    return 0,math.clamp((1-actual/ratio)*.5,0,.5)
end
do
    local mask=make("Frame",gui,{Name="LucidAspectMask",Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1,BorderSizePixel=0,Active=false,ZIndex=1,Visible=false})
    local bars={}
    for i=1,4 do
        bars[i]=make("Frame",mask,{BackgroundColor3=Color3.fromRGB(0,0,0),
            BorderSizePixel=0,Active=false,ZIndex=1})
    end
    function utility.updateAspect()
        local ratio=({["4:3"]=4/3,["16:9"]=16/9})[settings.aspectMode]
        if settings.aspectMode=="Custom" then
            local w,h=tonumber(settings.aspectWidth),tonumber(settings.aspectHeight)
            if w and h and w>=1 and w<=32 and h>=1 and h<=32 then ratio=w/h end
        end
        local x,y=utility.aspectBars(root.AbsoluteSize.X,root.AbsoluteSize.Y,ratio)
        bars[1].Position=UDim2.fromScale(0,0);bars[1].Size=UDim2.fromScale(x,1)
        bars[2].Position=UDim2.fromScale(1-x,0);bars[2].Size=UDim2.fromScale(x,1)
        bars[3].Position=UDim2.fromScale(0,0);bars[3].Size=UDim2.fromScale(1,y)
        bars[4].Position=UDim2.fromScale(0,1-y);bars[4].Size=UDim2.fromScale(1,y)
        mask.Visible=x>0 or y>0
    end
    local values={}
    for i=1,32 do values[i]=tostring(i) end
    cycleRow(visualPage,"Aspect Ratio","aspectMode",{"Native","4:3","16:9","Custom"},1690,30,utility.updateAspect)
    cycleRow(visualPage,"Custom width","aspectWidth",values,1725,30,utility.updateAspect)
    cycleRow(visualPage,"Custom height","aspectHeight",values,1760,30,utility.updateAspect)
end
cycleRow(combatPage,"Swap input","quickMaceMode",{"Manual","Practice click"},544,30)
cycleRow(combatPage,"Mace on chest swap","elytraMacePrep",{"Off","On"},578,30)
profiles.switches.quickMaceEnabled=utility.paintQuickMace
utility.quickMaceButton.Activated:Connect(function()
    settings.quickMaceEnabled=not settings.quickMaceEnabled
    utility.paintQuickMace(settings.quickMaceEnabled,false)
    if not settings.quickMaceEnabled and utility.clearQuickMace then utility.clearQuickMace() end
    utility.quickMaceStatus.Text=settings.quickMaceEnabled and "Tap MACE / press V" or "Disabled"
end)
local function resizeMobile(key)
    local button=key=="elytraButtonSize" and utility.mobileElytra or utility.mobileWind
    local multiplier=({Small=.85,Normal=1,Large=1.2})[settings[key]] or 1
    button.Size=UDim2.fromOffset(math.round(62*multiplier),math.round(46*multiplier))
    if utility.applyMobileLayout then task.defer(utility.applyMobileLayout) end
end
do
    local choices={"1","1.5","2","2.5","3","3.5","4","4.5","5","5.5","6","6.5","7","7.5","8","8.5","9"}
    cycleRow(combatPage,"Aim range","aimRange",choices,420,32)
    cycleRow(combatPage,"Trigger range","triggerRange",choices,455,32)
    cycleRow(combatPage,"Orbit speed","elytraOrbitSpeed",{"0.5","1","1.5","2","2.5","3","4","5"},752,30)
    cycleRow(combatPage,"Orbit radius","elytraOrbitRadius",{"2","3","4","5","6","7","8","10"},784,30)
    cycleRow(combatPage,"Attack delay","elytraAttackDelay",{"0.10","0.15","0.20","0.30","0.40","0.50","0.75","1.00"},816,30)
    cycleRow(combatPage,"Target distance","elytraTargetDistance",{"4","5","6","7","8","9","10","12"},848,30)
    cycleRow(combatPage,"Snap aim","elytraSnapAim",{"On","Off"},880,30)
end
cycleRow(combatPage,"Elytra button size","elytraButtonSize",{"Small","Normal","Large"},360,27,resizeMobile)
cycleRow(combatPage,"Wind button size","windButtonSize",{"Small","Normal","Large"},390,27,resizeMobile)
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
        local row,info,paint=createSwitch(visualPage,name,detail,y,height)
        if key=="wetGround" then utility.wetInfo=info end
        profiles.switches[key]=paint
        paint(settings[key],false)
        row.Activated:Connect(function()
            settings[key]=not settings[key]
            paint(settings[key],false)
        end)
    end
    addVisualSwitch("Jump particles","jumpParticles","World space",255,38)
    addVisualSwitch("Dummy ESP","dummyESP","Visible practice dummies",296,38)
    addVisualSwitch("Practice Bounds","practiceBounds","Hull estimate / native reach",1650,38)
    addVisualSwitch("Dummy NameTags","dummyNames","Name / health / distance",337,38)
    addVisualSwitch("Place Effect","placeEffect","Confirmed own block",378,38)
    addVisualSwitch("Block Outline","blockOutline","Selected terrain block",640,38)
    addVisualSwitch("Wet Ground","wetGround","Glossy puddles on terrain",680,38)
    addVisualSwitch("Butterflies","butterflies","Fluttering pairs of wings",1210,38)
    addVisualSwitch("Footprints","footprints","Fading steps on solid ground",1250,38)
    addVisualSwitch("Constellations","constellations","Twinkling star patterns",1290,38)
    local colors={"Theme","White","Cyan","Pink","Gold","Rainbow"}
    cycleRow(visualPage,"Wing palette","wingColor",{"Iris","Monarch","Lagoon","Sakura"},1370,27)
    cycleRow(visualPage,"Swarm size","swarmSize",{"Light","Normal","Dense"},1400,27)
    cycleRow(visualPage,"Print color","printColor",colors,1430,27)
    cycleRow(visualPage,"Print duration","printLife",{"Short","Normal","Long"},1460,27)
    cycleRow(visualPage,"Star color","starColor",colors,1490,27)
    cycleRow(visualPage,"Star lines","starLines",{"Fine","Bright","Off"},1520,27)
    cycleRow(visualPage,"Intensity","weatherLevel",{"Light","Normal","Rich"},1550,27,worldChanged)
    cycleRow(visualPage,"Rain puddles","rainPuddles",{"Auto","Manual"},1580,27)
    cycleRow(visualPage,"Surface finish","wetShine",{"Silk","Mirror","Dark"},1610,27)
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
cycleRow(visualPage,"Target style","targetStyle",{"Silk","Eclipse","Helix","Wisps","Scanner","Crystals","Lightning","Diamond"},1090,27)
cycleRow(visualPage,"Effect size","targetSize",{"Slim","Normal","Wide"},1650,27)
cycleRow(visualPage,"Target speed","targetSpeed",{"Slow","Normal","Fast"},1120,27)
cycleRow(visualPage,"Target color","scanColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1090,27)
cycleRow(visualPage,"Dummy box color","dummyColor",{"Theme","White","Cyan","Pink","Gold","Rainbow"},1120,27)
cycleRow(visualPage,"Watermark detail","watermarkStyle",{"FPS","Clock","Logo only"},1150,27)
cycleRow(visualPage,"HUD size","hudSize",{"Small","Normal","Large"},1180,27,function() if utility.refreshLayout then utility.refreshLayout() end end)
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
    profiles.ranges[key]={lo,hi,step}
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
do
    local themes={"Default","Astral","Ironclad","Glacier","Regal","Void"}
    cycleRow(vmPage,"Apple skin","appleSkin",themes,461,30)
    cycleRow(vmPage,"Pearl skin","pearlSkin",themes,493,30)
    utility.appleBindButton=plainButton(vmPage,"Bind held golden apple",UDim2.fromOffset(0,525),UDim2.new(1,-5,0,30))
    utility.appleBindButton.Name="Option:Bind held golden apple"
    utility.appleBindButton.BackgroundTransparency=.24
    utility.pearlBindButton=plainButton(vmPage,"Bind held ender pearl",UDim2.fromOffset(0,557),UDim2.new(1,-5,0,30))
    utility.pearlBindButton.Name="Option:Bind held ender pearl"
    utility.pearlBindButton.BackgroundTransparency=.24
    utility.refreshCosmeticBindings()
end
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
    arrange(combatPage,{
        {"Aim assist",{"Aim range"},"Visible practice dummies. Search distance in blocks."},
        {"Trigger",{"Trigger range"},"Search distance only. Native item reach still applies."},
        {"Auto Mace",{},"Available in practice; normal item rules."},
        {"Auto Totem",{},"Practice utility; requires the item."},
        {"Auto Potion",{},"Practice utility; requires matching potions."},
        {"Elytra Swap",{"Elytra button size","Mace on chest swap"},"Manual swap; optional chestplate + hotbar mace selection."},
        {"Mace Swap",{"Swap input"},"Tap MACE / V to equip or return. Practice click prepares a mace; it does not send an attack."},
        {"Wind Charge",{"Wind button size"},"First tap selects; next tap uses when looking down."},
        {"AirStuck",{},"Near practice dummies. Up to 3 seconds; ordinary attacks."},
        {"Combat Check",{},"Close the menu and aim at a practice dummy to read the live status."},
        {"Mobile buttons",{"Move mobile buttons"}},
    })
    arrange(visualPage,{
        {"Butterflies",{"Wing palette","Swarm size"}},
        {"Footprints",{"Print color","Print duration"}},
        {"Constellations",{"Star color","Star lines"}},
        {"Block Outline",{"Outline color","Outline shader","Line width"}},
        {"World Particles",{"Particle density"}},
        {"Atmosphere",{"Atmosphere","Intensity","Rain puddles"},"Auto adds wet surfaces during Heavy Rain. Manual follows Wet Ground."},{"Shaders",{"Shaders"}},{"Sky",{"Sky"}},
        {"Aspect Ratio",{"Aspect Ratio","Custom width","Custom height"},"Centered black bars only; camera projection and input are unchanged."},
        {"World Fog",{"World Fog","Fog color"}},{"Water Style",{"Water Style"}},
        {"Ambient Glow",{"Ambient Glow","Glow intensity"}},
        {"Aurora Sky",{"Aurora Sky","Aurora intensity"}},
        {"Wet Ground",{"Puddle density","Surface finish"},"Also active during Heavy Rain when Rain puddles is Auto."},
        {"World Palette",{"World Palette","Palette strength"}},
        {"Jump particles",{"Jump density"}},{"Place Effect",{"Place fade"}},
        {"Target ESP",{"Target style","Target color","Target speed","Effect size"}},{"Dummy ESP",{"Dummy box color"}},
        {"Practice Bounds",{},"Read-only movement hull estimate. Green/red shows native reach for the aimed dummy."},
        {"Dummy NameTags",{"NameTag size"}},{"Watermark",{"Watermark detail"}},{"Target HUD",{"HUD size"}},
    })
    arrange(vmPage,{
        {"ViewModel",{"Edit hand","Offset X","Offset Y","Offset Z","Scale","Pitch","Yaw","Roll","Reset selected hand"}},
        {"Swing",{"Swing","Preview swing"}},
        {"Sword skin",{"Sword skin"}},
        {"Mace skin",{"Mace skin"}},
        {"Totem skin",{"Totem skin"},"Main hand / offhand"},
        {"Golden apple",{"Apple skin","Bind held golden apple"},"If not detected, hold the apple and tap Bind."},
        {"Ender pearl",{"Pearl skin","Bind held ender pearl"},"If not detected, hold the pearl and tap Bind."},
        {"Custom glint",{"Custom glint","Glint speed"},"Pulse only"},
    })
end

profiles.tab=plainButton(frame,"Configs",UDim2.fromOffset(8,149),UDim2.fromOffset(66,31))
profiles.tab.TextXAlignment=Enum.TextXAlignment.Left
make("UIPadding",profiles.tab,{PaddingLeft=UDim.new(0,9)})
profiles.marker=combatMark:Clone()
profiles.marker.Parent=profiles.tab
-- Scripts workspace: preset library, visual builder and restricted Lua-style editor.
local scriptsTab=plainButton(frame,"Scripts",UDim2.fromOffset(8,184),UDim2.fromOffset(66,31))
scriptsTab.TextXAlignment=Enum.TextXAlignment.Left
make("UIPadding",scriptsTab,{PaddingLeft=UDim.new(0,9)})
local scriptsMark=combatMark:Clone()
scriptsMark.Parent=scriptsTab
local scriptsPage=make("ScrollingFrame",frame,{Name="Scripts",BackgroundTransparency=1,BorderSizePixel=0,
    Position=UDim2.fromOffset(93,41),Size=UDim2.fromOffset(261,220),CanvasSize=UDim2.fromOffset(0,690),
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y,Visible=false})
local scriptsTitle=label(scriptsPage,"VISUAL SCRIPT LAB",12,UDim2.fromOffset(2,0),UDim2.new(1,-5,0,20),palette.accent,Enum.Font.GothamBold)
label(scriptsPage,"Dummy-only cosmetic effects • local preview",9,UDim2.fromOffset(2,19),UDim2.new(1,-5,0,17),palette.muted)
local scriptsStatus=label(scriptsPage,"Choose a preset or build a visual.",9,UDim2.fromOffset(2,642),UDim2.new(1,-5,0,24),palette.muted)
local scriptsCode=make("TextBox",scriptsPage,{Name="CustomVisualScript",Position=UDim2.fromOffset(2,245),
    Size=UDim2.new(1,-7,0,125),BackgroundColor3=Color3.fromRGB(17,19,26),BackgroundTransparency=.05,
    BorderSizePixel=0,TextColor3=palette.text,PlaceholderColor3=palette.muted,TextSize=9,
    Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
    TextWrapped=false,MultiLine=true,ClearTextOnFocus=false,
    PlaceholderText="-- Create a cosmetic visual script here"})
round(scriptsCode,5)
make("UIPadding",scriptsCode,{PaddingLeft=UDim.new(0,6),PaddingTop=UDim.new(0,5)})
local selectedPreset="Void"
local presetCode={
    ["Cyberpunk"]='-- Cyberpunk / dummy visual preset\\nreturn { effect="Lightning", color="Cyan", intensity=1.0, target="Dummy" }',
    ["Void"]='-- Void / dummy visual preset\\nreturn { effect="VoidCollapse", color="Violet", intensity=1.2, target="Dummy" }',
    ["Divine"]='-- Divine / dummy visual preset\\nreturn { effect="Ascension", color="Gold", intensity=0.9, target="Dummy" }',
    ["Crimson"]='-- Crimson / dummy visual preset\\nreturn { effect="CrimsonBurst", color="Crimson", intensity=1.1, target="Dummy" }',
}
local function scriptButton(text,y,w,callback)
    local b=plainButton(scriptsPage,text,UDim2.fromOffset(2,y),UDim2.fromOffset(w,24))
    b.BackgroundTransparency=.22
    b.Activated:Connect(callback)
    return b
end
label(scriptsPage,"PRESETS",10,UDim2.fromOffset(2,41),UDim2.new(1,-5,0,17),palette.text,Enum.Font.GothamBold)
local presetButtons={}
for i,name in ipairs({"Cyberpunk","Void","Divine","Crimson"}) do
    local x=((i-1)%2)*126+2
    local y=61+math.floor((i-1)/2)*29
    local b=plainButton(scriptsPage,name,UDim2.fromOffset(x,y),UDim2.fromOffset(120,24))
    b.BackgroundTransparency=.22
    presetButtons[name]=b
    b.Activated:Connect(function()
        selectedPreset=name
        scriptsCode.Text=presetCode[name]
        scriptsStatus.Text="Selected preset: "..name.." • dummy-only"
        for n,button in pairs(presetButtons) do button.TextColor3=n==name and palette.accent or palette.text end
    end)
end
label(scriptsPage,"EFFECT LIBRARY",10,UDim2.fromOffset(2,125),UDim2.new(1,-5,0,17),palette.text,Enum.Font.GothamBold)
local effectNames={"Soul Explosion","Void Collapse","Crystal Burst","Divine Ascension",
    "Phantom Slash","Lightning Impact","Energy Ring","Crimson Burst"}
for i,name in ipairs(effectNames) do
    local col=(i-1)%2
    local row=math.floor((i-1)/2)
    scriptButton(name,145+row*25+col*126,120,function()
        scriptsStatus.Text=name.." • selected for dummy preview"
        scriptsCode.Text='-- '..name..'\\nreturn { effect="'..name..'", target="Dummy", localOnly=true }'
    end)
end
local attackStyle="Phantom Slash"
local killStyle="Soul Explosion"
local effectsEnabled=true
local attackCycle={"Phantom Slash","Lightning Impact","Energy Ring","Crimson Burst"}
local killCycle={"Soul Explosion","Void Collapse","Crystal Burst","Divine Ascension"}
local attackButton
attackButton=scriptButton("Attack: "..attackStyle,391,122,function()
    local i=table.find(attackCycle,attackStyle) or 1
    attackStyle=attackCycle[i%#attackCycle+1]
    attackButton.Text="Attack: "..attackStyle
    scriptsStatus.Text="Attack visual set to "..attackStyle
end)
local killButton
killButton=scriptButton("Kill: "..killStyle,391,122,function()
    local i=table.find(killCycle,killStyle) or 1
    killStyle=killCycle[i%#killCycle+1]
    killButton.Text="Kill: "..killStyle
    scriptsStatus.Text="Kill visual set to "..killStyle
end)
killButton.Position=UDim2.fromOffset(128,391)
local effectsToggle
effectsToggle=scriptButton("Effects: ON",420,122,function()
    effectsEnabled=not effectsEnabled
    effectsToggle.Text=effectsEnabled and "Effects: ON" or "Effects: OFF"
    scriptsStatus.Text=effectsToggle.Text
end)
label(scriptsPage,"VISUAL BUILDER",10,UDim2.fromOffset(2,222),UDim2.new(1,-5,0,17),palette.text,Enum.Font.GothamBold)
local builderChoices={"Particles","Ring","Lightning","Glow"}
for i,name in ipairs(builderChoices) do
    scriptButton("+ "..name,242,58,function()
        scriptsCode.Text=scriptsCode.Text.."\\n-- Builder: "..name
        scriptsStatus.Text="Added "..name.." block to the script draft."
    end)
end
label(scriptsPage,"CUSTOM SCRIPT DRAFT",10,UDim2.fromOffset(2,451),UDim2.new(1,-5,0,17),palette.text,Enum.Font.GothamBold)
local saveDraft=scriptButton("Save draft",584,82,function()
    profiles.customVisualDraft=scriptsCode.Text
    scriptsStatus.Text="Draft saved in this session."
end)
local loadDraft=scriptButton("Load draft",505,82,function()
    scriptsCode.Text=profiles.customVisualDraft or ""
    scriptsStatus.Text=profiles.customVisualDraft and "Draft loaded." or "No saved draft yet."
end)
loadDraft.Position=UDim2.fromOffset(90,584)
scriptButton("Clear",505,70,function() scriptsCode.Text="";scriptsStatus.Text="Draft cleared." end).Position=UDim2.fromOffset(178,584)
label(scriptsPage,"Editor stores drafts; arbitrary Lua execution is intentionally disabled.",9,
    UDim2.fromOffset(2,614),UDim2.new(1,-5,0,34),palette.muted)
profiles.page=make("ScrollingFrame",frame,{Name="Configs",BackgroundTransparency=1,BorderSizePixel=0,
    Position=UDim2.fromOffset(93,41),Size=UDim2.fromOffset(261,220),CanvasSize=UDim2.fromOffset(0,315),
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y,Visible=false})
local function openTab(which)
    profiles.page.Visible=which=="configs"
    scriptsPage.Visible=which=="scripts"
    combatPage.Visible, visualPage.Visible, vmPage.Visible = which == "combat", which == "visual", which == "vm"
    local function paintTab(tab, marker, active)
        tab.BackgroundTransparency = active and 0.25 or 1
        tab.TextColor3 = active and palette.text or palette.muted
        marker.Visible = active
    end
    paintTab(combatTab, combatMark, which == "combat")
    paintTab(visualTab, visualMark, which == "visual")
    paintTab(vmTab, vmMark, which == "vm")
    paintTab(profiles.tab,profiles.marker,which=="configs")
    paintTab(scriptsTab,scriptsMark,which=="scripts")
end
combatTab.Activated:Connect(function() openTab("combat") end)
visualTab.Activated:Connect(function() openTab("visual") end)
vmTab.Activated:Connect(function() openTab("vm") end)
profiles.tab.Activated:Connect(function() openTab("configs") end)
scriptsTab.Activated:Connect(function() openTab("scripts") end)
openTab("combat")

-- Minimal portrait HUD, no circular gauge. A mini target portrait is rendered
-- directly from the visible training dummy when its head can be identified.
local targetHud=make("Frame",root,{
    AnchorPoint=Vector2.new(0.5,0),Position=UDim2.fromScale(0.5,0.57),
    Size=UDim2.fromOffset(190,65),Visible=false,
    BackgroundColor3=Color3.fromRGB(18,19,25),BackgroundTransparency=0.12,BorderSizePixel=0,
})
local targetScale=make("UIScale",targetHud,{Scale=1})
round(targetHud,9)
make("UIStroke",targetHud,{Color=Color3.fromRGB(111,107,134),Transparency=0.72,Thickness=1})
make("UIGradient",targetHud,{Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(191,191,216)),Rotation=90})
local targetPortrait=make("Frame",targetHud,{
    Position=UDim2.fromOffset(5,5),Size=UDim2.fromOffset(55,55),
    BackgroundColor3=Color3.fromRGB(47,43,70),BorderSizePixel=0,ClipsDescendants=true,
})
round(targetPortrait,7)
profiles.portraitGradient=make("UIGradient",targetPortrait,{Color=ColorSequence.new(Color3.fromRGB(189,178,255),Color3.fromRGB(80,73,137)),Rotation=50})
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
local targetName=label(targetHud,"",15,UDim2.fromOffset(68,4),UDim2.fromOffset(114,21),
    palette.text,Enum.Font.GothamBold)
local targetHP=label(targetHud,"",11,UDim2.fromOffset(68,25),UDim2.fromOffset(68,15),
    palette.accent,Enum.Font.GothamMedium)
local targetMeta=label(targetHud,"",10,UDim2.fromOffset(136,25),UDim2.fromOffset(46,15),
    palette.muted,Enum.Font.GothamMedium)
targetMeta.TextXAlignment=Enum.TextXAlignment.Right
local meter=make("Frame",targetHud,{
    Position=UDim2.fromOffset(68,46),Size=UDim2.fromOffset(114,8),
    BackgroundColor3=Color3.fromRGB(52,50,65),BorderSizePixel=0,ClipsDescendants=true,
})
round(meter,4)
local meterFill=make("Frame",meter,{
    Size=UDim2.fromScale(0,1),BackgroundColor3=Color3.fromRGB(177,160,255),BorderSizePixel=0,
})
round(meterFill,4)
profiles.hpGradient=make("UIGradient",meterFill,{
    Color=ColorSequence.new(Color3.fromRGB(150,129,255),Color3.fromRGB(118,235,229)),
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
    utility.mobileElytra.Visible=UserInputService.TouchEnabled and (utility.layoutEditing or (utility.elytraEnabled and not value))
    utility.mobileWind.Visible=UserInputService.TouchEnabled and (utility.layoutEditing or (utility.windEnabled and not value))
    utility.mobileMace.Visible=UserInputService.TouchEnabled and (utility.layoutEditing or (settings.quickMaceEnabled and not value))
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

-- Explicit edit mode prevents dragging a mobile control from also activating it.
do
    local controls={Launcher=launcher,Elytra=utility.mobileElytra,Wind=utility.mobileWind,Mace=utility.mobileMace}
    local overlays={}
    local activeDrag=nil
    for _,button in pairs(controls) do button.AnchorPoint=Vector2.new(.5,.5) end
    local function defaultPosition(key,bounds,button)
        local wide=bounds.X>bounds.Y
        if key=="Launcher" then return Vector2.new(1-(12+button.AbsoluteSize.X/2)/bounds.X,(13+button.AbsoluteSize.Y/2)/bounds.Y) end
        if key=="Mace" then return Vector2.new(wide and .79 or .83,wide and .61 or .57) end
        return Vector2.new(wide and .79 or .83,key=="Wind" and (wide and .31 or .25) or (wide and .46 or .41))
    end
    local function clampButton(button,point)
        local bounds=root.AbsoluteSize
        if bounds.X<=0 or bounds.Y<=0 then return end
        local halfX=math.min(.5,(button.AbsoluteSize.X/2+4)/bounds.X)
        local halfY=math.min(.5,(button.AbsoluteSize.Y/2+4)/bounds.Y)
        return Vector2.new(math.clamp(point.X,halfX,1-halfX),math.clamp(point.Y,halfY,1-halfY))
    end
    utility.applyMobileLayout=function()
        local bounds=root.AbsoluteSize
        if bounds.X<=0 or bounds.Y<=0 then return end
        for key,button in pairs(controls) do
            local point=clampButton(button,savedMobileLayout[key] or defaultPosition(key,bounds,button))
            if point then button.Position=UDim2.fromScale(point.X,point.Y) end
        end
    end
    for key,button in pairs(controls) do
        local name=key=="Launcher" and "L" or string.upper(key)
        local overlay=plainButton(button,name,UDim2.fromScale(0,0),UDim2.fromScale(1,1))
        overlay.ZIndex=20;overlay.Visible=false;overlay.Active=true
        overlay.BackgroundColor3=palette.accentDark;overlay.BackgroundTransparency=.05
        overlay.TextSize=key=="Launcher" and 13 or 11
        overlays[key]=overlay
        -- Stable capture of each control's own position.
        local controlKey,controlButton=key,button
        overlay.InputBegan:Connect(function(input)
            if not utility.layoutEditing or activeDrag then return end
            if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
            activeDrag={key=controlKey,button=controlButton,input=input,
                start=Vector2.new(input.Position.X,input.Position.Y),
                origin=controlButton.AbsolutePosition-root.AbsolutePosition+controlButton.AbsoluteSize/2}
        end)
        if savedMobileLayout[key] then gui:SetAttribute("LucidPosition"..key,savedMobileLayout[key]) end
    end
    local move=UserInputService.InputChanged:Connect(function(input)
        local d=activeDrag
        if not d or not utility.layoutEditing then return end
        if d.input.UserInputType==Enum.UserInputType.Touch then
            if input~=d.input then return end
        elseif input.UserInputType~=Enum.UserInputType.MouseMovement then return end
        local bounds=root.AbsoluteSize
        if bounds.X<=0 or bounds.Y<=0 then return end
        local p=d.origin+Vector2.new(input.Position.X,input.Position.Y)-d.start
        local point=clampButton(d.button,Vector2.new(p.X/bounds.X,p.Y/bounds.Y))
        if point then
            savedMobileLayout[d.key]=point
            d.button.Position=UDim2.fromScale(point.X,point.Y)
            gui:SetAttribute("LucidPosition"..d.key,point)
        end
    end)
    local ended=UserInputService.InputEnded:Connect(function(input)
        if activeDrag and input==activeDrag.input then activeDrag=nil end
    end)
    local function setEditing(value)
        utility.layoutEditing=value
        activeDrag=nil
        for _,overlay in pairs(overlays) do overlay.Visible=value end
        utility.layoutDone.Visible=value
        utility.layoutReset.Visible=value
        utility.windHint.Visible=false
        utility.elytraHint.Visible=false
        setMenu(not value)
        utility.applyMobileLayout()
    end
    utility.layoutButton.Activated:Connect(function()
        if not UserInputService.TouchEnabled then utility.layoutButton.Text="Mobile only";return end
        if utility.busy then return end
        setEditing(true)
    end)
    utility.layoutDone.Activated:Connect(function() setEditing(false) end)
    utility.layoutReset.Activated:Connect(function()
        activeDrag=nil
        for key in pairs(controls) do savedMobileLayout[key]=nil;gui:SetAttribute("LucidPosition"..key,nil) end
        utility.applyMobileLayout()
    end)
    gui.Destroying:Connect(function() move:Disconnect();ended:Disconnect();activeDrag=nil end)
end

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
    utility.updateAspect()
    local wide = size.X > size.Y
    local widthLimit = size.X * (wide and 0.53 or 0.94)
    local heightLimit = size.Y * (wide and 0.73 or 0.54)
    panelScale.Scale = math.max(0.30, math.min(1, widthLimit/WINDOW_W, heightLimit/WINDOW_H))
    local hudScale = math.max(0.55, math.min(1, size.X*0.34/161, size.Y*0.13/31))
    launcherScale.Scale, watermarkScale.Scale = hudScale, hudScale
    watermark.Position = UDim2.new(1,-12,0,13+35*hudScale)
    targetScale.Scale = math.max(0.45, math.min(1, size.X*0.42/190, size.Y*0.17/65))*(settings.hudSize=="Small" and .72 or settings.hudSize=="Large" and 1 or .86)
    targetHud.Position = UDim2.fromScale(0.5,wide and 0.57 or 0.60)
    if utility.applyMobileLayout then utility.applyMobileLayout() end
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
-- The panel uses only local status and guarded read-only probes.
do
    local checking=false
    local panel=make("Frame",root,{Name="LucidCombatCheck",Position=UDim2.fromScale(.02,.07),
        Size=UDim2.fromOffset(286,192),Visible=false,ZIndex=12})
    glass(panel,8,.06)
    local report=label(panel,"Combat Check",11,UDim2.fromOffset(8,6),UDim2.new(1,-16,1,-12),palette.text,Enum.Font.GothamMedium)
    report.TextWrapped=true
    report.TextTruncate=Enum.TextTruncate.None
    report.TextYAlignment=Enum.TextYAlignment.Top
    report.ZIndex=13
    local scale=make("UIScale",panel,{Scale=1})
    utility.checkButton.Activated:Connect(function()
        checking=not checking
        utility.paintCheck(checking,false)
        utility.checkStatus.Text=checking and "Close menu / take screenshot" or "Show live status"
        panel.Visible=checking and not menuOpen and not utility.layoutEditing
    end)
    local elapsed=0
    local conn=RunService.RenderStepped:Connect(function(dt)
        panel.Visible=checking and not menuOpen and not utility.layoutEditing
        if not panel.Visible then return end
        elapsed+=dt
        if elapsed<.15 then return end
        elapsed=0
        scale.Scale=math.clamp(math.min(root.AbsoluteSize.X/305,root.AbsoluteSize.Y/210),.55,1)
        local extra="Core not initialized"
        if utility.combatCheckProbe then
            local ok,result=pcall(utility.combatCheckProbe)
            extra=ok and result or ("Probe error: "..tostring(result))
        end
        report.Text=scopeLabel.Text.." / Combat Check\nAim: "..aimStatus.Text.."\nTrigger: "..status.Text..
            "\nAir: "..utility.airStatus.Text.."\n"..extra
    end)
    gui.Destroying:Connect(function() conn:Disconnect() end)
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
        if watermarkOn then
            local mode=settings.watermarkStyle
            local compact=mode=="Logo only"
            watermark.Size=UDim2.fromOffset(compact and 94 or 161,31)
            markText.Visible=not compact
            profiles.badge.dot.Visible=not compact
            markText.Text=mode=="Clock" and os.date("%H:%M") or string.format("%d FPS",math.floor(fpsAverage+.5))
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
local weatherFX={}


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
    destroyEffect(weatherFX.bloom);destroyEffect(weatherFX.sun)
    table.clear(weatherFX)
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
        count=138, density=0.395, haze=2.25, air=Color3.fromRGB(228,238,250), decay=Color3.fromRGB(169,188,216),
        tint=Color3.fromRGB(229,241,255), brightness=0.018, saturation=-0.26, contrast=0.06,
        ambient=Color3.fromRGB(132,148,171), outdoor=Color3.fromRGB(174,190,210), light=1.65, exposure=0.05,
        cover=0.78, cloud=Color3.fromRGB(221,230,242), cloudDensity=0.48,
    },
    Spring={
        count=76, density=0.245, haze=0.88, air=Color3.fromRGB(231,241,222), decay=Color3.fromRGB(207,227,190),
        tint=Color3.fromRGB(255,245,233), brightness=0.016, saturation=0.13, contrast=0.052,
        ambient=Color3.fromRGB(116,120,105), outdoor=Color3.fromRGB(168,181,145), light=2.5, exposure=0.04,
        cover=0.35, cloud=Color3.fromRGB(255,244,232), cloudDensity=0.33,
    },
    ["Heavy Rain"]={
        count=185, density=0.407, haze=2.5, air=Color3.fromRGB(149,173,195), decay=Color3.fromRGB(90,110,139),
        tint=Color3.fromRGB(202,222,247), brightness=-0.034, saturation=-0.25, contrast=0.095,
        ambient=Color3.fromRGB(67,82,104), outdoor=Color3.fromRGB(91,105,125), light=1.14, exposure=-0.065,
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
    if appliedWeather==mode and (mode=="Off" or weatherFX.level==settings.weatherLevel) then return end
    clearWeather()
    if mode=="Off" then appliedWeather=mode; return end
    local p=weatherPresets[mode]
    if not p then return end
    weatherFX.level=settings.weatherLevel
    local strength=weatherFX.level=="Rich" and 1.22 or weatherFX.level=="Light" and .65 or 1
    local count=math.round(p.count*strength)
    weatherFX.cache={}
    weatherFX.params=RaycastParams.new()
    weatherFX.params.FilterType=Enum.RaycastFilterType.Exclude
    local lightValues={
        Ambient=p.ambient, OutdoorAmbient=p.outdoor, Brightness=p.light,
        ExposureCompensation=p.exposure, EnvironmentDiffuseScale=mode=="Heavy Rain" and 0.6 or 0.8,
        EnvironmentSpecularScale=mode=="Heavy Rain" and 0.85 or 0.45,
    }
    savedLight=readProperties(Lighting,lightValues)
    writeProperties(Lighting,lightValues)
    local airValues={Density=p.density*(.77+.23*strength),Haze=p.haze*strength,Color=p.air,Decay=p.decay,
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
        TintColor=Color3.new(1,1,1):Lerp(p.tint,math.min(1,strength)),Brightness=p.brightness*strength,
        Saturation=p.saturation*strength,Contrast=p.contrast*strength})
    weatherFX.bloom=make("BloomEffect",Lighting,{Name="LucidAirBloom",Threshold=1.12,
        Size=mode=="Winter" and 21 or 15,Intensity=(mode=="Heavy Rain" and .085 or .145)*strength})
    if mode~="Heavy Rain" then
        weatherFX.sun=make("SunRaysEffect",Lighting,{Name="LucidSeasonRays",Spread=.79,
            Intensity=(mode=="Spring" and .058 or .022)*strength})
    end
    weatherFolder=make("Folder",workspace,{Name="LucidLocalWeather"})
    local camera=workspace.CurrentCamera
    local origin=camera and camera.CFrame.Position or Vector3.zero
    for i=1,count do
        local near=i<=math.floor(count*.56)
        local pos, vel=spawnWeatherPart(origin,mode,true,near)
        local size,color,shape,transparency,material
        if mode=="Heavy Rain" then
            local length=rng:NextNumber(near and .66 or 1.25,near and 1.36 or 2.2)
            local width=near and 0.035 or 0.05
            size=Vector3.new(width,length,width); color=Color3.fromRGB(171,201,232)
            shape=Enum.PartType.Block; transparency=rng:NextNumber(.43,.69); material=Enum.Material.Neon
        elseif mode=="Winter" then
            local r=rng:NextNumber(0.075,0.19)*(near and 1 or 1.35)
            size=Vector3.new(r,r,r); color=Color3.fromRGB(242,249,255)
            shape=Enum.PartType.Ball; transparency=rng:NextNumber(.13,.42)
            material=i%3==0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
        else
            local r=rng:NextNumber(0.14,0.25)
            size=Vector3.new(.022,r,r*.61)
            color=i%5==0 and Color3.fromRGB(171,209,111) or i%3==0 and Color3.fromRGB(255,162,183) or Color3.fromRGB(255,223,235)
            shape=Enum.PartType.Cylinder; transparency=.085; material=Enum.Material.SmoothPlastic
        end
        local part=make("Part",weatherFolder,{Name="WeatherParticle", Anchored=true,
            CanCollide=false,CanQuery=false,CanTouch=false,CastShadow=false,Size=size,Color=color,
            Shape=shape,Transparency=1,Material=material,Position=pos})
        weatherParts[i]={part=part,pos=pos,vel=vel,near=near,alpha=transparency,phase=rng:NextNumber(0,math.pi*2)}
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
    local isWeather=key=="weather" or key=="weatherLevel"
    local isFog=key=="worldFog" or key=="fogColor"
    local title=isFog and "World Fog" or isWeather and "Atmosphere" or key=="shader" and "Shaders" or "Sky"
    local ok,err=pcall(function()
        if isFog then
            utility.applyWorldFog()
        elseif isWeather then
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
        elseif isWeather then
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

-- Cache roof heights in small nearby columns. Limit new probes each frame.
local function weatherFloor(pos,eye,now)
    local x,z=math.floor(pos.X/4),math.floor(pos.Z/4)
    local index=(x%20)*20+z%20
    local rec=weatherFX.cache[index]
    local valid=rec and rec.x==x and rec.z==z and math.abs(rec.y-eye.Y)<6
    if valid and rec.expires>now then return rec.floor end
    if weatherFX.budget<=0 then return valid and rec.floor or -math.huge end
    weatherFX.budget-=1
    local top=Vector3.new(4*x+2,eye.Y+36,4*z+2)
    local hit=workspace:Raycast(top,Vector3.new(0,-52,0),weatherFX.params)
    local floor=hit and hit.Position.Y or -math.huge
    weatherFX.cache[index]={x=x,z=z,y=eye.Y,floor=floor,expires=now+1.6}
    return floor
end
local function animateWeather(dt)
    if #weatherParts==0 then return end
    weatherElapsed+=dt
    if weatherElapsed<1/30 then return end
    local step=math.min(weatherElapsed,.1)
    weatherElapsed=0
    local camera=workspace.CurrentCamera
    if not camera then return end
    local origin=camera.CFrame.Position
    local t=time()
    if weatherFX.camera~=camera or weatherFX.character~=Players.LocalPlayer.Character then
        weatherFX.camera,weatherFX.character=camera,Players.LocalPlayer.Character
        local excluded={camera}
        if weatherFX.character then table.insert(excluded,weatherFX.character) end
        weatherFX.params.FilterDescendantsInstances=excluded
        table.clear(weatherFX.cache)
    end
    weatherFX.budget=6
    local wind=math.sin(t*.73)+.35*math.sin(t*1.73)
    local rain=appliedWeather=="Heavy Rain"
    for i,particle in ipairs(weatherParts) do
        local a=particle.phase
        local gust=math.sin(t*.91+a)
        local vel=particle.vel+Vector3.new(wind*(rain and 3.4 or 1.4),0,wind*.55)
        particle.pos+=vel*step
        local rel=particle.pos-origin
        local spread=particle.near and 14 or 32
        if rel.Y< -11 or rel.Y>32 or math.abs(rel.X)>spread or math.abs(rel.Z)>spread then
            local moved=rel.Magnitude>spread*2
            particle.pos,particle.vel=spawnWeatherPart(origin,appliedWeather,moved,particle.near)
            vel=particle.vel
        end
        local pos=particle.pos
        if rain then
            weatherCFrames[i]=CFrame.lookAt(pos,pos+vel)*CFrame.Angles(math.pi/2,0,0)
        elseif appliedWeather=="Spring" then
            pos+=Vector3.new(gust*.84,math.sin(t*2+a)*.24,math.cos(t*1.3+a)*.55)
            weatherCFrames[i]=CFrame.new(pos)*CFrame.Angles(t*1.64+a,.56+gust*.73,gust*1.36)
        else
            pos+=Vector3.new(gust*.63,.16*math.cos(t*1.3+a),math.cos(t+a)*.52)
            weatherCFrames[i]=CFrame.new(pos)
        end
        local gap=pos-origin
        local dist=gap.Magnitude
        local opacity=math.clamp((dist-.85)/1.9,0,1)*math.clamp((spread+6-dist)/8,0,1)
        if opacity>0 then
            local floor=weatherFloor(pos,origin,t)
            opacity*=math.clamp((pos.Y-floor)/(rain and 1.2 or .65),0,1)
        end
        if not rain then opacity*=.88+.12*math.sin(a+2.6*t) end
        local alpha=1-opacity*(1-particle.alpha)
        if not particle.last or math.abs(alpha-particle.last)>.025 or (alpha==1 and particle.last~=1) then
            particle.part.Transparency=alpha;particle.last=alpha
        end
    end
    workspace:BulkMoveTo(weatherMoves,weatherCFrames,Enum.BulkMoveMode.FireCFrameChanged)
end
local weatherConnection=RunService.RenderStepped:Connect(function(dt)
    if #weatherParts==0 then return end
    local ok,err=pcall(animateWeather,dt)
    if not ok then
        warn("[LUCID Weather]",err)
        settings.weather="Off"
        onWorldSettingsChanged("weather")
        visualStatus.Text="Weather: "..tostring(err)
        visualStatus.TextColor3=palette.error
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
        RocketController = require(C.RocketController),
        ItemUse = require(C.ItemUseController),
        RocketFlight = require(RS.Shared.RocketFlight),
        Items = require(RS.Shared.ItemLookup),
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
    utility.airStatus.Text = "Module error"
    utility.windStatus.Text = "Module error"
    utility.elytraStatus.Text = "Module error"
    utility.quickMaceStatus.Text = "Module error"
    warn("[DummyTrigger]", modules)
    return
end


local M = modules

-- Local-only dummy combat visuals. Health deltas are observed from the entity
-- view; no combat packets, player entities, or server state are modified.
do
    local Debris = game:GetService("Debris")
    local effectFolder = workspace:FindFirstChild("LUCID_DummyVisuals")
    if effectFolder then effectFolder:Destroy() end
    effectFolder = Instance.new("Folder")
    effectFolder.Name = "LUCID_DummyVisuals"
    effectFolder.Parent = workspace

    local effectState = {}
    local previousHealth = {}
    local previousModels = {}
    local lastScan = 0
    local function validDummy(entity)
        return type(entity)=="table" and entity.id~=nil and not entity.player
            and M.Entities.isDummy(entity) and typeof(entity.position)=="Vector3"
    end
    local function makePart(position,color,shape,size,transparency)
        local part=Instance.new("Part")
        part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
        part.Material=Enum.Material.Neon;part.Color=color;part.Shape=shape
        part.Size=size;part.Transparency=transparency or 0
        part.CFrame=CFrame.new(position);part.Parent=effectFolder
        Debris:AddItem(part,2.5)
        return part
    end
    local function burst(position,color,style)
        if typeof(position)~="Vector3" then return end
        local count=style=="kill" and 12 or 6
        for i=1,count do
            local angle=(math.pi*2*i)/count
            local dir=Vector3.new(math.cos(angle),0.45+((i%3)*0.18),math.sin(angle)).Unit
            local start=position+Vector3.new(0,0.8,0)
            local size=style=="kill" and 0.22 or 0.13
            local p=makePart(start,color,Enum.PartType.Ball,Vector3.new(size,size,size),0.05)
            local distance=style=="kill" and 3.4 or 1.8
            local goal={Position=start+dir*distance,Transparency=1,Size=Vector3.new(0.025,0.025,0.025)}
            TweenService:Create(p,TweenInfo.new(style=="kill" and 0.8 or 0.42,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal):Play()
        end
    end
    local function ring(position,color,scale,duration)
        local p=makePart(position,color,Enum.PartType.Cylinder,Vector3.new(0.10,1.1,1.1),0.12)
        p.CFrame=CFrame.new(position)*CFrame.Angles(0,0,math.rad(90))
        TweenService:Create(p,TweenInfo.new(duration,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),
            {Size=Vector3.new(0.07,scale,scale),Transparency=1}):Play()
    end
    local function slash(position,color)
        local p=makePart(position+Vector3.new(0,1.15,0),color,Enum.PartType.Block,Vector3.new(0.12,2.4,0.22),0.05)
        p.CFrame=CFrame.new(position+Vector3.new(0,1.15,0))*CFrame.Angles(0,0,math.rad(-35))
        TweenService:Create(p,TweenInfo.new(0.32,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),
            {Size=Vector3.new(0.02,3.2,0.04),Transparency=1}):Play()
    end
    local function lightning(position,color)
        for i=1,3 do
            local offset=Vector3.new((i-2)*0.45,1.8,0)
            local p=makePart(position+offset,color,Enum.PartType.Block,Vector3.new(0.07,2.7,0.07),0.05)
            p.CFrame=CFrame.new(position+offset)*CFrame.Angles(0,0,math.rad((i-2)*17))
            TweenService:Create(p,TweenInfo.new(0.28),{Transparency=1,Size=Vector3.new(0.015,3.2,0.015)}):Play()
        end
    end
    local colors={
        ["Phantom Slash"]=Color3.fromRGB(178,116,255),["Lightning Impact"]=Color3.fromRGB(91,220,255),
        ["Energy Ring"]=Color3.fromRGB(120,160,255),["Crimson Burst"]=Color3.fromRGB(255,72,128),
        ["Soul Explosion"]=Color3.fromRGB(185,112,255),["Void Collapse"]=Color3.fromRGB(112,82,220),
        ["Crystal Burst"]=Color3.fromRGB(100,230,255),["Divine Ascension"]=Color3.fromRGB(255,214,115)
    }
    local function playVisual(style,position,kind)
        if not effectsEnabled or typeof(position)~="Vector3" then return end
        local color=colors[style] or palette.accent
        if style=="Phantom Slash" then slash(position,color)
        elseif style=="Lightning Impact" then lightning(position,color)
        elseif style=="Energy Ring" then ring(position+Vector3.new(0,0.15,0),color,5,0.48)
        elseif style=="Crimson Burst" then ring(position,color,4.2,0.42);burst(position,color,"attack")
        elseif style=="Void Collapse" then
            ring(position+Vector3.new(0,1,0),color,3.8,0.7)
            local orb=makePart(position+Vector3.new(0,1,0),color,Enum.PartType.Ball,Vector3.new(1.2,1.2,1.2),0.2)
            TweenService:Create(orb,TweenInfo.new(0.65,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Size=Vector3.new(0.08,0.08,0.08),Transparency=1}):Play()
        elseif style=="Crystal Burst" then
            burst(position,color,"kill");ring(position,color,4.8,0.72)
        elseif style=="Divine Ascension" then
            ring(position,color,4.5,0.8)
            local beam=makePart(position+Vector3.new(0,2.2,0),color,Enum.PartType.Block,Vector3.new(0.32,4.4,0.32),0.25)
            TweenService:Create(beam,TweenInfo.new(0.8),{Transparency=1,Size=Vector3.new(0.04,5.5,0.04)}):Play()
            burst(position,color,"kill")
        else burst(position,color,kind) end
    end
    local conn=RunService.Heartbeat:Connect(function()
        if os.clock()-lastScan<0.09 then return end
        lastScan=os.clock()
        local ok,entities=pcall(M.Entities.getEntityViewList_5)
        if not ok or type(entities)~="table" then return end
        local seen={}
        for _,entity in pairs(entities) do
            if validDummy(entity) and type(entity.health)=="number" then
                local id=entity.id
                seen[id]=true
                local oldHealth=previousHealth[id]
                local position=entity.position
                if oldHealth and entity.health<oldHealth then
                    playVisual(attackStyle,position,"attack")
                end
                if oldHealth and oldHealth>0 and entity.health<=0 then
                    playVisual(killStyle,position,"kill")
                end
                previousHealth[id]=entity.health
                previousModels[id]=entity.model
            end
        end
        for id in pairs(previousHealth) do
            if not seen[id] then
                previousHealth[id]=nil
                previousModels[id]=nil
            end
        end
    end)
    gui.Destroying:Connect(function()
        conn:Disconnect()
        if effectFolder then effectFolder:Destroy() end
    end)
end
do
    local function bind(button,key,other,expected)
        button.Activated:Connect(function()
            local ok,err=pcall(function()
                local stack=M.Inventory.getSelectedStack()
                local info=M.Inventory.getSelectedItemInfo()
                local token=type(stack)=="table" and utility.cosmeticBinding(info,stack.itemId)
                if not token then button.Text="Hold item first";return end
                if settings[key]==token then settings[key]="";utility.refreshCosmeticBindings();return end
                local actual=utility.cosmeticKind(info,stack.itemId)
                if (actual and actual~=expected) or settings[other]==token then button.Text="Different item selected";return end
                settings[key]=token
                utility.refreshCosmeticBindings()
            end)
            if not ok then button.Text="Binding unavailable";warn("[LUCID Item binding]",err) end
        end)
    end
    bind(utility.appleBindButton,"appleBinding","pearlBinding","apple")
    bind(utility.pearlBindButton,"pearlBinding","appleBinding","pearl")
end

function utility.mouseInputFree()
    -- Mouse-lock state is meaningful on mouse-capable clients. On touch-only
    -- devices the inventory, blocked-input and detached-view checks still apply.
    if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then return false end
    return M.MouseLock.isFree()
end
utility.combatCheckProbe=function()
    local function read(fn)
        local ok,value=pcall(fn)
        if not ok then return "ERR:"..string.sub(tostring(value),1,38) end
        return tostring(value)
    end
    local target=read(function()
        local entity,_,hit=M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
        if not entity then return "none" end
        if entity.player then return "player" end
        if not M.Entities.isDummy(entity) then return "other" end
        if typeof(hit)~="Vector3" then return "dummy / no hit" end
        local eye=M.Movement.getEyePosition_5()
        if typeof(eye)~="Vector3" then return "dummy / eye unavailable" end
        local distance=(hit-eye).Magnitude
        if not (distance<math.huge) then return "dummy / invalid distance" end
        local reach=M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(),hit)
        return string.format("dummy %.2f blk / reach=%s / fight=%s",
            distance,tostring(reach),tostring(M.Combat.canFight_5(entity)))
    end)
    local dummies=read(function()
        local n=0
        for _,e in M.Entities.getEntityViewList_5() do
            if not e.player and M.Entities.isDummy(e) then n+=1 end
        end
        return n
    end)
    return "World="..read(M.Physics.isWorldLoaded).." Input="..read(M.Keybind.isInputBlocked)..
        "\nMouseFree="..read(M.MouseLock.isFree).." Touch="..tostring(UserInputService.TouchEnabled)..
        " Mouse="..tostring(UserInputService.MouseEnabled)..
        "\nAim="..settings.aimRange.." Trigger="..settings.triggerRange.." blocks"..
        "\nTarget: "..target.." / list: "..dummies..
        "\nGround="..read(M.Movement.isOnGround).." VY="..read(function()
            return string.format("%.3f",M.Movement.getVelocity().Y)
        end)..
        " Charge="..read(function() return string.format("%.2f",M.Strength.getAttackStrengthScale(0)) end)
end

-- Temporary practice hover. Uses the native guide path, not combat or network hooks.
do
    local STEP_AIR="LucidPracticeAirBeforeMovement"..utility.renderSuffix
    local PRACTICE_RADIUS=8 -- Blocks; local practice boundary, not attack range.
    local POSITION_TOLERANCE=0.01
    local anchor=nil
    local deadline=0
    local armed=false
    local function finiteVector(v)
        return typeof(v)=="Vector3" and v.Magnitude<math.huge
    end
    local function paint(message,fault)
        utility.paintAir(armed,fault==true)
        utility.airStatus.Text=message
        utility.airHint.Text=message
        utility.mobileAir.Text=anchor and "RELEASE" or "AIR / G"
        utility.mobileAir.BackgroundColor3=anchor and palette.accentDark or palette.glass
        utility.mobileAir.TextColor3=anchor and palette.accent or palette.text
        utility.mobileAir.Visible=armed and not menuOpen and not utility.layoutEditing
    end
    local function release(message)
        if anchor then
            local ok,err=pcall(M.Movement.setGuidePosition,nil)
            if not ok then
                warn("[LUCID AirStuck] Release failed",err)
                paint("Release failed / retry",true)
                return false
            end
            anchor=nil
            deadline=0
        end
        paint(message or (armed and "Airborne / near dummy" or "Disabled"))
        return true
    end
    utility.releaseAir=release
    local function available()
        if menuOpen or utility.layoutEditing or utility.busy or M.Inventory.isOpen()
            or M.Keybind.isInputBlocked() then return false,"Paused" end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Movement.isGliding() then return false,"Unavailable" end
        local position=M.Movement.getPosition()
        if not finiteVector(position) then return false,"Invalid position" end
        local targeted,_,hit=M.Combat.getTargetedEntity_5(3)
        if targeted and targeted.player then return false,"Practice only" end
        -- Same native targeting path as the working 9.9 release.
        if targeted and finiteVector(hit) and M.Entities.isDummy(targeted)
            and M.Combat.canFight_5(targeted)
            and not targeted.isInvisible and not targeted.isHidden and not targeted.isVanished then
            return true
        end
        if type(M.Entities.getEntityViewList_5)~="function" then return false,"Aim at dummy / no list" end
        local ok,entities=pcall(M.Entities.getEntityViewList_5)
        if not ok or type(entities)~="table" then return false,"Aim at dummy / list error" end
        local count=0
        for _,entity in pairs(entities) do
            count+=1
            if count>4096 then break end
            if type(entity)=="table" and not entity.player
                and finiteVector(entity.position)
                and (entity.position-position).Magnitude<=PRACTICE_RADIUS
                and M.Entities.isDummy(entity) and M.Combat.canFight_5(entity)
                and not entity.isInvisible and not entity.isHidden and not entity.isVanished then
                return true
            end
        end
        return false,"Move near training dummy"
    end
    utility.isAirHolding=function()
        if not armed or not anchor or time()>=deadline or M.Movement.isOnGround() then return false end
        local position=M.Movement.getPosition()
        local velocity=M.Movement.getVelocity()
        return finiteVector(position) and finiteVector(velocity)
            and (position-anchor).Magnitude<=POSITION_TOLERANCE and velocity.Magnitude<=0.003
    end
    local function activate()
        if not armed then return end
        if anchor then release();return end
        local ok,reason=available()
        if not ok then paint(reason);return end
        local position=M.Movement.getPosition()
        local velocity=M.Movement.getVelocity()
        if M.Movement.isOnGround() or not finiteVector(position) or not finiteVector(velocity)
            or math.abs(velocity.Y)<=0.003 then paint("Jump before enabling");return end
        if not M.Physics.isHullFree(position,M.Movement.getPose()) then
            paint("Blocked position");return
        end
        M.Movement.setGuidePosition(position)
        anchor=position
        deadline=time()+3
        paint("Holding / normal damage")
    end
    local function guarded(action)
        local ok,err=pcall(action)
        if not ok then
            armed=false
            release("Runtime error / see console")
            warn("[LUCID AirStuck]",err)
        end
    end
    utility.airButton.Activated:Connect(function()
        guarded(function()
            if armed then
                if release("Disabled") then armed=false;paint("Disabled") end
                return
            end
            if type(M.Movement.setGuidePosition)~="function" or type(M.Physics.isHullFree)~="function" then
                paint("Unsupported build",true);return
            end
            armed=true
            paint("Airborne / near dummy")
        end)
    end)
    utility.mobileAir.Activated:Connect(function() guarded(activate) end)
    local key=UserInputService.InputBegan:Connect(function(input,processed)
        if not processed and input.KeyCode==Enum.KeyCode.G then guarded(activate) end
    end)
    RunService:BindToRenderStep(STEP_AIR,Enum.RenderPriority.Camera.Value,function()
        guarded(function()
            utility.mobileAir.Visible=armed and not menuOpen and not utility.layoutEditing
            if not anchor then return end
            if not armed or time()>=deadline then release();return end
            local ok,reason=available()
            if not ok then release(reason);return end
            local position=M.Movement.getPosition()
            if M.Movement.isOnGround() or not finiteVector(position)
                or (position-anchor).Magnitude>POSITION_TOLERANCE
                or not M.Physics.isHullFree(position,M.Movement.getPose()) then
                release("Position changed / released");return
            end
        end)
    end)
    gui.Destroying:Connect(function()
        armed=false
        release("Disabled")
        key:Disconnect()
        RunService:UnbindFromRenderStep(STEP_AIR)
        utility.releaseAir=nil
        utility.isAirHolding=nil
    end)
    paint("Disabled")
end

-- Local scenery. Raycast and render in studs. MovementController reports blocks.
do
    local function effect(key,update,clear)
        local active,warned=false,false
        local conn=RunService.RenderStepped:Connect(function(dt)
            local on=settings[key] or (key=="wetGround" and appliedWeather=="Heavy Rain" and settings.rainPuddles=="Auto")
            if not on then
                if active then clear();active=false end
                return
            end
            active=true
            local ok,err=pcall(update,dt)
            if ok then warned=false
            else
                clear()
                if not warned then
                    warn("[LUCID "..key.."]",err)
                    visualStatus.Text=key..": "..tostring(err)
                    visualStatus.TextColor3=palette.error
                    warned=true
                end
            end
        end)
        gui.Destroying:Connect(function() conn:Disconnect();clear() end)
    end
    local function scene()
        local camera=workspace.CurrentCamera
        local b=M.Config.studsPerBlock
        if not camera or type(b)~="number" or not (b>0 and b<math.huge) or not M.Physics.isWorldLoaded()
            or M.Camera.isViewDetached() then return end
        return camera,b
    end
    local function part(parent,name,material,shape)
        return make("Part",parent,{Name=name,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,
            CastShadow=false,Material=material or Enum.Material.Neon,Shape=shape or Enum.PartType.Block,
            Size=Vector3.new(.04,.04,.04),Transparency=1})
    end
    local function filter(camera)
        local params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        local omit={camera}
        local character=Players.LocalPlayer.Character
        if character then table.insert(omit,character) end
        params.FilterDescendantsInstances=omit
        params.IgnoreWater=false
        return params
    end
    local down=Vector3.new(0,-1,0)
    local function floorAt(start,depth,b,params)
        local hit=workspace:Raycast(start,down*depth,params)
        local p,n,obj
        if hit then
            if hit.Material==Enum.Material.Water then return end
            p,n,obj=hit.Position,hit.Normal,hit.Instance
        elseif type(M.Physics.raycastBlocks)=="function" then
            -- Some maps render blocks that do not participate in Workspace queries.
            local ok,r=pcall(M.Physics.raycastBlocks,start/b,down,depth/b)
            if ok and r and typeof(r.position)=="Vector3" then p,n,obj=r.position*b,r.normal,r.part end
        end
        if not obj or not obj.Parent or typeof(n)~="Vector3" or n.Y<.985 or not p
            or not ((start-p).Magnitude<=depth+.025*b) then return end
        if obj:IsA("Terrain") then return p,Color3.fromRGB(90,109,121),obj end
        if not obj:IsA("BasePart") or obj.Transparency>=.97 or obj.Material==Enum.Material.Water
            or obj:FindFirstAncestorOfClass("Accessory") then return end
        local model=obj:FindFirstAncestorOfClass("Model")
        if model and model:FindFirstChildOfClass("Humanoid") then return end
        if M.Blocks and type(M.Blocks.getBlockInfo)=="function" then
            local ok,info=pcall(M.Blocks.getBlockInfo,obj)
            if ok and type(info)=="table" and info.fluid then return end
        end
        return p,obj.Color,obj
    end

    do
        local folder
        local patches,offsets={},{}
        local function status(text)
            if utility.wetInfo and utility.wetInfo.Text~=text then utility.wetInfo.Text=text end
        end
        local elapsed,refresh,lastCell,lastCamera,lastDensity=0,0,nil,nil,nil
        local function clear()
            if folder then folder:Destroy();folder=nil end
            table.clear(patches)
            status("Glossy puddles on terrain")
            elapsed,refresh,lastCell,lastCamera,lastDensity=0,0,nil,nil,nil
        end
        for x=-5,5 do for z=-5,5 do
            local d=x*x+z*z
            if d<=26 then table.insert(offsets,{x=x,z=z,d=d}) end
        end end
        table.sort(offsets,function(a,b) return a.d<b.d end)
        local function oval(name)
            return part(folder,name,Enum.Material.SmoothPlastic,Enum.PartType.Cylinder)
        end
        local function sample(camera,b)
            local eye=camera.CFrame.Position
            local origin=eye-Vector3.new(0,b*1.5,0)
            local ok,pos=pcall(M.Movement.getPosition)
            if ok and typeof(pos)=="Vector3" and (pos*b-eye).Magnitude<8*b then origin=pos*b end
            local grid=M.Config.building and M.Config.building.gridOffset
            if typeof(grid)~="Vector3" then grid=Vector3.zero end
            local cell=(origin-grid)/b
            local cx,cz=math.floor(cell.X),math.floor(cell.Z)
            local density=settings.wetDensity
            local key=cx.."/"..cz.."/"..math.floor(cell.Y)
            if refresh>0 and (lastCell==key or refresh>.52) and lastDensity==density and lastCamera==camera then return end
            lastDensity,lastCell,lastCamera=density,key,camera
            refresh=.75
            local params=filter(camera)
            local limit=density=="Dense" and 24 or density=="Light" and 8 or 16
            local count,casts=0,0
            local threshold=density=="Dense" and .76 or density=="Light" and .28 or .51
            for _,off in ipairs(offsets) do
                if count>=limit or casts>=42 then break end
                local x,z=cx+off.x,cz+off.z
                local seed=math.sin(x*12.9898+z*78.233)*43758.5453%1
                if seed<threshold or off.d<=1 then
                    local v=seed*97%1
                    local start=Vector3.new(grid.X+(x+.5+(v-.5)*.12)*b,origin.Y+1.12*b,
                        grid.Z+(z+.5+(seed-.5)*.12)*b)
                    casts+=1
                    local p,color,obj=floorAt(start,4.7*b,b,params)
                    if p then
                        local r=b*(.27+.12*v)
                        if obj:IsA("BasePart") and not obj:IsA("Terrain") then
                            local q=obj.CFrame:PointToObjectSpace(p)
                            if obj.CFrame.UpVector.Y>.99 then
                                r=math.min(r,obj.Size.X*.5-math.abs(q.X)-.01,obj.Size.Z*.5-math.abs(q.Z)-.01)
                            end
                        end
                        if r>.09*b then
                            count+=1
                            if not folder then folder=make("Folder",workspace,{Name="LucidWetGround"}) end
                            local rec=patches[count]
                            if not rec then
                                rec={base=oval("Pool"),lobe=oval("Inlet"),shine=oval("SkyReflect"),ripple=oval("Raindrop")}
                                patches[count]=rec
                            end
                            rec.point,rec.r,rec.seed,rec.color,rec.obj=p,r,v,color,obj
                        end
                    end
                end
            end
            for i=#patches,count+1,-1 do
                local rec=table.remove(patches)
                rec.base:Destroy();rec.lobe:Destroy();rec.shine:Destroy();rec.ripple:Destroy()
            end
        end
        local flat=CFrame.Angles(0,0,math.pi/2)
        local function disk(o,cf,w,h,c,t,a)
            o.CFrame=cf*flat;o.Size=Vector3.new(.012,w,h);o.Color=c
            o.Transparency=t;o.Reflectance=a
        end
        local function update(dt)
            local camera,b=scene()
            if not camera then
                if lastCamera then clear() end
                status("Waiting for world")
                return
            end
            elapsed+=dt;refresh-=dt
            if elapsed<1/20 and lastCamera==camera then return end
            elapsed=0
            sample(camera,b)
            if #patches==0 then status("No flat surface nearby")
            else status((settings.wetGround and "Puddles: " or "Rain auto: ")..#patches) end
            local t=time()
            local dark=settings.wetShine=="Dark"
            local shine=settings.wetShine=="Mirror" and .49 or dark and .14 or .29
            local sky=appliedWeather=="Heavy Rain" and Color3.fromRGB(157,192,223) or Color3.fromRGB(184,221,243)
            for _,rec in ipairs(patches) do
                if not rec.obj.Parent then
                    rec.base.Transparency=1;rec.lobe.Transparency=1;rec.shine.Transparency=1;rec.ripple.Transparency=1
                    refresh=0
                else
                    local r,v=rec.r,rec.seed
                    local cf=CFrame.new(rec.point+Vector3.new(0,.019,0))*CFrame.Angles(0,v*6.28,0)
                    local c=rec.color:Lerp(Color3.fromRGB(24,46,71),dark and .82 or .62)
                    local pulse=.5+.5*math.sin(t*1.6+v*12)
                    disk(rec.base,cf,r*2,r*(1.11+.42*v),c,.23,shine)
                    disk(rec.lobe,cf*CFrame.new(-r*.31,.003,r*.31)*CFrame.Angles(0,.46,0),r*1.27,r*.87,c,.24,shine)
                    disk(rec.shine,cf*CFrame.new(r*.16,.011,-r*.27),r*(.78+.22*pulse),r*.112,sky,.62+.13*pulse,shine)
                    if appliedWeather=="Heavy Rain" then
                        local f=(t*1.42+v*9)%1
                        local w=(.05+.71*f)*r
                        disk(rec.ripple,cf*CFrame.new(-r*.17,.018,r*.13),w,w,sky,.56+.44*f,0)
                    else rec.ripple.Transparency=1 end
                end
            end
        end
        effect("wetGround",update,clear)
    end

    do
        local folder,last,side,travel
        local marks={}
        local function clear()
            if folder then folder:Destroy();folder=nil end
            table.clear(marks)
            last,side,travel=nil,1,0
        end
        clear()
        local function update(dt)
            local camera,b=scene()
            if not camera or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then clear();return end
            local pos=M.Movement.getPosition()
            if typeof(pos)~="Vector3" or not (pos.Magnitude<math.huge) then clear();return end
            local delta=last and pos-last
            if delta and delta.Magnitude>6 then clear();delta=nil end
            last=pos
            local now=time()
            if delta and M.Movement.isOnGround() then
                local flat=Vector3.new(delta.X,0,delta.Z)
                travel+=flat.Magnitude
                if travel>=.56 and flat.Magnitude>.001 then
                    travel=travel%.56
                    local dir=flat.Unit
                    local lateral=Vector3.new(-dir.Z,0,dir.X)*(.115*side)
                    local point,_,surface=floorAt((pos+lateral+Vector3.new(0,.42,0))*b,b*.84,b,filter(camera))
                    if point then
                        if not folder then folder=make("Folder",workspace,{Name="LucidFootprints"}) end
                        local cf=CFrame.lookAt(point+Vector3.new(0,.021,0),point+Vector3.new(0,.021,0)+dir)*CFrame.Angles(0,.095*side,0)
                        local m=#marks>=18 and table.remove(marks,1) or {part(folder,"Toe"),part(folder,"Heel")}
                        m[1].CFrame=cf*CFrame.new(0,0,-.049*b);m[1].Size=Vector3.new(.122*b,.013,.142*b)
                        m[2].CFrame=cf*CFrame.new(0,0,.089*b);m[2].Size=Vector3.new(.103*b,.013,.078*b)
                        m.life=settings.printLife=="Short" and .9 or settings.printLife=="Long" and 3.8 or 2
                        m.start,m.surface=now,surface
                        table.insert(marks,m);side=-side
                    end
                end
            else travel=0 end
            for i=#marks,1,-1 do
                local m=marks[i]
                local f=(now-m.start)/m.life
                if f>=1 or not m.surface.Parent then
                    m[1]:Destroy();m[2]:Destroy();table.remove(marks,i)
                else
                    local color=utility.visualColor(settings.printColor,m.start)
                    for j=1,2 do m[j].Color=color;m[j].Transparency=.24+.76*f*f end
                end
            end
        end
        effect("footprints",update,clear)
    end

    do
        local folder,previous,elapsed
        local swarm={}
        local colors={Iris={Color3.fromRGB(179,135,255),Color3.fromRGB(119,217,255)},
            Lagoon={Color3.fromRGB(65,246,201),Color3.fromRGB(34,144,220)},
            Monarch={Color3.fromRGB(255,157,49),Color3.fromRGB(255,218,101)},
            Sakura={Color3.fromRGB(255,141,197),Color3.fromRGB(255,211,228)}}
        local function clear()
            if folder then folder:Destroy();folder=nil end
            folder,previous,elapsed=nil,nil,0
            table.clear(swarm)
        end
        clear()
        local function update(dt)
            local camera,b=scene()
            if not camera then clear();return end
            elapsed+=dt
            if elapsed<1/30 then return end
            elapsed=0
            local eye=camera.CFrame.Position
            local n=settings.swarmSize=="Light" and 4 or settings.swarmSize=="Dense" and 12 or 8
            if n~=#swarm or (previous and (eye-previous).Magnitude>12*b) then clear() end
            previous=eye
            if not folder then folder=make("Folder",workspace,{Name="LucidButterflies"}) end
            local t=time()
            local pair=colors[settings.wingColor]
            for i=1,n do
                local fly=swarm[i]
                if not fly then
                    fly={body=part(folder,"Body",Enum.Material.SmoothPlastic)}
                    for k=1,4 do fly[k]=part(folder,"Wing",Enum.Material.Neon) end
                    swarm[i]=fly
                end
                if not fly.home or (fly.home-eye).Magnitude>8*b then
                    local a=i*2.4+t*.16
                    fly.home=eye+Vector3.new(math.cos(a)*(2+i%4),i%5*.43-.67,math.sin(a)*(2+i%4))*b
                end
                local a=t*(.61+.061*i)+i*2.1
                local pos=fly.home+Vector3.new(math.sin(a)*1.16,.41*math.sin(a*1.7),math.cos(a)*1.16)*b
                local cf=CFrame.new(pos)*CFrame.Angles(.19*math.cos(a*1.7),a-math.pi*.5,.17*math.sin(a))
                local opacity=math.clamp(((pos-eye).Magnitude/b-.55)*1.9,0,1)
                fly.body.Size=Vector3.new(.026,.028,.159)*b;fly.body.CFrame=cf
                fly.body.Color=palette.glass;fly.body.Transparency=1-opacity
                for k=1,4 do
                    local sign=k<=2 and -1 or 1
                    local fore=k%2==1
                    local hinge=cf*CFrame.Angles(0,0,sign*(.44+.79*math.sin(t*17+i*3)))
                    local wing=fly[k]
                    wing.CFrame=hinge*CFrame.new(Vector3.new(sign*(fore and .082 or .065),0,fore and -.046 or .051)*b)
                        *CFrame.Angles(0,sign*(fore and .43 or -.34),0)
                    wing.Size=(fore and Vector3.new(.165,.013,.096) or Vector3.new(.116,.012,.077))*b
                    wing.Color=pair[fore and 1 or 2];wing.Transparency=1-opacity*(fore and .82 or .68)
                end
            end
        end
        effect("butterflies",update,clear)
    end

    do
        -- Stylized sky patterns on a camera-centred sphere, depth-tested by the world.
        local shapes={
            {{-26,34},{-14,23},{-2,36},{10,26},{24,41}},
            {{-26,47},{-16,42},{-8,43},{0,38},{15,42},{17,30},{3,27},{0,38}},
            {{-21,24},{-9,42},{8,47},{20,33},{0,17},{-9,42}},
            {{-24,31},{-14,40},{-3,27},{8,38},{20,30},{24,21}},
        }
        local folder
        local pieces,frames,offsets={}, {}, {}
        local tick=0
        local function clear()
            if folder then folder:Destroy();folder=nil end
            table.clear(pieces);table.clear(frames);table.clear(offsets);tick=0
        end
        local function create(cf,size,isStar)
            local p=part(folder,isStar and "Star" or "Link",Enum.Material.Neon,isStar and Enum.PartType.Ball or Enum.PartType.Block)
            p.Size=size;pieces[#pieces+1]=p;offsets[#offsets+1]=cf
        end
        local function build(b)
            folder=make("Folder",workspace,{Name="LucidConstellations"})
            for k,shape in ipairs(shapes) do
                local previous
                for j,point in ipairs(shape) do
                    local a=math.rad(point[1]+(k-1)*90)
                    local h=math.rad(point[2])
                    local p=Vector3.new(math.sin(a)*math.cos(h),math.sin(h),-math.cos(a)*math.cos(h))*(56*b)
                    if previous then
                        create(CFrame.lookAt((p+previous)*.5,p),Vector3.new(.022*b,.022*b,(p-previous).Magnitude),false)
                    end
                    local size=b*(j%3==1 and .25 or .165)
                    if k~=2 or j~=#shape then create(CFrame.new(p),Vector3.new(size,size,size),true) end
                    previous=p
                end
            end
        end
        local function update(dt)
            local camera,b=scene()
            if not camera then clear();return end
            if not folder then build(b) end
            tick+=dt
            local refresh=tick>=1/15 or #frames==0
            if refresh then tick=0 end
            local t=time()
            local color=utility.visualColor(settings.starColor,t)
            local center=CFrame.new(camera.CFrame.Position)
            for i,p in ipairs(pieces) do
                frames[i]=center*offsets[i]
                if refresh then
                    if p.Name=="Star" then
                        p.Color=color:Lerp(palette.text,.34)
                        p.Transparency=.19+.17*math.sin(1.7*t+i*.83)
                    else
                        p.Color=color
                        p.Transparency=settings.starLines=="Off" and 1 or settings.starLines=="Bright" and .29 or .62
                    end
                end
            end
            workspace:BulkMoveTo(pieces,frames,Enum.BulkMoveMode.FireCFrameChanged)
        end
        effect("constellations",update,clear)
    end
end

-- A missing new utility dependency must never suppress the original menu,
-- camera, trigger, target HUD, or unrelated settings.
utility.moduleErrors={}
for key,spec in pairs({
    Items={M.SharedFolder,"ItemLookup"}, ItemUse={M.ControllerFolder,"ItemUseController"},
    Cooldowns={M.ControllerFolder,"ItemCooldowns"}, Effects={M.ControllerFolder,"ActiveEffects"},
    Potions={M.SharedFolder,"PotionEffects"}, InventoryRules={M.SharedFolder,"InventoryRules"},
    PvpArea={M.SharedFolder,"PvpArea"}, ArmorSlots={M.SharedFolder,"ArmorSlots"},
    Blocks={M.SharedFolder,"Blocks"},
    BlockPlacement={M.SharedFolder,"BlockPlacement"}, Build={M.ControllerFolder,"BuildController"},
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
utility.triggerStep = "DummyTriggerAfterMovement"..utility.renderSuffix
local LAND_GRACE = 0.10
utility.aimStep = "DummyPracticeAimBeforeMovement"..utility.renderSuffix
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

function profiles.action(key,control,read,toggle)
    profiles.actions[key]={read=read,toggle=toggle}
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
    aimStatus.Text = aimEnabled and "Finding dummy" or "Aim disabled"
end

profiles.action("aim",aimButton,function() return aimEnabled==true end,function()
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
    local eye = M.Movement.getEyePosition_5()
    local nearest, bestPoint, bestDistance = nil, nil, utility.combatRange("aimRange")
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
    local snap = utility.elytraTargetEnabled==true and settings.elytraSnapAim=="On"
    local alpha = snap and 1 or (1 - math.exp(-AIM_SMOOTH * math.max(dt, 0)))
    lookSetter(currentYaw + deltaYaw * alpha, currentPitch + (pitch - currentPitch) * alpha)
    return "Torso: " .. string.format("%.1f blocks", bestDistance)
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

-- Elytra Target: all acquisition and attack paths are allow-listed to marked
-- training dummies. If any validation or native API is unavailable, the action stops.
do
    local targetEnabled=false
    local autoJump=false
    local autoFirework=false
    local nextAttack,nextRocket,nextJump=0,0,0
    local previousRocketSlot=nil
    utility.elytraTargetEnabled=false
    local function finiteVector(v)
        return typeof(v)=="Vector3" and v.X==v.X and v.Y==v.Y and v.Z==v.Z
            and math.abs(v.X)<1e6 and math.abs(v.Y)<1e6 and math.abs(v.Z)<1e6
    end
    local function validDummy(e)
        if type(e)~="table" or e.id==nil or e.player~=nil then return false end
        local ok,isDummy=pcall(M.Entities.isDummy,e)
        return ok and isDummy==true and finiteVector(e.position)
            and not e.isInvisible and not e.isHidden and not e.isVanished
    end
    local function nearestDummy()
        local origin=M.Movement.getPosition()
        if not finiteVector(origin) then return nil end
        local maxDistance=tonumber(settings.elytraTargetDistance) or 8
        local best,bestDistance=nil,maxDistance
        local ok,list=pcall(M.Entities.getEntityViewList_5)
        if not ok or type(list)~="table" then return nil end
        for _,e in pairs(list) do
            if validDummy(e) then
                local d=(e.position-origin).Magnitude
                if d<=bestDistance then
                    local canFightOk,canFight=pcall(M.Combat.canFight_5,e)
                    if canFightOk and canFight then best,bestDistance=e,d end
                end
            end
        end
        return best,bestDistance
    end
    local function selectRocket()
        if type(M.Inventory.selectSlot_5)~="function" or type(M.Inventory.getSelectedSlot_5)~="function"
            or type(M.Inventory.getSelectedStack)~="function" or type(M.Inventory.getItemCount_5)~="function" then
            return false,"Inventory API unavailable"
        end
        local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
        if type(slots)~="table" then return false,"Hotbar unavailable" end
        local current=M.Inventory.getSelectedSlot_5()
        for i=1,9 do
            local stack=slots[i]
            local info=stack and M.Items[stack.itemId]
            if stack and stack.count>0 and info and info.kind=="rocket" then
                if current~=i then
                    if not previousRocketSlot then
                        previousRocketSlot={slot=current,rocketSlot=i,rocketId=stack.itemId}
                    end
                    M.Inventory.selectSlot_5(i)
                    if M.Inventory.getSelectedSlot_5()~=i then return false,"Rocket slot rejected" end
                end
                return true,"Rocket ready"
            end
        end
        return false,"No rockets in hotbar"
    end
    local function fireRocket()
        if time()<nextRocket or not autoFirework then return end
        if not M.Movement.isGliding() or M.Movement.isUsingItem() or M.Inventory.isOpen()
            or M.Keybind.isInputBlocked() then return end
        local selected,reason=selectRocket()
        if not selected then utility.autoFireworkStatus.Text=reason;return end
        if type(M.Keybind.pressAction_5)~="function" then
            utility.autoFireworkStatus.Text="Native use input unavailable";return
        end
        M.Keybind.pressAction_5("useItem")
        nextRocket=time()+0.85
        utility.autoFireworkStatus.Text="Using rocket"
    end
    local function orbit(target,dt)
        local setWalk=M.Movement.setWalkTarget
        if type(setWalk)~="function" then return false,"Orbit API unavailable" end
        local center=target.position
        local radius=tonumber(settings.elytraOrbitRadius) or 5
        local speed=tonumber(settings.elytraOrbitSpeed) or 1.5
        local current=M.Movement.getPosition()
        local t=time()*speed
        -- setWalkTarget consumes horizontal displacement; preserve current altitude.
        local desired=center+Vector3.new(math.cos(t)*radius,current.Y-center.Y,math.sin(t)*radius)
        if not finiteVector(desired) then return false,"Invalid orbit point" end
        local ok,err=pcall(setWalk,desired)
        if not ok then return false,"Orbit rejected: "..tostring(err) end
        return true
    end
    local function snapTo(target)
        if not lookSetter then
            local setter,reason=resolveLookSetter()
            if not setter then return false,reason end
            lookSetter=setter
        end
        local eye=M.Movement.getEyePosition_5()
        local height=M.Physics.getPoseHeight(target.pose)*(target.scale or 1)
        local point=target.position+Vector3.new(0,height*0.55,0)
        if not finiteVector(eye) or not finiteVector(point) then return false,"Aim position invalid" end
        local delta=point-eye
        local horizontal=Vector3.new(delta.X,0,delta.Z).Magnitude
        local yaw=math.atan2(-delta.X,-delta.Z)
        local pitch=math.atan2(delta.Y,horizontal)
        lookSetter(yaw,pitch)
        return true
    end
    local function attackDummy(target)
        if time()<nextAttack then return "Attack cooldown" end
        if not validDummy(target) then return "Dummy validation failed" end
        local hitTarget,_,hit=M.Combat.getTargetedEntity_5(tonumber(settings.elytraTargetDistance) or 8)
        if hitTarget~=target or not validDummy(hitTarget) or not finiteVector(hit) then return "Aligning with dummy" end
        local eye=M.Movement.getEyePosition_5()
        local item=M.Inventory.getSelectedItemInfo()
        if not finiteVector(eye) or (hit-eye).Magnitude>(tonumber(settings.elytraTargetDistance) or 8)
            or not M.Combat.isInItemRange(item,hit) or not M.Strength.canAttackWithItem(item,0) then
            return "Out of attack range"
        end
        -- Revalidate immediately before the only attack request.
        if not validDummy(target) or target.player~=nil then return "Dummy validation failed" end
        local okFight,canFight=pcall(M.Combat.canFight_5,target)
        if not okFight or not canFight then return "Attack unavailable" end
        M.Viewmodel.swing_5()
        M.Network.Fire("client_request_attack_5",target.id,hit-target.position,
            M.Entities.getLastUpdateTick(),target.position,M.Camera.getLookTurn(),target.fromUpdateTick)
        M.History.addAttack_5()
        M.Strength.resetAttackAndSwitchTickers()
        nextAttack=time()+(tonumber(settings.elytraAttackDelay) or 0.2)
        return "Attacking dummy"
    end
    local function stopAll(reason)
        targetEnabled=false;autoJump=false;autoFirework=false
        utility.elytraTargetEnabled=false
        utility.paintElytraTarget(false,false);utility.paintAutoJump(false,false);utility.paintAutoFirework(false,false)
        utility.elytraTargetStatus.Text=reason or "Disabled"
        utility.autoJumpStatus.Text="Disabled";utility.autoFireworkStatus.Text="Disabled"
        if type(M.Movement.setWalkTarget)=="function" then pcall(M.Movement.setWalkTarget,nil) end
        if previousRocketSlot and M.Inventory.getSelectedSlot_5()==previousRocketSlot.rocketSlot
            and M.Inventory.getSelectedStack() and M.Inventory.getSelectedStack().itemId==previousRocketSlot.rocketId then
            pcall(M.Inventory.selectSlot_5,previousRocketSlot.slot)
        end
        previousRocketSlot=nil
    end
    profiles.action("elytraTarget",utility.elytraTargetButton,function() return targetEnabled end,function()
        targetEnabled=not targetEnabled;utility.elytraTargetEnabled=targetEnabled
        utility.paintElytraTarget(targetEnabled,false)
        utility.elytraTargetStatus.Text=targetEnabled and "Searching marked dummies" or "Disabled"
    end)
    profiles.action("autoJump",utility.autoJumpButton,function() return autoJump end,function()
        autoJump=not autoJump;utility.paintAutoJump(autoJump,false)
        utility.autoJumpStatus.Text=autoJump and "Waiting for ground" or "Disabled"
    end)
    profiles.action("autoFirework",utility.autoFireworkButton,function() return autoFirework end,function()
        autoFirework=not autoFirework;utility.paintAutoFirework(autoFirework,false)
        utility.autoFireworkStatus.Text=autoFirework and "Waiting for glide" or "Disabled"
    end)
    local stepName="LucidElytraTarget"..utility.renderSuffix
    RunService:BindToRenderStep(stepName,Enum.RenderPriority.Camera.Value-2,function(dt)
        if not (targetEnabled or autoJump or autoFirework) then return end
        local ok,err=pcall(function()
            if menuOpen or utility.layoutEditing or utility.busy or M.Inventory.isOpen()
                or M.Keybind.isInputBlocked() or not M.Physics.isWorldLoaded()
                or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                utility.elytraTargetStatus.Text="Paused / unavailable";return
            end
            local target=targetEnabled and nearestDummy() or nil
            if targetEnabled then
                if not target then utility.elytraTargetStatus.Text="No marked dummy in range";return end
                if settings.elytraSnapAim=="On" then
                    local aimed,why=snapTo(target)
                    if not aimed then utility.elytraTargetStatus.Text=why;return end
                end
                if M.Movement.isGliding() then
                    local moved,moveReason=orbit(target,dt)
                    utility.elytraTargetStatus.Text=moved and "Orbiting dummy" or moveReason
                else
                    utility.elytraTargetStatus.Text="Jump / glide to start orbit"
                end
                local attackMessage=attackDummy(target)
                if attackMessage=="Attacking dummy" then utility.elytraTargetStatus.Text=attackMessage end
            end
            if autoJump and M.Movement.isOnGround() and time()>=nextJump then
                M.Keybind.pressAction_5("jump");nextJump=time()+0.45
                utility.autoJumpStatus.Text="Jumping"
            end
            if autoFirework then fireRocket() end
        end)
        if not ok then
            warn("[LUCID Elytra Target]",err)
            stopAll("Runtime error / disabled")
        end
    end)
    gui.Destroying:Connect(function()
        stopAll("Disabled")
        RunService:UnbindFromRenderStep(stepName)
    end)
end

local function setEnabled(value)
    enabled = value
    lastAirTime = -math.huge
    paintTrigger(enabled, false)
    status.Text = enabled and "Aim at training dummy" or "Disabled"
end

profiles.action("trigger",button,function() return enabled==true end,function()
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

    local range=utility.combatRange("triggerRange")
    local target, _, hit = M.Combat.getTargetedEntity_5(range)
    if not target or typeof(hit)~="Vector3" or target.player
        or not M.Entities.isDummy(target) or not M.Combat.canFight_5(target)
        or target.isInvisible or target.isHidden or target.isVanished then
        return "Aim at training dummy"
    end
    local eye=M.Movement.getEyePosition_5()
    if typeof(eye)~="Vector3" or not ((hit-eye).Magnitude<=range+0.0001) then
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
        if not maceMode and item and item.kind=="sword" then
            -- Match the established falling-attack charge gate for swords.
            -- Native attack eligibility and reach are still checked below.
            if M.Strength.getAttackStrengthScale(0.5) <= 0.9 then
                return "Waiting for hover charge"
            end
        elseif M.Strength.getAttackStrengthScale(0) < 1 then
            return "Waiting for hover charge"
        end
    elseif maceMode then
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
    if maceMode then utility.lastMace=time() end
    return maceMode and ("Mace / "..mode) or mode
end

profiles.action("mace",utility.maceButton,function() return utility.maceEnabled==true end,function()
    utility.maceEnabled=not utility.maceEnabled
    utility.lastMace=-math.huge
    utility.paintMace(utility.maceEnabled,false)
    utility.maceStatus.Text=utility.maceEnabled and "Hold mace" or "Disabled"
end)
RunService:BindToRenderStep(utility.triggerStep, Enum.RenderPriority.Camera.Value + 3, function()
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
(function()
    local UTILITY_STEP="LucidPracticeUtilities"..utility.renderSuffix
    local nextTotem,nextPotion=0,0
    local retryEffect={speed=0,strength=0}
    local transaction=nil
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
    utility.readHotbarSnapshot=readSlots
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
        return not menuOpen and not utility.layoutEditing and M.Physics.isWorldLoaded() and not M.Camera.isViewDetached()
            and not M.Entities.isLocalSpectating() and not M.Entities.isLocalVanished()
            and isPractice() and UserInputService:GetFocusedTextBox()==nil
    end
    local function ready()
        return available() and not M.Inventory.isOpen() and not M.MouseLock.isFree()
            and not M.Keybind.isInputBlocked()
    end
    -- Quick select performs only the existing native hotbar action.
    local function initQuickMace()
        local restoreSlot=nil
        local function stackMatches(a,b)
            if a==nil or b==nil then return a==b end
            return a.itemId==b.itemId and a.count==b.count and a.durability==b.durability
                and a.isCharged==b.isCharged
        end
        local function isMace(stack)
            local info=stack and M.Items[stack.itemId]
            return info and info.kind=="mace" and type(stack.count)=="number"
                and stack.count>0 and stack.count<math.huge
                and (stack.durability==nil or (type(stack.durability)=="number" and stack.durability>0))
        end
        utility.clearQuickMace=function() restoreSlot=nil;utility.mobileMace.Text="MACE / V" end
        local function selectSlot(i,expected)
            M.Inventory.selectSlot_5(i)
            return M.Inventory.getSelectedSlot_5()==i and stackMatches(M.Inventory.getSelectedStack(),expected)
        end
        local function quickSelect(mode)
            if menuOpen or utility.layoutEditing or utility.busy then return "Paused / menu" end
            local reason=utilityDependency({"Items"})
            if reason then return reason end
            if type(M.Inventory.selectSlot_5)~="function" or type(M.Inventory.getSelectedSlot_5)~="function"
                or type(M.Inventory.getSelectedStack)~="function" then return "Native hotbar unavailable" end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
                or M.Entities.isLocalVanished() or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
                or M.Movement.isUsingItem() or UserInputService:GetFocusedTextBox()~=nil then
                return "Selection blocked"
            end
            local slots=readSlots()
            if not slots then return "Hotbar unavailable" end
            local current=M.Inventory.getSelectedSlot_5()
            if type(current)~="number" or current%1~=0 or current<1 or current>9 then return "Invalid selected slot" end
            if restoreSlot and (current~=restoreSlot.maceSlot or not isMace(slots[current])
                or slots[current].itemId~=restoreSlot.maceId) then restoreSlot=nil end
            if mode=="return" or (mode=="toggle" and restoreSlot) then
                local previous=restoreSlot
                restoreSlot=nil
                if not previous then return "No previous slot" end
                if not stackMatches(slots[previous.slot],previous.stack) then return "Previous slot changed" end
                return selectSlot(previous.slot,previous.stack) and "Previous slot selected" or "Return not confirmed"
            end
            if isMace(slots[current]) then return "Mace already selected" end
            for i=1,9 do
                if isMace(slots[i]) then
                    local desired=copyStack(slots[i])
                    local previous=copyStack(slots[current])
                    if not selectSlot(i,desired) then return "Selection not confirmed" end
                    restoreSlot={slot=current,stack=previous,maceSlot=i,maceId=desired.itemId}
                    return "Mace selected"
                end
            end
            return "Put mace in hotbar"
        end
        utility.quickMaceSelect=function(mode)
            local ok,result=pcall(quickSelect,mode)
            if not ok then
                restoreSlot=nil
                warn("[LUCID Mace Swap]",result)
                result="Selection error / console"
            end
            utility.quickMaceStatus.Text=result
            utility.mobileMace.Text=restoreSlot and "BACK / V" or "MACE / V"
            return result
        end
        utility.mobileMace.Activated:Connect(function()
            if settings.quickMaceEnabled then utility.quickMaceSelect("toggle") end
        end)
        local input=UserInputService.InputBegan:Connect(function(event,processed)
            if processed or not settings.quickMaceEnabled or menuOpen or utility.layoutEditing then return end
            if event.KeyCode==Enum.KeyCode.V then utility.quickMaceSelect("toggle");return end
            if event.UserInputType~=Enum.UserInputType.MouseButton1 or settings.quickMaceMode~="Practice click" then return end
            -- A real click can prepare the mace for practice only. No synthetic strike,
            -- sprint changes, packet rewrite or promise about native callback ordering.
            local ok,target=pcall(function()
                if utility.mouseInputFree() then return nil end
                local e,_,hit=M.Combat.getTargetedEntity_5(3)
                if e and not e.player and M.Entities.isDummy(e) and M.Combat.canFight_5(e)
                    and not e.isInvisible and not e.isHidden and not e.isVanished
                    and typeof(hit)=="Vector3" and M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(),hit) then return e end
            end)
            if ok and target then utility.quickMaceSelect("equip") end
        end)
        local conn=RunService.RenderStepped:Connect(function()
            utility.mobileMace.Visible=UserInputService.TouchEnabled and (utility.layoutEditing or (settings.quickMaceEnabled and not menuOpen))
            if not settings.quickMaceEnabled and settings.elytraMacePrep~="On" then restoreSlot=nil end
            if restoreSlot and M.Inventory.getSelectedSlot_5()~=restoreSlot.maceSlot then
                restoreSlot=nil
                utility.mobileMace.Text="MACE / V"
            end
        end)
        gui.Destroying:Connect(function() input:Disconnect();conn:Disconnect();restoreSlot=nil end)
    end
    initQuickMace()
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
        if not utility.elytraEnabled or not UserInputService.TouchEnabled or menuOpen or utility.layoutEditing then return end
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
            local message=t.equipArmor and "Chestplate selected" or "Elytra selected"
            finishElytra(message)
            if settings.elytraMacePrep=="On" and utility.quickMaceSelect then
                local result=utility.quickMaceSelect(t.equipArmor and "equip" or "return")
                elytraMessage(message.." / "..result)
            end
        else finishElytra("Equipment swap rejected") end
    end
    profiles.action("elytra",utility.elytraButton,function() return utility.elytraEnabled==true end,function()
        if not UserInputService.TouchEnabled then
            utility.elytraStatus.Text="Mobile only";return
        end
        utility.elytraEnabled=not utility.elytraEnabled
        if not utility.elytraEnabled and elytraTransaction then finishElytra("Disabled") end
        utility.paintElytra(utility.elytraEnabled,false)
        utility.mobileElytra.Visible=UserInputService.TouchEnabled and (utility.layoutEditing or (utility.elytraEnabled and not menuOpen))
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
    profiles.action("totem",utility.totemButton,function() return utility.totemEnabled==true end,function()
        if not utility.totemEnabled then
            local reason=utilityDependency({"Items"})
            if reason then utility.totemStatus.Text=reason;utility.paintTotem(false,true);return end
        end
        utility.totemEnabled=not utility.totemEnabled
        nextTotem=0
        utility.paintTotem(utility.totemEnabled,false)
        utility.totemStatus.Text=utility.totemEnabled and "Checking inventory" or "Disabled"
    end)
    profiles.action("potion",utility.potionButton,function() return utility.potionEnabled==true end,function()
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
        RunService:UnbindFromRenderStep(UTILITY_STEP)
        if transaction then pcall(endTransaction,transaction,"Disabled") end
    end)
end)()

-- A user-operated quick-select/use shortcut. Selection and throwing require
-- separate taps; normal aim, animation and cooldown are not overridden.
do
    local nextTap=0
    local hideAt=0
    local pending=nil
    local function windMessage(s)
        utility.windStatus.Text=s
        utility.windHint.Text=s
        utility.windHint.Visible=utility.windEnabled and not utility.layoutEditing
        hideAt=time()+2.5
    end
    local function handleWind()
        if not utility.windEnabled or menuOpen or utility.layoutEditing or not UserInputService.TouchEnabled then return end
        if utility.busy or time()<nextTap or pending then return end
        local reason=utilityDependency({"Items","ItemUse","Cooldowns","PvpArea"})
        if reason then windMessage(reason);return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
            or M.Entities.isLocalVanished() or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
            or M.Keybind.isActionBlocked("useItem") or M.Keybind.isActionDown("useItem")
            or M.Movement.isUsingItem() or UserInputService:GetFocusedTextBox()~=nil then windMessage("Use unavailable");return end
        local stack=M.Inventory.getSelectedStack()
        local info=stack and M.Items[stack.itemId]
        if not info or info.kind~="windCharge" or stack.count<=0 then
            local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
            if not slots then windMessage("Choose Wind Orb manually");return end
            for i=1,9 do
                local candidate=slots[i]
                local item=candidate and M.Items[candidate.itemId]
                if item and item.kind=="windCharge" and candidate.count>0 then
                    nextTap=time()+.15
                    M.Inventory.selectSlot_5(i)
                    windMessage(M.Inventory.getSelectedSlot_5()==i and "Wind Orb selected / tap again" or "Selecting Wind Orb / tap again")
                    return -- never throw automatically after a slot switch
                end
            end
            windMessage("Put Wind Orb in hotbar");return
        end
        if not M.ItemUse.hasUse(info) then windMessage("Native use unavailable");return end
        if M.Cooldowns.isCoolingDown(stack.itemId) then windMessage("Wind Orb cooling down");return end
        if M.Movement.getLookVector().Y>-.65 then windMessage("Look down first");return end
        if not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then windMessage("Use disabled in this area");return end
        nextTap=time()+.25
        pending={id=stack.itemId,count=stack.count,slot=M.Inventory.getSelectedSlot_5(),expires=time()+.8}
        windMessage("Using Wind Orb")
        M.Keybind.pressAction_5("useItem")
    end
    profiles.action("wind",utility.windButton,function() return utility.windEnabled==true end,function()
        if not UserInputService.TouchEnabled then utility.windStatus.Text="Mobile only";return end
        utility.windEnabled=not utility.windEnabled
        if not utility.windEnabled then pending=nil;utility.windHint.Visible=false end
        utility.paintWind(utility.windEnabled,false)
        utility.mobileWind.Visible=utility.layoutEditing or (utility.windEnabled and not menuOpen)
        utility.windStatus.Text=utility.windEnabled and "Tap to equip / tap to use" or "Disabled"
    end)
    utility.mobileWind.Activated:Connect(function()
        local ok,err=pcall(handleWind)
        if not ok then pending=nil;windMessage("Use error / console");warn("[LUCID Wind]",err) end
    end)
    local conn=RunService.RenderStepped:Connect(function()
        if time()>=hideAt then utility.windHint.Visible=false end
        if not pending then return end
        local ok,err=pcall(function()
            local stack=M.Inventory.getSelectedStack()
            if M.Inventory.getSelectedSlot_5()~=pending.slot then
                pending=nil;windMessage("Slot changed")
            elseif not stack or stack.itemId~=pending.id or stack.count<pending.count then
                pending=nil;windMessage("Item count changed")
            elseif M.Cooldowns.isCoolingDown(pending.id) then
                pending=nil;windMessage("Native cooldown started")
            elseif time()>pending.expires then
                pending=nil;windMessage("Use not observed")
            end
        end)
        if not ok then pending=nil;windMessage("Use error / console");warn("[LUCID Wind]",err) end
    end)
    gui.Destroying:Connect(function() conn:Disconnect();pending=nil end)
end

-- Cosmetic-only postrender transforms. Work from actual visible camera descendants
-- (including both held items and bare arms), not from a single cached item table.
do
    local function initCosmeticViewmodel()
    local RESTORE_STEP="LucidRestoreViewmodel"..utility.renderSuffix
    local RENDER_STEP="LucidRenderViewmodel"..utility.renderSuffix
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
    -- Original compact relic-style consumables, normalized to the held model.
    local appleDefinitions,pearlDefinitions=(function()
        local apples,pearls={},{}
        local rgb=Color3.fromRGB
        local palettes={
            Astral={rgb(181,133,57),rgb(255,215,119),rgb(101,162,200),rgb(128,244,255),rgb(35,91,117),rgb(86,181,212)},
            Ironclad={rgb(151,103,42),rgb(224,176,77),rgb(115,127,150),rgb(255,73,91),rgb(49,54,69),rgb(86,102,124)},
            Glacier={rgb(178,140,75),rgb(255,229,156),rgb(172,223,250),rgb(200,249,255),rgb(51,105,145),rgb(125,217,248)},
            Regal={rgb(179,111,31),rgb(255,218,101),rgb(239,185,69),rgb(229,52,94),rgb(109,62,47),rgb(198,46,87)},
            Void={rgb(135,99,54),rgb(226,177,106),rgb(87,68,127),rgb(194,111,255),rgb(42,27,73),rgb(114,65,161)},
        }
        local function add(list,p,s,color,material,rot,shape)
            list[#list+1]={p,s,color,material,rot or 0,shape}
        end
        local function radial(list,a,r1,y1,r2,y2,w,d,color,material)
            local r=(r1+r2)*.5
            add(list,{math.cos(a)*r,(y1+y2)*.5,math.sin(a)*r},
                {w,math.sqrt((r2-r1)^2+(y2-y1)^2)+.004,d},color,material,
                {0,-math.deg(a),math.deg(math.atan2(-(r2-r1),y2-y1))})
        end
        local function ring(list,r,y,n,w,h,color,material)
            local length=2*r*math.sin(math.pi/n)+.005
            for i=0,n-1 do
                local a=(i+.5)*math.pi*2/n
                local radius=r*math.cos(math.pi/n)
                add(list,{math.cos(a)*radius,y,math.sin(a)*radius},{w,h,length},
                    color,material,{0,-math.deg(a),0})
            end
        end
        for theme,p in pairs(palettes) do
            local base,gold,metal,glow,dark,glass=table.unpack(p)
            local a={}
            -- Sculpted eight-lobe gold body with a concave-looking shoulder.
            add(a,{0,-.045,0},{.60,.66,.60},base,"Metal",0,"Ball")
            for i=0,7 do
                local angle=i*math.pi/4
                local x,z=math.cos(angle),math.sin(angle)
                add(a,{x*.125,-.025,z*.125},{.44,.59,.44},
                    base:Lerp(gold,i%2==0 and .63 or .37),"Metal",0,"Ball")
                add(a,{x*.148,.175,z*.148},{.31,.27,.31},gold,"Metal",0,"Ball")
                -- Narrow inlaid polished stripe and a small gemstone rivet.
                radial(a,angle,.315,-.15,.332,.075,.025,.023,metal,"Metal")
                radial(a,angle,.332,.075,.246,.226,.018,.018,gold,"Metal")
                if i%2==0 then
                    add(a,{x*.344,.04,z*.344},{.04,.055,.04},glow,"Glass",{0,-math.deg(angle),45})
                end
            end
            add(a,{0,.253,0},{.085,.205,.205},dark,"Metal",{0,0,90},"Cylinder")
            add(a,{0,.29,0},{.027,.13,.13},metal,"Metal",{0,0,90},"Cylinder")
            add(a,{-.025,.36,0},{.065,.16,.065},dark,"Metal",{0,0,-12})
            add(a,{-.031,.44,0},{.035,.075,.075},gold,"Metal",{0,0,78},"Cylinder")
            add(a,{.113,.354,.012},{.21,.046,.09},metal,"Metal",{0,-10,26},"Ball")
            add(a,{.175,.396,.014},{.14,.026,.067},glow,"Glass",{0,-10,26},"Ball")
            add(a,{.111,.356,.013},{.17,.012,.02},gold,"Metal",{0,-10,26})
            apples[theme]=a

            local e={}
            -- Floating translucent orb, inner light and an articulated cage.
            add(e,{0,0,0},{.67,.67,.67},glass,"Glass",0,"Ball")
            add(e,{0,0,0},{.43,.43,.43},dark,"SmoothPlastic",0,"Ball")
            add(e,{0,0,0},{.29,.29,.29},glow,"Neon",0,"Ball")
            ring(e,.365,0,12,.028,.052,metal,"Metal")
            ring(e,.371,.038,12,.013,.012,gold,"Metal")
            for i=0,5 do
                local angle=i*math.pi/3
                local x,z=math.cos(angle),math.sin(angle)
                radial(e,angle,.145,-.31,.318,-.145,.048,.045,metal,"Metal")
                radial(e,angle,.318,.145,.145,.31,.048,.045,metal,"Metal")
                add(e,{x*.372,0,z*.372},{.055,.084,.055},dark,"Metal",{0,-math.deg(angle),0})
                add(e,{x*.402,0,z*.402},{.046,.043,.046},glow,"Neon",{0,-math.deg(angle),45})
            end
            for _,side in ipairs({-1,1}) do
                add(e,{0,side*.318,0},{.065,.20,.20},metal,"Metal",{0,0,90},"Cylinder")
                add(e,{0,side*.36,0},{.025,.15,.15},gold,"Metal",{0,0,90},"Cylinder")
                add(e,{0,side*.39,0},{.08,.08,.08},glow,"Glass",{0,45,45})
            end
            pearls[theme]=e
        end
        return apples,pearls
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
        local name=({mace="LucidOriginalMace",sword="LucidOriginalSword",totem="LucidOriginalTotem",apple="LucidOriginalApple",pearl="LucidOriginalPearl"})[kind]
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
            if state.kind=="totem" or state.kind=="apple" or state.kind=="pearl" then
                -- Relics and rounded consumables stay upright.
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
    local function getOffhandModel(vm,main,info,camera,kind)
        if not info or (kind~="totem" and kind~="apple" and kind~="pearl") then return nil end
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
            if ok and type(shown)=="table" and eligible(shown.model) and (main or kind=="totem") then
                return shown.model
            end
        end
        local exact,unique,count=nil,nil,0
        for _,group in ipairs(vm:GetChildren()) do
            if eligible(group) then
                local name=string.lower(group.Name)
                local normalized=name:gsub("[^%w]","")
                local matched=(kind=="totem" and name:find("totem",1,true)~=nil)
                    or (kind=="apple" and (normalized=="goldenapple" or normalized=="enchantedgoldenapple"))
                    or (kind=="pearl" and normalized=="enderpearl")
                if not matched and type(info.heldModel)=="string" and info.heldModel~="" then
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
        -- New consumables require a native or exact named model, never a guess.
        return exact or (kind=="totem" and count==1 and unique or nil)
    end
    local function renderSkin(state,source,info,camera,color,speed,now,kind)
        if not source or not info then clearSkin(state);return false,nil,{} end
        local parts=gatherParts(source)
        if #parts==0 then clearSkin(state);return false,nil,parts end
        local style,definition
        if kind=="mace" then style=settings.maceSkin;definition=maceDefinitions[style]
        elseif kind=="sword" then style=settings.swordSkin;definition=skinDefinitions[style]
        elseif kind=="totem" then style=settings.totemSkin;definition=totemDefinitions[style]
        elseif kind=="apple" then style=settings.appleSkin;definition=appleDefinitions[style]
        elseif kind=="pearl" then style=settings.pearlSkin;definition=pearlDefinitions[style] end
        if not definition then clearSkin(state);return false,source,parts end
        if not state.model or state.style~=style or state.kind~=kind or state.camera~=camera or state.source~=source then
            buildSkin(state,camera,style,source,definition,kind)
        end
        local cf,length=heldItemFrame(state,parts,camera)
        if not cf then clearSkin(state);return false,source,parts end
        local pulse=color and (.08+.20*(.5+.5*math.sin(now*speed*3))) or 0
        for _,p in ipairs(state.pieces) do
            p.part.Size=p.size*length
            p.part.CFrame=cf*CFrame.new(p.offset*length)*p.rotation
            p.part.Color=color and p.baseColor:Lerp(color,pulse) or p.baseColor
        end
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
        local mainId
        if settings.appleSkin~="Default" or settings.pearlSkin~="Default" then
            if type(M.Inventory.getSelectedStack)=="function" then
                local ok,stack=pcall(M.Inventory.getSelectedStack)
                if ok and type(stack)=="table" then mainId=stack.itemId end
            end
        end
        local kind=utility.cosmeticKind(info,mainId)
        local custom,target,parts=renderSkin(skins.Main,main,info,camera,color,speed,now,kind)
        local offInfo,offModel,offKind
        if (settings.totemSkin~="Default" or settings.appleSkin~="Default" or settings.pearlSkin~="Default")
            and M.Items and M.Inventory.getOffhandStack_5 then
            local stack=M.Inventory.getOffhandStack_5()
            offInfo=stack and M.Items[stack.itemId]
            offKind=utility.cosmeticKind(offInfo,stack and stack.itemId)
            if (offKind=="totem" and settings.totemSkin~="Default")
                or (offKind=="apple" and settings.appleSkin~="Default")
                or (offKind=="pearl" and settings.pearlSkin~="Default") then
                offModel=getOffhandModel(vm,main,offInfo,camera,offKind)
            end
        end
        renderSkin(skins.Offhand,offModel,offInfo,camera,color,speed,now,offKind)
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
            if not mainActive and not offActive and settings.swordSkin=="Default" and settings.maceSkin=="Default" and settings.totemSkin=="Default" and settings.appleSkin=="Default" and settings.pearlSkin=="Default" and settings.glintColor=="Off" then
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
-- Adjacent cubic Beams share endpoints and tangents. The anchor stays at
-- the dummy's feet so the animation is independent of camera rotations.
local ribbon={segments={},used=0}
function ribbon.begin(center)
    ribbon.used=0
    if not ribbon.anchor then
        ribbon.anchor=make("Part",scanFolder,{Name="RibbonAnchor",Transparency=1,Anchored=true,CastShadow=false,
            CanCollide=false,CanQuery=false,CanTouch=false,Size=Vector3.new(.05,.05,.05)})
    end
    ribbon.anchor.CFrame=CFrame.new(center)
end
function ribbon.finish()
    for i=ribbon.used+1,#ribbon.segments do ribbon.segments[i].beam.Enabled=false end
end
function ribbon.path(point,segments,width,color0,color1,opacity,taper)
    local step=1/segments
    local prev=point(0)
    local tangent=(point(step)-point(-step))*.5
    local function weight(u)
        if taper then return (1-u)^1.55 end
        return math.sin(math.pi*u)^.65
    end
    for i=1,segments do
        local u,v=(i-1)*step,i*step
        local nextPoint=point(v)
        local nextTangent=(point(v+step)-prev)*.5
        ribbon.used+=1
        local entry=ribbon.segments[ribbon.used]
        if not entry then
            local a=make("Attachment",ribbon.anchor,{Name="RibbonStart"})
            local b=make("Attachment",ribbon.anchor,{Name="RibbonEnd"})
            entry={a=a,b=b,beam=make("Beam",ribbon.anchor,{Attachment0=a,Attachment1=b,
                Name="LucidSilk",LightEmission=.86,LightInfluence=0,FaceCamera=true,Segments=6})}
            ribbon.segments[ribbon.used]=entry
        end
        local beam=entry.beam
        entry.a.Position=prev;entry.b.Position=nextPoint
        if tangent.Magnitude>.00001 then entry.a.Axis=tangent.Unit end
        if nextTangent.Magnitude>.00001 then entry.b.Axis=nextTangent.Unit end
        beam.CurveSize0=tangent.Magnitude/3;beam.CurveSize1=nextTangent.Magnitude/3
        if entry.width~=width or entry.opacity~=opacity or entry.u~=u or entry.v~=v or entry.taper~=taper then
            entry.width,entry.opacity,entry.u,entry.v,entry.taper=width,opacity,u,v,taper
            local w0,w1=weight(u),weight(v)
            beam.Width0=width*(.03+.97*w0);beam.Width1=width*(.03+.97*w1)
            beam.Transparency=NumberSequence.new(1-opacity*w0,1-opacity*w1)
            entry.c0=nil
        end
        if entry.c0~=color0 or entry.c1~=color1 then
            beam.Color=ColorSequence.new(color0:Lerp(color1,u),color0:Lerp(color1,v))
            entry.c0,entry.c1=color0,color1
        end
        beam.Enabled=true
        prev,tangent=nextPoint,nextTangent
    end
end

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
    if type(scale)~="number" or not (scale>0 and scale<math.huge) or typeof(target.position)~="Vector3" or not (target.position.Magnitude<math.huge) then setESP(nil);return end
    local block=M.Config.studsPerBlock
    local height=M.Physics.getPoseHeight(target.pose)*scale*block
    local center=target.position*block
    if not (height>0 and height<math.huge) then setESP(nil);return end
    local width=settings.targetSize=="Slim" and .82 or settings.targetSize=="Wide" and 1.28 or 1
    local radius=(M.Physics.PLAYER_WIDTH*.5*scale+.22*width)*block
    local style=settings.targetStyle
    if scanStyle~=style then scanStyle=style;scanPhase=0 end
    local speed=({Slow=.55,Normal=1,Fast=1.8})[settings.targetSpeed] or 1
    scanPhase=scanPhase+math.clamp(dt or 0,0,.1)*speed
    local phase=scanPhase
    local base=utility.visualColor(settings.scanColor)
    local white=Color3.fromRGB(246,247,255)
    local used=0
    local function piece(cf,size,color,material,transparency,shape)
        used=used+1
        local part=scanParts[used]
        if not part then
            part=make("Part",scanFolder,{Name="TargetEffect",Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false})
            scanParts[used]=part
        end
        part.Size=size;part.CFrame=cf;part.Color=color
        part.Material=material;part.Transparency=transparency
        part.Shape=shape or Enum.PartType.Block
    end
    local function line(a,b,width,color,alpha)
        if (b-a).Magnitude<.0001 then return end
        piece(CFrame.lookAt((a+b)*.5,b),Vector3.new(width,width,(b-a).Magnitude*1.025),color,Enum.Material.Neon,alpha or .09)
    end
    local unit=block*scale*width
    local neon=Enum.Material.Neon
    local function orbit(a,r,y)
        return center+Vector3.new(math.cos(a)*radius*r,height*y,math.sin(a)*radius*r)
    end
    local function spark(pos,size,tint,fade)
        piece(CFrame.new(pos),Vector3.new(size,size,size)*unit,tint,neon,fade,Enum.PartType.Ball)
    end
    ribbon.begin(center)
    local second=settings.scanColor=="Theme" and palette.secondary or base:Lerp(white,.42)
    local function stroke(path,n,w,tint,tail,taper)
        ribbon.path(path,n,unit*w*2.7,tint,tail,.19,taper)
        ribbon.path(path,n,unit*w,tint:Lerp(white,.46),tail,.96,taper)
    end
    if style=="Silk" then
        for arm=0,2 do
            local offset=arm*math.pi*2/3
            local tint=arm==1 and second or base
            local function trail(u)
                local a=phase*2.05+offset-u*2.94
                local y=.49+.32*math.sin(phase*1.86+offset-u*2.36)
                return orbit(a,1.22+.08*math.sin(a*2+phase),y)-center
            end
            stroke(trail,6,.067,tint,second,true)
            local p=center+trail(0)
            spark(p,.094,white,.04);spark(p,.155,tint,.68)
            for i=1,4 do
                local u=(phase*.52+i*.25)%1
                local offsetY=math.sin(phase*3+i*1.7)*.082*unit
                spark(center+trail(u)+Vector3.new(0,offsetY,0),.043*(1-u)+.009,tint,.22+.73*u)
            end
        end
    elseif style=="Eclipse" then
        for ring=0,1 do
            for arc=0,1 do
                local function arcPoint(u)
                    local a=phase*(ring==0 and 1.24 or -1.05)+arc*math.pi+u*2.98
                    local elevation=math.sin(a+phase*.32)*.265*(ring==0 and 1 or -1)
                    return orbit(a,1.28,.49+elevation)-center
                end
                local tint=ring==0 and base or second
                stroke(arcPoint,5,.029,tint,second,false)
                local pos=center+arcPoint(.5)
                spark(pos,.061,white,.05);spark(pos,.112,tint,.72)
            end
        end
    elseif style=="Helix" then
        for side=0,1 do
            local function turn(u)
                local a=phase*1.88+math.pi*side+u*math.pi*2.45
                return orbit(a,1.12+.08*math.cos(u*math.pi*2),.045+.91*u)-center
            end
            stroke(turn,10,.042,side==0 and base or second,side==0 and second or base,false)
            for j=0,5 do
                local u=(j/6+phase*.29)%1
                local f=math.sin(u*math.pi)
                spark(center+turn(u),.022+.033*f,white,1-.94*f)
            end
        end
    elseif style=="Wisps" then
        for arm=0,2 do
            local prev
            for j=0,12 do
                local u=j/12
                local a=phase*2.35+arm*2*math.pi/3-u*1.72
                local f=1-u
                local p=orbit(a,1.18+.08*math.cos(2*a),.48+.32*math.sin(1.7*phase+arm*2-u*1.65))
                if prev then
                    line(prev,p,unit*(.009+.052*f*f),base:Lerp(white,.72*f*f),.06+.9*u*u)
                else
                    spark(p,.105,base:Lerp(white,.85),.03)
                    spark(p,.19,base,.78)
                end
                if j%4==2 then spark(p+Vector3.new(0,.06*unit,0),.035*f+.012,base,.22+.55*u) end
                prev=p
            end
        end
    elseif style=="Crystals" then
        for i=0,4 do
            local a=phase*1.32+i*math.pi*.4
            local y=.48+.22*math.sin(phase*2+i*1.9)
            local cf=CFrame.new(orbit(a,1.22,y))*CFrame.Angles(.18*math.sin(a),phase*2-a,.26*math.cos(a))
            local tip=(cf*CFrame.new(0,.19*unit,0)).Position
            local foot=(cf*CFrame.new(0,-.16*unit,0)).Position
            local tint=base:Lerp(white,.45+.25*math.sin(a))
            for j=0,3 do
                local corner=(cf*CFrame.Angles(0,j*math.pi/2,0)*CFrame.new(.086*unit,0,0)).Position
                line(tip,corner,unit*.013,tint,.08)
                line(foot,corner,unit*.012,base,.22)
            end
            piece(cf,Vector3.new(.077,.19,.077)*unit,base,neon,.26)
            spark(tip,.036,white,.03)
        end
    elseif style=="Lightning" then
        for bolt=0,2 do
            local prev
            local pulse=.5+.5*math.sin(phase*8+bolt*2)
            for i=0,8 do
                local u=i/8
                local a=phase*1.6+bolt*math.pi*2/3+u*.99
                local reach=1.15+.13*math.sin(i*12.7+bolt*8.2+phase*13)+.07*math.sin(i*7.9-phase*9)
                local point=orbit(a,reach,.035+u*.93)
                if prev then
                    line(prev,point,.054*unit,base,.84-.18*pulse)
                    line(prev,point,.016*unit,base:Lerp(white,.42+.45*pulse),.08)
                    if i==3 or i==6 then
                        line(point,orbit(a+.23,reach+.14,u-.12),.011*unit,base,.36)
                    end
                end
                prev=point
            end
        end
    elseif style=="Diamond" then
        local top=orbit(0,0,1.04)
        local bottom=orbit(0,0,.03)
        for i=0,3 do
            local a=phase*.9+i*math.pi/2
            local p=orbit(a,1.25,.51)
            local q=orbit(a+math.pi/2,1.25,.51)
            local tint=base:Lerp(white,.34+.32*math.cos(phase*3-i*1.57))
            line(top,p,.016*unit,tint,.15)
            line(p,bottom,.016*unit,base,.22)
            line(p,q,.012*unit,base,.38)
            spark(p,.067,tint,.02)
            for j=0,3 do
                local f=(phase*.68+i*.25-j*.038)%1
                local pos=f<.5 and top:Lerp(p,f*2) or p:Lerp(bottom,f*2-1)
                spark(pos,.056-.011*j,white,.08+.18*j)
            end
        end
    else
        local progress=(1-math.cos(phase*4.2))*.5
        local y=.04+.92*progress
        local lag=.04+.92*(1-math.cos(phase*4.2-.24))*.5
        for i=0,27 do
            local a=i*math.pi/14
            local b=a+math.pi/14
            local glow=(.5+.5*math.cos(2*a-phase*4))^2
            line(orbit(a,1,y),orbit(b,1,y),(.014+.014*glow)*unit,base:Lerp(white,.72*glow),.12)
            line(orbit(a,1.02,lag),orbit(b,1.02,lag),.028*unit,base,.84-.29*glow)
        end
    end
    ribbon.finish()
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
    local target=aimEnabled and lastAimTarget or nil
    local displayRange=utility.combatRange("aimRange")
    if not target then
        displayRange=utility.combatRange("triggerRange")
        target=M.Combat.getTargetedEntity_5(displayRange)
    end
    if not target or target.player or not M.Entities.isDummy(target)
        or not M.Combat.canFight_5(target) or target.isInvisible
        or target.isHidden or target.isVanished then
        clearTarget(); return
    end
    local eye=M.Movement.getEyePosition_5()
    local height=M.Physics.getPoseHeight(target.pose)*(target.scale or 1)
    local delta=target.position+Vector3.new(0,height*0.55,0)-eye
    local dist=delta.Magnitude
    if dist<1e-6 or dist>displayRange or M.Physics.getBlockHitDistance(eye,delta.Unit,dist)~=nil then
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
    enabled=false
    aimEnabled=false
    lookSetter=nil
    hudConnection:Disconnect()
    scanFolder:Destroy()
    if meterTween then meterTween:Cancel() end
    RunService:UnbindFromRenderStep(utility.aimStep)
    RunService:UnbindFromRenderStep(utility.triggerStep)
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
                p.part.Color=i%5==0 and palette.text or palette.accent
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
            if not (settings.dummyESP or settings.dummyNames or settings.practiceBounds) or menuOpen
                or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                if next(records) then clear() end
                elapsed=0;return
            end
            elapsed=elapsed+dt
            if elapsed<1/24 then return end
            elapsed=0
            local eye=M.Movement.getEyePosition_5()
            local aimedId,reach,hitDistance
            if settings.practiceBounds then
                local ok,t,r,d=pcall(function()
                    local target,_,hit=M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
                    if not target or target.player or not M.Entities.isDummy(target) or typeof(hit)~="Vector3" then return end
                    local distance=(hit-eye).Magnitude
                    if not (distance<math.huge) then return end
                    return target.id,M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(),hit)==true,distance
                end)
                if ok then aimedId,reach,hitDistance=t,r,d end
            end
            local choices={}
            local maxDistance=(settings.dummyESP or settings.dummyNames) and MAX_DISTANCE or math.max(6,utility.combatRange("triggerRange"))
            for _,e in pairs(M.Entities.getEntityViewList_5()) do
                if e.id~=nil and not e.player and M.Entities.isDummy(e) and typeof(e.position)=="Vector3"
                    and type(e.health)=="number" and e.health>0 and not e.isHidden and not e.isInvisible and not e.isVanished then
                    local scale=type(e.scale)=="number" and e.scale or 1
                    local h=M.Physics.getPoseHeight(e.pose)*scale
                    local center=e.position+Vector3.new(0,h*0.5,0)
                    local delta=center-eye
                    local distance=delta.Magnitude
                    if distance>0.001 and distance<=maxDistance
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
                r.billboard.Size=UDim2.fromOffset(math.floor((settings.practiceBounds and 155 or 100)*tagScale),math.floor(24*tagScale))
                r.name.TextSize=math.max(8,math.floor(10*tagScale+.5))
                r.stats.TextSize=math.max(8,math.floor(9*tagScale+.5))
                local color=utility.visualColor(settings.dummyColor)
                if settings.practiceBounds and e.id==aimedId and reach~=nil then
                    color=reach and Color3.fromRGB(105,240,154) or palette.error
                end
                r.outline.Color3=color
                r.outline.SurfaceColor3=color
                r.outline.Visible=settings.dummyESP or settings.practiceBounds
                r.billboard.Enabled=settings.dummyNames or settings.practiceBounds
                local name
                if typeof(e.model)=="Instance" and type(M.Config.world.nametagNameAttribute)=="string" then
                    name=e.model:GetAttribute(M.Config.world.nametagNameAttribute)
                end
                r.name.Text=type(name)=="string" and name~="" and name or "Dummy"
                r.stats.Text=string.format("%d HP · %.1f",math.ceil(e.health),c.distance)
                if settings.practiceBounds then
                    if not settings.dummyNames then r.name.Text="Hull estimate" end
                    if e.id==aimedId and reach~=nil and hitDistance then
                        r.stats.Text=string.format("%.2f blk / reach %s",hitDistance,reach and "YES" or "NO")
                        r.stats.TextColor3=color
                    else
                        r.stats.Text=string.format("%.1f blk / aim to test",c.distance)
                        r.stats.TextColor3=palette.muted
                    end
                else r.stats.TextColor3=palette.accent end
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

-- Portable data only. Profiles never evaluate text or accept a path from JSON.
do
    local themes={
        Lagoon={0x66E6D7,0x71AEFF}, Iris={0xB499FF,0xF4A9F2},
        Coral={0xFF9480,0xFFD08A}, Frost={0x83C9FF,0xCEFBFF},
        Rose={0xFF8FBB,0xFFBBC7}, Matcha={0xA6E594,0xE2E995},
        Solar={0xFFD26B,0xFF964F}, Mono={0xEFF1F8,0xA4AEC3},
    }
    local order={"Lagoon","Iris","Coral","Frost","Rose","Matcha","Solar","Mono"}
    local function rgb(n)
        return Color3.fromRGB(math.floor(n/65536)%256,math.floor(n/256)%256,n%256)
    end
    local swatches={}
    local function applyTheme(name)
        local pair=themes[name]
        local accent,secondary=rgb(pair[1]),rgb(pair[2])
        local nextPalette={
            glass=Color3.fromRGB(11,13,19):Lerp(accent,.023),
            surface=Color3.fromRGB(25,28,37):Lerp(accent,.051),
            line=Color3.fromRGB(97,103,122):Lerp(accent,.23),
            accent=accent,accentDark=Color3.fromRGB(26,29,39):Lerp(accent,.37),
            muted=Color3.fromRGB(157,162,183):Lerp(secondary,.12),
        }
        local function tint(obj,key)
            local oldColor=obj[key]
            for k,value in pairs(nextPalette) do
                if oldColor==palette[k] then obj[key]=value;break end
            end
        end
        for _,obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("GuiObject") then
                tint(obj,"BackgroundColor3")
                if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then tint(obj,"TextColor3") end
                if obj:IsA("ScrollingFrame") then tint(obj,"ScrollBarImageColor3") end
            elseif obj:IsA("UIStroke") then tint(obj,"Color") end
        end
        for k,value in pairs(nextPalette) do palette[k]=value end
        palette.secondary=secondary
        settings.theme=name
        local badge=profiles.badge
        badge.edge.Color=accent;badge.first.BackgroundColor3=accent;badge.second.BackgroundColor3=secondary
        badge.dot.BackgroundColor3=secondary
        badge.word.Color=ColorSequence.new(palette.text,accent)
        badge.stripe.Color=ColorSequence.new(accent,secondary)
        profiles.hpGradient.Color=ColorSequence.new(accent,secondary)
        profiles.portraitGradient.Color=ColorSequence.new(secondary,accent)
        targetPortrait.BackgroundColor3=Color3.fromRGB(88,91,112)
        targetHud.BackgroundColor3=palette.glass
        targetIcon.TextColor3=accent
        if previousFraction>=0 then targetHP.TextColor3=palette.error:Lerp(accent,previousFraction) end
        for id,button in pairs(swatches) do
            button.BackgroundColor3=id==name and palette.accentDark or palette.surface
            button.TextColor3=id==name and palette.text or palette.muted
            button:FindFirstChild("BorderMark").Enabled=id==name
            button:FindFirstChild("BorderMark").Color=accent
        end
    end
    local http=game:GetService("HttpService")
    local slot=1
    local page=profiles.page
    local function capture()
        local result={format="LUCID98",options=table.clone(settings),actions={},positions={},
            watermark=watermarkOn,hud=hudOn}
        for _,hand in ipairs({"Main","Offhand"}) do result.options[hand]=table.clone(settings[hand]) end
        for key,action in pairs(profiles.actions) do result.actions[key]=action.read() end
        for key,p in pairs(savedMobileLayout) do result.positions[key]={x=p.X,y=p.Y} end
        return result
    end
    local defaults=capture()
    defaults.positions={}
    defaults.options=profiles.defaults
    defaults.watermark,defaults.hud=true,true
    for key in pairs(defaults.actions) do defaults.actions[key]=false end
    local function number(n,lo,hi) return type(n)=="number" and n>=lo and n<=hi end
    local function valid(data)
        if type(data)~="table" or data.format~="LUCID98" or type(data.options)~="table" or
            type(data.positions)~="table" or type(data.actions)~="table" or
            type(data.watermark)~="boolean" or type(data.hud)~="boolean" then return false end
        for key in pairs(data.options) do if defaults.options[key]==nil then return false end end
        for key,default in pairs(defaults.options) do
            local value=data.options[key]
            if type(value)~=type(default) then return false end
            if key=="theme" then
                if not themes[value] then return false end
            elseif key=="appleBinding" or key=="pearlBinding" then
                if not utility.validCosmeticBinding(value) then return false end
            elseif type(default)=="string" then
                local option=profiles.options[key]
                if not option or not table.find(option.values,value) then return false end
            elseif type(default)=="table" then
                for field in pairs(value) do if not profiles.ranges[field] then return false end end
                for field,range in pairs(profiles.ranges) do
                    local v=value[field]
                    if not number(v,range[1],range[2]) then return false end
                    local index=(v-range[1])/range[3]
                    if math.abs(index-math.round(index))>.0001 then return false end
                end
            end
        end
        if data.options.appleBinding~="" and data.options.appleBinding==data.options.pearlBinding then return false end
        for k,v in pairs(data.positions) do
            if (k~="Launcher" and k~="Elytra" and k~="Wind" and k~="Mace") or type(v)~="table"
                or not number(v.x,0,1) or not number(v.y,0,1) then return false end
        end
        for k in pairs(data.actions) do if not profiles.actions[k] then return false end end
        for k in pairs(profiles.actions) do if type(data.actions[k])~="boolean" then return false end end
        return true
    end
    local function apply(data)
        for k,v in pairs(data.options) do settings[k]=type(v)=="table" and table.clone(v) or v end
        for _,key in ipairs({"weather","shader","sky"}) do
            if not onWorldSettingsChanged(key) then error("Cannot apply "..key,0) end
        end
        applyTheme(settings.theme)
        for k,entry in pairs(profiles.options) do entry.label.Text=tostring(settings[k]) end
        utility.refreshCosmeticBindings()
        utility.updateAspect()
        if not settings.quickMaceEnabled and utility.clearQuickMace then utility.clearQuickMace() end
        utility.quickMaceStatus.Text=settings.quickMaceEnabled and "Tap MACE / press V" or "Disabled"
        for _,refresh in pairs(valueLabels) do refresh() end
        for k,paint in pairs(profiles.switches) do paint(settings[k],false) end
        utility.paintWorldParticles(settings.worldParticles,false)
        utility.worldParticleInfo.Text=settings.worldParticles and "Floating particles / theme color" or "Disabled"
        paintESP(settings.esp,false)
        watermarkOn,hudOn=data.watermark,data.hud
        paintWatermark(watermarkOn,false);paintHud(hudOn,false)
        watermark.Visible=watermarkOn
        clearTarget()
        for _,key in ipairs({"Launcher","Elytra","Wind","Mace"}) do
            local p=data.positions[key]
            savedMobileLayout[key]=p and Vector2.new(p.x,p.y) or nil
            gui:SetAttribute("LucidPosition"..key,savedMobileLayout[key])
        end
        resizeMobile("elytraButtonSize");resizeMobile("windButtonSize");utility.refreshLayout()
        for _,key in ipairs({"aim","trigger","mace","totem","potion","elytra","wind"}) do
            local action=profiles.actions[key]
            if action.read()~=data.actions[key] then
                action.toggle()
                if action.read()~=data.actions[key] then error("Unavailable: "..key,0) end
            end
        end
    end
    local function restore(data)
        if not valid(data) then return false,"Invalid profile or version" end
        if utility.busy or utility.layoutEditing then return false,"Finish current action first" end
        local previous=capture()
        local ok,err=pcall(apply,data)
        if not ok then
            local undone=pcall(apply,previous)
            return false,undone and tostring(err) or "Restore incomplete. Check settings."
        end
        return true
    end
    local function decode(raw)
        if type(raw)~="string" or #raw==0 or #raw>16384 then return nil end
        local ok,v=pcall(http.JSONDecode,http,raw)
        if not ok then return nil end
        -- Fill only the explicitly added settings in older LUCID98 profiles.
        if type(v)=="table" and v.format=="LUCID98" and type(v.options)=="table" then
            for _,key in ipairs({"aimRange","triggerRange","appleSkin","pearlSkin","appleBinding","pearlBinding","practiceBounds","aspectMode","aspectWidth","aspectHeight","quickMaceEnabled","quickMaceMode","elytraMacePrep"}) do
                if v.options[key]==nil then v.options[key]=defaults.options[key] end
            end
        end
        if valid(v) then return v end
    end
    local function encode()
        local data=capture()
        assert(valid(data),"Invalid setting")
        local raw=http:JSONEncode(data)
        assert(decode(raw),"Profile validation failed")
        return raw
    end
    local function filename(i) return "LUCID_98_profile_"..i..".json" end
    local function save(i)
        local raw=encode()
        profiles.cache[i]=raw
        gui:SetAttribute("Lucid98Slot"..i,raw)
        if type(writefile)=="function" and type(readfile)=="function" then
            local ok=pcall(function()
                local path=filename(i)
                local exists,old=pcall(readfile,path)
                if exists and old~=nil and not decode(old) then error("Unknown file") end
                if not exists and type(isfile)=="function" and isfile(path) then error("Cannot read") end
                writefile(path,raw)
                assert(readfile(path)==raw)
            end)
            if ok then return "Saved "..i.." to disk" end
        end
        return "Slot "..i.." saved in session only"
    end
    local function load(i)
        local raw=profiles.cache[i]
        if not raw and type(readfile)=="function" then
            local ok,value=pcall(readfile,filename(i))
            if ok then raw=value end
        end
        if not raw then return false,"Empty or unreadable slot" end
        local ok,err=restore(decode(raw))
        return ok,err or "Loaded "..i
    end
    local function control(text,x,y,width)
        local button=plainButton(page,text,UDim2.fromOffset(x,y),UDim2.fromOffset(width,28))
        button.BackgroundTransparency=.24;button.TextSize=11
        return button
    end
    label(page,"THEME",10,UDim2.fromOffset(3,0),UDim2.fromOffset(120,16),palette.muted,Enum.Font.GothamBold)
    for i,name in ipairs(order) do
        local button=control(name,2+((i-1)%4)*64,19+math.floor((i-1)/4)*32,60)
        button.TextSize=10
        local line=make("Frame",button,{BorderSizePixel=0,Position=UDim2.fromOffset(6,23),Size=UDim2.fromOffset(48,2),
            BackgroundColor3=Color3.new(1,1,1)})
        make("UIGradient",line,{Color=ColorSequence.new(rgb(themes[name][1]),rgb(themes[name][2]))})
        make("UIStroke",button,{Name="BorderMark",ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1,Transparency=.2})
        swatches[name]=button
        button.Activated:Connect(function() applyTheme(name) end)
    end
    local message=label(page,"Choose a slot to save or load",11,UDim2.fromOffset(3,87),UDim2.fromOffset(249,20),palette.muted)
    local selector=control("Slot 1  >",2,112,72)
    local saveBtn=control("Save",78,112,54)
    local loadBtn=control("Load",136,112,54)
    local resetBtn=control("Reset",194,112,60)
    local transfer=make("TextBox",page,{Name="ProfileJSON",PlaceholderText="Paste profile JSON here",Text="",
        ClearTextOnFocus=false,MultiLine=false,TextWrapped=false,TextSize=11,Font=Enum.Font.Code,TextColor3=palette.text,
        Position=UDim2.fromOffset(2,149),Size=UDim2.fromOffset(252,29),TextXAlignment=Enum.TextXAlignment.Left,
        ClipsDescendants=true,BackgroundColor3=palette.surface,BorderSizePixel=0})
    round(transfer,5)
    make("UIPadding",transfer,{PaddingLeft=UDim.new(0,7),PaddingRight=UDim.new(0,7)})
    local exportBtn=control("Export JSON",2,184,124)
    local importBtn=control("Apply JSON",130,184,124)
    local help=label(page,"Save replaces the selected slot. Load and Apply restore all switches. Reset restores defaults without erasing slots. If disk access is unavailable, export before leaving.",11,
        UDim2.fromOffset(4,220),UDim2.fromOffset(246,80),palette.muted)
    help.TextWrapped=true;help.TextTruncate=Enum.TextTruncate.None
    local working=false
    local function bind(btn,run)
        btn.Activated:Connect(function()
            if working then return end
            working=true
            local ok,success,text=pcall(run)
            working=false
            message.TextColor3=ok and success and palette.accent or palette.error
            message.Text=ok and text or "Profile error. Check console."
            if not ok then warn("[LUCID Configs]",success) end
        end)
    end
    bind(selector,function()
        slot=slot%3+1;selector.Text="Slot "..slot.."  >"
        return true,"Selected slot "..slot
    end)
    bind(saveBtn,function() return true,save(slot) end)
    bind(loadBtn,function() return load(slot) end)
    bind(resetBtn,function()
        local ok,err=restore(defaults)
        return ok,err or "Defaults restored"
    end)
    bind(exportBtn,function()
        local raw=encode()
        transfer.Text=raw
        if type(setclipboard)=="function" and pcall(setclipboard,raw) then return true,"Profile copied" end
        transfer:CaptureFocus();transfer.CursorPosition=#raw+1;transfer.SelectionStart=1
        return true,"Copy selected JSON"
    end)
    bind(importBtn,function()
        local ok,err=restore(decode(transfer.Text))
        return ok,err or "Applied. Save to keep it."
    end)
    applyTheme(settings.theme)
end


scopeLabel.Text="READY  9.15"
print("[LUCID 9.15] Core and visuals initialized")
