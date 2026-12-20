-- LUCID | PC + Touch | Community build
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- LUCID | Optional presence relay. Install the same source as a Script in
-- ServerScriptService in a place you control. The server runs only this branch.
-- Only compact, allowlisted cosmetic selections cross the relay.
local function lucidStyle(input)
    if type(input)~="table" then return nil end
    local out={}
    local function choice(k,values)
        if type(input[k])=="string" and table.find(values,input[k]) then out[k]=input[k] end
    end
    choice("pet",{"Cat","Fox","Bunny","Sprout","Robot","Drum","LARP 333"})
    choice("hat",{"Top Hat","Crown","Wizard"})
    choice("tint",{"Violet","Mint","Rose","Ice"})
    choice("wing",{"Classic","Seraph"})
    choice("outfit",{"Сталь","Обсидиан","Фиолетовый страж","Кот-пиццайоло","Лягушка-песто","Пингвин-джелато"})
    choice("size",{"0.7","1","1.3","1.6"})
    choice("travel",{"Fly","Ground"})
    choice("side",{"Left","Right"})
    choice("height",{"Normal","High"})
    choice("motion",{"Still","Flap"})
    if type(input.color)=="string" and #input.color==7 and input.color:match("^#%x%x%x%x%x%x$") then out.color=input.color end
    if type(input.scale)=="number" and input.scale>=.5 and input.scale<=2 then out.scale=input.scale end
    return out
end
if RunService:IsServer() then
    if RS:FindFirstChild("LucidPresenceV2") then return end
    local event=Instance.new("RemoteEvent")
    event.Name="LucidPresenceV2"
    local live,last={},{}
    local function leave(p)
        if not live[p] then return end
        live[p]=nil
        for viewer in pairs(live) do event:FireClient(viewer,p.UserId,false) end
    end
    event.OnServerEvent:Connect(function(p,enabled,style,ids)
        if enabled==false then leave(p);return end
        if enabled~=true or time()-(last[p] or -9)<1 then return end
        last[p]=time()
        local allowed={}
        if type(ids)=="table" then
            for i=1,64 do
                local id=ids[i]
                if not id then break end
                if type(id)=="number" and id>0 and id%1==0 then allowed[id]=true end
            end
        end
        local first=not live[p]
        local data=lucidStyle(style)
        local old=live[p]
        live[p]={at=time(),ids=allowed,data=data}
        for other,rec in pairs(live) do
            if other~=p then
                local mutual=rec.ids[p.UserId] and allowed[other.UserId]
                if first or mutual or (old and old.ids[other.UserId] and rec.ids[p.UserId]) then
                    event:FireClient(other,p.UserId,true,mutual and data or nil)
                    event:FireClient(p,other.UserId,true,mutual and rec.data or nil)
                end
            end
        end
        event:FireClient(p,p.UserId,true)
    end)
    Players.PlayerRemoving:Connect(function(p) leave(p);last[p]=nil end)
    local elapsed=0
    RunService.Heartbeat:Connect(function(dt)
        elapsed=elapsed+dt
        if elapsed<5 then return end
        elapsed=0
        for p,t in pairs(live) do if time()-t.at>35 then leave(p) end end
    end)
    event.Parent=RS
    return
end

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
local savedMobileLayout = {}
local profiles = {cache={}, options={}, switches={}, ranges={}, actions={}}

for _, key in ipairs({"Launcher","Elytra","Wind","Rocket","Air","Aim","Trigger","F5"}) do
    local value = playerGui:GetAttribute("LucidSessionPosition"..key)
    if typeof(value) == "Vector2" then savedMobileLayout[key] = value end
end
for i = 1, 3 do
    local data = playerGui:GetAttribute("LucidSessionSlot"..i)
    if type(data) == "string" and #data <= 16384 then profiles.cache[i] = data end
end
if old then
    for _, key in ipairs({"Launcher","Elytra","Wind","Rocket","Air","Aim","Trigger","F5"}) do
        local value = old:GetAttribute("LucidPosition"..key)
        if typeof(value) == "Vector2" then savedMobileLayout[key] = value end
    end
    for i = 1, 3 do
        local data = old:GetAttribute("Lucid98Slot"..i)
        if type(data) == "string" and #data <= 16384 then profiles.cache[i] = data end
    end
    local unload = old:FindFirstChild("LucidUnload")
    if unload and unload:IsA("BindableFunction") then
        local success, err = pcall(function() unload:Invoke() end)
        if not success then warn("[LUCID Previous Unload]", err) end
    end
    if old.Parent then old:Destroy() end
end

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name = "DummyTriggerPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- One owner for runtime connections, render callbacks, queued work and cleanup.
-- Unload works synchronously even with Deferred signal behavior.
;(function()
    local lifecycle = {
        state = "active", cleanups = {}, connections = {}, renders = {},
        jobs = {}, objects = setmetatable({}, {__mode = "k"}),
    }
    profiles.lifecycle = lifecycle

    local function safe(label, fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then
            warn("[LUCID Unload / "..label.."]", err)
        end
        return ok
    end
    function lifecycle.onUnload(fn)
        if lifecycle.state == "active" then
            table.insert(lifecycle.cleanups, fn)
        else
            safe("late cleanup", fn)
        end
    end
    function lifecycle.connect(signal, fn)
        local conn = signal:Connect(function(...)
            if lifecycle.state == "active" then return fn(...) end
        end)
        if lifecycle.state ~= "active" then
            conn:Disconnect()
        else
            -- Prune detached world/GUI listeners so repeated world changes do not accumulate references.
            for c in pairs(lifecycle.connections) do
                if not c.Connected then lifecycle.connections[c] = nil end
            end
            lifecycle.connections[conn] = true
        end
        return conn
    end
    function lifecycle.bindRender(name, priority, fn)
        if lifecycle.state ~= "active" then return end
        RunService:BindToRenderStep(name, priority, function(...)
            if lifecycle.state == "active" then return fn(...) end
        end)
        lifecycle.renders[name] = true
    end
    function lifecycle.unbindRender(name)
        if not lifecycle.renders[name] then return end
        RunService:UnbindFromRenderStep(name)
        lifecycle.renders[name] = nil
    end
    local function queue(method, fn, ...)
        if lifecycle.state ~= "active" then return end
        local co = coroutine.create(function(...)
            if lifecycle.state == "active" then
                local ok, err = pcall(fn, ...)
                if not ok then warn("[LUCID Task]", err) end
            end
            lifecycle.jobs[coroutine.running()] = nil
        end)
        lifecycle.jobs[co] = true
        method(co, ...)
    end
    function lifecycle.defer(fn, ...) queue(task.defer, fn, ...) end
    function lifecycle.spawn(fn, ...) queue(task.spawn, fn, ...) end

    local function saveSession()
        for _, key in ipairs({"Launcher","Elytra","Wind","Rocket","Air","Aim","Trigger","F5"}) do
            playerGui:SetAttribute("LucidSessionPosition"..key, savedMobileLayout[key])
        end
        for i = 1, 3 do
            playerGui:SetAttribute("LucidSessionSlot"..i, profiles.cache[i])
        end
    end

    function lifecycle.unload(fromDestroy)
        if lifecycle.state ~= "active" then return lifecycle.state == "unloaded" end
        lifecycle.state = "unloading"
        safe("keep saved profiles", saveSession)

        -- Stop callbacks before restoring altered game state.
        for conn in pairs(lifecycle.connections) do
            safe("disconnect", function() conn:Disconnect() end)
        end
        table.clear(lifecycle.connections)
        for name in pairs(lifecycle.renders) do
            safe("render step", lifecycle.unbindRender, name)
        end
        table.clear(lifecycle.renders)
        local running = coroutine.running()
        for co in pairs(lifecycle.jobs) do
            if co ~= running and coroutine.status(co) ~= "dead" then
                safe("cancel task", task.cancel, co)
            end
        end
        table.clear(lifecycle.jobs)

        -- Each subsystem restores its own state; failures cannot stop the remaining cleanups.
        for i = #lifecycle.cleanups, 1, -1 do
            safe("cleanup "..i, lifecycle.cleanups[i])
        end
        table.clear(lifecycle.cleanups)
        -- Fallback for external objects created before a subsystem completed initialization.
        for object in pairs(lifecycle.objects) do
            safe("remove object", function() object:Destroy() end)
        end
        table.clear(lifecycle.objects)
        lifecycle.state = "unloaded"
        if not fromDestroy then safe("remove GUI", function() gui:Destroy() end) end
        print("[LUCID] Unloaded. You can run the script again.")
        return true
    end

    local invoke = Instance.new("BindableFunction")
    invoke.Name = "LucidUnload"
    invoke.OnInvoke = function() return lifecycle.unload(false) end
    invoke.Parent = gui
    gui.Destroying:Connect(function() lifecycle.unload(true) end)
end)()

local palette = {
    glass=Color3.fromRGB(15,15,16),surface=Color3.fromRGB(29,29,30),line=Color3.fromRGB(80,80,82),
    text=Color3.fromRGB(243,243,243),muted=Color3.fromRGB(151,151,154),accent=Color3.fromRGB(232,232,232),
    accentDark=Color3.fromRGB(53,53,55),error=Color3.fromRGB(235,117,117),
}
profiles.hudPalette=table.clone(palette)
local function make(class, parent, props)
    if profiles.lifecycle.state ~= "active" then error("[LUCID] Script unloaded", 0) end
    local object = Instance.new(class)
    if parent == nil or parent == workspace or parent == Lighting or (parent and parent:IsA("Camera")) then
        profiles.lifecycle.objects[object] = true
    end
    for k, v in pairs(props or {}) do object[k] = v end
    object.Parent = parent
    return object
end
local function round(parent, radius)
    return make("UICorner",parent,{CornerRadius=UDim.new(0,math.min(radius or 8,15))})
end
local function glass(parent, radius, transparency)
    parent.BackgroundColor3 = palette.glass
    parent.BackgroundTransparency=math.min(.10,transparency or .04)
    parent.BorderSizePixel = 0
    round(parent, radius)
    make("UIStroke",parent,{Color=palette.line,Transparency=.48,Thickness=1})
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
    round(b,8)
    return b
end
local function hairline(parent, pos, dimensions)
    return make("Frame", parent, {
        Position = pos, Size = dimensions, BackgroundColor3 = palette.line,
        BackgroundTransparency = 0.8, BorderSizePixel = 0,
    })
end

-- Shared GUI-only motion controller. Latest target wins; repeated paints do
-- not create additional tweens. All outstanding tweens stop on Unload.
;(function()
    local motion={tracks=setmetatable({}, {__mode="k"}),baseScale=1,menuEpoch=0,activeTab=nil}
    profiles.motion=motion
    function motion.tween(obj,channel,goal,seconds,style)
        local byObject=motion.tracks[obj]
        if not byObject then byObject={};motion.tracks[obj]=byObject end
        local old=byObject[channel]
        if old then
            local same=true
            for key,value in pairs(goal) do if old.goal[key]~=value then same=false;break end end
            if same then for key in pairs(old.goal) do if goal[key]==nil then same=false;break end end end
            if same then return old.tween end
            if old.tween then old.tween:Cancel() end
        end
        local entry={goal=goal};byObject[channel]=entry
        if seconds<=0 or not gui.Parent then for key,value in pairs(goal) do obj[key]=value end;return nil end
        local tween=TweenService:Create(obj,TweenInfo.new(seconds,style or Enum.EasingStyle.Quint,Enum.EasingDirection.Out),goal)
        entry.tween=tween;tween:Play();return tween
    end
    function motion.clear(obj,channel)
        local entries=motion.tracks[obj]
        local entry=entries and entries[channel]
        if entry then if entry.tween then entry.tween:Cancel() end;entries[channel]=nil end
    end
    function motion.finishColors()
        for object,entries in pairs(motion.tracks) do
            for channel,entry in pairs(entries) do
                if entry.goal.BackgroundColor3 or entry.goal.TextColor3 or entry.goal.Color then
                    if entry.tween then entry.tween:Cancel() end
                    for key,value in pairs(entry.goal) do object[key]=value end
                    entries[channel]=nil
                end
            end
        end
    end
    function motion.after(seconds,callback)
        profiles.lifecycle.spawn(function() task.wait(seconds);if profiles.lifecycle.state=="active" then callback() end end)
    end
    function motion.hover(button)
        if button:FindFirstChild("LucidHover") then return end
        local edge=make("UIStroke",button,{Name="LucidHover",ApplyStrokeMode=Enum.ApplyStrokeMode.Border,
            Color=palette.accent,Thickness=1,Transparency=1})
        local over=false
        local function set(value)
            edge.Color=(profiles.menuFrame and button:IsDescendantOf(profiles.menuFrame) and palette or profiles.hudPalette).accent
            motion.tween(edge,"hover",{Transparency=value},.13,Enum.EasingStyle.Quad)
        end
        profiles.lifecycle.connect(button.MouseEnter,function() over=true;set(.53) end)
        profiles.lifecycle.connect(button.MouseLeave,function() over=false;set(1) end)
        profiles.lifecycle.connect(button.MouseButton1Down,function() set(.14) end)
        profiles.lifecycle.connect(button.MouseButton1Up,function() set(over and .53 or 1) end)
    end
    profiles.lifecycle.onUnload(function()
        for _,entries in pairs(motion.tracks) do for _,entry in pairs(entries) do if entry.tween then entry.tween:Cancel() end end end
        table.clear(motion.tracks)
    end)
end)()

local root = make("Frame", gui, {
    ZIndex = 2,
    Size = UDim2.fromScale(1,1), BackgroundTransparency = 1,
    BorderSizePixel = 0, Active = false,
})
local launcher = plainButton(root, "", UDim2.new(1,-12,0,13), UDim2.fromOffset(27,27))
launcher.AnchorPoint = Vector2.new(1,0)
glass(launcher,9,.04)
local launcherScale = make("UIScale", launcher, {Scale = 1})
local launchIcon = label(launcher, "x", 15, UDim2.fromOffset(0,0),
    UDim2.fromScale(1,1), palette.accent, Enum.Font.GothamBold)
launchIcon.TextXAlignment = Enum.TextXAlignment.Center

-- Watermark: contrast wordmark + independent telemetry tile.
local watermark=make("Frame",root,{Name="LucidRibbon",AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,9),
    Size=UDim2.fromOffset(155,28),BorderSizePixel=0,BackgroundTransparency=1,ClipsDescendants=true})
local watermarkScale=make("UIScale",watermark,{Scale=1})
local markText=label(watermark,"—",13,UDim2.fromOffset(34,0),UDim2.fromOffset(40,28),palette.text,Enum.Font.Code)
markText.TextXAlignment=Enum.TextXAlignment.Right
;(function()
    local badge={};profiles.badge=badge
    badge.first=make("Frame",watermark,{Name="Wordmark",Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(70,28),
        BackgroundColor3=palette.accent,BorderSizePixel=0});round(badge.first,9)
    badge.word=label(badge.first,"lucid.",17,UDim2.fromOffset(3,0),UDim2.new(1,-6,1,0),palette.glass,Enum.Font.GothamBlack)
    badge.word.TextXAlignment=Enum.TextXAlignment.Center
    badge.second=make("Frame",watermark,{Name="Telemetry",Position=UDim2.fromOffset(75,0),Size=UDim2.fromOffset(80,28),
        BackgroundColor3=palette.glass,BackgroundTransparency=.04,BorderSizePixel=0});round(badge.second,9)
    badge.edge=make("UIStroke",badge.second,{Thickness=1,Transparency=.43,Color=palette.line})
    badge.metricLabel=label(badge.second,"FPS",9,UDim2.fromOffset(7,0),UDim2.fromOffset(27,28),palette.muted,Enum.Font.GothamMedium)
    markText.Parent=badge.second
    function badge.update(mode,fps,ping)
        local compact=mode=="Logo only"
        local both=mode=="FPS + Ping"
        badge.second.Visible=not compact;markText.Visible=not compact
        local width=compact and 70 or both and 223 or 155
        profiles.motion.tween(watermark,"ribbon",{Size=UDim2.fromOffset(width,28)},.18)
        badge.second.Size=UDim2.fromOffset(both and 148 or 80,28)
        badge.metricLabel.Size=UDim2.fromOffset(both and 53 or 27,28)
        markText.Position=UDim2.fromOffset(both and 63 or 34,0)
        markText.Size=UDim2.fromOffset(both and 78 or 40,28)
        if not compact then
            local fpsText=tostring(math.floor(math.max(0,fps)+.5))
            local pingText=ping and tostring(math.floor(math.max(0,ping)+.5)) or "--"
            local metric=both and "FPS / MS" or mode=="Ping" and "MS" or mode=="Clock" and "TIME" or "FPS"
            local value=both and (fpsText.." / "..pingText) or mode=="Ping" and pingText or mode=="Clock" and os.date("%H:%M") or fpsText
            if badge.metricLabel.Text~=metric then badge.metricLabel.Text=metric end
            if markText.Text~=value then markText.Text=value end
        end
    end
end)()

local WINDOW_W, WINDOW_H = 746, 452
local frame=make("CanvasGroup",root,{Name="LucidMinimal",AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.48),
    Size=UDim2.fromOffset(WINDOW_W,WINDOW_H),ZIndex=5,GroupTransparency=0,ClipsDescendants=true})
profiles.menuFrame=frame
glass(frame,14,.02)
;(function()
    local stroke=frame:FindFirstChildOfClass("UIStroke")
    if stroke then stroke.Transparency=.20;stroke.Thickness=1 end
    hairline(frame,UDim2.fromOffset(0,51),UDim2.new(1,0,0,1))
    hairline(frame,UDim2.fromOffset(0,92),UDim2.new(1,0,0,1))
    profiles.motion.pageTitle=label(frame,"Combat modules",13,UDim2.fromOffset(16,101),UDim2.fromOffset(303,25),palette.muted,Enum.Font.GothamMedium)
    profiles.motion.inspectors={}
end)()
local panelScale=make("UIScale",frame,{Scale=1})
;(function()
    local mark=make("Frame",frame,{Name="Emblem",Position=UDim2.fromOffset(18,14),Size=UDim2.fromOffset(23,23),
        BackgroundColor3=palette.accent,BorderSizePixel=0,Rotation=45})
    round(mark,6)
    local cut=make("Frame",mark,{Position=UDim2.fromOffset(5,5),Size=UDim2.fromOffset(13,13),
        BackgroundColor3=palette.glass,BorderSizePixel=0})
    round(cut,4)
    label(frame,"lucid.",22,UDim2.fromOffset(54,6),UDim2.fromOffset(74,38),palette.text,Enum.Font.GothamBlack)
end)()
local scopeLabel=label(frame,"LOADING",11,UDim2.new(1,-204,0,13),UDim2.fromOffset(150,25),palette.muted,Enum.Font.Code)
scopeLabel.TextXAlignment=Enum.TextXAlignment.Right
local close=plainButton(frame,"×",UDim2.new(1,-41,0,10),UDim2.fromOffset(28,30))
close.TextSize=21;close.TextColor3=palette.muted;close.BackgroundTransparency=1
profiles.motion.hover(close)
local combatTab=plainButton(frame,"Combat",UDim2.fromOffset(12,54),UDim2.fromOffset(108,35))
local visualTab=plainButton(frame,"Visuals",UDim2.fromOffset(124,54),UDim2.fromOffset(108,35))
local vmTab=plainButton(frame,"ViewModel",UDim2.fromOffset(236,54),UDim2.fromOffset(108,35))
;(function()
    for _,tab in ipairs({combatTab,visualTab,vmTab}) do
        tab.TextSize=13;tab.TextXAlignment=Enum.TextXAlignment.Center;profiles.motion.hover(tab)
    end
end)()
local combatMark=make("Frame",combatTab,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,0),
    Size=UDim2.new(1,-16,0,2),BorderSizePixel=0,BackgroundColor3=palette.accent})
local visualMark=combatMark:Clone();visualMark.Parent=visualTab
local vmMark=combatMark:Clone();vmMark.Parent=vmTab
local combatPage=make("ScrollingFrame",frame,{Name="CombatPage",BackgroundTransparency=1,BorderSizePixel=0,
    Position=UDim2.fromOffset(15,132),Size=UDim2.fromOffset(310,305),CanvasSize=UDim2.fromOffset(0,355),
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y})
local visualPage=make("ScrollingFrame",frame,{Name="VisualPage",BackgroundTransparency=1,BorderSizePixel=0,
    Position=UDim2.fromOffset(15,132),Size=UDim2.fromOffset(310,305),CanvasSize=UDim2.fromOffset(0,638),Visible=false,
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y})
local vmPage=make("ScrollingFrame",frame,{Name="ViewModelPage",BackgroundTransparency=1,BorderSizePixel=0,
    Position=UDim2.fromOffset(15,132),Size=UDim2.fromOffset(310,305),CanvasSize=UDim2.fromOffset(0,458),Visible=false,
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y})

profiles.cosPage=visualPage:Clone()
profiles.cosPage.Name="CosmeticsPage"
profiles.cosPage.Parent=frame
profiles.cosTab=plainButton(frame,"Косметика",UDim2.fromOffset(302,54),UDim2.fromOffset(119,35))
profiles.cosTab.TextSize=13
profiles.cosTab.TextXAlignment=Enum.TextXAlignment.Center
profiles.motion.hover(profiles.cosTab)
profiles.cosMark=combatMark:Clone();profiles.cosMark.Parent=profiles.cosTab
combatTab.Size=UDim2.fromOffset(84,35)
visualTab.Position=UDim2.fromOffset(99,54);visualTab.Size=UDim2.fromOffset(84,35)
vmTab.Position=UDim2.fromOffset(186,54);vmTab.Size=UDim2.fromOffset(113,35)
-- Keyboard bindings share the existing switch callbacks and painted state.
profiles.binds = {rows = {}, names = {}, order = {}, shortcuts = {}, pending = nil, dirty = true}
function profiles.binds.connect(row, callback)
    local entry = profiles.binds.rows[row]
    if entry then entry.callback = callback end
    return profiles.lifecycle.connect(row.Activated, callback)
end

function profiles.binds.caption(entry)
    if not entry.button then return end
    local pending=profiles.binds.pending==entry
    entry.button.Text=pending and "..." or "BD"
    profiles.motion.tween(entry.button,"binding",{TextColor3=pending and palette.text or entry.key and palette.accent or palette.muted,
        BackgroundColor3=pending and palette.accentDark or palette.surface,BackgroundTransparency=pending and .06 or .28},.14)
    if entry.keyLabel then
        entry.keyLabel.Text = profiles.binds.pending == entry and "Press key" or (entry.key and entry.key.Name or "")
    end
end

function profiles.binds.cancel()
    local previous = profiles.binds.pending
    profiles.binds.pending = nil
    if previous then profiles.binds.caption(previous) end
end

function profiles.binds.attach(row, shell, expand)
    local entry = profiles.binds.rows[row]
    if not entry then return end
    -- Keep the switch clickable; reserve independent hit areas on the right.
    row.Size=UDim2.new(1,-82,0,45)
    expand.Position=UDim2.new(1,-70,0,13)
    expand.Size=UDim2.fromOffset(25,26)
    entry.button=plainButton(shell,"BD",UDim2.new(1,-39,0,7),UDim2.fromOffset(33,24))
    entry.button.Name = "Bind"
    entry.button.TextSize = 11
    entry.button.BackgroundTransparency = .30
    entry.keyLabel=label(shell,"",9,UDim2.new(1,-43,0,32),UDim2.fromOffset(40,15),palette.muted,Enum.Font.Code)
    profiles.motion.hover(entry.button)
    entry.keyLabel.TextXAlignment = Enum.TextXAlignment.Center
    profiles.lifecycle.connect(entry.button.Activated, function()
        local same = profiles.binds.pending == entry
        profiles.binds.cancel()
        if not same then
            profiles.binds.pending = entry
            profiles.binds.caption(entry)
        end
    end)
    profiles.binds.caption(entry)
end

-- Each entry owns its own binding. A single key may be shared by any
-- number of independent entries, including action shortcuts and the menu.
function profiles.binds.assign(entry,key)
    entry.key = key
    if entry.writeKey then entry.writeKey(key) end
    profiles.binds.caption(entry)
    profiles.binds.dirty = true
end
function profiles.binds.syncShortcuts()
    for _,entry in ipairs(profiles.binds.order) do
        if entry.settingKey then
            entry.key = profiles.binds.keyFromName(entry.readKey())
            profiles.binds.caption(entry)
        end
    end
    profiles.binds.dirty = true
end

function profiles.binds.keyFromName(name)
    if type(name) ~= "string" or #name > 64 then return nil end
    local ok, key = pcall(function() return Enum.KeyCode[name] end)
    if not ok or not key or key == Enum.KeyCode.Unknown or key == Enum.KeyCode.Escape
        or key == Enum.KeyCode.Backspace or key == Enum.KeyCode.Delete then return nil end
    -- Accept keyboard keys only; exclude gamepads, mouse and touch codes.
    if name:match("^Button") or name:match("^DPad") or name:match("^Thumbstick") then return nil end
    return key
end

function profiles.binds.capture()
    local result = {}
    for _, entry in ipairs(profiles.binds.order) do
        if not entry.settingKey and entry.key then result[entry.name] = entry.key.Name end
    end
    return result
end

function profiles.binds.valid(data)
    if data == nil then return true end -- backwards-compatible old profiles
    if type(data) ~= "table" then return false end
    for name, key in pairs(data) do
        if not profiles.binds.names[name] or not profiles.binds.keyFromName(key) then return false end
    end
    return true
end

function profiles.binds.apply(data)
    profiles.binds.cancel()
    for _, entry in ipairs(profiles.binds.order) do
        if not entry.settingKey then
            entry.key = data and profiles.binds.keyFromName(data[entry.name]) or nil
            profiles.binds.caption(entry)
        end
    end
    profiles.binds.dirty = true
end

local function createSwitch(parent, rowName, detail, y, height)
    local row = make("TextButton", parent, {
        Name = "Function:"..rowName, Text = "", AutoButtonColor = false, Active = true,
        BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(0,y), Size = UDim2.new(1,0,0,height),
    })
    label(row,rowName,14,UDim2.fromOffset(1,0),
        detail=="" and UDim2.new(1,-53,1,0) or UDim2.new(1,-53,0,24),
        palette.text, Enum.Font.GothamMedium)
    local info=label(row,detail,10,UDim2.fromOffset(1,25),UDim2.new(1,-53,0,16),palette.muted)
    info.Visible = detail ~= ""
    local track = make("Frame", row, {
        AnchorPoint = Vector2.new(1,0.5), Position = UDim2.new(1,-2,0.5,0),
        Size=UDim2.fromOffset(38,21),BackgroundColor3=palette.glass,BorderSizePixel=0,
    })
    round(track,11)
    make("UIStroke",track,{Color=palette.line,Transparency=.25,Thickness=1})
    local knob=make("Frame",track,{
        Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(15,15),
        BackgroundColor3 = palette.muted, BorderSizePixel = 0,
    })
    round(knob,8)
    local entry = {name = rowName, on = false}
    profiles.binds.rows[row] = entry
    profiles.binds.names[rowName] = entry
    table.insert(profiles.binds.order, entry)
    local function paint(on, fault)
        local active = on == true and not fault
        if entry.on ~= active then
            entry.on = active
            profiles.binds.dirty = true
        end
        profiles.motion.tween(track,"switch",{BackgroundColor3=fault and palette.error or (active and palette.accentDark or palette.glass)},.16)
        profiles.motion.tween(knob,"switch",{BackgroundColor3=fault and palette.error or (active and palette.accent or palette.muted),
            BackgroundTransparency=(active or fault) and 0 or .10,Position=UDim2.fromOffset(active and 20 or 3,3),
            Size=UDim2.fromOffset(15,15)},.19,Enum.EasingStyle.Quint)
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
utility.auraButton, utility.auraStatus, utility.paintAura = createSwitch(combatPage,"Kill Aura","Disabled",1380,40)
utility.maceButton, utility.maceStatus, utility.paintMace = createSwitch(combatPage, "Auto Mace", "Disabled", 90, 40)
hairline(combatPage, UDim2.fromOffset(2,132), UDim2.new(1,-4,0,1))
utility.totemButton, utility.totemStatus, utility.paintTotem = createSwitch(combatPage, "Auto Totem", "Disabled", 134, 40)
hairline(combatPage, UDim2.fromOffset(2,176), UDim2.new(1,-4,0,1))
utility.potionButton, utility.potionStatus, utility.paintPotion = createSwitch(combatPage, "Auto Potion", "Disabled", 178, 40)
hairline(combatPage, UDim2.fromOffset(2,220), UDim2.new(1,-4,0,1))
utility.elytraButton, utility.elytraStatus, utility.paintElytra = createSwitch(combatPage, "Elytra Swap", "Disabled", 222, 42)
utility.elytraEnabled = false
utility.mobileElytra = plainButton(root, "ELYTRA", UDim2.fromScale(0.79,0.43), UDim2.fromOffset(62,46))
utility.mobileElytra.AnchorPoint = Vector2.new(0.5,0.5)
utility.mobileElytra.Visible = false
utility.mobileElytra.ZIndex = 4
glass(utility.mobileElytra,10,.04)
utility.mobileElytra.Font=Enum.Font.Code;utility.mobileElytra.TextSize=12
utility.elytraHint = label(utility.mobileElytra, "", 9, UDim2.new(0.5,-80,1,5), UDim2.fromOffset(160,20), palette.text, Enum.Font.GothamMedium)
utility.elytraHint.TextXAlignment = Enum.TextXAlignment.Center
utility.elytraHint.TextStrokeTransparency = 0.3
utility.elytraHint.ZIndex = 4
utility.elytraHint.Visible = false
utility.mobileRocket = plainButton(root, "FIREWORK", UDim2.fromScale(.66,.43), UDim2.fromOffset(76,43))
utility.mobileRocket.AnchorPoint = Vector2.new(.5,.5)
utility.mobileRocket.Visible = false
utility.mobileRocket.ZIndex = 4
glass(utility.mobileRocket,10,.04)
utility.mobileRocket.Font=Enum.Font.Code;utility.mobileRocket.TextSize=12
utility.rocketHint = label(utility.mobileRocket, "", 10, UDim2.new(.5,-90,1,3), UDim2.fromOffset(180,26), palette.text, Enum.Font.GothamMedium)
utility.rocketHint.TextXAlignment = Enum.TextXAlignment.Center
utility.rocketHint.TextWrapped = true
utility.rocketHint.TextStrokeTransparency = .3
utility.rocketHint.Visible = false
utility.rocketHint.ZIndex = 4
utility.rocketBindButton = plainButton(combatPage, "Bind held firework", UDim2.fromOffset(0,670), UDim2.new(1,-5,0,30))
utility.rocketBindButton.Name = "Option:Bind held firework"
utility.rocketBindButton.BackgroundTransparency = .24
utility.windButton, utility.windStatus, utility.paintWind = createSwitch(combatPage, "Wind Charge", "Disabled", 266, 42)
utility.windEnabled = false
utility.mobileWind = plainButton(root, "WIND", UDim2.fromScale(0.79,0.31), UDim2.fromOffset(62,46))
utility.mobileWind.AnchorPoint = Vector2.new(0.5,0.5)
utility.mobileWind.Visible = false
utility.mobileWind.ZIndex = 4
glass(utility.mobileWind,10,.04)
utility.mobileWind.Font=Enum.Font.Code;utility.mobileWind.TextSize=12
utility.windHint = label(utility.mobileWind, "", 9, UDim2.new(0.5,-85,1,5), UDim2.fromOffset(170,20), palette.text, Enum.Font.GothamMedium)
utility.windHint.TextXAlignment = Enum.TextXAlignment.Center
utility.windHint.TextStrokeTransparency = 0.3
utility.windHint.ZIndex = 4
utility.windHint.Visible = false
utility.airButton, utility.airStatus, utility.paintAir = createSwitch(combatPage, "AirStuck", "Disabled", 312, 40)
utility.mobileAir = plainButton(root, "AIR", UDim2.fromScale(.19,.32), UDim2.fromOffset(76,43))
utility.mobileAir.AnchorPoint = Vector2.new(.5,.5)
utility.mobileAir.Visible = false
utility.mobileAir.ZIndex = 4
glass(utility.mobileAir,10,.04)
utility.mobileAir.Font=Enum.Font.Code;utility.mobileAir.TextSize=12
utility.airHint = label(utility.mobileAir, "", 10, UDim2.new(.5,-90,1,3), UDim2.fromOffset(180,26), palette.text, Enum.Font.GothamMedium)
utility.airHint.TextXAlignment = Enum.TextXAlignment.Center
utility.airHint.TextWrapped = true
utility.airHint.TextStrokeTransparency = .25
utility.airHint.ZIndex = 4
utility.checkButton, utility.checkStatus, utility.paintCheck = createSwitch(combatPage, "Combat Check", "Show live status", 356, 40)
utility.comboButton, utility.comboStatus, utility.paintCombo = createSwitch(combatPage, "Pearl + Wind", "Disabled", 710, 40)
utility.pearlThrowButton, utility.pearlThrowStatus, utility.paintPearlThrow = createSwitch(combatPage, "Pearl Throw", "Disabled", 840, 40)
utility.layoutButton = plainButton(combatPage, "Move screen buttons", UDim2.fromOffset(0,313), UDim2.new(1,-5,0,33))
utility.layoutButton.Name = "Option:Move screen buttons"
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

-- === SETTINGS ===
local settings = {
    theme = "Iris", hudTheme = "Iris", guiBackground = "Auto", guiAccent = "Auto", hudBackground = "Auto", hudAccent = "Auto", targetSize = "Normal", fpsBoost = false, performanceLevel = "Balanced", reduceGraphics = "On", friendMarksEnabled = true,
    hitEffects = false, killEffects = false, hitStyle = "Starburst", killStyle = "Ascension", impactColor = "Theme", impactDensity = "Normal",
    butterflies = false, wingColor = "Iris", swarmSize = "Normal",
    footprints = false, printColor = "Cyan", printLife = "Normal",
    constellations = false, starColor = "White", starLines = "Fine",
    weatherLevel = "Normal", rainPuddles = "Auto", wetShine = "Silk",
    weather = "Off", shader = "Natural", sky = "Default", swing = "Classic",

    appleBinding = "", pearlBinding = "", practiceBounds = false, nameTagSize = "Compact",
    worldFog = "Off", fogColor = "Mist", waterStyle = "Off", ambientGlow = "Off", glowIntensity = "Soft",
    blockOutline = false, outlineColor = "Theme", outlineStyle = "Pulse", outlineWidth = "Normal",
    auroraSky = "Off", auroraIntensity = "Soft", wetGround = false, wetDensity = "Normal",
    worldPalette = "Off", paletteStrength = "Soft", jumpDensity = "Normal",
    placeDuration = "Normal", scanColor = "Theme", targetStyle = "Silk", targetSpeed = "Normal", dummyColor = "Theme", watermarkStyle = "FPS + Ping", hudSize = "Normal",
    elytraButtonSize = "Normal", elytraUseKey = "Off", fireworkUseKey = "Off", fireworkItemId = "", windButtonSize = "Normal",
    menuUseKey = "RightShift", airUseKey = "Off", windUseKey = "Off",
    keyBindPosition = "Top right", keyBindSize = "Normal",
    comboEnabled = false, comboMace = false, comboDelay = "0.10", comboAngle = "89", pearlThrowEnabled = false,
    aimRange = "3", triggerRange = "3", auraRange="3", auraAutoJump="On", auraReturnView="On", auraCameraMode="Fixed",
    aspectMode = "Native", aspectWidth = "16", aspectHeight = "9",
    elytraMacePrep = "Off",
    esp = false, worldParticles = true, worldParticleDensity = "Normal", jumpParticles = false, dummyESP = false, dummyNames = false, placeEffect = true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
-- Additional visual settings share the existing profile and input system.
profiles.extraVisuals={
    arcOn=false,arcMode="Оба",arcSpeed="30",arcGravity="12",noRenderFire=false,shareWear="Off",
    aimFeel="Normal",shieldMode="Off",petMode="Ground",
    lastHitOn=false,lastHitMode="Удержание",lastHitSeconds="2",noSlowOn=false,
    noSlowWeb="Вкл",noSlowFood="Вкл",autoToolOn=false,toolReturn="Вкл",toolBag="Вкл",
    phoneControls="Авто",phoneDistance="3",
    outfitOn=false,outfitStyle="Фиолетовый страж",outfitMotion="On",
    petOn=false,hatOn=false,petKind="Cat",petSize="1",petSide="Left",hatKind="Crown",hatHeight="Normal",wearTint="Violet",presenceMode="Server",
    windMode="Jump",windDelay="40",season="None",seasonStrength="70%",skyLight="0",skyHour="12",skyMinute="00",
    aspectStrength="100%",wingHideElytra="On",
    wingGuard="On",wingGap="Armor",wingsOn=false,wingDesign="Seraph",wingRate=1,wingTint="#AA89FF",wingScale=1,wingMotion="Flap",
    leftHandGlow=1.3,rightHandGlow=1.3,
    customFog=false, customFogColor="#B7B7F9", customFogDensity=50, customFogDistance=300,
    leftHandOn=false, leftHandColor="#84DCFF", leftHandMaterial="Smooth",
    leftHandAlpha=0, leftHandRainbow="Off", leftHandSpeed=1,
    rightHandOn=false, rightHandColor="#B7A1FF", rightHandMaterial="Smooth",
    rightHandAlpha=0, rightHandRainbow="Off", rightHandSpeed=1,
}
profiles.boostOptions={
    {"outfitOn","Keep Outfit","On"},
    {"petOn","Keep Pet","On"},{"hatOn","Keep Hat","On"},
    {"aspect","Keep Aspect Ratio","On"},
    {"wingsOn","Keep Wings","On"},
    {"leftHandOn","Keep Left Hand","On"},
    {"rightHandOn","Keep Right Hand","On"},
    {"arcOn","Keep Pearl path","On"},{"noRenderFire","Keep NoRender","On"},
    {"customFog","Keep Custom Fog","On"},
    {"worldFog","Keep World Fog","Off"},
    {"weather","Keep Atmosphere","Off"},
    {"shader","Keep Shaders","Off"},
    {"sky","Keep Sky","Off"},
    {"worldParticles","Keep World Particles","Off"},
    {"jumpParticles","Keep Jump particles","Off"},
    {"placeEffect","Keep Place Effect","Off"},
    {"waterStyle","Keep Water Style","Off"},
    {"ambientGlow","Keep Ambient Glow","Off"},
    {"blockOutline","Keep Block Outline","Off"},
    {"auroraSky","Keep Aurora Sky","Off"},
    {"worldPalette","Keep World Palette","Off"},
    {"hitEffects","Keep Hit Effects","Off"},
    {"killEffects","Keep Kill Effects","Off"},
    {"blur","Keep Menu blur","Off"},
 }
for _,spec in ipairs(profiles.boostOptions) do profiles.extraVisuals["keep_"..spec[1]]=spec[3] end
for key,value in pairs(profiles.extraVisuals) do settings[key]=value end
profiles.defaults = table.clone(settings)
profiles.defaults.Main = table.clone(settings.Main)
profiles.defaults.Offhand = table.clone(settings.Offhand)

-- FPS Boost owns only LUCID visuals. Never change the game's native
-- shadows, post processing, graphics quality, simulation or input timing.
;(function()
    local perf={visuals={},pending={},wasBoost=nil,appliedBoost=nil}
    profiles.performance=perf
    function perf.paused(key)
        if not settings.fpsBoost then return false end
        if key=="impacts" then return settings.keep_hitEffects~="On" and settings.keep_killEffects~="On" end
        return settings["keep_"..key]~="On"
    end
    function perf.maximum()
        return settings.fpsBoost and settings.performanceLevel=="Maximum"
    end
    function perf.interval(normal,balanced,maximum)
        if not settings.fpsBoost then return normal end
        return perf.maximum() and maximum or balanced
    end
    function perf.pauseTargetEffects()
        return settings.fpsBoost and settings.reduceGraphics=="On"
    end
    function perf.text(object,value)
        if object.Text~=value then object.Text=value end
    end
    -- Every visual module receives one cleanup on entering Boost. A late
    -- registration receives its own cleanup, not a second cleanup of others.
    function perf.visual(key,fn)
        local record={Connected=true,callback=fn,key=key}
        function record:Disconnect()
            self.Connected=false
            perf.visuals[self]=nil
            perf.pending[self]=nil
        end
        perf.visuals[record]=true
        perf.dirty=true
        return record
    end
    local function run(record,dt)
        if not record.Connected then return end
        local ok,err=pcall(record.callback,dt)
        if not ok then
            record:Disconnect()
            warn("[LUCID visual scheduler]",err)
        end
    end
    local pump=profiles.lifecycle.connect(RunService.RenderStepped,function(dt)
        local boost=settings.fpsBoost
        if boost~=perf.wasBoost or perf.dirty then
            perf.wasBoost=boost
            perf.dirty=false
            for record in pairs(perf.visuals) do
                local pause=perf.paused(record.key)
                if pause and not record.paused then perf.pending[record]=true end
                if not pause then perf.pending[record]=nil end
                record.paused=pause
            end
        end
        for i=1,2 do
            local record=next(perf.pending)
            if not record then break end
            perf.pending[record]=nil
            run(record,dt)
        end
        for record in pairs(perf.visuals) do
            if not record.paused then run(record,dt) end
        end
    end)
    profiles.lifecycle.onUnload(function()
        pump:Disconnect()
        for record in pairs(perf.visuals) do record.Connected=false end
        table.clear(perf.visuals)
        table.clear(perf.pending)
    end)
end)()

-- Friend marks are local to this client and use stable Roblox player IDs.
;(function()
    local friends = {ids = {}, limit = 64}
    profiles.friendMarks = friends
    function friends.validId(id)
        return type(id) == "number" and id == id and id > 0 and id <= 9007199254740991 and id % 1 == 0
    end
    function friends.capture()
        local result = {}
        for id in pairs(friends.ids) do result[#result+1] = id end
        table.sort(result)
        return result
    end
    function friends.valid(ids)
        if ids == nil then return true end -- old profiles do not contain a friends list
        if type(ids) ~= "table" or #ids > friends.limit then return false end
        local seen, count = {}, 0
        for index,id in pairs(ids) do
            if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #ids
                or not friends.validId(id) or seen[id] then return false end
            seen[id] = true; count = count + 1
        end
        return count == #ids
    end
    local function changed()
        local saved = friends.capture()
        playerGui:SetAttribute("LucidSessionFriendIds", table.concat(saved,","))
        if friends.onChanged then friends.onChanged() end
    end
    function friends.apply(ids)
        if not friends.valid(ids) then return false end
        table.clear(friends.ids)
        for _,id in ipairs(ids or {}) do friends.ids[id] = true end
        changed()
        return true
    end
    function friends.toggle(id)
        if not friends.validId(id) then return nil,"Invalid player" end
        if friends.ids[id] then
            friends.ids[id] = nil
            changed()
            return false
        end
        if #friends.capture() >= friends.limit then return nil,"Friend list full" end
        friends.ids[id] = true
        changed()
        return true
    end
    local raw = playerGui:GetAttribute("LucidSessionFriendIds")
    local saved = {}
    if type(raw) == "string" and #raw <= 2048 then
        for token in raw:gmatch("[^,]+") do saved[#saved+1] = tonumber(token) or 0 end
    end
    if friends.valid(saved) then friends.apply(saved) end
end)()

function utility.shortcutRow(parent,name,settingKey,y,hudName,activeWhen)
    local registry = profiles.binds
    local row = make("Frame",parent,{Name="Option:"..name,Position=UDim2.fromOffset(2,y),
        Size=UDim2.new(1,-5,0,30),BackgroundTransparency=1,BorderSizePixel=0})
    label(row,name,12,UDim2.fromOffset(2,0),UDim2.new(1,-132,1,0),palette.text,Enum.Font.GothamMedium)
    local entry = {name=hudName or name,settingKey=settingKey,on=false,activeWhen=activeWhen}
    entry.readKey = function() return settings[settingKey] end
    entry.writeKey = function(key) settings[settingKey] = key and key.Name or "Off" end
    entry.key = registry.keyFromName(entry.readKey())
    registry.shortcuts[settingKey] = entry
    registry.order[#registry.order+1] = entry
    entry.button = plainButton(row,"BD",UDim2.new(1,-38,0,3),UDim2.fromOffset(35,24))
    entry.button.BackgroundTransparency=.24
    entry.keyLabel = label(row,"",11,UDim2.new(1,-122,0,0),UDim2.fromOffset(78,30),palette.accent)
    entry.keyLabel.TextXAlignment = Enum.TextXAlignment.Right
    profiles.lifecycle.connect(entry.button.Activated, function()
        local same = registry.pending == entry
        registry.cancel()
        if not same then registry.pending=entry;registry.caption(entry) end
    end)
    registry.caption(entry)
    return row
end
function utility.keyCaption(name,key)
    return key == "Off" and name or (name .. " / " .. key)
end
function utility.validFireworkBinding(value)
    return type(value) == "string" and #value <= 128 and not value:find("[%c]")
end
function utility.refreshFireworkBinding()
    utility.rocketBindButton.Text = settings.fireworkItemId == "" and "Bind held firework" or "Firework bound / rebind"
end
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
    label(row,name,13,UDim2.fromOffset(2,0),UDim2.new(.47,0,1,0),palette.text,Enum.Font.GothamMedium)
    local value = label(row,tostring(settings[key]),12,UDim2.new(.47,0,0,0),UDim2.new(.53,-14,1,0),palette.accent)
    profiles.options[key] = {values = values, label = value}
    value.Name = "OptionValue"
    value.TextXAlignment = Enum.TextXAlignment.Right
    local arrow = label(row, ">", 12, UDim2.new(1,-12,0,0), UDim2.fromOffset(10,height), palette.muted)
    arrow.TextXAlignment = Enum.TextXAlignment.Center
    hairline(parent, UDim2.fromOffset(2,y+height), UDim2.new(1,-4,0,1))
    profiles.lifecycle.connect(row.Activated, function()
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

-- Full viewport stretch. Only the 3D projection changes, never the input GUI.
;(function()
    local presets={"Native","4:3","5:4","3:2","16:10","16:9","18:9","19:9","20:9","21:9","1:1","Custom"}
    local factors={"100%","105%","110%","115%","120%","125%","130%","135%","140%","150%","175%","200%","80%","90%"}
    function utility.aspectFactor(x,y)
        local mode=settings.aspectMode
        if mode=="Native" or x<=1 or y<=1 then return 1 end
        local a,b=mode:match("^(%d+):(%d+)$")
        if mode=="Custom" then a,b=settings.aspectWidth,settings.aspectHeight end
        a,b=tonumber(a),tonumber(b)
        if not a or not b or a<=0 or b<=0 then return 1 end
        local target=a/b
        if y>x and mode~="Custom" then target=1/target end
        local multiplier=(tonumber(settings.aspectStrength:match("%d+")) or 100)/100
        return math.clamp((x/y)/target*multiplier,.5,2.5)
    end
    local suffix=utility.renderSuffix
    local early,late="LucidStretchReset"..suffix,"LucidStretch"..suffix
    local camera,base,applied,original,owned,lastX,lastY,method,factor,coefficient
    local running=false
    local watch,finish,normalFov,zoomFov
    local function restoreMatrix()
        if camera and applied and camera.CFrame==applied then camera.CFrame=base end
        applied,base=nil,nil
    end
    utility.resetProjection=restoreMatrix
    local function reset()
        if watch then watch:Disconnect();watch=nil end
        if camera and zoomFov and camera.FieldOfView==zoomFov then camera.FieldOfView=normalFov end
        normalFov,zoomFov=nil,nil
        utility.stretchActive=false
        if utility.restoreNames then utility.restoreNames() end
        if camera then
            pcall(restoreMatrix)
            if owned~=nil then pcall(function()
                if camera.ViewStretch==owned then camera.ViewStretch=original end
            end) end
        end
        camera,original,owned,base,applied,method=nil,nil,nil,nil,nil,nil
    end
    local function projection(cf)
        local p=camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(0,0,-10)))
        local q=camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(1,1,-10)))
        return math.abs((q.X-p.X)/(q.Y-p.Y))
    end
    local function centered(cf)
        local point=camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(0,0,-10)))
        return math.abs(point.X-lastX*.5)<1.5 and math.abs(point.Y-lastY*.5)<1.5
    end
    local retryAt=0
    local function matrix(n)
        return CFrame.new(0,0,0,n,0,0,0,1,0,0,0,1)
    end
    local function calibrate(cam,size)
        reset()
        camera=cam
        lastX,lastY=size.X,size.Y
        factor=utility.aspectFactor(lastX,lastY)
        method="idle"
        if math.abs(factor-1)<.001 then return end
        local cf=cam.CFrame
        local before=projection(cf)
        local ok,accepted=pcall(function()
            original=cam.ViewStretch
            for _,n in ipairs({factor,1/factor}) do
                cam.ViewStretch=n
                owned=cam.ViewStretch
                if centered(cf) and math.abs(projection(cf)/before-factor)<.015 then return true end
            end
        end)
        if ok and accepted then
            method="native"
            local busy=false
            if cam.GetPropertyChangedSignal then
                watch=cam:GetPropertyChangedSignal("ViewStretch"):Connect(function()
                    if busy or camera~=cam or method~="native" or cam.ViewStretch==owned then return end
                    busy=true
                    pcall(function() cam.ViewStretch=owned end)
                    busy=false
                end)
            end
            return
        end
        if original~=nil then pcall(function() cam.ViewStretch=original end) end
        owned=nil
        -- Older clients may only support a render-time camera transform.
        for _,n in ipairs({factor,1/factor}) do
            base=cf
            cam.CFrame=cf*matrix(n)
            applied=cam.CFrame
            local actual=centered(cf) and projection(cf)/before or 0
            restoreMatrix()
            if math.abs(actual-factor)<.015 then method="matrix";coefficient=matrix(n);return end
        end
        -- If the engine normalizes both transforms, use a mild symmetric zoom.
        -- Do not repeatedly distort and reset the projection on a timer.
        method="zoom"
        factor=math.clamp(math.sqrt(factor),.85,1.2)
    end
    local function render()
        local cam=workspace.CurrentCamera
        if not cam then reset();return end
        local size=cam.ViewportSize
        if size.X<2 or size.Y<2 then reset();return end
        if camera~=cam or size.X~=lastX or size.Y~=lastY then calibrate(cam,size) end
        utility.stretchActive=method=="native" or method=="matrix"
        if method=="zoom" then
            if zoomFov and cam.FieldOfView==zoomFov then return end
            normalFov=cam.FieldOfView
            cam.FieldOfView=math.clamp(math.deg(2*math.atan(math.tan(math.rad(normalFov)*.5)/factor)),1,120)
            zoomFov=cam.FieldOfView
        elseif method=="native" then
            if cam.ViewStretch~=owned then cam.ViewStretch=owned end
        elseif method=="matrix" then
            if applied and cam.CFrame==applied then return end
            base=cam.CFrame
            cam.CFrame=base*coefficient
            applied=cam.CFrame
        end
    end
    local middle="LucidProjection"..suffix
    local function sync()
        if not running or time()<retryAt then return end
        local ok,err=pcall(render)
        if not ok then
            reset()
            retryAt=time()+.5
            warn("[LUCID Stretch]",err)
        end
    end
    local function stop()
        if finish then finish:Disconnect();finish=nil end
        if running then
            profiles.lifecycle.unbindRender(middle)
            profiles.lifecycle.unbindRender(early)
            profiles.lifecycle.unbindRender(late)
            running=false
        end
        reset()
    end
    function utility.updateAspect()
        retryAt=0
        reset()
        if settings.aspectMode=="Native" or profiles.performance.paused("aspect") then stop();return end
        if running then return end
        running=true
        profiles.lifecycle.bindRender(early,Enum.RenderPriority.First.Value-1,restoreMatrix)
        -- Align projection before HUD layout, then repair late camera resets.
        profiles.lifecycle.bindRender(middle,Enum.RenderPriority.Camera.Value+8,sync)
        profiles.lifecycle.bindRender(late,Enum.RenderPriority.Last.Value+10,sync)
        finish=RunService.RenderStepped:Connect(function()
            sync()
            if utility.stretchActive and utility.alignNames then utility.alignNames() end
        end)
    end
    profiles.lifecycle.onUnload(stop)
    local values={}
    for i=1,32 do values[i]=tostring(i) end
    cycleRow(visualPage,"Aspect Ratio","aspectMode",presets,1690,36,utility.updateAspect)
    cycleRow(visualPage,"Width multiplier","aspectStrength",factors,1700,36,utility.updateAspect)
    cycleRow(visualPage,"Custom width","aspectWidth",values,1725,36,utility.updateAspect)
    cycleRow(visualPage,"Custom height","aspectHeight",values,1760,36,utility.updateAspect)
end)()

;(function()
    local function feature(name,key,caption)
        local row,info,paint=createSwitch(combatPage,name,caption,0,40)
        profiles.switches[key]=paint
        profiles.binds.connect(row,function()
            settings[key]=not settings[key]
            paint(settings[key],false)
            if key=="lastHitOn" and utility.resetLastHit then utility.resetLastHit() end
            if key=="noSlowOn" and utility.refreshWeb then utility.refreshWeb() end
            if key=="autoToolOn" and utility.resetAutoTool then utility.resetAutoTool() end
        end)
        return info
    end
    utility.autoToolInfo=feature("Auto Tool","autoToolOn","Выключено")
    cycleRow(combatPage,"Из инвентаря","toolBag",{"Вкл","Выкл"},0,36)
    cycleRow(combatPage,"Возврат слота","toolReturn",{"Вкл","Выкл"},0,36)
    utility.lastHitInfo=feature("Last Hit","lastHitOn","Выключено")
    utility.noSlowInfo=feature("No Slow","noSlowOn","Выключено")
    local function refreshSlow()
        if utility.refreshWeb then utility.refreshWeb() end
    end
    cycleRow(combatPage,"Еда","noSlowFood",{"Вкл","Выкл"},0,36,refreshSlow)
    cycleRow(combatPage,"Паутина","noSlowWeb",{"Вкл","Выкл"},0,36,refreshSlow)
    local function reset()
        if utility.resetLastHit then utility.resetLastHit() end
    end
    cycleRow(combatPage,"Режим Last Hit","lastHitMode",{"Удержание","Задержка"},0,36,reset)
    cycleRow(combatPage,"Время (сек.)","lastHitSeconds",{"1","2","3","4","5","6","7","8","9","10"},0,36,reset)
end)()

cycleRow(combatPage, "Mace on chest swap", "elytraMacePrep", {"Off","On"}, 578, 30)

;(function()
    local function resizeMobile(key)
        local button = key == "elytraButtonSize" and utility.mobileElytra or utility.mobileWind
        local multiplier = ({Small = .85, Normal = 1, Large = 1.2})[settings[key]] or 1
        button.Size = UDim2.fromOffset(math.round(62 * multiplier), math.round(46 * multiplier))
        if utility.applyMobileLayout then profiles.lifecycle.defer(utility.applyMobileLayout) end
    end
    utility.resizeMobile = resizeMobile
end)()

;(function()
    local choices = {"1","1.5","2","2.5","3","3.5","4","4.5","5","5.5","6","6.5","7","7.5","8","8.5","9"}
    cycleRow(combatPage,"Плавность","aimFeel",{"Soft","Normal","Fast"},0,36)
    cycleRow(combatPage,"Ломать щит","shieldMode",{"Off","On"},0,36)
    cycleRow(combatPage, "Aim range", "aimRange", choices, 420, 32)
    cycleRow(combatPage, "Trigger range", "triggerRange", choices, 455, 32)
    cycleRow(combatPage,"Aura range","auraRange",choices,1424,32)
    cycleRow(combatPage,"Aura auto jump","auraAutoJump",{"Off","On"},1460,32)
    cycleRow(combatPage,"Return view","auraReturnView",{"Off","On"},1496,32)
    cycleRow(combatPage,"Aura camera","auraCameraMode",{"Fixed","Smooth"},1842,32)
end)()
cycleRow(combatPage, "Elytra button size", "elytraButtonSize", {"Small","Normal","Large"}, 360, 27, utility.resizeMobile)
utility.shortcutRow(combatPage,"Swap key","elytraUseKey",610,"Equip Elytra",function() return utility.elytraEnabled end)
utility.shortcutRow(combatPage,"Firework key","fireworkUseKey",640,"Firework",function() return utility.elytraEnabled end)
utility.shortcutRow(combatPage,"Air action key","airUseKey",970,"Air hold",function() return profiles.binds.rows[utility.airButton].on end)
cycleRow(combatPage,"Кнопки на экране","phoneControls",{"Авто","Показать","Скрыть"},0,36,function()
    if utility.updateTouchMode then utility.updateTouchMode() end
end)
cycleRow(combatPage,"Дистанция F5","phoneDistance",{"2","3","4","5"},0,36)
utility.shortcutRow(combatPage,"Wind use key","windUseKey",1000,"Wind use",function() return utility.windEnabled end)
cycleRow(combatPage, "Wind button size", "windButtonSize", {"Small","Normal","Large"}, 390, 27, utility.resizeMobile)
cycleRow(combatPage, "Combo delay (s)", "comboDelay", {"0.05","0.08","0.10","0.15","0.20","0.35","0.50","0.75"}, 760, 30)
cycleRow(combatPage, "Upward angle", "comboAngle", {"70","80","85","89"}, 880, 30)
;(function()
    local row = plainButton(combatPage, "", UDim2.fromOffset(0,790), UDim2.new(1,-5,0,33))
    row.Name = "Option:Equip mace after combo"
    label(row,"Equip mace after combo",12,UDim2.fromOffset(2,0),UDim2.new(1,-35,1,0),palette.text,Enum.Font.GothamMedium)
    local box = make("Frame",row,{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-4,.5,0),
        Size=UDim2.fromOffset(19,19),BackgroundColor3=palette.surface,BorderSizePixel=0})
    round(box,4)
    make("UIStroke",box,{Color=palette.line,Transparency=.5})
    local check = label(box,"✓",13,UDim2.fromOffset(0,0),UDim2.fromScale(1,1),palette.text,Enum.Font.GothamBold)
    check.TextXAlignment = Enum.TextXAlignment.Center
    local function paint(on)
        box.BackgroundColor3 = on and palette.accentDark or palette.surface
        check.Visible = on == true
        check.TextColor3 = palette.accent
    end
    profiles.switches.comboMace = paint
    profiles.switches.comboEnabled = utility.paintCombo
    profiles.switches.pearlThrowEnabled = utility.paintPearlThrow
    paint(settings.comboMace)
    profiles.lifecycle.connect(row.Activated, function()
        settings.comboMace = not settings.comboMace
        paint(settings.comboMace)
    end)
end)()

;(function()
    local friends = profiles.friendMarks
    local row, info, paint = createSwitch(combatPage, "Friend Mark", "", 1040, 40)
    local function update()
        local count = #friends.capture()
        info.Text = settings.friendMarksEnabled and (tostring(count).." marked / aim + BD") or "Hidden"
        info.Visible = true
    end
    profiles.switches.friendMarksEnabled = function(on, fault)
        paint(on, fault); update()
    end
    friends.onChanged = update
    profiles.switches.friendMarksEnabled(settings.friendMarksEnabled, false)
    profiles.binds.connect(row, function()
        settings.friendMarksEnabled = not settings.friendMarksEnabled
        profiles.switches.friendMarksEnabled(settings.friendMarksEnabled, false)
        if not settings.friendMarksEnabled and friends.hide then friends.hide() end
    end)
    local entry = profiles.binds.rows[row]
    entry.keyCallback = function()
        if utility.toggleFriendMark then utility.toggleFriendMark() else info.Text = "Loading player markers" end
    end
    utility.friendPanelButton=plainButton(combatPage,"Окно друзей",UDim2.fromOffset(0,0),UDim2.new(1,0,0,40))
    utility.friendPanelButton.Name="Option:Окно друзей";utility.friendPanelButton.BackgroundTransparency=.1
    local clear = plainButton(combatPage, "Clear friends", UDim2.fromOffset(2,1090), UDim2.new(1,-5,0,30))
    clear.Name = "Option:Clear friends"
    clear.BackgroundTransparency = .28
    profiles.lifecycle.connect(clear.Activated, function() friends.apply({}); if friends.hide then friends.hide() end end)
    friends.status = function(text) info.Text = text; info.Visible = true end
end)()


local function worldChanged(key)
    if onWorldSettingsChanged then return onWorldSettingsChanged(key) end
    settings[key] = key == "sky" and "Default" or "Off"
    return false
end

;(function()
    local row, info, paint = createSwitch(visualPage, "FPS Boost", "Pause LUCID effects only", 2080, 40)
    profiles.switches.fpsBoost = function(on, fault)
        paint(on, fault)
        local count=0
        for _,spec in ipairs(profiles.boostOptions) do
            if settings["keep_"..spec[1]]=="On" then count=count+1 end
        end
        info.Text=(on and settings.performanceLevel or "Off").." / Keep "..count.."/"..#profiles.boostOptions
    end
    profiles.switches.fpsBoost(settings.fpsBoost, false)
    profiles.binds.connect(row, function()
        settings.fpsBoost = not settings.fpsBoost
        profiles.switches.fpsBoost(settings.fpsBoost, false)
        if utility.applyFPSMode then utility.applyFPSMode() end
    end)
end)()
;(function()
    local function changed()
        profiles.switches.fpsBoost(settings.fpsBoost,false)
        if utility.applyFPSMode then utility.applyFPSMode() end
    end
    local actions=make("Frame",visualPage,{Name="Option:Visual selection",BackgroundTransparency=1,Size=UDim2.new(1,0,0,39)})
    local function bulk(title,x,value)
        local button=plainButton(actions,title,UDim2.new(x,0,0,0),UDim2.new(.49,0,1,0))
        button.BackgroundTransparency=.24
        button.TextSize=13
        button.AutoButtonColor=true
        profiles.lifecycle.connect(button.Activated,function()
            for _,spec in ipairs(profiles.boostOptions) do
                local key="keep_"..spec[1]
                settings[key]=value
                profiles.options[key].label.Text=value
            end
            profiles.switches.fpsBoost(settings.fpsBoost,false)
            if settings.fpsBoost then utility.applyFPSMode("allVisuals") end
        end)
    end
    bulk("Keep all",0,"On")
    bulk("Keep none",.51,"Off")
    for _,spec in ipairs(profiles.boostOptions) do
        cycleRow(visualPage,spec[2],"keep_"..spec[1],{"Off","On"},0,36,function(key)
            profiles.performance.dirty=true
            profiles.switches.fpsBoost(settings.fpsBoost,false)
            if settings.fpsBoost and utility.applyFPSMode then utility.applyFPSMode(key) end
        end)
    end
    cycleRow(visualPage,"Performance level","performanceLevel",{"Balanced","Maximum"},2124,32,changed)
    cycleRow(visualPage,"Pause target effects","reduceGraphics",{"On","Off"},2160,32,changed)
end)()

;(function()
    local row, info, paint = createSwitch(visualPage, "World Particles", "Floating particles / theme color", 0, 38)
    utility.worldParticleInfo, utility.paintWorldParticles = info, paint
    profiles.binds.rows[row].activeWhen = function() return settings.worldParticles and not profiles.performance.paused("worldParticles") end
    paint(settings.worldParticles, false)
    profiles.binds.connect(row, function()
        settings.worldParticles = not settings.worldParticles
        paint(settings.worldParticles, false)
        info.Text = settings.worldParticles and "Floating particles / theme color" or "Disabled"
    end)
end)()
cycleRow(visualPage, "Particle density", "worldParticleDensity", {"Light","Normal","Dense"}, 41, 27)
cycleRow(visualPage, "Atmosphere", "weather", {"Off","Winter","Spring","Heavy Rain"}, 74, 27, worldChanged)
cycleRow(visualPage, "Shaders", "shader", {"Off","Natural","Cinematic","Vibrant","Soft","Night"}, 104, 27, worldChanged)
cycleRow(visualPage,"Sky","sky",{"Default","Dawn","Day","Sunset","Night","Custom"},134,27,worldChanged)
;(function()
    local hours,minutes={},{}
    for i=0,23 do hours[#hours+1]=string.format("%02d",i) end
    for i=0,55,5 do minutes[#minutes+1]=string.format("%02d",i) end
    local function changeTime(key)
        local old=settings.sky
        settings.sky="Custom"
        if not worldChanged(key) then settings.sky=old;return false end
        profiles.options.sky.label.Text="Custom"
        return true
    end
    cycleRow(visualPage,"Hour","skyHour",hours,0,36,changeTime)
    cycleRow(visualPage,"Minute","skyMinute",minutes,0,36,changeTime)
    cycleRow(visualPage,"Season","season",{"None","Winter","Spring","Summer","Autumn"},0,36,worldChanged)
    cycleRow(visualPage,"Season strength","seasonStrength",{"10%","25%","40%","55%","70%","85%","100%"},0,36,worldChanged)
    cycleRow(visualPage,"Brightness","skyLight",{"-10","-5","0","3","6","10"},0,36,worldChanged)
    cycleRow(combatPage,"Wind mode","windMode",{"Jump","Manual"},0,36)
    cycleRow(combatPage,"Wind delay (ms)","windDelay",{"0","20","40","60","80","100","120"},0,36)
end)()
local espButton, _, paintESP = createSwitch(visualPage, "Target ESP", "Visible practice target", 164, 27)
local wmButton, _, paintWatermark = createSwitch(visualPage, "Watermark", "", 194, 27)
local hudButton, _, paintHud = createSwitch(visualPage, "Target HUD", "", 224, 27)

;(function()
    local function addVisualSwitch(name, key, detail, y, height)
        local row, info, paint = createSwitch(visualPage, name, detail, y, height)
        if key == "wetGround" then utility.wetInfo = info end
        if key == "hitEffects" or key == "killEffects" or key == "jumpParticles" or key == "placeEffect" or key == "blockOutline" then
            profiles.binds.rows[row].activeWhen = function() return settings[key] and not profiles.performance.paused(key) end
        end
        profiles.switches[key] = paint
        paint(settings[key], false)
        profiles.binds.connect(row, function()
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
end)()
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
cycleRow(visualPage, "Watermark detail", "watermarkStyle", {"FPS + Ping","FPS","Ping","Clock","Logo only"}, 1150, 27)
cycleRow(visualPage, "HUD size", "hudSize", {"Small","Normal","Large"}, 1180, 27, function() if utility.refreshLayout then utility.refreshLayout() end end)
cycleRow(visualPage, "Key Bind position", "keyBindPosition", {"Top right","Top left","Middle right","Middle left","Bottom right","Bottom left"}, 2010, 30)
cycleRow(visualPage, "Key Bind size", "keyBindSize", {"Tiny","Small","Normal","Large","XL"}, 2040, 30)
local visualStatus = label(visualPage, "Initializing visuals...", 10, UDim2.fromOffset(2,603), UDim2.new(1,-5,0,31), palette.muted)
visualStatus.Name = "PageStatus"
visualStatus.TextWrapped = true
profiles.binds.connect(espButton, function()
    settings.esp = not settings.esp
    paintESP(settings.esp, false)
end)

-- Integrated visual controls
;(function()
    local fields={}
    profiles.visualFields=fields
local function rgb(hex) return Color3.fromHex(hex) end
local function parse(s)
    local hex=s:match("^%s*#?(%x%x%x%x%x%x)%s*$")
    if hex then return rgb(hex) end
    local a,b,c=s:match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*$")
    if a and math.max(tonumber(a),tonumber(b),tonumber(c))<=255 then
        return Color3.fromRGB(tonumber(a),tonumber(b),tonumber(c))
    end
end

    local function refreshHands()
        if utility.updateHands then utility.updateHands() end
    end
    local function refreshFog()
        if onWorldSettingsChanged then return onWorldSettingsChanged("customFog") end
        return true
    end
    local function toggle(name,key,detail,changed)
        local row,info,paint=createSwitch(visualPage,name,detail,0,40)
        profiles.switches[key]=paint
        profiles.binds.rows[row].activeWhen=function() return settings[key] and not profiles.performance.paused(key) end
        profiles.binds.connect(row,function()
            settings[key]=not settings[key]
            local ok,result=pcall(changed)
            if not ok or result==false then
                settings[key]=false
                pcall(changed)
                info.Text="Unavailable"
                paint(false,true)
                warn("[LUCID Visuals]",name,result)
                return
            end
            info.Text=detail
            paint(settings[key],false)
        end)
    end
    local function field(name,key,lo,hi,changed)
        local row=make("Frame",visualPage,{Name="Option:"..name,BackgroundTransparency=1,Size=UDim2.new(1,0,0,40)})
        label(row,name,13,UDim2.fromOffset(2,0),UDim2.new(.5,-3,1,0),palette.text,Enum.Font.GothamMedium)
        local box=make("TextBox",row,{Name="Value",Position=UDim2.new(.52,0,0,2),Size=UDim2.new(.48,-3,1,-4),
            TextSize=13,Font=Enum.Font.Code,TextColor3=palette.text,BackgroundColor3=palette.glass,
            ClearTextOnFocus=false,BorderSizePixel=0,Text=tostring(settings[key])})
        round(box,7)
        local sample
        if not lo then
            sample=make("Frame",row,{Position=UDim2.new(.52,7,.5,-5),Size=UDim2.fromOffset(10,10),
                BorderSizePixel=0,ZIndex=box.ZIndex+1})
            round(sample,5)
        end
        local function refresh()
            box.Text=tostring(settings[key])
            if sample then sample.BackgroundColor3=parse(settings[key]) end
        end
        fields[key]={min=lo,max=hi,refresh=refresh}
        refresh()
        profiles.lifecycle.connect(box.Focused,function() box.TextColor3=palette.text end)
        profiles.lifecycle.connect(box.FocusLost,function()
            local value
            if lo then
                local n=tonumber((box.Text:gsub(",",".")))
                if n and n==n and math.abs(n)<math.huge then value=math.clamp(n,lo,hi) end
            else
                local color=parse(box.Text)
                if color then value="#"..color:ToHex():upper() end
            end
            if value~=nil then
                if settings[key]~=value then settings[key]=value;changed() end
            else
                box.TextColor3=palette.error
            end
            refresh()
        end)
    end
    function utility.refreshVisualFields()
        for _,entry in pairs(fields) do entry.refresh() end
        refreshHands()
    end
    local function refreshWear()
        if utility.updateWear then utility.updateWear() end
    end
    local function refreshOutfit()
        if utility.updateOutfit then utility.updateOutfit() end
    end
    toggle("Мой облик","outfitOn","Вид от третьего лица",refreshOutfit)
    cycleRow(visualPage,"Персонаж","outfitStyle",{"Сталь","Обсидиан","Фиолетовый страж","Кот-пиццайоло","Лягушка-песто","Пингвин-джелато"},0,36,refreshOutfit)
    cycleRow(visualPage,"Анимация тела","outfitMotion",{"On","Off"},0,36,refreshOutfit)
    toggle("Траектория перла","arcOn","Прицел и следы бросков",function() end)
    cycleRow(visualPage,"Показывать","arcMode",{"Оба","Броски","Прицел"},0,36)
    toggle("NoRender","noRenderFire","Огонь на экране",function() if utility.refreshFireOverlay then utility.refreshFireOverlay() end end)
    cycleRow(visualPage,"Скорость жемчуга","arcSpeed",{"20","25","30","35","40","45"},0,36)
    cycleRow(visualPage,"Гравитация","arcGravity",{"8","10","12","15","18","20"},0,36)
    cycleRow(visualPage,"Обмен с друзьями","shareWear",{"Off","On"},0,36,function()
        if utility.requestWear then utility.requestWear() end
    end)
    toggle("Питомец","petOn","Спутник рядом с тобой",refreshWear)
    cycleRow(visualPage,"Передвижение","petMode",{"Ground","Fly"},0,36,refreshWear)
    toggle("Шляпа","hatOn","Головной убор",refreshWear)
    cycleRow(visualPage,"Вид питомца","petKind",{"Cat","Fox","Bunny","Sprout","Robot","Drum","LARP 333"},0,36,refreshWear)
    cycleRow(visualPage,"Размер питомца","petSize",{"0.7","1","1.3","1.6"},0,36,refreshWear)
    cycleRow(visualPage,"Сторона","petSide",{"Left","Right"},0,36,refreshWear)
    cycleRow(visualPage,"Головной убор","hatKind",{"Crown","Top Hat","Wizard"},0,36,refreshWear)
    cycleRow(visualPage,"Посадка","hatHeight",{"Normal","High"},0,36,refreshWear)
    cycleRow(visualPage,"Цвет аксессуаров","wearTint",{"Violet","Mint","Rose","Ice"},0,36,refreshWear)
    local sync,info,paint=createSwitch(visualPage,"Логотип LUCID","Выключено",0,40)
    utility.presenceInfo=info;utility.paintPresence=paint
    profiles.binds.connect(sync,function()
        if not utility.presence then info.Text="Модули не загружены";return end
        utility.presenceOn=not utility.presenceOn
        paint(utility.presenceOn,false)
        utility.presence()
    end)
    cycleRow(visualPage,"Связь","presenceMode",{"Server","Chat"},0,36,function()
        if utility.presence then utility.presence() end
    end)
    toggle("Wings","wingsOn","Third person only",refreshHands)
    cycleRow(visualPage,"Отступ от спины","wingGap",{"Close","Normal","Armor"},0,36)
    cycleRow(visualPage,"Защита у стен","wingGuard",{"On","Off"},0,36)
    cycleRow(visualPage,"Wing style","wingDesign",{"Seraph","Classic"},0,36,refreshHands)
    field("Flap speed","wingRate",.2,3,refreshHands)
    field("Wing color","wingTint",nil,nil,refreshHands)
    field("Wing size","wingScale",.5,2,refreshHands)
    cycleRow(visualPage,"Hide elytra","wingHideElytra",{"On","Off"},0,36,refreshHands)
    cycleRow(visualPage,"Wing motion","wingMotion",{"Flap","Still"},0,36,refreshHands)
    toggle("Custom Fog","customFog","Overrides World Fog",refreshFog)
    field("Custom fog color","customFogColor",nil,nil,refreshFog)
    field("Density (%)","customFogDensity",0,100,refreshFog)
    field("Distance (studs)","customFogDistance",5,5000,refreshFog)
    for _,side in ipairs({"Left","Right"}) do
        local key=side:lower().."Hand"
        toggle(side.." Hand",key.."On","Hand Chams",refreshHands)
        field(side.." color",key.."Color",nil,nil,refreshHands)
        field(side.." glow (0-3)",key.."Glow",0,3,refreshHands)
        cycleRow(visualPage,side.." material",key.."Material",{"Smooth","Neon","Glass"},0,36,refreshHands)
        field(side.." transparency (%)",key.."Alpha",0,100,refreshHands)
        cycleRow(visualPage,side.." Rainbow",key.."Rainbow",{"Off","On"},0,36,refreshHands)
        field(side.." speed",key.."Speed",.1,10,refreshHands)
    end
end)()

local valueLabels = {}
cycleRow(vmPage, "Edit hand", "hand", {"Main","Offhand"}, 0, 28, function()
    for _, refresh in pairs(valueLabels) do refresh() end
end)
cycleRow(vmPage, "Swing", "swing", {"Classic","Katana","Cyclone","Phantom","Executioner"}, 32, 28)

;(function()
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
        profiles.lifecycle.connect(minus.Activated, function() change(-1) end)
        profiles.lifecycle.connect(plus.Activated, function() change(1) end)
        refresh()
    end
    utility.stepRow = stepRow
end)()
utility.stepRow(vmPage, "Offset X", "x", -0.5, 0.5, 0.05, 64, 2)
utility.stepRow(vmPage, "Offset Y", "y", -0.5, 0.5, 0.05, 94, 2)
utility.stepRow(vmPage, "Offset Z", "z", -0.5, 0.5, 0.05, 124, 2)
utility.stepRow(vmPage, "Scale", "size", 0.65, 1.5, 0.05, 154, 2)
utility.stepRow(vmPage, "Pitch", "pitch", -90, 90, 5, 184, 0)
utility.stepRow(vmPage, "Yaw", "yaw", -90, 90, 5, 214, 0)
utility.stepRow(vmPage, "Roll", "roll", -180, 180, 5, 244, 0)
local resetVM = plainButton(vmPage, "Reset selected hand", UDim2.fromOffset(0,278), UDim2.new(1,-6,0,27))
resetVM.Name = "Option:Reset selected hand"
resetVM.BackgroundTransparency = 0.35
profiles.lifecycle.connect(resetVM.Activated, function()
    settings[settings.hand] = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0}
    for _, refresh in pairs(valueLabels) do refresh() end
end)

local previewSwing
local previewButton = plainButton(vmPage, "Preview swing", UDim2.fromOffset(0,310), UDim2.new(1,-6,0,29))
previewButton.Name = "Option:Preview swing"
previewButton.BackgroundColor3 = palette.accentDark
previewButton.BackgroundTransparency = 0.25
local vmStatus = label(vmPage, "Предметы игры · настройка рук и взмаха", 10, UDim2.fromOffset(2,435), UDim2.new(1,-8,0,20), palette.muted)
vmStatus.Name = "PageStatus"
profiles.lifecycle.connect(previewButton.Activated, function()
    if previewSwing then previewSwing() end
end)

;(function()
    local motion=profiles.motion
    local ru={
        ["Мой облик"]="Меняет твою модель на этом экране. Выбери персонажа и включи вид от третьего лица. Для возврата к обычному виду выключи переключатель.",
        ["Персонаж"]="Нажимай для смены образа. Костюм совместим со шляпой и крыльями.",
        ["Анимация тела"]="Включает шаги, движение рук при прыжке и дыхание в покое.",
        ["Keep Outfit"]="Оставить выбранный облик при включённом FPS Boost.",
        ["Отступ от спины"]="Armor оставляет место для брони. Normal и Close сдвигают крылья ближе к спине.",
        ["Защита у стен"]="Крылья складываются у блоков независимо друг от друга и снова расправляются на открытом месте.",
        ["Логотип LUCID"]="Server показывает метки участников с включённой связью. В режиме Chat напиши lucid on в общий чат на 5 минут или lucid off для снятия. Золотая метка означает ручную заявку.",
        ["Связь"]="Server требует серверный скрипт. Chat распознаёт сообщения в стандартном чате Roblox. Клиент ничего не пишет сам.",
        ["Питомец"]="Кот, лиса, кролик, Росток, робот или деревянный барабанщик. Выбери бег или полёт. Виден от третьего лица.",
        ["Шляпа"]="Выбери корону, цилиндр или колпак волшебника. Посадка High поднимает убор над волосами.",
        ["Цвет аксессуаров"]="Меняет общий цвет отделки шляпы и питомца.",
        ["Сторона"]="Left — питомец слева, Right — справа.",
        ["Размер питомца"]="Размер спутника относительно обычного.",
        ["Keep Pet"]="Сохранить питомца при включённом FPS Boost.",
        ["Keep Hat"]="Сохранить головной убор при включённом FPS Boost.",
        ["Aim assist"]="Помогает плавно наводить прицел на видимую цель в заданном радиусе.",
        ["Trigger"]="Наведи прицел на цель. Когда удар доступен, скрипт нажмёт атаку за тебя.",
        ["Kill Aura"]="Автоматически атакует доступную цель. Fixed требует попадания прицелом, Smooth плавно поворачивает камеру.",
        ["Friend Mark"]="Наведи прицел и нажми бинд, чтобы отметить друга или снять отметку. Друзей автоматические атаки пропускают.",
        ["Auto Mace"]="Подготавливает булаву для удара при падении. Булава должна быть в инвентаре.",
        ["Auto Totem"]="Подставляет доступный тотем в свободную руку.",
        ["Auto Potion"]="Проверяет эффекты и использует подходящее зелье, если оно есть.",
        ["Elytra Swap"]="Меняет нагрудник на элитры и обратно. Для фейерверка назначь отдельную клавишу.",
        ["Wind Charge"]="Включи модуль, выбери Jump и назначь Wind use key. Клавиша или кнопка WIND запускает прыжок и бросок под ноги. Нужен заряд в хотбаре.",
        ["Pearl + Wind"]="Бросает жемчуг вверх, затем выпускает заряд ветра в том же направлении.",
        ["Pearl Throw"]="По бинду бросает жемчуг туда, куда направлен прицел.",
        ["AirStuck"]="Пытается ненадолго задержать персонажа в воздухе рядом с целью.",
        ["Combat Check"]="Показывает состояние боя и причину, по которой действие недоступно.",
        ["Screen buttons"]="F5 переключает вид от первого или третьего лица. Aim и Trigger работают независимо. Нажми Move UI, перетащи кнопки и нажми Done.",
        ["Кнопки на экране"]="Авто показывает F5, Aim и Trigger при сенсорном вводе. Показать оставляет их и при подключённой клавиатуре.",
        ["Дистанция F5"]="Расстояние до камеры в блоках. У стен камера автоматически приближается.",
        ["Wings"]="Показывает декоративные крылья за спиной. Включи вид от третьего лица.",
        ["FPS Boost"]="Приостанавливает часть эффектов. Выбери Keep для тех, которые хочешь оставить.",
        ["Custom Fog"]="Задаёт цвет, плотность и дальность тумана. Цвет можно ввести в HEX или RGB.",
        ["Left Hand"]="Меняет цвет, свечение, материал и прозрачность левой руки.",
        ["Right Hand"]="Меняет цвет, свечение, материал и прозрачность правой руки.",
        ["Butterflies"]="Добавляет летающих бабочек. Можно выбрать расцветку и количество.",
        ["Footprints"]="Оставляет за тобой исчезающие следы. Настрой цвет и длительность.",
        ["Constellations"]="Показывает мерцающие звёзды и соединяющие их линии.",
        ["Block Outline"]="Обводит блок под прицелом. Можно менять цвет, толщину и стиль контура.",
        ["World Particles"]="Добавляет парящие частицы вокруг персонажа.",
        ["Atmosphere"]="Выбирает погоду и силу осадков. Для снега поставь Winter, для ливня Heavy Rain.",
        ["Shaders"]="Меняет освещение и цвет картинки. Natural даёт мягкий контраст, Off отключает обработку.",
        ["Sky"]="Выбери время суток или задай часы и минуты. Сезон, его интенсивность и яркость можно менять отдельно.",
        ["Aspect Ratio"]="Меняет пропорции картинки. Native возвращает обычный вид. При отсутствии поддержки используется приближение.",
        ["World Fog"]="Меняет стандартный туман. Для своего цвета включи Custom Fog.",
        ["Water Style"]="Меняет оттенок и оформление воды.",
        ["Ambient Glow"]="Добавляет мягкое свечение вокруг персонажа.",
        ["Aurora Sky"]="Добавляет северное сияние. Выбери оттенок и яркость.",
        ["Wet Ground"]="Показывает влажные участки и блики на земле.",
        ["World Palette"]="Меняет оттенки мира. Выбери палитру и силу окрашивания.",
        ["Hit Effects"]="Показывает частицы при подтверждённом попадании.",
        ["Kill Effects"]="Запускает эффект после подтверждённой гибели цели.",
        ["Jump particles"]="При прыжке под ногами появляются частицы.",
        ["Place Effect"]="Добавляет короткую анимацию после установки блока.",
        ["Target ESP"]="Показывает выбранный визуальный эффект на тренировочной цели.",
        ["Dummy ESP"]="Обводит видимые тренировочные манекены.",
        ["Practice Bounds"]="Показывает примерные границы цели и доступность удара.",
        ["Dummy NameTags"]="Показывает имя, здоровье и расстояние над манекеном.",
        ["Watermark"]="Выбирает, что показывать рядом с логотипом, например FPS, пинг или часы.",
        ["Target HUD"]="Показывает карточку цели и её здоровье.",
        ["Key Bind HUD"]="Показывает активные функции с назначенными клавишами. Положение и размер меняются здесь.",
        ["ViewModel"]="Настраивает положение, поворот и размер предмета в выбранной руке.",
        ["Swing"]="Меняет анимацию взмаха. Для проверки нажми Preview swing.",
        ["Wind mode"]="Jump выполняет прыжок с броском под ноги. Manual оставляет ручное наведение.",
        ["Wind delay (ms)"]="Задержка броска после команды прыжка в миллисекундах. Сначала попробуй 40.",
        ["Wind use key"]="Нажми BD и выбери клавишу для броска. Backspace снимет назначение.",
        ["Season"]="Сезонная окраска света. Winter — зима, Spring — весна, Summer — лето, Autumn — осень, None — без окраски.",
        ["Season strength"]="Насколько сильно выбранный сезон меняет цвета мира.",
        ["Hour"]="Часы от 00 до 23. При изменении автоматически включается свой режим времени.",
        ["Minute"]="Минуты с шагом 5. При изменении автоматически включается свой режим времени.",
        ["Brightness"]="Осветляет или затемняет картинку. Ноль оставляет яркость выбранного режима.",
        ["Aim range"]="Радиус поиска цели для наведения в блоках.",
        ["Trigger range"]="Дальность поиска под прицелом в блоках. Дальность самого удара задаёт игра.",
        ["Aura range"]="Радиус поиска цели для автоматической атаки.",
        ["Aura auto jump"]="Пробует прыгнуть перед ударом по доступной цели.",
        ["Aura camera"]="Fixed сохраняет направление, Smooth плавно наводится.",
        ["Return view"]="Возвращает камеру после наведения.",
        ["Clear friends"]="Снимает отметки со всех друзей.",
        ["Elytra button size"]="Размер экранной кнопки элитр.",
        ["Swap key"]="Клавиша смены нагрудника и элитр.",
        ["Firework key"]="Клавиша запуска фейерверка во время полёта.",
        ["Bind held firework"]="Запомнить фейерверк, который ты держишь.",
        ["Mace on chest swap"]="Подготовить булаву после смены нагрудника.",
        ["Wind button size"]="Размер кнопки WIND на экране.",
        ["Equip mace after combo"]="После серии бросков выбрать булаву.",
        ["Combo delay (s)"]="Минимальный промежуток между бросками в секундах.",
        ["Upward angle"]="Угол броска вверх в градусах.",
        ["Air action key"]="Клавиша задержки в воздухе.",
        ["Move screen buttons"]="Перетащи кнопки и заверши редактирование.",
        ["Wing style"]="Выбор модели крыльев.",
        ["Wing color"]="Основной цвет крыльев.",
        ["Wing size"]="Размер крыльев относительно персонажа.",
        ["Wing motion"]="Flap включает взмахи, Still оставляет крылья неподвижными.",
        ["Flap speed"]="Скорость взмахов крыльев.",
        ["Hide elytra"]="Скрывает видимые элитры при включённых крыльях, сохраняя экипировку.",
        ["Visual selection"]="Keep all сохраняет все эффекты, Keep none приостанавливает все из списка.",
        ["Performance level"]="Balanced сохраняет больше плавности эффектов, Maximum уменьшает частоту обновлений.",
        ["Pause target effects"]="Приостанавливает оформление цели во время оптимизации.",
        ["Custom fog color"]="Цвет тумана в формате HEX или RGB.",
        ["Density (%)"]="Плотность тумана в процентах.",
        ["Distance (studs)"]="На каком расстоянии туман достигнет выбранной плотности.",
        ["Wing palette"]="Расцветка крыльев бабочек.",
        ["Swarm size"]="Количество бабочек.",
        ["Print color"]="Цвет следов.",
        ["Print duration"]="Как долго остаются следы.",
        ["Star color"]="Цвет звёзд.",
        ["Star lines"]="Яркость линий между звёздами.",
        ["Outline color"]="Цвет контура блока.",
        ["Outline shader"]="Стиль обводки блока.",
        ["Line width"]="Толщина контура.",
        ["Particle density"]="Количество парящих частиц.",
        ["Intensity"]="Интенсивность погоды.",
        ["Rain puddles"]="Auto добавляет лужи в ливень, Manual использует настройку Wet Ground.",
        ["Width multiplier"]="Дополнительное растяжение по горизонтали.",
        ["Custom width"]="Ширина в собственном соотношении сторон Custom.",
        ["Custom height"]="Высота в собственном соотношении сторон Custom.",
        ["Fog color"]="Цвет стандартного тумана.",
        ["Glow intensity"]="Яркость свечения.",
        ["Aurora intensity"]="Яркость северного сияния.",
        ["Puddle density"]="Количество луж.",
        ["Surface finish"]="Тип блеска мокрой поверхности.",
        ["Palette strength"]="Сила изменения цветов мира.",
        ["Hit style"]="Стиль частиц при попадании.",
        ["Impact color"]="Общий цвет эффектов удара и гибели.",
        ["Impact density"]="Количество частиц эффекта.",
        ["Kill style"]="Стиль эффекта гибели цели.",
        ["Jump density"]="Количество частиц при прыжке.",
        ["Place fade"]="Скорость исчезновения подсветки блока.",
        ["Target style"]="Вид эффекта вокруг цели.",
        ["Target color"]="Цвет эффекта цели.",
        ["Target speed"]="Скорость анимации цели.",
        ["Effect size"]="Размер эффекта вокруг цели.",
        ["Dummy box color"]="Цвет контура манекена.",
        ["NameTag size"]="Размер надписи над манекеном.",
        ["Watermark detail"]="Какие показатели выводить рядом с логотипом.",
        ["HUD size"]="Размер карточки цели.",
        ["Key Bind position"]="Угол экрана для списка активных клавиш.",
        ["Key Bind size"]="Размер списка активных клавиш.",
        ["Edit hand"]="Выбор основной или второй руки.",
        ["Scale"]="Размер предмета.",
        ["Pitch"]="Наклон вверх и вниз.",
        ["Yaw"]="Поворот влево и вправо.",
        ["Roll"]="Наклон вбок.",
        ["Reset selected hand"]="Сброс положения и поворота выбранной руки.",
        ["Preview swing"]="Посмотреть выбранный взмах.",
        ["Left color"]="Цвет левой руки.",
        ["Left glow (0-3)"]="Яркость свечения левой руки.",
        ["Left material"]="Материал левой руки.",
        ["Left transparency (%)"]="Прозрачность левой руки.",
        ["Left Rainbow"]="Радужный цвет левой руки.",
        ["Left speed"]="Скорость смены цвета левой руки.",
        ["Right color"]="Цвет правой руки.",
        ["Right glow (0-3)"]="Яркость свечения правой руки.",
        ["Right material"]="Материал правой руки.",
        ["Right transparency (%)"]="Прозрачность правой руки.",
        ["Right Rainbow"]="Радужный цвет правой руки.",
        ["Right speed"]="Скорость смены цвета правой руки.",
        ["Offset X"]="Смещение предмета по горизонтали.",
        ["Offset Y"]="Смещение предмета по вертикали.",
        ["Offset Z"]="Смещение предмета по глубине.",
        ["Keep Aspect Ratio"]="On сохраняет растяжение экрана при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Wings"]="On сохраняет крылья при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Left Hand"]="On сохраняет эффект левой руки при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Right Hand"]="On сохраняет эффект правой руки при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Pearl path"]="Сохраняет линию броска жемчуга при оптимизации.",
        ["Keep NoRender"]="Оставляет скрытие огня при оптимизации.",
        ["Траектория перла"]="Пунктир показывает твой прогноз. Цветная линия следует за брошенным перлом. Ник виден, если игра сообщает владельца. Золотой след отмечает последнюю видимую точку.",
        ["Показывать"]="Броски показывают следы летящих перлов, Прицел показывает прогноз в руке. Оба объединяет эти режимы.",
        ["NoRender"]="Скрывает распознанный огонь на экране. Урон и огонь в мире сохраняются.",
        ["Обмен с друзьями"]="В режиме Server друзья с взаимной отметкой и включённым обменом видят косметику друг друга. Нужен сервер LUCID V2.",
        ["Last Hit"]="Работает с Trigger или Kill Aura. После удара выбирает ту же цель. Для наведения включи Aim assist. Действуют обычные ограничения дистанции и скорости ударов.",
        ["Режим Last Hit"]="Удержание оставляет одну цель на выбранное время. Задержка делает паузу после удара, затем даёт две секунды на повтор по той же цели.",
        ["Время (сек.)"]="От 1 до 10 секунд. В режиме удержания каждый следующий удар сохраняет исходный срок.",
        ["Auto Tool"]="Удерживай ЛКМ на блоке или сделай долгое нажатие на экране. Сначала ищет инструмент в хотбаре, затем в инвентаре. Ручная смена слота до отпускания имеет приоритет.",
        ["Из инвентаря"]="Если нужного инструмента нет в хотбаре, ищет его в слотах 10–36. При обмене может открыться инвентарь.",
        ["Возврат слота"]="При отпускании возвращает прежний слот и одолженный инструмент. Если выключить, инструмент останется в хотбаре.",
        ["No Slow"]="Сохраняет обычный шаг на земле во время еды и в паутине. Выбери нужные условия ниже. Бинд BD общий. При откате или отказе движения No Slow отключается.",
        ["Еда"]="Когда ешь предмет из выбранного слота, продолжай идти на WASD. Поднятый щит и натянутый лук сохраняют обычное поведение.",
        ["Паутина"]="Поддерживает шаг при движении по паутине. Если в это время ешь, скорость не складывается.",
        ["Ломать щит"]="Когда цель под прицелом поднимает щит, меняет меч на топор из хотбара. Trigger повторяет удары по готовности. При снятии блока возвращает меч.",
        ["Плавность"]="Soft — мягкое наведение, Fast — более быстрый поворот.",
        ["Передвижение"]="Ground — бежит по земле, Fly — парит рядом.",
        ["Окно друзей"]="Выбери игрока на сервере, найди его по нику или назначь клавишу отметки.",
        ["Keep Custom Fog"]="On сохраняет свой туман при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep World Fog"]="On сохраняет туман мира при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Atmosphere"]="On сохраняет погоду при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Shaders"]="On сохраняет шейдеры при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Sky"]="On сохраняет время и сезон при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep World Particles"]="On сохраняет частицы мира при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Jump particles"]="On сохраняет частицы прыжка при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Place Effect"]="On сохраняет эффект установки блока при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Water Style"]="On сохраняет стиль воды при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Ambient Glow"]="On сохраняет свечение при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Block Outline"]="On сохраняет контур блока при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Aurora Sky"]="On сохраняет северное сияние при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep World Palette"]="On сохраняет палитру мира при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Hit Effects"]="On сохраняет эффект попадания при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Kill Effects"]="On сохраняет эффект гибели при FPS Boost. Сам эффект нужно включить отдельно.",
        ["Keep Menu blur"]="On сохраняет размытие меню при FPS Boost. Сам эффект нужно включить отдельно.",
    }
    local help=label(frame,"",12,UDim2.fromOffset(128,2),UDim2.fromOffset(414,47),palette.text)
    help.TextWrapped=true
    help.TextTruncate=Enum.TextTruncate.None
    help.Visible=false
    help.ZIndex=20
    local owner
    local function explain(row,text)
        if not text then return end
        profiles.lifecycle.connect(row.MouseEnter,function()
            owner=row;help.Text=text;help.Visible=true
        end)
        profiles.lifecycle.connect(row.MouseLeave,function()
            if owner==row then owner=nil;help.Visible=false end
        end)
    end
    profiles.lifecycle.connect(frame:GetPropertyChangedSignal("Visible"),function() owner=nil;help.Visible=false end)
    utility.explain=explain
    explain(profiles.cosTab,"Крылья, питомцы, головные уборы и логотип LUCID.")
    explain(combatTab,"Боевые функции, предметы и назначение клавиш.")
    explain(visualTab,"Оформление мира, неба, персонажа и интерфейса.")
    explain(vmTab,"Вид предметов, положение рук и анимации.")
    explain(close,"Закрыть меню. Скрипт продолжит работать.")
    local function arrange(page,groups)
        local controls,footer={},nil
        for _,child in ipairs(page:GetChildren()) do
            if child.Name:sub(1,9)=="Function:" or child.Name:sub(1,7)=="Option:" then controls[child.Name]=child
            elseif child.Name=="PageStatus" then footer=child
            elseif child:IsA("Frame") then child:Destroy() end
        end
        local cards={}
        make("UIListLayout",page,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,1)})
        local panel=make("Frame",frame,{Name=page.Name.."Inspector",Position=UDim2.fromOffset(339,104),Size=UDim2.fromOffset(391,333),
            BackgroundColor3=palette.surface,BackgroundTransparency=.18,BorderSizePixel=0,Visible=false,ClipsDescendants=true})
        round(panel,11)
        make("UIStroke",panel,{Thickness=1,Color=palette.line,Transparency=.48})
        local panelTitle=label(panel,"Настройки",17,UDim2.fromOffset(14,7),UDim2.new(1,-28,0,32),palette.text,Enum.Font.GothamMedium)
        hairline(panel,UDim2.fromOffset(14,43),UDim2.new(1,-28,0,1))
        local scroll=make("ScrollingFrame",panel,{Name="OptionScroll",Position=UDim2.fromOffset(13,54),Size=UDim2.new(1,-26,1,-65),
            BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.fromOffset(0,0),ScrollBarThickness=2,
            ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y})
        local empty=label(scroll,"Нажми ▼ рядом с функцией, чтобы открыть настройки.",13,UDim2.fromOffset(1,0),UDim2.new(1,-4,0,42),palette.muted)
        empty.TextWrapped=true;empty.TextYAlignment=Enum.TextYAlignment.Top
        motion.inspectors[page]={panel=panel}
        local selected=nil
        local function paintSelection()
            for _,card in ipairs(cards) do
                local active=card==selected
                motion.tween(card.frame,"selection",{BackgroundTransparency=active and .02 or .88},.15)
                motion.tween(card.plus,"selection",{Rotation=active and 180 or 0,TextColor3=active and palette.accent or palette.muted},.17)
                card.content.Visible=active
            end
        end
        local function open(card)
            if selected==card then selected=nil else selected=card end
            paintSelection()
            empty.Visible=selected==nil
            panelTitle.Text=selected and selected.title or "Настройки"
            scroll.CanvasPosition=Vector2.new(0,0)
            scroll.CanvasSize=UDim2.fromOffset(0,selected and selected.height+4 or 42)
            if selected then
                motion.clear(selected.content,"detail")
                selected.content.Position=UDim2.fromOffset(6,0)
                motion.tween(selected.content,"detail",{Position=UDim2.fromOffset(0,0)},.18)
            end
        end
        local function addOption(content,row,y)
            row.Parent=content;row.Position=UDim2.fromOffset(0,y)
            local h=math.max(35,row.Size.Y.Offset)
            row.Size=UDim2.new(1,-3,0,h)
            return y+h+7
        end
        local function addRow(name,main,optionNames,description)
            local shell=make("Frame",page,{Name="Card:"..name,Size=UDim2.new(1,-5,0,52),BackgroundColor3=palette.surface,
                BackgroundTransparency=1,BorderSizePixel=0,LayoutOrder=#cards+1,ClipsDescendants=true})
            round(shell,8)
            description=ru[name] or description
            explain(shell,description)
            local divider=hairline(shell,UDim2.new(0,1,1,-1),UDim2.new(1,-2,0,1));divider.BackgroundTransparency=.77
            local expand=plainButton(shell,"▼",UDim2.new(1,-29,0,13),UDim2.fromOffset(23,26))
            expand.Name="Expand";expand.TextColor3=palette.muted;expand.TextSize=11;motion.hover(expand)
            if main then
                main.Parent=shell;main.Position=UDim2.fromOffset(5,3);main.Size=UDim2.new(1,-37,0,45)
                profiles.binds.attach(main,shell,expand)
                local bind=shell:FindFirstChild("Bind")
                if bind then explain(bind,"Нажми BD и выбери клавишу. Backspace убирает назначение, Esc отменяет выбор.") end
            end
            local content=make("Frame",scroll,{Name="Options:"..name,Position=UDim2.fromOffset(0,0),Size=UDim2.new(1,-3,0,0),
                BackgroundTransparency=1,BorderSizePixel=0,Visible=false})
            local y=0
            if description then
                local h=math.max(35,17*math.ceil((utf8.len(description) or #description)/42)+8)
                local note=label(content,description,12,UDim2.fromOffset(1,0),UDim2.new(1,-4,0,h),palette.muted)
                note.TextWrapped=true;note.TextTruncate=Enum.TextTruncate.None;note.TextYAlignment=Enum.TextYAlignment.Top
                y=h+9
            end
            local summary
            for _,option in ipairs(optionNames or {}) do
                local key="Option:"..option;local row=controls[key]
                if row then explain(row,ru[option] or description);controls[key]=nil;y=addOption(content,row,y);summary=summary or row:FindFirstChild("OptionValue") end
            end
            if y==0 then
                label(content,"Дополнительных настроек нет.",12,UDim2.fromOffset(1,0),UDim2.new(1,-3,0,28),palette.muted);y=28
            end
            content.Size=UDim2.new(1,-3,0,y)
            local card={frame=shell,plus=expand,content=content,height=y,title=name}
            cards[#cards+1]=card
            profiles.lifecycle.connect(expand.Activated,function() open(card) end)
            if not main then
                local head=plainButton(shell,"",UDim2.fromOffset(5,3),UDim2.new(1,-35,0,45));head.Name="SettingsHeader"
                label(head,name,14,UDim2.fromOffset(1,2),UDim2.new(1,-5,0,22),palette.text,Enum.Font.GothamMedium)
                local subtitle=label(head,summary and summary.Text or "Settings",11,UDim2.fromOffset(1,24),UDim2.new(1,-5,0,15),palette.muted)
                if summary then profiles.lifecycle.connect(summary:GetPropertyChangedSignal("Text"),function() subtitle.Text=summary.Text end) end
                profiles.lifecycle.connect(head.Activated,function() open(card) end)
            end
        end
        for _,group in ipairs(groups) do
            local name,main=group[1],controls["Function:"..group[1]]
            controls["Function:"..name]=nil;addRow(name,main,group[2],group[3])
        end
        local extras={};for key in pairs(controls) do extras[#extras+1]=key end;table.sort(extras)
        for _,key in ipairs(extras) do
            local row=controls[key]
            if row then
                local name=key:match(":(.*)") or key
                if key:sub(1,7)=="Option:" then addRow(name,nil,{name},nil)
                else controls[key]=nil;addRow(name,row,{},nil) end
            end
        end
        if footer then footer.Size=UDim2.new(1,-5,0,32);footer.LayoutOrder=#cards+1 end
        page.CanvasSize=UDim2.fromOffset(0,#cards*53+(footer and 33 or 0)+3)
        if cards[1] then open(cards[1]) end
    end
    arrange(combatPage, {
        {"Aim assist", {"Aim range","Плавность"}, "Visible targets. Search distance in blocks."},
        {"Trigger", {"Trigger range","Ломать щит"}, "Search distance only. Native item reach still applies."},
        {"Last Hit", {"Режим Last Hit","Время (сек.)"}},
        {"No Slow", {"Еда","Паутина"}},
        {"Auto Tool", {"Из инвентаря","Возврат слота"}},
        {"Kill Aura", {"Aura range","Aura auto jump","Aura camera","Return view"}, "Fixed never rotates your camera and requires the native ray to hit a target. Smooth uses gradual real aim instead of a snap. Auto jump confirms a reachable target and uses the native jump action."},
        {"Friend Mark", {"Окно друзей","Clear friends"}, "Aim at a player, press BD key to mark / unmark. Marked friends are skipped by all automated attacks, even with arrows hidden. Switch hides arrows without clearing the list."},
        {"Auto Mace", {}, "Available; normal item rules."},
        {"Auto Totem", {}, "Utility; requires the item."},
        {"Auto Potion", {}, "Utility; requires matching potions."},
        {"Elytra Swap", {"Elytra button size", "Swap key", "Firework key", "Bind held firework", "Mace on chest swap"}, "Assign separate BD keys for equipment swap and firework use."},
        {"Wind Charge", {"Wind mode","Wind use key","Wind delay (ms)","Wind button size"}, "Назначь клавишу действия в Wind use key."},
        {"Pearl + Wind", {"Equip mace after combo", "Combo delay (s)", "Upward angle"}, "Throws pearl then Wind Charge along the confirmed first throw direction. Delay is the minimum time between uses; actual slot/cooldown still apply."},
        {"Pearl Throw", {}, "Enable and assign BD. One pearl in your current look direction; no aim adjustment."},
        {"AirStuck", {"Air action key"}, "Assign an action key. Near any valid target. Up to 3 seconds."},
        {"Combat Check", {}, "Close the menu and aim at a target to read the live status."},
        {"Screen buttons", {"Кнопки на экране","Дистанция F5","Move screen buttons"}},
    })
    local cosmetics={
        {"Мой облик",{"Персонаж","Анимация тела"}},
        {"Wings", {"Wing style","Wing color","Wing size","Отступ от спины","Защита у стен","Wing motion","Flap speed","Hide elytra"}, "Local wings. Zoom out to third person. Size from 0.5 to 2. During Boost enable Keep Wings."},
        {"Питомец",{"Вид питомца","Передвижение","Размер питомца","Сторона"}},
        {"Шляпа",{"Головной убор","Посадка"}},
        {"Цвет аксессуаров",{"Цвет аксессуаров"}},
        {"Логотип LUCID",{"Связь","Обмен с друзьями"}},
    }
    for _,group in ipairs(cosmetics) do
        local row=visualPage:FindFirstChild("Function:"..group[1])
        if row then row.Parent=profiles.cosPage end
        for _,name in ipairs(group[2]) do
            local option=visualPage:FindFirstChild("Option:"..name)
            if option then option.Parent=profiles.cosPage end
        end
    end
    arrange(profiles.cosPage,cosmetics)
    arrange(visualPage, {
        {"Траектория перла",{"Показывать","Скорость жемчуга","Гравитация"}},
        {"NoRender",{}},
        {"FPS Boost", {"Visual selection","Performance level","Pause target effects","Keep Aspect Ratio","Keep Wings","Keep Outfit","Keep Pet","Keep Hat","Keep Left Hand","Keep Right Hand","Keep Pearl path","Keep NoRender","Keep Custom Fog","Keep World Fog","Keep Atmosphere","Keep Shaders","Keep Sky","Keep World Particles","Keep Jump particles","Keep Place Effect","Keep Water Style","Keep Ambient Glow","Keep Block Outline","Keep Aurora Sky","Keep World Palette","Keep Hit Effects","Keep Kill Effects","Keep Menu blur"}, "Keep On lets an enabled effect run during Boost. Enable the effect separately. Off pauses it until Boost ends."},
        {"Custom Fog", {"Custom fog color","Density (%)","Distance (studs)"}, "Use #B7B7F9 or 183,183,249. Density sets the fog level at the chosen distance. Disable to restore World Fog."},
        {"Left Hand", {"Left color","Left glow (0-3)","Left material","Left transparency (%)","Left Rainbow","Left speed"}, "HEX or RGB. Rainbow speed from 0.1 to 10."},
        {"Right Hand", {"Right color","Right glow (0-3)","Right material","Right transparency (%)","Right Rainbow","Right speed"}, "HEX or RGB. Rainbow speed from 0.1 to 10."},
        {"Butterflies", {"Wing palette", "Swarm size"}},
        {"Footprints", {"Print color", "Print duration"}},
        {"Constellations", {"Star color", "Star lines"}},
        {"Block Outline", {"Outline color", "Outline shader", "Line width"}},
        {"World Particles", {"Particle density"}},
        {"Atmosphere", {"Atmosphere", "Intensity", "Rain puddles"}, "Auto adds wet surfaces during Heavy Rain. Manual follows Wet Ground."},
        {"Shaders", {"Shaders"}}, {"Sky", {"Sky","Hour","Minute","Season","Season strength","Brightness"}},
        {"Aspect Ratio", {"Aspect Ratio", "Width multiplier", "Custom width", "Custom height"}, "Full screen stretch. Unsupported cameras use gentle zoom. Select Native to reset."},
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
        {"Key Bind HUD", {"Key Bind position", "Key Bind size"}},
    })
    arrange(vmPage, {
        {"ViewModel", {"Edit hand", "Offset X", "Offset Y", "Offset Z", "Scale", "Pitch", "Yaw", "Roll", "Reset selected hand"}},
        {"Swing", {"Swing", "Preview swing"}},
    })
end)()

profiles.tab=plainButton(frame,"Configs",UDim2.fromOffset(424,54),UDim2.fromOffset(103,35))
utility.explain(profiles.tab,"Цвета меню и HUD, сохранение и загрузка настроек.")
profiles.tab.TextSize=13;profiles.motion.hover(profiles.tab)
;(function()
    local button=plainButton(frame,"Unload",UDim2.new(1,-88,0,57),UDim2.fromOffset(72,29))
    button.TextSize=13;profiles.motion.hover(button)
    utility.explain(button,"Полностью выключить скрипт и убрать его интерфейс.")
    button.Name = "UnloadButton"
    button.TextColor3 = palette.error
    button.BackgroundTransparency = .30
    button.AutoButtonColor = true
    profiles.lifecycle.connect(button.Activated, function()
        button.Text = "Unloading"
        button.Active = false
        profiles.lifecycle.unload(false)
    end)
end)()
utility.layoutSidebar=plainButton(frame,"Move UI",UDim2.new(1,-174,0,57),UDim2.fromOffset(80,29))
utility.explain(utility.layoutSidebar,"Переместить кнопки на экране.")
utility.layoutSidebar.TextSize=13;profiles.motion.hover(utility.layoutSidebar)
utility.layoutSidebar.BackgroundTransparency = .30
utility.layoutSidebar.AutoButtonColor = true
profiles.tab.TextXAlignment=Enum.TextXAlignment.Center
profiles.marker = combatMark:Clone()
profiles.marker.Parent = profiles.tab
profiles.page = make("ScrollingFrame", frame, {Name="Configs", BackgroundTransparency=1, BorderSizePixel=0,
    Position=UDim2.fromOffset(15,132),Size=UDim2.fromOffset(715,305),CanvasSize=UDim2.fromOffset(0,305),
    ScrollBarThickness=2,ScrollBarImageColor3=palette.muted,ScrollingDirection=Enum.ScrollingDirection.Y,Visible=false})

;(function() local row=utility.shortcutRow(profiles.page,"GUI menu key","menuUseKey",228,nil,nil);utility.explain(row,"Назначить клавишу открытия меню. По умолчанию правый Shift.");row.Size=UDim2.fromOffset(308,34) end)()
-- Session roster. Stable account IDs, one list shared with Friend Mark.
;(function()
    local friends=profiles.friendMarks
    local launch=plainButton(profiles.page,"Друзья  →",UDim2.fromOffset(3,266),UDim2.fromOffset(308,35))
    launch.TextSize=14;launch.BackgroundTransparency=.08
    local panel=make("Frame",frame,{Name="Friends",Position=UDim2.fromOffset(10,98),Size=UDim2.fromOffset(726,344),
        BackgroundColor3=palette.glass,BorderSizePixel=0,Active=true,Visible=false,ZIndex=30})
    round(panel,12)
    make("UIStroke",panel,{Color=palette.line,Transparency=.35})
    local function btn(parent,text,x,y,w)
        local b=plainButton(parent,text,UDim2.fromOffset(x,y),UDim2.fromOffset(w,36))
        b.BackgroundTransparency=.09;b.TextSize=14;b.AutoButtonColor=true;b.ZIndex=4
        return b
    end
    local closePanel=btn(panel,"Закрыть",603,9,108)
    local title=label(panel,"Друзья",18,UDim2.fromOffset(17,9),UDim2.fromOffset(550,34),palette.text,Enum.Font.GothamBold)
    local box=make("TextBox",panel,{Text="",PlaceholderText="@ник игрока с сервера",ClearTextOnFocus=false,
        TextColor3=palette.text,PlaceholderColor3=palette.muted,BackgroundColor3=palette.surface,TextSize=14,
        Font=Enum.Font.Gotham,Position=UDim2.fromOffset(16,54),Size=UDim2.fromOffset(251,36),BorderSizePixel=0})
    round(box,8)
    local add=btn(panel,"＋",273,54,63)
    local bind=btn(panel,"BD",369,54,342)
    local entry=profiles.binds.names["Friend Mark"]
    local state=label(panel,"",12,UDim2.fromOffset(17,307),UDim2.fromOffset(690,30),palette.muted)
    local function list(x,name)
        label(panel,name,12,UDim2.fromOffset(x,94),UDim2.fromOffset(330,25),palette.muted)
        return make("ScrollingFrame",panel,{BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.fromOffset(x,120),
            Size=UDim2.fromOffset(342,182),CanvasSize=UDim2.fromOffset(0,0),ScrollBarThickness=4,ScrollBarImageColor3=palette.accent})
    end
    local server=list(16,"На сервере")
    local saved=list(369,"Мои друзья")
    local known={}
    local function query() return box.Text:lower():match("^%s*@?(.-)%s*$") end
    local function toggle(id)
        local marked,err=friends.toggle(id)
        if marked==nil then state.Text=err;return end
        state.Text=marked and "Игрок добавлен в список LUCID" or "Отметка снята"
        if friends.hide then friends.hide() end
    end
    local function row(parent,index,name,id)
        local item=btn(parent,"",0,index*43,331)
        label(item,name,13,UDim2.fromOffset(12,0),UDim2.new(1,-53,1,0),palette.text)
        local sign=label(item,parent==saved and "−" or "+",22,UDim2.new(1,-39,0,0),UDim2.fromOffset(35,35),parent==saved and palette.error or palette.accent)
        sign.TextXAlignment=Enum.TextXAlignment.Center
        item.Activated:Connect(function() toggle(id) end)
    end
    local function fill()
        if not panel.Visible then return end
        server:ClearAllChildren();saved:ClearAllChildren()
        local q=query()
        local n,k=0,0
        local players=Players:GetPlayers()
        table.sort(players,function(a,b)return a.Name:lower()<b.Name:lower() end)
        for _,p in ipairs(players) do
            known[p.UserId]=p.Name
            if p~=Players.LocalPlayer and not friends.ids[p.UserId] and
                (p.Name:lower():find(q,1,true) or p.DisplayName:lower():find(q,1,true)) then
                row(server,n,"@"..p.Name.."   "..p.DisplayName,p.UserId);n=n+1
            end
        end
        for _,id in ipairs(friends.capture()) do
            row(saved,k,known[id] and "@"..known[id] or "ID "..tostring(id),id);k=k+1
        end
        title.Text="Друзья   /   "..k
        server.CanvasSize=UDim2.fromOffset(0,n*43);saved.CanvasSize=UDim2.fromOffset(0,k*43)
        if n==0 then label(server,"Нет совпадений",13,UDim2.fromOffset(5,0),UDim2.fromOffset(320,35),palette.muted) end
        if k==0 then label(saved,"Здесь будут отмеченные игроки",13,UDim2.fromOffset(5,0),UDim2.fromOffset(320,35),palette.muted) end
    end
    local function addByName()
        local q=query()
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=Players.LocalPlayer and p.Name:lower()==q then
                if friends.ids[p.UserId] then state.Text="Уже в списке";return end
                toggle(p.UserId);box.Text="";return
            end
        end
        state.Text="Введи полный @ник или нажми + рядом с игроком."
    end
    local function dismiss()
        panel.Visible=false
        if profiles.binds.pending==entry then profiles.binds.cancel() end
        if box:IsFocused() then box:ReleaseFocus(false) end
    end
    local function open()
        panel.Visible=true
        state.Text="Назначь BD, закрой меню и наведи прицел на игрока. Повторное нажатие снимает отметку."
        fill()
    end
    utility.hideRoster=dismiss
    local prior=friends.onChanged
    friends.onChanged=function() if prior then prior() end;friends.visibleEntities=nil;fill() end
    local connect=profiles.lifecycle.connect
    connect(launch.Activated,open)
    connect(utility.friendPanelButton.Activated,open)
    connect(closePanel.Activated,dismiss)
    connect(box:GetPropertyChangedSignal("Text"),fill)
    connect(add.Activated,addByName)
    connect(box.FocusLost,function(enter) if enter then addByName() end end)
    connect(bind.Activated,function()
        local pending=profiles.binds.pending==entry
        profiles.binds.cancel()
        if not pending then profiles.binds.pending=entry;profiles.binds.caption(entry) end
    end)
    connect(Players.PlayerAdded,function() profiles.lifecycle.defer(fill) end)
    connect(Players.PlayerRemoving,function(p)known[p.UserId]=p.Name;profiles.lifecycle.defer(fill) end)
    connect(RunService.Heartbeat,function()
        if panel.Visible then
            local key=profiles.binds.pending==entry and "Нажми клавишу" or (entry.key and entry.key.Name or "не задан")
            profiles.performance.text(bind,"BD  ·  Отметить под прицелом   /   "..key)
        end
    end)
end)()

local function openTab(which)
    if utility.hideRoster then utility.hideRoster() end
    local motion=profiles.motion
    if motion.activeTab==which then return end
    motion.activeTab=which
    local pages={combat=combatPage,visual=visualPage,vm=vmPage,cos=profiles.cosPage,configs=profiles.page}
    local titles={combat="Бой и управление",visual="Оформление мира",vm="Руки и анимация",cos="Косметика",configs="Профили"}
    for name,page in pairs(pages) do
        motion.clear(page,"slide")
        page.Visible=name==which
        page.Position=UDim2.fromOffset(name==which and 21 or 15,132)
        local inspector=motion.inspectors[page]
        if inspector then inspector.panel.Visible=name==which end
    end
    motion.pageTitle.Text=titles[which] or which
    motion.tween(pages[which],"slide",{Position=UDim2.fromOffset(15,132)},.18)
    local function paintTab(tab,marker,active)
        marker.Visible=true
        tab.BackgroundColor3=palette.accentDark;motion.tween(tab,"selected",{BackgroundTransparency=active and .23 or 1,TextColor3=active and palette.text or palette.muted},.16)
        motion.tween(marker,"selected",{BackgroundTransparency=active and 0 or 1},.16)
    end
    paintTab(combatTab,combatMark,which=="combat")
    paintTab(visualTab,visualMark,which=="visual")
    paintTab(vmTab,vmMark,which=="vm")
    paintTab(profiles.cosTab,profiles.cosMark,which=="cos")
    paintTab(profiles.tab,profiles.marker,which=="configs")
end
profiles.lifecycle.connect(combatTab.Activated, function() openTab("combat") end)
profiles.lifecycle.connect(visualTab.Activated, function() openTab("visual") end)
profiles.lifecycle.connect(vmTab.Activated, function() openTab("vm") end)
profiles.lifecycle.connect(profiles.cosTab.Activated,function() openTab("cos") end)
profiles.lifecycle.connect(profiles.tab.Activated, function() openTab("configs") end)
openTab("combat")

-- === TARGET HUD PORTRAIT ===
;(function()
    local targetHud = make("Frame", root, {
        AnchorPoint = Vector2.new(0.5,0), Position = UDim2.fromScale(0.5,0.57),
        Size=UDim2.fromOffset(234,67),Visible=false,
        BackgroundColor3=palette.glass,BackgroundTransparency=.04,BorderSizePixel=0,
    })
    profiles.targetHud = targetHud
    local targetScale = make("UIScale", targetHud, {Scale = 1})
    profiles.targetScale = targetScale
    round(targetHud,12)
    make("UIStroke",targetHud,{Color=palette.line,Transparency=.42,Thickness=1})
    local targetPortrait = make("Frame", targetHud, {
        Position=UDim2.fromOffset(9,8),Size=UDim2.fromOffset(43,43),
        BackgroundColor3=palette.surface,BorderSizePixel=0,ClipsDescendants=true,
    })
    round(targetPortrait,9)
    profiles.targetPortrait=targetPortrait
    local targetIcon=label(targetPortrait,"+",25,UDim2.fromScale(0,0),UDim2.fromScale(1,1),palette.muted,Enum.Font.Code)
    targetIcon.TextXAlignment = Enum.TextXAlignment.Center
    local portraitView = make("ViewportFrame", targetPortrait, {
        Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Visible = false,
        Ambient=Color3.fromRGB(180,180,180),LightColor=Color3.fromRGB(255,255,255),
        LightDirection = Vector3.new(-1,-1,1),
    })
    local portraitCamera = make("Camera", portraitView, {FieldOfView = 33})
    portraitView.CurrentCamera = portraitCamera
    profiles.portraitView = portraitView
    profiles.portraitCamera = portraitCamera
    profiles.targetIcon = targetIcon
    local portraitPart, portraitSource, portraitRig, portraitFindAt

    local function setPortrait(target)
        if profiles.performance.pauseTargetEffects() then
            if portraitPart then portraitPart:Destroy();portraitPart=nil end
            portraitSource,portraitRig,portraitFindAt=nil,nil,nil
            if portraitView.Visible then portraitView.Visible=false end
            if not targetIcon.Visible then targetIcon.Visible=true end
            return
        end
        local rig = target and target.highlight and target.highlight.Adornee
        if typeof(rig) ~= "Instance" then rig = target and target.model end
        local source = nil
        local now=time()
        if rig==portraitRig then
            if portraitPart and portraitPart.Parent and portraitSource and portraitSource:IsDescendantOf(rig) then return end
            if portraitSource==nil and portraitFindAt and now-portraitFindAt<1 then return end
        end
        portraitRig=rig;portraitFindAt=now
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
    profiles.setPortrait = setPortrait

    local targetName=label(targetHud,"",15,UDim2.fromOffset(61,7),UDim2.fromOffset(163,23),palette.text,Enum.Font.GothamMedium)
    local targetHP=label(targetHud,"",11,UDim2.fromOffset(61,31),UDim2.fromOffset(92,17),palette.text,Enum.Font.Code)
    local targetMeta=label(targetHud,"",10,UDim2.fromOffset(151,31),UDim2.fromOffset(73,17),palette.muted,Enum.Font.Code)
    targetMeta.TextXAlignment = Enum.TextXAlignment.Right
    profiles.targetName = targetName
    profiles.targetHP = targetHP
    profiles.targetMeta = targetMeta

    local meter = make("Frame", targetHud, {
        Position=UDim2.fromOffset(9,57),Size=UDim2.fromOffset(216,3),
        BackgroundColor3=palette.surface,BorderSizePixel=0,ClipsDescendants=true,
    })
    round(meter,2)
    local meterFill=make("Frame",meter,{Size=UDim2.fromScale(0,1),BackgroundColor3=palette.accent,BorderSizePixel=0})
    round(meterFill,2);profiles.meterFill=meterFill
    local meterTween
    local previousFraction = -1

    local function setHealthMeter(fraction)
        fraction = math.clamp(fraction, 0, 1)
        if fraction == previousFraction then return end
        previousFraction = fraction
        profiles.healthFraction=fraction
        if meterTween then meterTween:Cancel() end
        meterFill.BackgroundColor3=profiles.hudPalette.error:Lerp(profiles.hudPalette.accent,math.min(1,fraction*2))
        targetHP.TextColor3=fraction<.25 and profiles.hudPalette.error or profiles.hudPalette.text
        if fraction == 0 or not targetHud.Visible then
            meterFill.Size = UDim2.fromScale(fraction, 1)
        else
            meterTween = TweenService:Create(meterFill, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Size = UDim2.fromScale(fraction, 1)})
            meterTween:Play()
        end
    end
    profiles.setHealthMeter = setHealthMeter
    profiles.meterTween = function() return meterTween end
end)()

local watermarkOn, hudOn = true, true
local menuOpen = true
paintWatermark(true, false)
paintHud(true, false)
profiles.binds.connect(wmButton, function()
    watermarkOn = not watermarkOn
    watermark.Visible = watermarkOn
    markText.Text = ""
    paintWatermark(watermarkOn, false)
end)
profiles.binds.connect(hudButton, function()
    hudOn = not hudOn
    if not hudOn then profiles.targetHud.Visible = false end
    paintHud(hudOn, false)
end)

local blur
pcall(function()
    blur = make("BlurEffect", Lighting, {Name = "LucidPracticeMenuBlur", Size = 0, Enabled = false})
end)
local blurTween
function utility.updateMenuBlur(value)
    if not blur then return end
    if blurTween then blurTween:Cancel(); blurTween = nil end
    if profiles.performance.paused("blur") then blur.Enabled=false;blur.Size=0;return end
    if value then blur.Enabled=true end
    blurTween=TweenService:Create(blur,TweenInfo.new(.20,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Size=value and 7 or 0})
    blurTween:Play()
    if not value then profiles.motion.after(.21,function() if not menuOpen then blur.Enabled=false end end) end
end
function utility.applyFPSMode(key)
    local perf=profiles.performance
    perf.dirty=true
    if key or perf.appliedBoost~=settings.fpsBoost then
        if key=="allVisuals" then key=nil end
        if not key or key=="keep_aspect" then utility.updateAspect() end
        if utility.updateHands then utility.updateHands() end
        if utility.updateWear then utility.updateWear() end
        if utility.updateOutfit then utility.updateOutfit() end
        perf.appliedBoost=settings.fpsBoost
        if not key or key=="keep_blur" then utility.updateMenuBlur(menuOpen) end
        if onWorldSettingsChanged then
            for _,name in ipairs({"weather","shader","sky"}) do
                if not key or key=="keep_"..name then onWorldSettingsChanged(name) end
            end
            if key=="keep_customFog" or key=="keep_worldFog" then onWorldSettingsChanged("worldFog") end
        end
    end
    profiles.binds.dirty = true
end

-- Local phone camera. Leave the game's controls and PC F5 binding intact.
;(function()
    local prefix="LucidMobileView"..utility.renderSuffix
    local resetStep,viewStep=prefix.."Reset",prefix.."Apply"
    local camera,source,placed
    local lastRig,probeAt,filter,oldChar,oldCamera
    local viewModel,pausedParts,inspectAt=nil,{},0
    local distance=0
    local function restoreView()
        for part,alpha in pairs(pausedParts) do
            if part.Parent and part.LocalTransparencyModifier==1 then part.LocalTransparencyModifier=alpha end
            pausedParts[part]=nil
        end
        inspectAt=0;viewModel=nil
    end
    local function hideView()
        if not utility.findVisualView then return end
        if time()>=inspectAt then
            local vm=utility.findVisualView()
            if vm~=viewModel then restoreView();viewModel=vm end
            inspectAt=time()+.18
            if vm then
                for _,p in ipairs(vm:GetDescendants()) do
                    if p:IsA("BasePart") and pausedParts[p]==nil then pausedParts[p]=p.LocalTransparencyModifier end
                end
            end
        end
        for p,alpha in pairs(pausedParts) do
            if not p.Parent or not p:IsDescendantOf(viewModel) then
                if p.Parent and p.LocalTransparencyModifier==1 then p.LocalTransparencyModifier=alpha end
                pausedParts[p]=nil
            elseif p.LocalTransparencyModifier~=1 then p.LocalTransparencyModifier=1 end
        end
    end
    local function restoreCamera()
        if camera and placed and camera.CFrame==placed then camera.CFrame=source end
        source,placed=nil,nil
    end
    local function stop()
        if utility.thirdPerson then
            profiles.lifecycle.unbindRender(resetStep)
            profiles.lifecycle.unbindRender(viewStep)
            utility.thirdPerson=false
        end
        if utility.resetProjection then utility.resetProjection() end
        restoreCamera()
        restoreView()
        camera,lastRig,filter,oldChar,oldCamera,probeAt=nil,nil,nil,nil,nil,nil
        distance=0
        utility.phoneViewActive=false
    end
    local function update(dt)
        local m=profiles.M
        local cam=workspace.CurrentCamera
        if not cam or not m or (m.Camera and m.Camera.isViewDetached and m.Camera.isViewDetached())
            or (m.Physics and m.Physics.isWorldLoaded and not m.Physics.isWorldLoaded())
            or (m.Entities and m.Entities.isLocalSpectating and m.Entities.isLocalSpectating()) then
            restoreCamera();restoreView();distance=0;utility.phoneViewActive=false;return
        end
        if camera~=cam then restoreCamera();restoreView();camera=cam;distance=0 end
        if placed then restoreCamera() end
        local char=Players.LocalPlayer.Character
        if not filter or oldChar~=char or oldCamera~=cam or time()>=probeAt then
            local rig=utility.localVisualRig and utility.localVisualRig()
            probeAt=time()+.4
            if not filter or rig~=lastRig or oldChar~=char or oldCamera~=cam then
                filter=RaycastParams.new()
                filter.FilterType=Enum.RaycastFilterType.Exclude
                local exclude={cam}
                if char then table.insert(exclude,char) end
                if rig and rig~=char and rig~=workspace then table.insert(exclude,rig) end
                filter.FilterDescendantsInstances=exclude
                filter.IgnoreWater=true
                oldChar,oldCamera,lastRig=char,cam,rig
            end
        end
        local u=math.clamp(tonumber(m.Config and m.Config.studsPerBlock) or 3,.25,32)
        source=cam.CFrame
        local dir=-source.LookVector
        local goal=u*(tonumber(settings.phoneDistance) or 3)
        local hit=workspace:Spherecast(source.Position,u*.145,dir*goal,filter)
        if hit then goal=math.clamp(hit.Distance-u*.06,0,goal) end
        distance=math.min(goal,distance+(goal-distance)*(1-math.exp(-17*math.clamp(dt,.001,.12))))
        if math.abs(goal-distance)<.002 then distance=goal end
        cam.CFrame=source+dir*distance
        placed=cam.CFrame
        utility.phoneViewActive=distance>u*.45
        if utility.phoneViewActive then hideView() else restoreView() end
    end
    function utility.setPhoneCamera(on)
        if not on then stop();return end
        if utility.thirdPerson or not profiles.M then return end
        utility.thirdPerson=true
        -- Restore after the aspect transform has been removed and before camera input.
        profiles.lifecycle.bindRender(resetStep,Enum.RenderPriority.First.Value,restoreCamera)
        profiles.lifecycle.bindRender(viewStep,Enum.RenderPriority.Camera.Value+6,function(dt)
            local ok,err=pcall(update,dt)
            if not ok then
                stop();utility.syncTouch()
                warn("[LUCID F5]",err)
            end
        end)
    end
    profiles.lifecycle.onUnload(stop)
end)()

-- Touch HUD. The registered menu actions remain the sole source of truth.
;(function()
    local input=UserInputService
    local hasPreferred,preferredSignal=pcall(function()
        return input:GetPropertyChangedSignal("PreferredInput")
    end)
    local function touchMode()
        if not input.TouchEnabled then return false end
        if hasPreferred then return input.PreferredInput==Enum.PreferredInput.Touch end
        return not input.KeyboardEnabled or not input.MouseEnabled
    end
    local f5={
        read=function()return utility.thirdPerson==true end,
        toggle=function()utility.setPhoneCamera(not utility.thirdPerson)end
    }
    local function actionFor(key)
        if key=="f5" then return profiles.M and f5 end
        return profiles.actions[key]
    end
    local function create(key,title)
        local b=plainButton(root,"",UDim2.fromScale(.2,.45),UDim2.fromOffset(98,44))
        local lamp=make("Frame",b,{Name="State",Position=UDim2.fromOffset(6,19),Size=UDim2.fromOffset(6,6),BorderSizePixel=0})
        round(lamp,3)
        b.Name="Touch"..title
        b.AnchorPoint=Vector2.new(.5,.5)
        b.Visible=false
        b.ZIndex=4
        b.BackgroundTransparency=.05
        b.Font=Enum.Font.GothamMedium
        local edge=make("UIStroke",b,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1,Transparency=.2})
        local function sync()
            local action=actionFor(key)
            local isOn=action and action.read()
            local theme=profiles.hudPalette
            local state=isOn and "ON" or "OFF"
            if key=="f5" then state=isOn and "3P" or "1P" end
            b.Text=title.."  "..(action and state or "...")
            b.BackgroundColor3=isOn and theme.accentDark or theme.glass
            b.TextColor3=theme.text
            lamp.BackgroundColor3=isOn and theme.accent or theme.muted
            edge.Color=isOn and theme.accent or theme.line
            b.Visible=utility.showPhone and (utility.layoutEditing or not menuOpen)
        end
        profiles.lifecycle.connect(b.Activated,function()
            if menuOpen or utility.layoutEditing or not utility.showPhone or not b.Visible or input:GetFocusedTextBox() then return end
            local action=actionFor(key)
            if not action then return end
            local ok,err=pcall(action.toggle)
            sync()
            if not ok then warn("[LUCID Touch]",title,err) end
        end)
        return b,sync
    end
    local aim,syncAim=create("aim","Aim")
    local trigger,syncTrigger=create("trigger","Trigger")
    local cameraButton,syncCamera=create("f5","F5")
    utility.mobileAim,utility.mobileTrigger,utility.mobileCamera=aim,trigger,cameraButton
    function utility.syncTouch()
        syncAim()
        syncTrigger()
        syncCamera()
    end
    local function updateInput()
        utility.touchMode=touchMode()
        utility.showPhone=settings.phoneControls=="Показать" or (settings.phoneControls=="Авто" and utility.touchMode)
        if not utility.showPhone and utility.thirdPerson then utility.setPhoneCamera(false) end
        gui:SetAttribute("LucidTouchMode",utility.touchMode)
        utility.syncTouch()
        if utility.applyMobileLayout then utility.applyMobileLayout() end
    end
    utility.updateTouchMode=updateInput
    if hasPreferred then profiles.lifecycle.connect(preferredSignal,updateInput) end
    for _,property in ipairs({"TouchEnabled","KeyboardEnabled","MouseEnabled"}) do
        profiles.lifecycle.connect(input:GetPropertyChangedSignal(property),updateInput)
    end
    updateInput()
end)()

local function setMenu(value)
    if value and utility.resetLastHit then utility.resetLastHit() end
    if value and utility.stopWebWalk then utility.stopWebWalk() end
    if not value then profiles.binds.cancel();utility.hideRoster() end
    menuOpen = value
    utility.syncTouch()
    if (value or utility.layoutEditing) and utility.releaseAir then utility.releaseAir("Paused") end
    do
        local motion=profiles.motion
        motion.menuEpoch=motion.menuEpoch+1
        local epoch=motion.menuEpoch
        if value then
            if not frame.Visible then frame.GroupTransparency=1;panelScale.Scale=motion.baseScale*.94 end
            frame.Visible=true
            motion.tween(frame,"menu",{GroupTransparency=0},.20)
            motion.tween(panelScale,"menuScale",{Scale=motion.baseScale},.24)
        else
            motion.tween(frame,"menu",{GroupTransparency=1},.17)
            motion.tween(panelScale,"menuScale",{Scale=motion.baseScale*.96},.18)
            motion.after(.19,function() if motion.menuEpoch==epoch and not menuOpen then frame.Visible=false end end)
        end
        -- During the closing fade, do not accept clicks on hidden controls.
        pcall(function() frame.Interactable=value end)
    end
    utility.mobileElytra.Visible = utility.layoutEditing or (utility.elytraEnabled and not value)
    utility.mobileRocket.Visible = utility.mobileElytra.Visible
    utility.mobileWind.Visible = utility.layoutEditing or (utility.windEnabled and not value)
    profiles.targetHud.Visible = false
    launchIcon.Text = value and "x" or "L"
    utility.updateMenuBlur(value)
end
profiles.lifecycle.connect(close.Activated, function() setMenu(false) end)
profiles.lifecycle.connect(launcher.Activated, function() if not utility.layoutEditing then setMenu(not menuOpen) end end)

-- Active-only key bind HUD, kept separate from the settings window.
;(function()
    local registry = profiles.binds
    local hud = make("Frame",root,{Name="KeyBindHUD",AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-12,0,90),Size=UDim2.fromOffset(220,32),
        Visible=false,ZIndex=4,Active=false})
    glass(hud,12,.04)
    local scale = make("UIScale",hud,{Scale=1})
    local heading=label(hud,"KEY BIND",11,UDim2.fromOffset(10,0),UDim2.new(1,-20,0,28),palette.muted,Enum.Font.GothamMedium)
    hairline(hud,UDim2.fromOffset(10,28),UDim2.new(1,-20,0,1))
    heading.ZIndex = 5
    local body = make("Frame",hud,{BackgroundTransparency=1,Position=UDim2.fromOffset(10,33),
        Size=UDim2.new(1,-20,1,-37),ZIndex=5})
    local function refresh()
        local size = root.AbsoluteSize
        if size.X > 0 and size.Y > 0 then
            local desired = ({Tiny=.65,Small=.82,Normal=1,Large=1.2,XL=1.4})[settings.keyBindSize] or 1
            local baseHeight = math.max(32,hud.Size.Y.Offset)
            scale.Scale = math.min(desired, size.X*.48/220, size.Y*.72/baseHeight)
            local pos = settings.keyBindPosition
            local right = pos:find("right",1,true) ~= nil
            local bottom = pos:find("Bottom",1,true) ~= nil
            local middle = pos:find("Middle",1,true) ~= nil
            local anchorY = bottom and 1 or middle and .5 or 0
            local offsetY = bottom and -12 or middle and 0 or 12
            if pos == "Top right" and watermark.Visible then
                offsetY=watermark.Position.Y.Offset+28*watermarkScale.Scale+8
                scale.Scale = math.min(scale.Scale, math.max(0,size.Y-offsetY-12)/baseHeight)
            end
            hud.AnchorPoint = Vector2.new(right and 1 or 0,anchorY)
            hud.Position = UDim2.new(right and 1 or 0,right and -12 or 12,anchorY,offsetY)
        end
        for _,entry in ipairs(registry.order) do
            if entry.activeWhen then
                local on = entry.activeWhen() == true
                if entry.on ~= on then entry.on = on; registry.dirty = true end
            end
        end
        if not registry.dirty then return end
        registry.dirty = false
        body:ClearAllChildren()
        local y = 0
        hud.BackgroundColor3 = profiles.hudPalette.glass
        heading.TextColor3=profiles.hudPalette.muted
        for _, entry in ipairs(registry.order) do
            if entry.on and entry.key then
                make("Frame",body,{Position=UDim2.fromOffset(0,y+9),Size=UDim2.fromOffset(4,4),BackgroundColor3=profiles.hudPalette.accent,BorderSizePixel=0,ZIndex=6})
                local name=label(body,entry.name,12,UDim2.fromOffset(11,y),UDim2.new(1,-87,0,23),profiles.hudPalette.text)
                local key=label(body,entry.key.Name,11,UDim2.new(1,-74,0,y),UDim2.fromOffset(73,23),profiles.hudPalette.muted,Enum.Font.Code)
                name.ZIndex=6;key.ZIndex=6;key.TextXAlignment=Enum.TextXAlignment.Right
                y += 23
            end
        end
        hud.ClipsDescendants=true
        hud.Visible=y>0
        profiles.motion.tween(hud,"hudSize",{Size=UDim2.fromOffset(220,40+y)},.18)
    end
    local input = profiles.lifecycle.connect(UserInputService.InputBegan, function(event, processed)
        if event.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() then return end
        local key = event.KeyCode
        if registry.pending then
            local entry = registry.pending
            if key == Enum.KeyCode.Unknown then return end
            if key == Enum.KeyCode.Backspace or key == Enum.KeyCode.Delete then
                registry.assign(entry,nil)
            elseif key ~= Enum.KeyCode.Escape then
                local selected = registry.keyFromName(key.Name)
                if not selected then return end
                registry.assign(entry,selected)
            end
            -- Leave capture marked until after this InputBegan dispatch.
            profiles.lifecycle.defer(function()
                if registry.pending == entry then registry.cancel() end
                registry.dirty = true
            end)
            return
        end
        if utility.layoutEditing then return end
        local menu = registry.shortcuts.menuUseKey
        local toggleMenu = menu and menu.key == key
        local canDispatch = not processed
        if canDispatch and not menuOpen and profiles.M then
            local mod = profiles.M.Keybind
            if mod and type(mod.isInputBlocked) == "function" then
                local ok, blocked = pcall(mod.isInputBlocked)
                canDispatch = ok and not blocked
            end
        end
        if canDispatch then
            -- Every matching entry is dispatched once. Switches run before
            -- momentary actions so a shared key can enable and activate a module.
            local function invoke(entry, callback)
                if profiles.lifecycle.state ~= "active" then return end
                local ok, err = pcall(callback)
                if not ok then warn("[LUCID Key Bind]",entry.name,err) end
            end
            for _, entry in ipairs(registry.order) do
                if entry ~= menu and entry.key == key and not entry.settingKey
                    and not entry.keyCallback and entry.callback then
                    invoke(entry, entry.callback)
                end
            end
            for _, entry in ipairs(registry.order) do
                if entry ~= menu and entry.key == key and entry.keyCallback then
                    invoke(entry, entry.keyCallback)
                end
            end
        end
        -- The menu shares the same key without capturing it exclusively.
        -- Keep the original menu state during the action dispatch.
        if toggleMenu and profiles.lifecycle.state == "active" then setMenu(not menuOpen) end
    end)
    local hudTick = 0
    local render = profiles.lifecycle.connect(RunService.Heartbeat, function(dt)
        hudTick = hudTick + dt
        if registry.dirty or hudTick >= profiles.performance.interval(.08,.10,.12) then
            hudTick = 0
            refresh()
        end
    end)
    profiles.lifecycle.onUnload(function()
        input:Disconnect(); render:Disconnect(); registry.cancel()
    end)
    refresh()
end)()

-- === MOBILE LAYOUT / DRAG / RESPONSIVE ===
;(function()
    local controls = {Launcher = launcher, Elytra = utility.mobileElytra, Wind = utility.mobileWind, Rocket = utility.mobileRocket, Air = utility.mobileAir, Aim = utility.mobileAim, Trigger = utility.mobileTrigger, F5 = utility.mobileCamera}
    local overlays = {}
    local activeDrag = nil
    for _, button in pairs(controls) do button.AnchorPoint = Vector2.new(.5,.5) end

    local function defaultPosition(key, bounds, button)
        local wide = bounds.X > bounds.Y
        if key == "Launcher" then
            return Vector2.new(1 - (12 + button.AbsoluteSize.X / 2) / bounds.X, (13 + button.AbsoluteSize.Y / 2) / bounds.Y)
        end
        if key=="Aim" or key=="Trigger" or key=="F5" then
            local x=wide and .365 or .185
            local y=wide and math.max(.36,124/bounds.Y) or .40
            local row=key=="F5" and -1 or key=="Trigger" and 1 or 0
            return Vector2.new(x,y+row*52/bounds.Y)
        end
        if key == "Air" then return Vector2.new(.19,.32) end
        if key == "Rocket" then return Vector2.new(wide and .66 or .60, wide and .46 or .41) end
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
        local name = key == "Launcher" and "L" or key == "Rocket" and "FIRE" or key == "Elytra" and "ELY" or string.upper(key)
        local overlay = plainButton(button, name, UDim2.fromScale(0,0), UDim2.fromScale(1,1))
        overlay.ZIndex = 20; overlay.Visible = false; overlay.Active = true
        overlay.BackgroundColor3 = palette.accentDark; overlay.BackgroundTransparency = .05
        overlay.TextSize = key == "Launcher" and 13 or 11
        overlays[key] = overlay
        local controlKey, controlButton = key, button
        profiles.lifecycle.connect(overlay.InputBegan, function(input)
            if not utility.layoutEditing or activeDrag then return end
            if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            activeDrag = {key = controlKey, button = controlButton, input = input,
                start = Vector2.new(input.Position.X, input.Position.Y),
                origin = controlButton.AbsolutePosition - root.AbsolutePosition + controlButton.AbsoluteSize / 2}
        end)
        if savedMobileLayout[key] then gui:SetAttribute("LucidPosition"..key, savedMobileLayout[key]) end
    end

    local move = profiles.lifecycle.connect(UserInputService.InputChanged, function(input)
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

    local ended = profiles.lifecycle.connect(UserInputService.InputEnded, function(input)
        if activeDrag and (input == activeDrag.input or
            (activeDrag.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)) then
            activeDrag = nil
        end
    end)

    local function setEditing(value)
        utility.layoutDone.Position=UDim2.new(.5,66,0,24)
        utility.layoutReset.Position=UDim2.new(.5,-50,0,24)
        utility.layoutEditing = value
        activeDrag = nil
        for _, overlay in pairs(overlays) do overlay.Visible = value end
        utility.layoutDone.Visible = value;watermark.Visible=watermarkOn and not value
        utility.layoutReset.Visible = value
        utility.windHint.Visible = false
        utility.elytraHint.Visible = false
        utility.rocketHint.Visible = false
        utility.mobileAir.Visible = value
        setMenu(not value)
        utility.applyMobileLayout()
    end

    local function openLayout()
        if utility.busy then return end
        setEditing(true)
    end
    profiles.lifecycle.connect(utility.layoutButton.Activated, openLayout)
    profiles.lifecycle.connect(utility.layoutSidebar.Activated, openLayout)
    profiles.lifecycle.connect(utility.layoutDone.Activated, function() setEditing(false) end)
    profiles.lifecycle.connect(utility.layoutReset.Activated, function()
        activeDrag = nil
        for key in pairs(controls) do savedMobileLayout[key] = nil; gui:SetAttribute("LucidPosition"..key, nil) end
        utility.applyMobileLayout()
    end)
    profiles.lifecycle.onUnload(function() move:Disconnect(); ended:Disconnect(); activeDrag = nil end)
end)()

;(function()
    local dragZone = make("Frame", frame, {
        Position = UDim2.fromOffset(0,0), Size=UDim2.new(1,-49,0,48),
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
    utility.clampPosition = clampPosition

    profiles.lifecycle.connect(dragZone.InputBegan, function(input)
        if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        if dragInput then return end
        dragInput = input
        dragStart = Vector2.new(input.Position.X, input.Position.Y)
        dragOrigin = frame.AbsolutePosition - root.AbsolutePosition + frame.AbsoluteSize / 2
    end)
    local dragMove = profiles.lifecycle.connect(UserInputService.InputChanged, function(input)
        if not dragInput then return end
        if dragInput.UserInputType == Enum.UserInputType.Touch then
            if input ~= dragInput then return end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
        local pos = dragOrigin + delta
        clampPosition(pos.X, pos.Y)
    end)
    local dragEnd = profiles.lifecycle.connect(UserInputService.InputEnded, function(input)
        if input == dragInput then dragInput, dragStart, dragOrigin = nil, nil, nil end
    end)
    profiles.lifecycle.onUnload(function()
        dragMove:Disconnect()
        dragEnd:Disconnect()
    end)
end)()

;(function()
    local previousViewport
    local function updateResponsive()
        local size = root.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 or size == previousViewport then return end
        previousViewport = size
        utility.updateAspect()
        local wide = size.X > size.Y
        local widthLimit=size.X*(wide and .88 or .97)
        local heightLimit=size.Y*(wide and .84 or .76)
        profiles.motion.baseScale=math.max(.25,math.min(1,widthLimit/WINDOW_W,heightLimit/WINDOW_H))
        profiles.motion.clear(panelScale,"menuScale")
        panelScale.Scale=profiles.motion.baseScale*(menuOpen and 1 or .96)
        local hudScale = math.max(0.55, math.min(1, size.X * .42 / 223, size.Y * .13 / 28))
        launcherScale.Scale, watermarkScale.Scale = hudScale, hudScale
        watermark.Position = UDim2.new(.5,0,0,9)
        profiles.targetScale.Scale = math.max(0.45, math.min(1, size.X * .42 / 234, size.Y * .17 / 67))
            * (settings.hudSize == "Small" and .72 or settings.hudSize == "Large" and 1 or .86)
        profiles.targetHud.Position = UDim2.fromScale(0.5, wide and 0.57 or 0.60)
        if utility.applyMobileLayout then utility.applyMobileLayout() end
        if utility.clampPosition then
            utility.clampPosition(frame.Position.X.Scale * size.X, frame.Position.Y.Scale * size.Y)
        end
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
    utility.safeResponsive = safeResponsive
end)()

-- === COMBAT CHECK PANEL ===
;(function()
    local checking = false
    local panel = make("Frame", root, {Name = "LucidCombatCheck", Position = UDim2.fromScale(.02,.07),
        Size = UDim2.fromOffset(286,192), Visible = false, ZIndex = 12})
    glass(panel,10,.04)
    local report = label(panel, "Combat Check", 11, UDim2.fromOffset(8,6), UDim2.new(1,-16,1,-12), palette.text, Enum.Font.GothamMedium)
    report.TextWrapped = true
    report.TextTruncate = Enum.TextTruncate.None
    report.TextYAlignment = Enum.TextYAlignment.Top
    report.ZIndex = 13
    local scale = make("UIScale", panel, {Scale = 1})
    profiles.binds.connect(utility.checkButton, function()
        checking = not checking
        utility.paintCheck(checking, false)
        utility.checkStatus.Text = checking and "Close menu / take screenshot" or "Show live status"
        panel.Visible = checking and not menuOpen and not utility.layoutEditing
    end)
    local elapsed = 0
    local conn = profiles.lifecycle.connect(RunService.RenderStepped, function(dt)
        panel.Visible = checking and not menuOpen and not utility.layoutEditing
        if not panel.Visible then return end
        elapsed += dt
        if elapsed < profiles.performance.interval(.15,.20,.30) then return end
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
    profiles.lifecycle.onUnload(function() conn:Disconnect() end)
end)()

utility.safeResponsive()
;(function()
    local menuOk, menuError = pcall(setMenu, true)
    if not menuOk then warn("[LUCID Menu]", menuError) end
end)()
local uiSizeConnection = profiles.lifecycle.connect(root:GetPropertyChangedSignal("AbsoluteSize"), utility.safeResponsive)
utility.safeResponsive()

;(function()
    local frames,elapsed,pingElapsed=0,0,1
    local ping
    local stats
    pcall(function() stats=game:GetService("Stats") end)
    local function readPing()
        local ok,value=pcall(function() return stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
        if ok and type(value)=="number" and value==value and value>=0 and value<math.huge then return value end
        return nil
    end
    local fpsConnection=profiles.lifecycle.connect(RunService.RenderStepped,function(dt)
        if dt<=0 then return end
        frames=frames+1;elapsed=elapsed+dt;pingElapsed=pingElapsed+dt
        if elapsed<profiles.performance.interval(.4,.65,.85) then return end
        local fps=frames/elapsed
        frames,elapsed=0,0
        if not watermarkOn then return end
        local mode=settings.watermarkStyle
        if (mode=="FPS + Ping" or mode=="Ping") and pingElapsed>=1 then
            ping=readPing();pingElapsed=0
        end
        profiles.badge.update(mode,fps,ping)
    end)
    profiles.lifecycle.onUnload(function()
        uiSizeConnection:Disconnect()
        fpsConnection:Disconnect()
        if blurTween then blurTween:Cancel() end
        if blur then blur:Destroy() end
    end)
end)()

-- === WEATHER / SHADER / SKY / FOG ===
;(function()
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
    utility.applyWeather = applyWeather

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
            Natural = {tint=Color3.fromRGB(255,253,250), brightness=.012, contrast=.055, saturation=.075, bloom=.045, rays=0},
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

    local requestedClock
    local function applySky(mode)
        local paused=profiles.performance.paused("sky")
        local season=paused and "None" or settings.season
        local signature=table.concat({mode,season,settings.seasonStrength,settings.skyHour,settings.skyMinute,settings.skyLight},"/")
        if appliedSky==signature then return end
        local hours={Dawn=6,Day=12.5,Sunset=18,Night=0,Custom=tonumber(settings.skyHour)+tonumber(settings.skyMinute)/60}
        requestedClock=hours[mode]
        if requestedClock then
            if savedClockTime==nil then savedClockTime=Lighting.ClockTime end
            Lighting.ClockTime=requestedClock
        elseif savedClockTime~=nil then
            Lighting.ClockTime=savedClockTime
            savedClockTime=nil
        end
        local light=paused and 0 or tonumber(settings.skyLight)/100
        if mode=="Default" and season=="None" and light==0 then
            destroyEffect(skyGrade);skyGrade=nil
        else
            local white=Color3.fromRGB(255,255,255)
            local tones={Dawn=Color3.fromRGB(255,229,218),Sunset=Color3.fromRGB(255,215,185),Night=Color3.fromRGB(192,208,255)}
            local t=tones[mode] or white
            local seasons={
                Winter={209,231,255,-.17,.025},Spring={243,255,230,.12,.02},
                Summer={255,244,217,.16,.025},Autumn={255,212,169,.11,-.01}
            }
            local p=seasons[season]
            local strength=tonumber(settings.seasonStrength:match("%d+"))/100
            local sat=0
            if p then
                local c=white:Lerp(Color3.fromRGB(p[1],p[2],p[3]),strength)
                t=Color3.new(t.R*c.R,t.G*c.G,t.B*c.B)
                sat=p[4]*strength
                light=light+p[5]*strength
            end
            skyGrade=skyGrade or make("ColorCorrectionEffect",Lighting,{Name="LucidSkyGrade"})
            skyGrade.TintColor=t
            skyGrade.Brightness=light+(({Day=.02,Sunset=.015,Night=-.06})[mode] or 0)
            skyGrade.Saturation=sat
            skyGrade.Contrast=.02
        end
        appliedSky=signature
    end
    profiles.lifecycle.connect(Lighting:GetPropertyChangedSignal("ClockTime"),function()
        if requestedClock and math.abs(Lighting.ClockTime-requestedClock)>.002 then
            savedClockTime=Lighting.ClockTime
            Lighting.ClockTime=requestedClock
        end
    end)
    ;(function()
        local fogObject, fogOriginal
        local fogPalettes = {
            Mist = {Color3.fromRGB(217,226,233), Color3.fromRGB(161,181,196)},
            Lavender = {Color3.fromRGB(218,208,239), Color3.fromRGB(155,145,194)},
            Blue = {Color3.fromRGB(192,221,238), Color3.fromRGB(104,151,186)},
            Amber = {Color3.fromRGB(241,222,193), Color3.fromRGB(190,157,120)},
        }
        local fogStrength = {Light = {.26,.9}, Dense = {.42,2.1}, Heavy = {.56,3.3}}
        -- Custom distance fog temporarily suspends Atmosphere. Restore it
        -- before weather changes, preset fog changes and unload.
        local light=Lighting
        local original,atmospheres
        local function updateFog(enabled)
            local fog={on=enabled,color=Color3.fromHex(settings.customFogColor:sub(2)),density=settings.customFogDensity,distance=settings.customFogDistance}
            if fog.on and fog.density>0 then
                if not original then
                    original={light.FogStart,light.FogEnd,light.FogColor}
                    atmospheres={}
                    for _,a in ipairs(light:GetChildren()) do
                        if a:IsA("Atmosphere") then
                            table.insert(atmospheres,a)
                            a.Parent=nil
                        end
                    end
                end
                light.FogColor=fog.color
                light.FogStart=0
                -- Density determines how much fog has accumulated at the chosen distance.
                light.FogEnd=fog.distance*100/fog.density
            elseif original then
                light.FogStart,light.FogEnd,light.FogColor=table.unpack(original)
                for _,a in ipairs(atmospheres) do
                    pcall(function() if not a.Parent then a.Parent=light end end)
                end
                original,atmospheres=nil,nil
            end
        end
        function utility.clearWorldFog()
            if original then updateFog(false) end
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
            if settings.customFog and not profiles.performance.paused("customFog") then updateFog(true);return end
            local strength = not profiles.performance.paused("worldFog") and fogStrength[settings.worldFog]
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
    end)()

    onWorldSettingsChanged = function(key)
        local isWeather = key == "weather" or key == "weatherLevel"
        local isFog = key == "worldFog" or key == "fogColor" or key == "customFog"
        local title = isFog and "World Fog" or isWeather and "Atmosphere" or key == "shader" and "Shaders" or "Sky"
        local ok, err = pcall(function()
            if isFog then
                utility.applyWorldFog()
            elseif isWeather then
                utility.clearWorldFog()
                applyWeather(profiles.performance.paused("weather") and "Off" or settings.weather)
                utility.applyWorldFog()
            elseif key == "shader" then
                applyShader(profiles.performance.paused("shader") and "Off" or settings.shader)
            else
                applySky(profiles.performance.paused("sky") and "Default" or settings.sky)
            end
        end)
        if not ok then
            warn("[LUCID " .. title .. "]", err)
            if isFog then
                pcall(utility.clearWorldFog)
                if settings.customFog then
                    settings.customFog=false
                    profiles.switches.customFog(false,true)
                    pcall(utility.applyWorldFog)
                else settings.worldFog = "Off" end
            elseif isWeather then
                pcall(utility.clearWorldFog); pcall(clearWeather); appliedWeather = nil; settings.weather = "Off"
                pcall(utility.applyWorldFog)
            elseif key == "shader" then
                pcall(clearShader); appliedShader = nil; settings.shader = "Off"
            else
                requestedClock=nil;pcall(destroyEffect,skyGrade);skyGrade=nil;appliedSky=nil; settings.sky = "Default"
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

    local weatherConnection = profiles.performance.visual("weather",function(dt)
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

    profiles.lifecycle.onUnload(function()
        weatherConnection:Disconnect()
        utility.clearWorldFog()
        clearWeather()
        clearShader()
        requestedClock=nil
        destroyEffect(skyGrade)
        if savedClockTime ~= nil then
            pcall(function() Lighting.ClockTime = savedClockTime end)
            savedClockTime = nil
        end
    end)
end)()

-- Local cosmetics: shared rig lookup for hands, skins and wings.
;(function()
    local player=Players.LocalPlayer
    local function token(n) return tostring(n or ""):lower():gsub("[^%w]","") end
    utility.visualToken=token
    local arms={leftarm="Left",lefthand="Left",leftupperarm="Left",leftlowerarm="Left",larm="Left",handleft="Left",
        rightarm="Right",righthand="Right",rightupperarm="Right",rightlowerarm="Right",rarm="Right",handright="Right",arm="Right",hand="Right"}
    function utility.armSide(obj) return arms[token(obj.Name)] end
    local function findView()
        local cam=workspace.CurrentCamera
        if not cam then return end
        return cam:FindFirstChild("Viewmodel") or cam:FindFirstChild("ViewModel")
            or cam:FindFirstChild("viewmodel") or cam:FindFirstChild("ViewModel",true)
            or cam:FindFirstChild("Viewmodel",true)
    end
    utility.findVisualView=findView
    local function gameRig()
        local m=profiles.M
        if not m or not m.Entities or not m.Entities.getEntityViewList_5 then return end
        local ok,list=pcall(m.Entities.getEntityViewList_5)
        if ok and type(list)=="table" then
            for _,e in pairs(list) do
                local id=type(e)=="table" and e.player
                if type(id)=="table" then id=id.UserId or id.userId end
                if id==player or id==player.UserId or id==tostring(player.UserId) or id==player.Name then
                    local rig=e.model or (e.highlight and e.highlight.Adornee)
                    if typeof(rig)=="Instance" and rig.Parent and rig:IsDescendantOf(workspace) then return rig,e end
                    return nil,e
                end
            end
        end
    end
    utility.localVisualRig=gameRig
    local function torso(rig)
        if not rig then return end
        for _,name in ipairs({"UpperTorso","Torso","Body","Chest","HumanoidRootPart","RootPart","Root"}) do
            local p=rig:FindFirstChild(name,true)
            if p and p:IsA("BasePart") then return p end
        end
        if rig:IsA("Model") then return rig.PrimaryPart end
        if rig:IsA("BasePart") then return rig end
    end
    local colors,items,watchers={},{},{}
    local materials={Smooth=Enum.Material.SmoothPlastic,Glass=Enum.Material.Glass,Neon=Enum.Material.Neon}
    local function release(p)
        local r=items[p]
        if not r then return end
        items[p]=nil
        if r.light then r.light:Destroy() end
        if r.halo then r.halo:Destroy() end
        if r.saved then
            pcall(function() p.Color=r.saved[1];p.Material=r.saved[2];p.Transparency=r.saved[3] end)
        end
    end
    local function register(p,root)
        if items[p] or not p:IsA("BasePart") or p:FindFirstAncestorOfClass("Tool") or p:FindFirstAncestorOfClass("Accessory") then return end
        local node=p
        while node and node~=root do
            local n=token(node.Name)
            if n:find("item",1,true) or n:find("weapon",1,true) or n=="handle" then return end
            local side=arms[n]
            if side then
                items[p]={side=side,key=side:lower().."Hand",root=root}
                return
            end
            node=node.Parent
        end
    end
    local function watch(key,root)
        local w=watchers[key]
        if w and w.root==root then return end
        if w then
            w.add:Disconnect();w.remove:Disconnect()
            for p,r in pairs(items) do if r.root==w.root then release(p) end end
            watchers[key]=nil
        end
        if root then
            watchers[key]={root=root,add=profiles.lifecycle.connect(root.DescendantAdded,function(p)register(p,root)end),
                remove=profiles.lifecycle.connect(root.DescendantRemoving,release)}
            for _,p in ipairs(root:GetDescendants()) do register(p,root) end
        end
    end
    local function paint()
        local lights={}
        local reset={}
        local now=time()
        for p,r in pairs(items) do
            local key=r.key
            if not p.Parent then release(p)
            elseif settings[key.."On"] and not profiles.performance.paused(key.."On") and (r.saved or p.Transparency<1) then
                if not r.saved then r.saved={p.Color,p.Material,p.Transparency} end
                local alpha=settings[key.."Alpha"]/100
                local tint=colors[key]
                if settings[key.."Rainbow"]=="On" then tint=Color3.fromHSV((now*settings[key.."Speed"]/6)%1,.76,1) end
                local mat=materials[settings[key.."Material"]]
                if p.Material~=mat then p.Material=mat end
                if p.Color~=tint then p.Color=tint end
                if p.Transparency~=alpha then p.Transparency=alpha end
                local strength=settings[key.."Glow"]
                if strength>0 and alpha<1 and p.LocalTransparencyModifier<1 then
                    if not r.halo or not r.halo.Parent then
                        r.halo=make("Highlight",p,{Name="LucidHandGlow",Adornee=p,DepthMode=Enum.HighlightDepthMode.Occluded})
                    end
                    local halo=r.halo
                    halo.FillColor=tint;halo.OutlineColor=tint
                    halo.FillTransparency=1-(1-alpha)*math.min(.65,.2*strength)
                    halo.OutlineTransparency=1-(1-alpha)*math.min(.95,.65*strength)
                    lights[r.root]=lights[r.root] or {}
                    if not lights[r.root][key] then
                        lights[r.root][key]=true
                        if not r.light or not r.light.Parent then
                            r.light=make("PointLight",p,{Name="LucidHandLight",Shadows=false,Range=5})
                        end
                        r.light.Brightness=strength*(1-alpha);r.light.Color=tint
                    elseif r.light then r.light:Destroy();r.light=nil end
                else
                    if r.light then r.light:Destroy();r.light=nil end
                    if r.halo then r.halo:Destroy();r.halo=nil end
                end
            elseif r.saved then
                reset[p]=r.root
            end
        end
        for p,root in pairs(reset) do release(p);register(p,root) end
    end

    -- Two articulated wings. Authored in local torso units, with separate
    -- tapered feathers, dark coverts and luminous shafts on both sides.
    local wings,panels,anchor,builtScale,shade,design
    local phase,last=0,time()
    local covers,hidden,outfitHidden={},{},{}
    local function reveal()
        for p,alpha in pairs(hidden) do
            pcall(function() if outfitHidden[p]==nil and p.LocalTransparencyModifier==1 then p.LocalTransparencyModifier=alpha end end)
            hidden[p]=nil
        end
    end
    local function trackGlider(rig,char)
        local nextParts={}
        if settings.wingHideElytra=="On" then
            local ok,worn=pcall(function()
                local m=profiles.M
                local info=m.Items[m.Inventory.getWornItemId("chest")]
                return info and info.kind=="glider"
            end)
            local function scan(root)
                if not root or root==workspace then return end
                for _,p in ipairs(root:GetDescendants()) do
                    if p:IsA("BasePart") then
                        local node,matched=p,false
                        while node and node~=root do
                            if node:IsA("Tool") then matched=false;break end
                            local n=token(node.Name)
                            if n:find("elytr",1,true) or n:find("glider",1,true)
                                or (ok and worn and (n=="leftwing" or n=="rightwing" or n=="wingleft" or n=="wingright")) then
                                matched=true
                            end
                            node=node.Parent
                        end
                        if matched then nextParts[p]=root end
                    end
                end
            end
            scan(rig)
            if char~=rig then scan(char) end
        end
        for p in pairs(hidden) do if not nextParts[p] then reveal();break end end
        covers=nextParts
    end
    local function conceal()
        for p,root in pairs(covers) do
            if p.Parent and p:IsDescendantOf(root) then
                if hidden[p]==nil then hidden[p]=outfitHidden[p] or p.LocalTransparencyModifier end
                if p.LocalTransparencyModifier~=1 then p.LocalTransparencyModifier=1 end
            else
                covers[p]=nil
                if hidden[p]~=nil then if outfitHidden[p]==nil then p.LocalTransparencyModifier=hidden[p] end;hidden[p]=nil end
            end
        end
    end
    local function clearWings()
        reveal()
        covers={}
        if panels then for _,model in pairs(panels) do if not model.Parent then model:Destroy() end end end
        if wings then wings:Destroy() end
        wings,panels,anchor,builtScale,shade=nil,nil,nil,nil,nil
    end
    function utility.makePlumes(scale,shade,design)
        local accent=Color3.fromHex(shade:sub(2))
        local dark=Color3.fromRGB(20,19,45)
        local white=Color3.fromRGB(232,249,255)
        local wings=make("Folder",nil,{Name="LucidWings"})
        local panels={}
        for _,sign in ipairs({-1,1}) do
            local model=make("Model",wings,{Name=sign<0 and "LeftWing" or "RightWing"})
            panels[sign]=model
            local function segment(x,y,u,v,width,z,color,neon,soft)
                local a=Vector3.new(sign*x,y,z)*scale
                local b=Vector3.new(sign*u,v,z)*scale
                local d=b-a
                local cf=CFrame.new((a+b)*.5)*CFrame.Angles(0,0,math.atan2(-d.X,d.Y))
                make("Part",model,{Shape=soft and Enum.PartType.Ball or Enum.PartType.Block,Name=neon and "Lumen" or "Feather",Anchored=true,CanCollide=false,CanTouch=false,
                    CanQuery=false,CastShadow=false,Size=Vector3.new(width*scale,d.Magnitude,(neon and .055 or .105)*scale),
                    CFrame=cf,Color=color,Material=neon and Enum.Material.Neon or Enum.Material.SmoothPlastic})
            end
            if design=="Seraph" then
                -- Layered primaries and shorter coverts, swept up at the tips.
                for i=0,10 do
                    local t=i/10
                    local x=.09+1.67*t
                    local y=.04+1.25*t+.30*math.sin(math.pi*t)
                    local u=.60+3.45*t-.26*math.sin(math.pi*t)
                    local v=-1.85+2.55*t+1.80*t^3
                    local z=.18*t
                    local mid=dark:Lerp(accent,.24+.53*t)
                    local tip=accent:Lerp(white,.18+.48*t)
                    segment(x,y,u,v,.43-.12*t,z,mid,false,true)
                    segment(x+(u-x)*.47,y+(v-y)*.47,u,v,.17,z+.037,tip,false,true)
                    segment(x,y,u,v,.035,z+.065,tip,true,true)
                    local rx,ry=x*.88,y*.93
                    segment(rx,ry,x+(u-x)*.55,y+(v-y)*.55,.36,z+.13,dark:Lerp(accent,.16+.42*t),false,true)
                end
                for i=0,5 do
                    local t=i/6
                    local q=(i+1)/6
                    local x,y=2.7*t,1.67*t+.25*math.sin(math.pi*t)
                    local u,v=2.7*q,1.67*q+.25*math.sin(math.pi*q)
                    segment(x,y,u,v,.15,.37,accent,false)
                    segment(x,y,u,v,.048,.44,accent:Lerp(white,.58),true)
                end
                segment(.03,-.21,.20,.35,.29,.45,white,true,true)
            else
            for i=0,8 do
                local t=i/8
                local x=.12+1.84*t
                local y=.04+1.28*t+.17*math.sin(math.pi*t)
                local u=x+.53+1.16*t
                local v=y-1.82+2.55*t*t
                local z=.11*t
                local tone=dark:Lerp(accent,.24+.46*t)
                local mx,my=x+(u-x)*.74,y+(v-y)*.74
                segment(x,y,mx,my,.29,z,tone,false)
                segment(mx-.04,my+.045,u,v,.15,z,tone:Lerp(accent,.4),false)
                segment(x,y,u,v,.032,z+.069,accent:Lerp(white,.38*t),true)
            end
            segment(0,0,1.30,1.09,.24,.14,dark,false)
            segment(1.25,1.05,2.77,1.79,.19,.14,dark,false)
            segment(0,0,1.30,1.09,.06,.22,accent,true)
            segment(1.27,1.07,2.77,1.79,.045,.22,accent,true)
            end
            model.WorldPivot=CFrame.identity
        end
        return wings,panels
    end
    local function build(base,scale)
        clearWings()
        anchor,builtScale,shade,design=base,scale,settings.wingTint,settings.wingDesign
        wings,panels=utility.makePlumes(scale,shade,design)
    end
    -- Prefer the rendered local avatar. The view and physics clocks can differ.
    local proxy={Name="LocalVisualAnchor",Parent=true}
    local avatar,entity,headPart,bodyPart,nextScan=nil,nil,nil,nil,-1
    local previous,blend=nil,0
    local function scanAvatar()
        if time()<nextScan and (not avatar or avatar.Parent) then return end
        nextScan=time()+.32
        local model,e=gameRig()
        local rig=model or player.Character
        if rig~=avatar then previous=nil;blend=0 end
        avatar,entity=rig,e
        bodyPart=torso(rig)
        headPart=rig and rig:FindFirstChild("Head",true)
        if headPart and not headPart:IsA("BasePart") then headPart=nil end
    end
    local lastBody,lastTop,oldFeet,oldEye
    local function smooth(old,goal,dt,unit)
        if not old or dt<=0 or (goal.Position-old.Position).Magnitude>unit*.24 then return goal end
        local shift=(goal.Position-old.Position).Magnitude
        local alpha=math.max(1-math.exp(-45*dt),1-.034*unit/math.max(shift,.001))
        local blended=old:Lerp(goal,alpha)
        return CFrame.new(blended.Position)*goal.Rotation
    end
    local function localPose()
        local m=profiles.M
        if not m or not m.Movement or not m.Config then return false end
        local unit=m.Config.studsPerBlock
        if type(unit)~="number" or unit<=0 then return false end
        scanAvatar()
        local move=m.Movement
        local eye=move.getEyePosition_5()*unit
        local look=move.getLookVector()
        local flying=move.isGliding and move.isGliding()
        local feet=move.getPosition and move.getPosition()
        local drawn
        if entity and m.Entities and m.Entities.getEntityDrawPosition then
            local ok,p=pcall(m.Entities.getEntityDrawPosition,entity.id)
            if ok and typeof(p)=="Vector3" then drawn=p end
        end
        if feet then
            local frozen=oldFeet and oldEye and (feet-oldFeet).Magnitude>.001 and (eye-oldEye).Magnitude<.0001
            oldFeet,oldEye=feet,eye
            local height=eye.Y/unit-feet.Y
            if frozen and not flying then height=1.62 end
            if height<.15 or height>2.25 then height=flying and .4 or 1.62 end
            if drawn and (drawn-feet).Magnitude<1.3 and not frozen then
                eye=(drawn+Vector3.new(0,height,0))*unit
            elseif not flying and (frozen or (eye-feet*unit-Vector3.new(0,height*unit,0)).Magnitude>unit*.32) then
                eye=(feet+Vector3.new(0,height,0))*unit
            end
        end
        local flat=Vector3.new(look.X,0,look.Z)
        if flat.Magnitude<.001 then flat=proxy.forward or Vector3.new(0,0,-1) end
        proxy.forward=flat.Unit
        local pose=CFrame.lookAt(eye,eye+proxy.forward)
        local now=time()
        local dt=math.clamp(now-(previous or now),0,.1)
        if previous==nil then blend=flying and 1 or 0
        else blend=blend+((flying and 1 or 0)-blend)*(1-math.exp(-16*dt)) end
        previous=now
        if blend>.001 then
            pose=pose*CFrame.Angles((math.asin(math.clamp(look.Y,-1,1))-math.rad(80))*blend,0,0)
        end
        local body=pose*CFrame.new(0,-.41*unit,0)
        local top=pose*CFrame.new(0,.224*unit,0)
        local depth=.18*unit
        local function near(part,expected)
            return part and part.Parent and (part.CFrame.Position-expected).Magnitude<unit*(entity and .9 or .26)
        end
        if near(bodyPart,body.Position) then
            local b=bodyPart.CFrame
            if bodyPart.Name=="HumanoidRootPart" then b=b*CFrame.new(0,.16*unit,0) end
            if entity or (b.Position-body.Position).Magnitude<unit*.12 then
                body=b
                depth=math.clamp(bodyPart.Size.Z*.5,.14*unit,.36*unit)
            end
        end
        if near(headPart,eye) then
            local head=headPart.CFrame
            top=head*CFrame.new(0,headPart.Size.Y*.5+.036*unit,0)
        end
        if dt>0 or not lastBody or (lastBody.Position-body.Position).Magnitude>unit*.06 then
            lastBody=smooth(lastBody,body,dt,unit)
            lastTop=smooth(lastTop,top,dt,unit)
        end
        body,top=lastBody,lastTop
        proxy.eye,proxy.top,proxy.depth=eye,top,depth
        proxy.CFrame=body
        proxy.Size=Vector3.new(.64,.7,.36)*unit
        return true
    end
    local params,ignoredRig,ignoredChar,ignoredCamera
    local function space(origin,delta)
        if not workspace.Raycast then return 1 end
        if not params or ignoredRig~=avatar or ignoredChar~=player.Character or ignoredCamera~=workspace.CurrentCamera then
            params=RaycastParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            local list={}
            if avatar then table.insert(list,avatar) end
            if player.Character then table.insert(list,player.Character) end
            if workspace.CurrentCamera then table.insert(list,workspace.CurrentCamera) end
            params.FilterDescendantsInstances=list
            ignoredRig,ignoredChar,ignoredCamera=avatar,player.Character,workspace.CurrentCamera
        end
        local hit=workspace:Raycast(origin,delta,params)
        if not hit then return 1 end
        return math.clamp((hit.Distance-.12)/math.max(.001,delta.Magnitude),0,1)
    end
    local limits,fold,scales={},{},{}
    local nextProbe,checkedWing=0,nil
    local function drawWings(dt)
        local cam=workspace.CurrentCamera
        local valid=true
        if anchor==proxy then
            local ok,ready=pcall(localPose)
            valid=ok and ready
        end
        if not valid or not anchor or not anchor.Parent or not cam then
            reveal()
            if wings and wings.Parent then wings.Parent=nil end
            return
        end
        local cf=anchor.CFrame
        local scale=builtScale
        local distance=(cam.CFrame.Position-(anchor==proxy and proxy.eye or cf.Position)).Magnitude
        if distance<math.max(1.65,anchor.Size.Y*.9) then
            reveal()
            if wings.Parent then wings.Parent=nil end
            return
        end
        local now=time()
        dt=math.clamp(dt or now-last,0,.1)
        if settings.wingMotion=="Flap" then phase=(phase+dt*2.35*settings.wingRate)%(2*math.pi) end
        last=now
        local flap=settings.wingMotion=="Flap" and (.205*math.sin(phase)+.043*math.sin(phase*2-.55)) or 0
        local lift=settings.wingMotion=="Flap" and .105*math.cos(phase-.24) or 0
        local baseSize=anchor.Size.X/2
        local depth=anchor==proxy and proxy.depth or anchor.Size.Z*.5
        local gap=({Close=.18,Normal=.32,Armor=.5})[settings.wingGap] or .32
        local h=anchor.Name=="HumanoidRootPart" and .63 or .19
        if checkedWing~=wings then
            checkedWing=wings;limits={};fold={};scales={};nextProbe=0
        end
        local probe=now>=nextProbe
        if probe then nextProbe=now+(settings.fpsBoost and .066 or .032) end
        local shown=false
        for side,model in pairs(panels) do
            local origin=cf*CFrame.new(side*.29*baseSize,h*baseSize,depth+gap*baseSize+.11*scale)
            local target=origin*CFrame.Angles(0,-side*(.43+flap),side*lift)
            if probe then
                local limit=1
                if settings.wingGuard=="On" then
                    if space(cf.Position,origin.Position-cf.Position)<1 then limit=0
                    else
                        local function check(x,y,z)
                            local ray=target:VectorToWorldSpace(Vector3.new(side*x,y,z)*scale)
                            return space(origin.Position,ray)
                        end
                        limit=math.min(check(4.24,2.58,.27),check(3.75,.95,.32),check(2.4,-.78,.26),check(.77,-2.02,.16))
                    end
                end
                limits[side]=limit
            end
            local limit=limits[side] or 1
            local amount=fold[side] or limit
            amount=math.min(limit,amount+(limit-amount)*(1-math.exp(-10*dt)))
            if amount>.993 then amount=1 end
            fold[side]=amount
            if amount<.17 then
                if model.Parent then model.Parent=nil end
            else
                local factor=math.floor(amount*24+.0001)/24
                if (scales[side] or 1)~=factor then
                    model:ScaleTo(factor);scales[side]=factor
                end
                model:PivotTo(target)
                if not model.Parent then model.Parent=wings end
                shown=true
            end
        end
        if not wings.Parent then wings.Parent=workspace end
        if shown then conceal() else reveal() end
    end
    local timer,render,rig
    local function allowed(key) return settings[key] and not profiles.performance.paused(key) end
    -- Local third-person outfits. All pieces are inert and stay outside the character.
    ;(function()
        local shell,groups,style,unit,connection
        local clock,energy,air,prior=0,0,0,nil
        local source,character,due=nil,nil,0
        local function unmask(p)
            local a=outfitHidden[p]
            if a~=nil then
                if hidden[p]~=nil then hidden[p]=a
                elseif p.Parent and p.LocalTransparencyModifier==1 then p.LocalTransparencyModifier=a end
                outfitHidden[p]=nil
            end
        end
        local function restore()
            for p in pairs(outfitHidden) do unmask(p) end
            source,character,due=nil,nil,0
            prior,energy,air=nil,0,0
            if shell and shell.Parent then shell.Parent=nil end
        end
        local function mask()
            if source~=avatar or character~=player.Character or time()>=due then
                source,character,due=avatar,player.Character,time()+.25
                local keep={}
                local function scan(root)
                    if not root or root==workspace or not root.Parent then return end
                    local function collect(p)
                        if not p:IsA("BasePart") then return end
                        local node=p
                        while node and node~=root do
                            if node:IsA("Tool") or node.Name=="Viewmodel" or node.Name=="ViewModel" then return end
                            node=node.Parent
                        end
                        keep[p]=true
                        if outfitHidden[p]==nil then
                            outfitHidden[p]=hidden[p] or p.LocalTransparencyModifier
                        end
                    end
                    collect(root)
                    for _,p in ipairs(root:GetDescendants()) do collect(p) end
                end
                scan(source)
                if character~=source then scan(character) end
                for p in pairs(outfitHidden) do if not keep[p] then unmask(p) end end
            end
            for p in pairs(outfitHidden) do
                if not p.Parent then unmask(p)
                elseif p.LocalTransparencyModifier~=1 then p.LocalTransparencyModifier=1 end
            end
        end
        local function remove()
            restore()
            if shell then shell:Destroy() end
            shell,groups,style=nil,nil,nil
        end
        function utility.makeOutfit(mode,unit)
            local shell=make("Folder",nil,{Name="LucidOutfit"})
            local groups={}
            for _,name in ipairs({"Body","Head","ArmL","ArmR","LegL","LegR"}) do
                groups[name]=make("Model",shell,{Name="Outfit"..name})
            end
            local rgb=Color3.fromRGB
            local ink,cream,gold=rgb(27,25,48),rgb(255,244,218),rgb(255,184,59)
            local red,green,rose=rgb(211,43,59),rgb(34,150,87),rgb(255,134,157)
            local violet,neon=rgb(102,61,193),rgb(92,246,233)
            local cat=mode=="Кот-пиццайоло"
            local frog=mode=="Лягушка-песто"
            local ice=mode=="Пингвин-джелато"
            local guard=not (cat or frog or ice)
            local fur=cat and rgb(241,133,48) or frog and rgb(133,204,64) or ice and rgb(33,50,82) or ink
            local coat=cat and cream or frog and green or ice and rgb(111,199,230) or violet
            local trim=cat and red or frog and gold or ice and rose or neon
            local function part(group,x,y,z,w,h,d,c,angle,ball,light)
                make("Part",groups[group],{Name="OutfitDetail",Anchored=true,CanCollide=false,CanQuery=false,
                    CanTouch=false,CastShadow=false,Color=c,Size=Vector3.new(w,h,d)*unit,
                    Shape=ball and Enum.PartType.Ball or Enum.PartType.Block,
                    Material=light and Enum.Material.Neon or Enum.Material.SmoothPlastic,
                    CFrame=CFrame.new(x*unit,y*unit,z*unit)*CFrame.Angles(0,0,math.rad(angle or 0))})
            end
            local function face(...) part("Head",...) end
            local function body(...) part("Body",...) end
            if mode=="Сталь" or mode=="Обсидиан" then
                local dark=mode=="Обсидиан"
                local edge=dark and rgb(9,9,13) or rgb(45,45,49)
                local plate=dark and rgb(24,24,30) or rgb(152,153,158)
                local rim=dark and rgb(50,49,59) or rgb(199,200,204)
                local mid=dark and rgb(35,35,43) or rgb(110,111,118)
                local visor=rgb(15,13,16)
                local brass=rgb(174,130,69)
                local shine=rgb(227,177,93)
                -- Closed pixel helm, recessed face and stepped gold nose guard.
                face(0,0,0,.625,.55,.586,edge)
                face(0,.01,-.296,.52,.352,.027,visor)
                face(0,.217,0,.648,.118,.612,plate)
                face(0,.251,-.314,.48,.042,.018,rim)
                face(-.198,.248,-.325,.111,.045,.013,mid)
                face(0,.148,-.327,.153,.104,.04,mid)
                face(0,.012,-.338,.093,.239,.045,brass)
                face(-.022,.032,-.365,.037,.186,.018,shine)
                face(0,-.116,-.35,.221,.092,.046,brass)
                face(0,-.183,-.336,.146,.055,.048,shine)
                face(0,-.236,-.302,.226,.06,.044,plate)
                face(0,0,.296,.53,.321,.022,plate)
                face(0,-.131,.31,.422,.05,.024,mid)
                body(0,-.048,0,.587,.686,.41,edge)
                body(0,.03,0,.608,.426,.441,plate)
                body(0,.225,0,.396,.118,.462,edge)
                body(0,.17,-.239,.245,.067,.027,mid)
                body(0,-.219,0,.482,.082,.439,mid)
                body(0,-.324,0,.618,.095,.436,edge)
                body(0,-.313,-.23,.13,.073,.028,rim)
                body(0,.028,.231,.39,.273,.045,mid)
                for i=0,2 do
                    body(0,.063-.091*i,.263,.305-.044*i,.052,.025,plate)
                    if dark then body(0,.06-.097*i,-.232,.373-.037*i,.058,.032,i==0 and rim or mid) end
                end
                for _,s in ipairs({-1,1}) do
                    face(s*.263,.036,-.311,.092,.262,.064,plate)
                    face(s*.215,-.112,-.311,.127,.106,.066,mid)
                    face(s*.318,.013,0,.041,.294,.355,plate)
                    face(s*.34,.066,0,.012,.098,.244,rim)
                    face(s*.169,.093,-.326,.115,.106,.03,plate)
                    body(s*.213,.19,-.229,.147,.105,.034,plate)
                    body(s*.272,-.128,-.223,.066,.132,.02,mid)
                    body(s*.196,-.353,0,.158,.147,.441,plate)
                    local a=s<0 and "ArmL" or "ArmR"
                    local l=s<0 and "LegL" or "LegR"
                    part(a,0,-.235,0,.199,.619,.28,edge)
                    part(a,s*.027,.049,0,.314,.273,.43,edge,s*12)
                    part(a,s*.03,.062,0,.228,.178,.447,plate,s*12)
                    part(a,s*.03,.113,0,.177,.052,.459,rim,s*12)
                    part(a,s*.131,-.011,0,.072,.118,.401,mid,s*12)
                    part(a,0,-.302,0,.221,.202,.322,plate)
                    part(a,0,-.4,0,.236,.071,.326,mid)
                    part(a,0,-.538,0,.207,.158,.266,edge)
                    part(l,0,-.376,0,.264,.739,.314,edge)
                    part(l,0,-.189,0,.19,.275,.334,plate)
                    part(l,s*.087,-.147,0,.04,.173,.345,mid)
                    part(l,0,-.396,-.038,.251,.139,.321,mid)
                    part(l,0,-.57,0,.21,.205,.349,plate)
                    part(l,0,-.72,-.035,.267,.164,.419,edge)
                    part(l,0,-.701,-.192,.21,.079,.12,plate)
                end
                for _,g in pairs(groups) do g.WorldPivot=CFrame.identity end
                return shell,groups
            end
            body(0,-.045,0,.57,.68,.365,coat)
            body(0,-.325,0,.58,.103,.38,guard and ink or trim)
            body(0,.239,0,.60,.111,.392,trim)
            body(.14,.099,-.209,.09,.24,.046,trim,-14)
            face(0,0,0,.614,.546,.54,fur)
            if guard then
                face(0,.23,0,.649,.127,.588,violet)
                face(0,.025,-.276,.578,.194,.042,rgb(51,46,87))
                face(0,-.155,-.282,.433,.144,.051,violet)
                body(0,-.026,-.197,.205,.205,.04,ink,45)
                body(0,-.026,-.223,.116,.116,.035,neon,45,false,true)
            elseif cat then
                face(0,-.112,-.278,.332,.143,.075,cream)
                face(0,-.066,-.326,.074,.047,.034,rose)
                body(0,-.075,-.194,.392,.344,.03,green)
                body(0,-.034,-.22,.224,.224,.03,gold,0,true)
                body(-.038,-.012,-.24,.058,.058,.024,red,0,true)
                body(.045,-.06,-.24,.057,.057,.024,red,0,true)
            elseif frog then
                face(0,-.113,-.281,.305,.029,.026,ink)
                body(0,-.08,-.2,.39,.395,.06,rgb(218,237,131),0,true)
                body(-.06,.02,-.24,.096,.187,.041,green,42,true)
                body(.052,.031,-.24,.092,.153,.041,green,-35,true)
            else
                face(0,-.042,-.277,.503,.375,.047,cream)
                face(0,-.094,-.341,.165,.074,.125,gold)
                body(0,-.071,-.182,.40,.458,.101,cream,0,true)
                body(-.047,-.077,-.242,.10,.126,.024,gold,-13)
                body(-.061,.024,-.251,.177,.14,.044,rose,0,true)
                body(-.032,.094,-.253,.115,.124,.04,neon,0,true)
            end
            for _,side in ipairs({-1,1}) do
                local arm=side<0 and "ArmL" or "ArmR"
                local leg=side<0 and "LegL" or "LegR"
                part(arm,0,-.219,0,.193,.575,.266,coat)
                part(arm,0,-.454,0,.203,.087,.278,trim)
                part(arm,0,-.56,0,.188,.139,.23,fur)
                part(leg,0,-.323,0,.246,.656,.283,guard and ink or fur)
                part(leg,0,-.714,-.036,.26,.186,.368,guard and violet or ice and gold or coat)
                part(leg,0,-.78,-.036,.27,.055,.381,guard and neon or cream)
                if guard then
                    face(side*.139,.023,-.305,.146,.048,.03,neon,side*12,false,true)
                    face(side*.302,.062,0,.07,.309,.57,violet)
                    face(side*.344,.016,-.016,.031,.159,.165,neon,0,false,true)
                    body(side*.206,.125,-.198,.055,.223,.035,ink,-side*24)
                    part(arm,0,0,0,.246,.181,.324,ink)
                else
                    local y=frog and .192 or .041
                    if frog then
                        face(side*.158,y,-.248,.221,.208,.113,cream,0,true)
                        face(side*.165,-.088,-.285,.035,.064,.03,ink,-side*33)
                    elseif cat then
                        face(side*.227,.264,0,.122,.161,.13,fur,-side*12)
                        face(side*.227,.269,-.071,.066,.086,.02,rose,-side*12)
                        face(side*.219,-.109,-.296,.115,.02,.025,ink,side*14)
                        face(side*.119,.219,-.278,.045,.099,.025,rgb(159,73,43))
                    else
                        face(side*.246,.121,-.276,.115,.171,.04,fur,side*30)
                    end
                    face(side*.143,y,-.315,.071,.097,.035,ink)
                    face(side*.143-.011,y+.025,-.337,.026,.031,.017,cream)
                    face(side*.211,frog and .015 or -.063,-.306,.076,.036,.023,rose)
                end
            end
            for _,g in pairs(groups) do g.WorldPivot=CFrame.identity end
            return shell,groups
        end
        local function build(mode,u)
            remove()
            unit,style=u,mode
            shell,groups=utility.makeOutfit(mode,u)
        end
        local function render(dt)
            local m=profiles.M
            local cam=workspace.CurrentCamera
            if not m or not cam or not m.Movement or not m.Config or
                (m.Physics and m.Physics.isWorldLoaded and not m.Physics.isWorldLoaded()) or
                (m.Entities and m.Entities.isLocalSpectating and m.Entities.isLocalSpectating()) or
                (m.Camera and m.Camera.isViewDetached and m.Camera.isViewDetached()) or not localPose() then
                restore();return
            end
            local u=m.Config.studsPerBlock
            if (cam.CFrame.Position-proxy.eye).Magnitude<.66*u or (not avatar and not entity) then restore();return end
            if not shell or style~=settings.outfitStyle or unit~=u then build(settings.outfitStyle,u) end
            local cf=proxy.CFrame
            dt=math.clamp(dt or .016,.001,.1)
            local p=cf.Position
            local delta=prior and p-prior or Vector3.zero
            prior=p
            local speed=math.sqrt(delta.X*delta.X+delta.Z*delta.Z)/(u*dt)
            if speed>22 then speed=0 end
            local moving=settings.outfitMotion=="On"
            local airborne=moving and m.Movement.isOnGround and not m.Movement.isOnGround()
            local k=1-math.exp(-14*dt)
            air=air+((airborne and 1 or 0)-air)*k
            energy=energy+((moving and math.clamp(speed/4.5,0,1) or 0)-energy)*k
            clock=(clock+dt*(6+energy*6))%(math.pi*2)
            local swing=math.sin(clock)*energy*(1-air)
            local breath=moving and .014*math.sin(time()*2.9)*(1-energy) or 0
            local lift=(breath+.031*math.abs(swing))*u
            groups.Body:PivotTo(cf*CFrame.new(0,lift,0)*CFrame.Angles(0,.065*swing,0))
            groups.Head:PivotTo(proxy.top*CFrame.new(0,-.273*u,0))
            for _,side in ipairs({-1,1}) do
                local arm=side<0 and groups.ArmL or groups.ArmR
                local leg=side<0 and groups.LegL or groups.LegR
                arm:PivotTo(cf*CFrame.new(side*.399*u,.182*u+lift,0)*CFrame.Angles(-side*swing*.68+air*.24,0,side*(.06+air*.72)))
                leg:PivotTo(cf*CFrame.new(side*.14*u,-.397*u,0)*CFrame.Angles(side*swing*.74+side*air*.27,0,0))
            end
            mask()
            if not shell.Parent then shell.Parent=workspace end
        end
        local function stop()
            if connection then connection:Disconnect();connection=nil end
            remove()
        end
        function utility.updateOutfit()
            if not allowed("outfitOn") then stop();return end
            if connection then return end
            connection=profiles.lifecycle.connect(RunService.RenderStepped,function(dt)
                local ok,err=pcall(render,dt)
                if not ok then
                    stop()
                    settings.outfitOn=false
                    profiles.switches.outfitOn(false,true)
                    warn("[LUCID Outfit]",err)
                end
            end)
        end
        profiles.lifecycle.onUnload(stop)
    end)()
    -- Local accessories use the same moving coordinate system as the wings.
    ;(function()
        local pet,hat,key,draw,follow
        local function clear()
            if pet then pet:Destroy() end
            if hat then hat:Destroy() end
            pet,hat,key,follow=nil,nil,nil,nil
        end
        -- LARP 333: original Blender mesh, packed geometry/UVs and baked rig poses.
        -- No Roblox asset ID or external GLB download is needed. Uses Roblox's
        -- supported Mesh/Image APIs when enabled by the experience.
        local larpPacked = [==[{"meshes":[{"name":"Body","center":[-0.003417,0.31726,-0.088413],"size":[0.496041,1.270666,0.599173],"nv":6321,"nf":11512,"v":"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","f":"AAACAAEAAwAFAAQABgAIAAcACQALAAoADAAOAA0ADwARABAAEgAUABMAFQAXABYAAgAZABgAAgAAABkAGgAcABsAHQAfAB4AIAAiACEAIwAlACQAJgAoACcAKQArACoALAAuAC0ALwAxADAAMgA0ADMANQA3ADYAOAA6ADkAOwA9ADwAPgBAAD8AQQBDAEIARABGAEUARwBJAEgAPAA9AEoASwBIAEwATQBPAE4AUABSAFEAUwBVAFQAVgBYAFcAWQBbAFoAXABeAF0AXwBhAGAAYgBkAGMAZQBnAGYAaABqAGkAawBtAGwAbgBwAG8AcQBzAHIASgB1AHQATgBMAHYAUQBOAHcAVABRAHgAeQBUAHoAewB9AHwAfgCAAH8AgQCDAIIAhACGAIUAhwCJAIgAigCMAIsAjQCPAI4AYACRAJAAdgCTAJIAdwCSAJQAeACUAJUAegCVAJYAfACWAJcAfwCXAJgAggCYAJkAhQCZAJoAiACaAJsAnACeAJ0AnwChAKAAkACjAKIApACmAKUApwCkAKgAqQCrAKoArACuAK0ArwCxALAAsgCvALAAswCyALQAtQCzALQAtgC1ALcAuAC2ALkAugC8ALsAvQC/AL4AwADCAMEAnQDDAMEAogCgAMQApQCiAMQAqAClAMQAxQCoAMYAqgDFAMYArQCqAMYAsADIAMcAtwC0AMkAuQC3AMkAvgC7AMoAywDNAMwAwQDMAM4ABQAAAAEABQADAAAACAADAAQACAAGAAMACwAGAAcACwAJAAYADgAJAAoADgAMAAkAEQAMAA0AEQAPAAwAFAAPABAAFAASAA8AFwASABMAFwAVABIAMgAVABYAMgDPABUANQDPADIANQDQAM8AOADQADUAOADRANAAOwDRADgAOwDSANEAOwDTANIAOwDUANMA1ADVANMA1ADWANUA1gDXANUA1gDYANcA2ADZANcA2ADaANkA2wDcANkA2wDdANwA2QDaANsA3gDfANwA3gDgAN8A3ADdAN4A4QDiAN8A4QDjAOIA3wDgAOEA5ADlAOIA5ADmAOUA4gDjAOQA5wDoAOUA5wDpAOgA5QDmAOcA6gDrAOgA6gDsAOsA6ADpAOoA7QDuAOsA7QDvAO4A6wDsAO0A8ADxAO4A8ADyAPEA7gDvAPAAHADxAPMAHAAaAPEA8QDyAPMAHwAaABsAHwAdABoAIgAdAB4AIgAgAB0AJQAgACEAJQAjACAAKAAjACQAKAAmACMAKwAmACcAKwApACYALgApACoALgAsACkAMQAsAC0AMQAvACwAPgAvADAAPgD0AC8AQQD0AD4AQQD1APQARAD1AEEARAD2APUARwD2AEQARwD3APYARwD4APcARwD5APgA+QD6APgA+QD7APoA+wD8APoA+wD9APwA/QD+APwA/QD/AP4AAAEBAf4AAAECAQEB/gD/AAABAwEEAQEBAwEFAQQBAQECAQMBBgEHAQQBBgEIAQcBBAEFAQYBCQEKAQcBCQELAQoBBwEIAQkBDAENAQoBDAEOAQ0BCgELAQwBDwEQAQ0BDwERARABDQEOAQ8BEgETARABEgEUARMBEAERARIBFQEWARMBFQEXARYBEwEUARUBFwEYARYBFwEZARgBGgEYABsBGgECABgAHAECABoBHAEBAAIAHQEBABwBHQEFAAEAHgEFAB0BHgEEAAUAHwEEAB4BHwEIAAQAIAEIAB8BIAEHAAgAIQEHACABIQELAAcAIgELACEBIgEKAAsAIwEKACIBIwEOAAoAJAEOACMBJAENAA4AJQENACQBJQERAA0AJgERACUBJgEQABEAJwEQACYBJwEUABAAKAEUACcBKAETABQAKQETACgBKQEXABMAKgEXACkBKgEWABcANAAWACoBNAAyABYANwAyADMANwA1ADIAOgA1ADYAOgA4ADUAPQA4ADkAPQA7ADgAPADUADsAPAArAdQALAHWANQALAEtAdYA1AArASwBLgHYANYALgEvAdgA1gAtAS4BMAHaANgAMAExAdoA2AAvATABMQHbANoAMQEyAdsAMgHdANsAMgEzAd0AMwHeAN0AMwE0Ad4ANAHgAN4ANAE1AeAANQHhAOAANQE2AeEANgHjAOEANgE3AeMANwHkAOMANwE4AeQAOAHmAOQAOAE5AeYAOQHnAOYAOQE6AecAOgHpAOcAOgE7AekAOwHqAOkAOwE8AeoAPAHsAOoAPAE9AewAPQHtAOwAPQE+Ae0APgHvAO0APgE/Ae8APwHwAO8APwFAAfAAQAHyAPAAQAFBAfIAQQHzAPIAQQFCAfMAQwHzAEIBQwEcAPMARAEcAEMBRAEbABwARQEbAEQBRQEfABsARgEfAEUBRgEeAB8ARwEeAEYBRwEiAB4ASAEiAEcBSAEhACIASQEhAEgBSQElACEASgElAEkBSgEkACUASwEkAEoBSwEoACQATAEoAEsBTAEnACgATQEnAEwBTQErACcATgErAE0BTgEqACsATwEqAE4BTwEuACoAUAEuAE8BUAEtAC4AUQEtAFABUQExAC0AUgExAFEBUgEwADEAQAAwAFIBQAA+ADAAQwA+AD8AQwBBAD4ARgBBAEIARgBEAEEASQBEAEUASQBHAEQASAD5AEcASABLAPkATwD7APkATwBNAPsA+QBLAE8AUgD9APsAUgBQAP0A+wBNAFIAVQD/AP0AVQBTAP8A/QBQAFUAUwAAAf8AUwBTAQABUwECAQABUwFUAQIBVAEDAQIBVAFVAQMBVQEFAQMBVQFWAQUBVgEGAQUBVgFXAQYBVwEIAQYBVwFYAQgBWAEJAQgBWAFZAQkBWQELAQkBWQFaAQsBWgEMAQsBWgFbAQwBWwEOAQwBWwFcAQ4BXAEPAQ4BXAFdAQ8BXQERAQ8BXQFeAREBXgESAREBXgFfARIBXwEUARIBXwFgARQBYAEVARQBYAFhARUBYQEXARUBYQFiARcBYgEZARcBYgFjARkBZAEaARsBZAFYABoBWAAcARoBWABWABwBVgAdARwBVgBbAB0BWwAeAR0BWwBZAB4BWQAfAR4BWQBeAB8BXgAgAR8BXgBcACABXAAhASABXABlASEBZQEiASEBZQFhACIBYQAjASIBYQBfACMBXwAkASMBXwBkACQBZAAlASQBZABiACUBYgAmASUBYgBnACYBZwAnASYBZwBlACcBZQAoAScBZQBqACgBagApASgBagBoACkBaAAqASkBaABtACoBbQA0ACoBbQBrADQAawAzADQAawBwADMAcAA3ADMAcABuADcAbgA2ADcAbgBzADYAcwA6ADYAcwBxADoAcQA5ADoAcQB1ADkAdQA9ADkAdQBKAD0AZgE8AEoAZgErATwAZwErAWYBZwEsASsBaAEsAWcBaAEtASwBaQEtAWgBaQEuAS0BagEuAWkBagEvAS4BawEvAWoBawEwAS8BbAEwAWsBbAExATABbQExAWwBbQEyATEBbgEyAW0BbgEzATIBbwEzAW4BbwE0ATMBcAE0AW8BcAE1ATQBcQE1AXABcQE2ATUBcgE2AXEBcgE3ATYBcwE3AXIBcwE4ATcBdAE4AXMBdAE5ATgBdQE5AXQBdQE6ATkBdgE6AXUBdgE7AToBdwE7AXYBdwE8ATsBeAE8AXcBeAE9ATwBeQE9AXgBeQE+AT0BegE+AXkBegE/AT4BewE/AXoBewFAAT8BfAFAAXsBfAFBAUABfQFBAXwBfQFCAUEBfgFCAX0BfgFDAUIBfwFDAX4BfwFEAUMBgAFEAX8BgAFFAUQBgQFFAYABgQFGAUUBggFGAYEBggFHAUYBgwFHAYIBgwFIAUcBhAFIAYMBhAFJAUgBhQFJAYQBhQFKAUkBhgFKAYUBhgFLAUoBhwFLAYYBhwFMAUsBiAFMAYcBiAFNAUwBiQFNAYgBiQFOAU0BigFOAYkBigFPAU4BiwFPAYoBiwFQAU8BjAFQAYsBjAFRAVABjQFRAYwBjQFSAVEBjgFAAI0BjgE/AEAAUgGNAUAAjwFDAI4BjwFCAEMAPwCOAUMAkAFGAI8BkAFFAEYAQgCPAUYATABJAJABTABIAEkARQCQAUkATABPAEsATABOAE8ATgBSAE0ATgBRAFIAUQBVAFAAUQBUAFUAVABTAVMAVAB5AFMBeQBUAVMBeQB9AFQBfQBVAVQBfQB7AFUBewBWAVUBewCAAFYBgABXAVYBgAB+AFcBfgBYAVcBfgCDAFgBgwBZAVgBgwCBAFkBgQBaAVkBgQCGAFoBhgBbAVoBhgCEAFsBhABcAVsBhACJAFwBiQBdAVwBiQCHAF0BhwBeAV0BhwCMAF4BjABfAV4BjACKAF8BigBgAV8BigCPAGABjwBhAWABjwCNAGEBjQBiAWEBjQCRAWIBkQFjAWIBkQGSAWMBkwFYAGQBkwFXAFgAVwBbAFYAVwBaAFsAWgBeAFkAWgBdAF4AXQBlAVwAXQCRAGUBkQBhAGUBkQBgAGEAYABkAF8AYABjAGQAYwBnAGIAYwBmAGcAZgBqAGUAZgBpAGoAaQBtAGgAaQBsAG0AbABwAGsAbABvAHAAbwBzAG4AbwByAHMAcgB1AHEAcgB0AHUAlAFmAZUBlAFnAWYBSgB0AJUBSgCVAWYBlgFoAZQBlgFpAWgBZwGUAWgBlwFqAZYBlwFrAWoBaQGWAWoBmAFsAZcBmAFtAWwBawGXAWwBmQFuAZgBmQFvAW4BbQGYAW4BmgFwAZkBmgFxAXABbwGZAXABmwFyAZoBmwFzAXIBcQGaAXIBnAF0AZsBnAF1AXQBcwGbAXQBnQF2AZwBnQF3AXYBdQGcAXYBngF4AZ0BngF5AXgBdwGdAXgBnwF6AZ4BnwF7AXoBeQGeAXoBoAF8AZ8BoAF9AXwBewGfAXwBoQF+AaABoQF/AX4BfQGgAX4BogGAAaEBogGBAYABfwGhAYABowGCAaIBowGDAYIBgQGiAYIBpAGEAaMBpAGFAYQBgwGjAYQBpQGGAaQBpQGHAYYBhQGkAYYBpgGIAaUBpgGJAYgBhwGlAYgBpwGKAaYBpwGLAYoBiQGmAYoBqAGMAacBqAGNAYwBiwGnAYwBqQGNAagBqQGOAY0BqgGOAakBqgGPAY4BqwGPAaoBqwGQAY8BrAGQAasBrAFMAJABegB9AHkAegB8AH0ATACsAXYATgB2AHcAUQB3AHgAVAB4AHoAfACAAHsAfAB/AIAAfwCDAH4AfwCCAIMAggCGAIEAggCFAIYAhQCJAIQAhQCIAIkAiACMAIcAiACLAIwAiwCPAIoAiwCOAI8AjgCRAY0AjgCeAJEBngCSAZEBngCcAJIBrQFXAJMBrQGhAFcAoQBaAFcAoQCfAFoAnwBdAFoAnwCjAF0AowCRAF0AowCQAJEApgBjAGAApgCkAGMAYACQAKYApABmAGMApACnAGYApwBpAGYApwCuAWkArgFsAGkArgGrAGwAqwBvAGwAqwCpAG8AqQByAG8AqQCuAHIArgB0AHIArgCsAHQArACVAXQArACvAZUBsAGVAa8BsAGUAZUBsQGUAbABsQGWAZQBsgGWAbEBsgGXAZYBswGXAbIBswGYAZcBtAGYAbMBtAGZAZgBtQGZAbQBtQGaAZkBtgGaAbUBtgGbAZoBtwGbAbYBtwGcAZsBuAGcAbcBuAGdAZwBuQGdAbgBuQGeAZ0BugGeAbkBugGfAZ4BuwGfAboBuwGgAZ8BsQCgAbsBsQChAaABrwChAbEArwCiAaEBrwCjAaIBrwCyAKMBsgCkAaMBsgCzAKQBswClAaQBswC1AKUBtQCmAaUBtQC2AKYBtgCnAaYBtgC4AKcBuACoAacBuAC8AKgBvACpAagBvAC6AKkBugCqAakBugC/AKoBvwCrAaoBvwC9AKsBvQCsAasBvQCTAKwBwACIAJsAwACLAIgArAGTAHYAdgCSAHcAdwCUAHgAeACVAHoAegCWAHwAfACXAH8AfwCYAIIAggCZAIUAhQCaAIgAwACOAIsAwADDAI4AwwCeAI4AwwCdAJ4AvAGhAK0BvAGgAKEAoACjAJ8AoACiAKMAogCmAJAAogClAKYAqACuAacAqADFAK4BpAClAKgAxQCrAK4BxQCqAKsAqgCuAKkAqgCtAK4ArQCvAawArQC9Aa8BvgGwAb0BvgGxAbABrwG9AbABvwGyAb4BvwGzAbIBsQG+AbIBwAG0Ab8BwAG1AbQBswG/AbQBwQG2AcABwQG3AbYBtQHAAbYBwgG4AcEBwgG5AbgBtwHBAbgByAC6AcIByAC7AboBuQHCAboBuQC8ALgAuQC7ALwAuwHIALEAsQDIALAAsgCwALQAtQC0ALcAtgC3ALkAuwC/ALoAuwC+AL8AvgCTAL0AvgDDAZMAxAGSAMMBxAGUAJIAkwDDAZIAxQGVAMQBxQGWAJUAlADEAZUAywCXAMUBywCYAJcAlgDFAZcAwgCZAMsAwgCaAJkAmADLAJkAxgGgALwBxgHEAKAAmgDCAJsAmwDCAMAAwADBAMMAnQDBAMcBxgC9Aa0AxgDIAb0BqADEAMYAyQG+AcgByQG/Ab4BvQHIAb4BygHAAckBygHBAcABvwHJAcABxwDCAcoBxwDIAMIBwQHKAcIBxwC0ALAAxwDJALQAyQC7ALkAyQDKALsAygDDAb4AygDNAMMBywHBAM4AywHHAcEAwwHNAMQBxAHNAMUBxQHNAMsAywDMAMIAwgDMAMEAAwAZAAAAGQATARYBEwENARABDQEHAQoBBwEBAQQBAQH8AP4A/AD4APoA+AD2APcA9gD0APUA9AAsAC8ALAAmACkAJgAgACMAIAAaAB0AGgDuAPEA7gDoAOsA6ADiAOUA4gDcAN8A3ADXANkA1wDTANUA0wDRANIA0QDPANAAzwASABUAEgAMAA8ADAAGAAkABgAZAAMAGQANARMBDQEBAQcBAQH4APwA+AD0APYA9AAmACwAJgAaACAAGgDoAO4A6ADcAOIA3ADTANcA0wDPANEAzwAMABIADAAZAAYAGQABAQ0BAQH0APgA9AAaACYAGgDcAOgA3ADPANMAzwAZAAwAGQD0AAEB9ADcABoA3AAZAM8AGQDcAPQAxgHGAMQAxgDJAcgByQHHAMoBxwDKAMkAygDMAM0AzADGAc4AxgHJAcYAyQHKAMcAygDGAcwAyQHGAcoAzAHOAc0BzwHOAdABzQHOAc8B0QHMAc0BzQHPAdIB0wHNAdIB0QHNAdMB1AHRAdUB1gHTAdIB1wHVAdgB2QHTAdYB2gHXAdgB2gHSAdcB1gHaAdsB3AHWAdsB3QHZAdwB2wHaAd4B3wHbAd4B3AHbAeAB4AHbAd8B4QHcAeAB3QHcAeIB4wHfAd4B5AHhAeUB4wHnAeYB6AHmAekB6QHkAeoB6wHlAeYB5gHoAewB7QHpAeoB6AHpAe0B7gHrAeYB7gHmAewB6gHrAe8B7AHoAe0B7wHrAe4B8AHqAe8B7gHsAfEB7wHuAfIB8gHuAfEB8wHvAfIB8AHzAfQB9QHxAfYB9QHyAfEB9wH4AfQB9gH4AfkB9wH0AfoB+wH5AfwBzAHUAdABzAHRAdQB/QH3AfoB/QH6Af4B/wH7AfwB/AH9AQACAQIDAgICAgIFAgQCBgIDAgcCBwIDAgECAQIEAggCBwIBAgkCCAIEAgoC2QHVAdMB2QHYAdUBzwHQAdQBzwHUAdcB0gHPAdcB1QHRAdMB1AHVAdcB3QELAtkB3QEMAgsC1gHSAdoB2AELAtoB2QHWAdwB2AHZAQsC5QHqAeQB5QHrAeoB2gELAgwC2gEMAt4BDALdAecBDALnAd4B3AHhAeIB4AHfAeMB4QHgAeUB5wHdAeIB3gHnAeMB4AHjAeUB5wHiAekB4gHhAeQB5wHpAeYB4wHmAeUB4gHkAekBBgL9Af4BBgIAAv0B7QHqAfAB7AHtAfEB8AHvAfMB7QH4AfEB7QHwAfgB8QH4AfYB+AHwAfQB8wHyAfUB8wH1AfoB9AHzAfoB+AH3AfkB9QH2AfkB9QH5AfsB+gH1AQ0C+QH3AfwBDQL1AfsB+gENAv4B9wH9AfwB+wH/AQ0C/wH8AQUCAgL/AQUCDQL/AQIC/gENAgMC/gEDAgYCBgIOAgACBgIHAg4CAwINAgIC/AEAAgUCBQIAAg4CBAIFAg4CAQICAgQCBAIOAgoCDgIHAg8CAQIIAgkCCgIOAg8CBwIJAg8CEAISAhECEAIRAhMCFAITAhUCFAIVAhYCFwIWAhgCGQIbAhoCGQIaAhwCHQIcAh4CHQIeAh8CIAIfAiECEQISAiICIwIlAiQCIwIkAiYCJwImAigCKQIoAioCKwIqAiwCGgIbAi0CLgIwAi8CLgIvAjECMgIxAjMCNAIzAjUCNgI1AjcCOAI3AjkCOgISAhACEAITAhQCFAIWAhcCIwI8AjsCIwInAjwCKQI9AjwCKQIrAj0CPAInAikCIQI+AiACIQIuAj4CPQIrAhsCPQIbAhkCGQIcAh0CHQIfAiACLgI/Aj4CLgIyAj8CGAI7AhcCGAIjAjsCNAJAAj8CNAI2AkACPwIyAjQCNgI6AkACNgI4AjoCIgITAhECIgJBAhMCEgJCAiICQQIVAhMCQQJDAhUCQwIWAhUCQwJEAhYCRAIYAhYCRAJFAhgCRgIrAiwCRgIbAisCGAJFAiUCGAIlAiMCIwImAicCJwIoAikCKQIqAisCLQIcAhoCLQJHAhwCGwJGAi0CRwIeAhwCRwJIAh4CSAIfAh4CSAJJAh8CSQIhAh8CSQJKAiECIQJKAjACIQIwAi4CLgIxAjICMgIzAjQCNAI1AjYCNgI3AjgCEAJAAjoCQAI+Aj8CPgIdAiACHQI9AhkCPQI7AjwCOwIUAhcCFAJAAhACQAIdAj4CHQI7Aj0COwJAAhQCQAI7Ah0CMwI3AjUCNwIiAkICIgJDAkECQwJFAkQCRQIkAiUCJAIoAiYCKAIsAioCLAItAkYCLQJIAkcCSAJKAkkCSgIvAjACLwIzAjECMwIiAjcCIgJFAkMCRQIoAiQCKAItAiwCLQJKAkgCSgIzAi8CMwJFAiICRQItAigCLQIzAkoCRQIzAi0CSwJNAkwCTgJQAk8CTQJSAlECTAJTAk4CTgJTAlACUwJNAlQCVQJXAlYCUQJYAlQCUQJZAlgCVgJaAlkCVAJcAlsCWAJZAloCXAJYAl0CWgJXAl4CXAJdAl8CYAJcAl8CYQJaAmICYAJkAmMCXwJlAmQCXwJhAmUCYQJmAmUCVQJnAlcCZgJhAmICVwJnAl4CZQJmAmgCaQJqAk8CZgJiAmsCawJiAmwCaQJuAm0CXgJsAmICbgJoAm0CbwJmAmsCbAJeAmcCaAJvAm0CaQJwAmoCbwJrAnECbQJyAnACcQJrAnMCbAJnAnMCbwJ0AnICcgJ0AnACdAJxAnUCcAJ2AmoCdAJ1AncCdQJzAngCdgJ0AnkCdQJ4AnoCdwJ1AnoCagJ7Ak8CdgJ8AnsCeQJ9AnwCegJ/An4CegJ+AoACfQKAAksCgAJ+AlICgQJ/AlUCgAJSAksCfQJLAoICfgKBAlICggJLAkwCgAJ5AncCgAJ9AnkCggJOAk8CVQJWAoECUgKBAlECSwJSAk0CTAJNAlMCgQJWAlECVgJZAlECUQJUAk0CVgJXAloCUAJTAlsCTwJQAoMCVAJbAlMCUAJbAoMCVAJYAlwCgwJpAk8CWAJaAl0CXAJgAlsCWwJjAoMCWwJgAmMCXQJhAl8CWgJhAl0CgwJjAmkCWgJeAmICZAJuAmMCYAJfAmQCYwJuAmkCZQJoAmQCZAJoAm4CZgJvAmgCbQJwAmkCawJsAnMCbwJyAm0CcQJ0Am8CcQJzAnUCZwJ4AnMCdAJ2AnACZwJ/AngCdAJ3AnkCZwJVAn8CdgJ7AmoCfwJ6AngCeQJ8AnYCdwJ6AoACfAKCAnsCfwKBAn4CfAJ9AoICggJPAnsCggJMAk4ChAKGAoUChAKHAoYChQKJAogChQKGAokCiAKLAooCiAKJAosCigKNAowCigKLAo0CjAKPAo4CjAKNAo8CjgKRApACjgKPApECkAKTApICkAKRApMCkgKVApQCkgKTApUClAKXApYClAKVApcClgKZApgClgKXApkCmAKbApoCmAKZApsCmgKdApwCmgKbAp0CnAKfAp4CnAKdAp8CngKhAqACngKfAqECoAKjAqICoAKhAqMCogKlAqQCogKjAqUCpAKnAqYCpAKlAqcCpgKpAqgCpgKnAqkCqAKrAqoCqAKpAqsCqgKtAqwCqgKrAq0CrAKvAq4CrAKtAq8CrgKxArACrgKvArECsAKzArICsAKxArMCsgK1ArQCsgKzArUCtAK3ArYCtAK1ArcCtgK5ArgCtgK3ArkCuAK7AroCuAK5ArsCugK9ArwCugK7Ar0CvAK/Ar4CvAK9Ar8CvgLBAsACvgK/AsECwALDAsICwALBAsMCwgLFAsQCwgLDAsUCxALHAsYCxALFAscCxgLJAsgCxgLHAskCyALLAsoCyALJAssCygLNAswCygLLAs0CzALPAs4CzALNAs8CzgLRAtACzgLPAtEC0ALTAtIC0ALRAtMC0gLVAtQC0gLTAtUC1ALXAtYC1ALVAtcC1gLZAtgC1gLXAtkC2ALbAtoC2ALZAtsC2gLdAtwC2gLbAt0C3ALfAt4C3ALdAt8C3gLhAuAC3gLfAuEC4ALjAuIC4ALhAuMC4gLlAuQC4gLjAuUC5gLoAucC6QLmAuoC6wLtAuwC5wLoAu4C7wLxAvAC7wLsAvEC8gLnAu4C8wL0AuoC9QLvAvYC9wLrAvUC+AL5AvMC6gL7AvoC8wLqAvwC/QL+AvgC/wL1AvYCAAMCAwED/wL2AgMDBAP3Av8C+gIAAwUD/QL4AgYDAwP9AgcDCAP6AgUDBwP9AgYDCQMBAwoDBQMBAwkDBgP8AgsD/wIDAwwDDQMGAwsDDgP8AggDCAMFAw8DDAMHAw0DEAMKAwQDEQMEA/8CEQP/AhIDDwMJAxADDgMIAxMDFAMMAw0DEgMMAxQDEwMPAxADFAMWAxUDEAMRAxcDEwMQAxgDGQMUAxUDGAMQAxcDFwMSAxoDGQMVAxsDEwMYAxwDHQMTAxwDHgMSAxkDHwMdAyADGQMbAyEDIgMdAyMDIQMbAyQDJQMZAyEDHwMgAyYDJgMgAycDGgMeAygDJwMaAygDJgMnAykDKgMfAyYDKgMjAx8DDgMNAwsDDgMWAw0DKwMhAyQD6ALtAu4C5gLnAuoCLAPpAvQCLAP0AvAC8QIsA/AC7gLtAusC6QLqAvQC9QLsAu8C6wLsAvUC8AL0AvkC7gICA/IC+wLnAvIC6gLnAvsC+QL0AvMC7wLwAv4C7wL+AvYC7gLrAgID8AL5Av4CAgPrAvcC8gICAwAD+wLyAgAD/gL5AvgC+wIAA/oC6gL6AvwC9gL+Av0C9wL1Av8CAgP3AgED+ALzAvwC9gL9AgMDAQP3AgQDAAMBAwUD+AL8AgYD/AL6AggDAQMEAwoDAwMHAwwDBwMGAw0DCwP8Ag4DBQMJAw8DCQMKAxADEAMEAxED/wIMAxIDCAMPAxMDIgMWAw4DIgMVAxYDFAMNAxYDEQMSAxcDDgMTAx0DDgMdAyIDFwMgAxwDFwMnAyADEgMUAxkDHAMYAxcDFQMiAxsDGgMSAx4DHQMcAyADFwMaAycDIwMbAyIDIwMkAxsDHQMfAyMDKwMlAyEDKwMoAyUDHgMZAyUDJAMjAysDHgMlAygDKwMjAyoDJwMoAykDLQMvAy4DMAMyAzEDMwMwAzQDNQMzAzYDNwMyAy0DMQMyAzcDOAM1AzYDOQM4AzoDNwMtAzsDPAMxAzcDOwMtAz0DPQM5Az4DPwM2A0ADPAM3A0EDQgM8A0EDQwNAA0QDRQM7Az4DRANGA0IDRwM+A0gDQwNEA0kDSgM/A0MDQQNMA0sDTQNCA0EDTgM+A0cDTwNBA0sDTQNBA08DSwNFA1ADUQNDA0kDSQNCA1IDUwNKA1QDVQNHA1MDTwNLA1YDVwNNA08DVwNPA1YDWANVA1kDWgNJA1IDVgNQA1sDXANSA1cDXQNUA14DXwNYA1kDVwNWA2ADVANRA14DYQNdA14DWQNdA2EDYANWA2IDYQNeA2MDXANXA2QDZQNhA2MDYgNbA2YDZwNcA2QDaANhA2UDaANfA2EDZANgA2kDXgNaA2oDYwNeA2oDZwNkA2kDZgNsA2sDbQNmA24DbwNqA2cDcANlA3EDMgMvAy0DMAMxAzQDMQNEAzQDMQNGA0QDPQMuAzkDLQMuAz0DMwM0AzYDRgMxAzwDSAM5AzoDSAM+AzkDQAM0A0QDNgM0A0ADOAM2AzoDNQM5Ay4DNQM4AzkDOgM2Az8DOwNBAzcDOwNMA0EDOgM/A3IDSAM6A3IDOwM9Az4DWANsA04DWANfA2wDRgM8A0IDPwNAA0MDTAM7A0UDRANCA0kDSANyA0cDcgM/A0oDTANFA0sDRwNyA0oDRQM+A04DRQNOA1ADSgNDA1EDRwNKA1MDQgNNA1IDWANHA1UDTgNHA1gDSgNRA1QDSwNQA1YDUgNNA1cDUwNUA10DVQNTA10DVQNdA1kDUQNJA1oDUANOA1sDWgNSA1wDYgNpA2ADYgNmA2kDWwNOA2wDUQNaA14DVgNbA2IDXwNZA2EDVwNgA2QDWwNsA2YDWgNcA2cDbANfA2gDcwNsA2gDcwNrA2wDWgNnA2oDYwNqA2UDcANoA2UDcANzA2gDaQNmA20DZQNqA3EDaQNvA2cDaQNtA28DZgNrA24DcQNqA28DdAN2A3UDdwN5A3gDegN0A3UDewN9A3wDfgN6A3UDewN8A38DgAN1A4EDgAOBA4IDgwOFA4QDhAN3A4YDhwN+A4ADiAOEA4YDhgOKA4kDiAOGA4sDjAOOA40DjwORA5ADiQORA48DkgOIA5MDlAOQA5UDlAOVA5YDlwOPA5QDmAONA5IDmQONA5gDlgOMA5oDmAOSA5MDlwOUA5sDnAOZA5gDnQOXA5sDmAOTA54DnAOYA58DoAOWA5oDoQOaA5wDogOdA5sDowOdA6IDowOiA6QDnwOeA6UDoQOfA6YDpwOoA6MDqQOhA6YDpAOiA6oDpwOjA6QDqwOsA6ADpQOuA60DrwOlA7ADsQOgA6kDsgOqA6sDsgOkA6oDswN5A4UDtAN8A30DtAN6A3wDdgOBA3UDtAN0A3oDtQN2A7MDtQOBA3YDfQN3A3gDfQN7A3cDhQN5A3cDswOFA7UDigN7A38DigOGA3sDfAN6A38DtQOFA7YDgQO1A7YDfgN1A4ADgQO2A4IDfwN6A34DhQN3A4QDtgOFA4MDdwN7A4YDtgODA7cDggO2A7cDfwN+A4oDiAO3A4MDiAOOA7cDigN+A4cDtwO4A4IDtwOOA7gDggOVA4ADggO4A5UDgAOQA4cDgAOVA5ADiAONA44DiAOSA40DgwOEA4gDhwOQA5EDigOHA5EDigORA4kDuAOOA4wDhgOJA4sDlwOoA7kDlwOdA6gDiAOLA5MDjwOQA5QDlQO4A4wDjAONA5kDlQOMA5YDuQOJA48DiwOJA7kDjAOZA5oDuQOPA5cDlAOWA7oDlAO6A5sDmgOZA5wDkwOLA54DuQOuA4sDuQOoA64DrAObA7oDrAOiA5sDngOLA64DugOWA6ADmAOeA58DoAOaA6EDnAOfA6EDugOgA6wDuwOuA6cDuwOtA64DqAOdA6MDoAOhA6kDngOuA6UDpgOfA6UDrgOoA6cDogOsA6oDpgOlA68DqgOsA6sDpgOxA6kDpgOvA7EDsgOnA6QDsgO7A6cDqwOgA7EDpQOtA7ADvAO+A70DvwPBA8ADwgO/A8MDxAPGA8UDwAPBA8cDyAPCA8MDyQPIA8MDxAPFA8oDywO8A8wDxAPKA80DzAPEA80DzgPQA88D0QPMA80DzwPQA9ID0wPVA9QD1gPXA84D2APLA9ED2QPbA9oD3APPA9ID3QPUA94D3APSA98D2gPWA+AD3gPYA+ED4gPaA+AD4wPWA9wD5APZA+ID3QPeA+UD5gPdA+UD3wPdA+YD4gPgA+cD5QPhA+gD6QPnA+oD6wPkA+kD7APmA+UD4wPmA+0D7gPjA+8D8APpA+oD6wPpA/AD8QPlA+gD8gPwA+oD6wPwA/ID8QPoA/MD9APvA+0D8gPqA/UD9gPFA8YD9gPIA8UD9wPoA/gD+QPsA/ED9APtA/oD6gPuA/UD+QPxA/MD+gP5A/sD/AP1A/QD/QPyA/wD/gPyA/0D8wP3A/8DAAT6A/sDAAT0A/oDxgPMA70DxgPEA8wDxwO+A7wDwQO+A8cDvwPAA8MD9gPCA8gDxwPQA8ADxwPTA9ADvAO9A8wDxQPIA8oDxwO8A9UDxwPVA9MDwAPOA8MDwAPQA84D3QPSA9QD3QPfA9ID1wPDA84DyQPDA9cDyAPJA8oD1QO8A8sDygPJA9cDygPXA9sDzQPKA9sDywPMA9ED0APTA9ID2wPXA9oD1QPLA9QD0gPTA9QD2gPXA9YD1APLA9gDzgPPA9YDzQPbA9kDzQPZA9ED1APYA94D1gPPA9wD2APRAwEE2QMCBNED2QPkAwIE2AMBBOED2QPaA+ID4APWA+MD5gPcA98D5gPjA9wDAQTRAwIE3gPhA+UD5AP4AwIE5APrA/gD4APjA+cD4gPnA+kD5APiA+kD5wPjA+4D4QMBBOgDAgToAwEEAgT4A+gD6wP3A/gD6wPyA/cD5gPsA+0D5wPuA+oD4wPtA+8D7APlA/ED7gPvA/QD+QPtA+wD+QP6A+0D8wPoA/cD/wP5A/MD/wP7A/kD7gP0A/UD8gP1A/wD9wPyA/4D9wP+A/8D/AP0AwAEAwQFBAQEBgQIBAcEBQQKBAkEBAQLBAYEBgQLBAgECwQFBAwEDQQPBA4ECQQQBAwECQQOBBAEDAQSBBEEEAQOBBMEEgQQBBQEEwQPBBUEEgQUBBYEFwQSBBYEGAQTBBkEFwQbBBoEFgQcBBsEFgQYBBwEGAQdBBwEDQQeBA8EHQQYBBkEDwQeBBUEHAQdBB8EIAQhBAcEHQQZBCIEIgQZBCMEIAQlBCQEFQQjBBkEJQQfBCQEJgQdBCIEIwQVBB4EHwQmBCQEIAQnBCEEJgQiBCgEJAQpBCcEKAQiBCoEIwQeBCoEJgQrBCkEKQQsBCcEKQQrBCwEKwQoBC0ELQQqBC4EJwQsBCEELQQuBC8EIQQwBAcEMQQzBDIELAQyBDAEMQQvBDQELgQ2BDUELgQ1BDQEMwQxBDcEOAQ2BA0ENAQDBDcENAQ1BAMENQQ4BAMEOQQ3BAMEOgQ5BAYEAwQEBDkEOgQGBAcEDQQOBDgECgQ4BAkEAwQKBAUEBAQFBAsEOAQOBAkECQQMBAUEDgQPBBMECAQLBBEEBwQIBDsEDAQRBAsECAQRBDsEDAQQBBIEOwQgBAcEEAQTBBQEEgQXBBEEEQQaBDsEEQQXBBoEOwQaBCAEFAQYBBYEEwQYBBQEEwQVBBkEGwQlBBoEFwQWBBsEGgQlBCAEHAQfBBsEGwQfBCUEHQQmBB8EJAQnBCAEIgQjBCoEJgQpBCQEKAQrBCYEKAQqBC0EHgQuBCoEKwQxBCwEHgQ2BC4ELQQvBCsEHgQNBDYELAQwBCEEKwQvBDEEMQQyBCwELwQuBDQEMgQ6BDAEMQQ0BDcENgQ4BDUEMgQzBDkEOQQ6BDIEMwQ3BDkEOgQHBDAEOAQKBAMEOQQEBAYEPAQ+BD0EPwRBBEAEPgRDBEIEPQREBD8EPwREBEEERQRHBEYERAQ+BEgEQgRKBEkEQgRJBEgERgRLBEoESARNBEwESQRKBEsETQRJBE4ESwRHBE8ETQROBFAEUQRNBFAEUQRTBFIEVARLBFUEUARUBFYEUARWBFMEVARXBFYERQRYBEcERwRYBE8EVwRUBFUEWQRaBEAEVgRXBFsEVwRVBFwEXQRbBF4EXARVBF8EWQRdBF4ETwRfBFUEWwRgBF4EYARXBFwEXwRPBFgEWQRhBFoEYgRcBGMEYARcBGIEXgRkBGEEXwRYBGMEYARlBGQEZQRiBGYEZARlBGEEZQRmBGcEZgRjBGgEYQRpBFoEaQRlBGoEZgRoBGsEZwRmBGsEWgRsBEAEaQRtBGwEagRuBG0EawRwBG8EawRvBHEEbgRxBDwEcgRwBEUEcQRDBDwEcQRvBEMEbgQ8BHMEbwRyBEMEcQRqBGcEcQRuBGoEcwQ8BD0EcwQ/BEAERQRGBHIEPARDBD4EQwRyBEIEPQQ+BEQEcgRGBEIERgRKBEIEQgRIBD4EQARBBHQERgRHBEsEQQREBEwEQQRMBHQESARMBEQESARJBE0EdARZBEAESQRLBE4ETARSBHQETARRBFIETQRRBEwETgRUBFAESwRUBE4EdARSBFkESwRPBFUEUQRQBFMEUwRdBFIEUgRdBFkEVgRbBFMEUwRbBF0EVwRgBFsEXgRhBFkEYARkBF4EXARfBGMEYgRjBGYEYgRlBGAEZQRpBGEEWARoBGMEZQRnBGoEWARwBGgEWARFBHAEaQRsBFoEcARrBGgEagRtBGkEZwRrBHEEbQRzBGwEbQRuBHMEcARyBG8EcwRABGwEcwQ9BD8EdQR3BHYEeAR6BHkEegR8BHsEfQR/BH4EdQR2BIAEfgSBBHYEggSEBIMEhQSGBIQEewSIBIcEfwR5BIkEgQR/BIoEdgSLBIAEiwSBBIwEgASNBIYEiwSOBI0EiASPBIcEjQSOBJAEigSJBJEEjgSMBJIEewSTBJEEgwSGBJAEigSRBJQEigSVBJIEhwSWBJMEgwSXBIIEmASSBJkElQSUBJoEjwScBJsEggSXBJ0EmASfBJ4ElASTBJYEmASZBJ8EmgSUBKAEoQSeBKIEoQSjBJcEnwSaBKQEoASWBKUEpgSfBKcEqASPBKkEjwSbBKkEqgSnBKsEqgStBKwErgSwBK8EqwSxBKoEsASlBLIEqwSuBK8ErwSwBLMErwSzBLQEsQS1BK0EsgSpBLYErwS0BLEEtwStBLgEsgS2BLMEuQS7BLoEqQS8BLYEugS3BL0EswS+BLQEnAS/BJsEtgTABLMEmwTBBLwEvgSzBMAEwAS2BMIEtwS4BL0EuQTDBJ0EvgTFBMQEvQTHBMYEyATCBMkEugS9BMoEvATLBMIEyQTCBMsEzATEBMUEywS8BMEEzQTOBMYEugTPBMME0ATIBNEEzATFBNAEygTSBM8EzgTMBNMEzATUBNMEzgTTBNIEywTBBNUE0gTXBNYE0QTJBNgEyQTLBNgEywTVBNgE0gTWBM8E0wTZBNcE2gTUBNsE1wTcBNYE1wTZBNwEzwTWBN0E3gTYBN8E2gTbBOAE2wThBOAE4QTeBN8E1gTiBN0E2gTgBNkEvwTjBNUE5ATcBOUE4QTfBOYE3QTnBMME3wToBOYE6QThBOYE5wTdBOoE6wTgBOwE4gTkBO0EwwTnBJ0E4gTtBOoE5QTuBO0E5QTrBO4E7wTmBPAE6ATyBPEE8gTjBPEE8wTvBPQE7gT2BPUE6ATxBPAE8QT3BPAE9ATwBPcE9gTzBPgE+QT1BPoEfATjBIgE9AT7BPgE9AT3BPsE9gR3BPwE9wR4BPsEggTqBIQEeAR8BHoEdwT4BH4E+gT8BIUE+wR5BH0E/AR3BHUEfgR2BHcEmgSZBJUEmgSfBJkEiAR7BHwEeQR/BH0EdQSABIUEggSdBOcEeQR6BIkEfgR/BIEEhASGBIMEgASGBIUEfwSJBIoEdgSBBIsEegR7BIkEgASLBI0EgQSKBIwEiwSMBI4EewSRBIkEjQSQBIYEigSSBIwEiAScBI8EhwSTBHsEjgSSBJgEigSUBJUEgwShBJcEgwSQBKEEkgSVBJkEhwSPBJYEkASOBJ4EkQSTBJQEmASeBI4EkASeBKEE/QSaBKAE/QSkBJoElwS5BJ0EnwSmBJ4ElASWBKAErgSnBKQErgSrBKcEpgSiBJ4EoQSiBKMElgSPBKgEqASlBJYEnwSkBKcEoASlBP0EogSsBKMEogSqBKwEpgSqBKIEpQSwBP0EpwSqBKYElwS7BLkEowS7BJcEsASkBP0EsASuBKQEtwS7BKwEtwS6BLsEowSsBLsEpQSpBLIEqASpBKUEsgSzBLAEqgSxBK0ErwSxBKsErQS3BKwEzQS0BMQEzQS1BLQEqQSbBLwEtQS4BK0EtAS1BLEEmwS/BMEEtQTHBLgEtQTNBMcEyAS+BMAEyATFBL4EvATCBLYEvgTEBLQEuATHBL0E3gTUBNEE3gTbBNQEuQS6BMMEwATCBMgEvQTGBMoEzQTGBMcExATMBM0EzQTMBM4ExQTIBNAEygTPBLoEzgTSBMYEyATJBNEExgTSBMoEzATQBNQE0ATRBNQEvwTVBMEE0wTXBNIE0QTYBN4E0wTaBNkEzwTdBMME1ATaBNME7wTsBOkE7wTzBOwE2wTeBOEE1QTfBNgE3ATkBNYE5ATiBNYE2QTrBNwE2QTgBOsE1QTyBN8E4QTpBOAEvwScBOME6wTlBNwEhQT5BPoEhQSEBPkE4gTqBN0E8gToBN8E4ATpBOwE1QTjBPIE5QTtBOQE8wTrBOwE8wTuBOsE6QTmBO8E5gToBPAE7gTzBPYE7QT5BOoE7gT1BO0E7wTwBPQE9QT5BO0E8QR8BPcE4wR8BPEE8wT0BPgE9QT2BPwE4wScBIgE/AT6BPUE9gT4BHcE5wTqBIIE9wR8BHgEeAR5BPsE+QSEBOoE+AR9BH4E+wR9BPgE/AR1BIUE/gQABf8EAQUDBQIFAwUFBQQFBgUIBQcF/gT/BAkFBwUKBf8ECwUNBQwFDgUPBQ0FBAURBRAFCAUCBRIFCgUIBRMF/wQUBQkFFAUKBRUFCQUWBQ8FFAUXBRYFEQUYBRAFFgUXBRkFEwUSBRoFFwUVBRsFBAUcBRoFDAUPBRkFEwUdBRsFEwUaBR4FEAUfBRwFDAUgBQsFIQUbBSIFGAUkBSMFHQUeBSUFHgUcBR8FIQUiBSYFJQUeBScFCwUgBSgFIQUmBSkFKgUpBSsFKgUsBSAFJgUlBS0FLgUYBS8FJwUfBTAFMQUmBTIFGAUjBS8FMwUyBTQFNAU1BTMFNgUwBTcFNAU5BTgFMwU7BToFOQU2BTgFOAU2BTwFOAU8BT0FNQU+BTsFNwUvBT8FOAU9BTUFNwU/BTwFQAVCBUEFLwVDBT8FRAU7BUUFQQVEBUYFPAVHBT0FJAVIBSMFPwVJBTwFIwVKBUMFRwU8BUkFSQU/BUsFRAVFBUYFQAVMBSgFRwVOBU0FTwVLBVAFQQVGBVEFQwVSBUsFRgVUBVMFUAVLBVIFVQVNBU4FUgVDBUoFVgVXBVMFQQVYBUwFVQVOBVkFUQVaBVgFWQVPBVsFVQVdBVwFVwVcBVoFVwVVBVwFWwVQBV4FUAVSBV4FUgVfBV4FWgVgBVgFUgVKBV8FWgVhBWAFXAViBWEFYwVdBWQFYQVlBWAFYQViBWUFWAVgBWYFZwVeBWgFYwVpBWIFYwVkBWkFZAVqBWkFagVnBWgFYAVrBWYFSAVsBV8FbQVlBW4FagVoBW8FZgVwBUwFaAVxBW8FcgVqBW8FcAVmBXMFdAVpBXUFTAVwBSgFawVtBXYFawV2BXMFdQVyBXcFbgV4BXYFbgV0BXgFdwVvBXkFcQV7BXoFewVsBXoFeAV9BXwFcQV6BXkFegV+BXkFfwV5BX4FfQWBBYAFggV8BYMFBQVsBREFfwWEBYAFfwV+BYQFfQUABYUFfgUBBYQFCwVzBQ0FAQUFBQMFAAWABQcFgwWFBQ4FhAUCBQYFhQUABf4EBwX/BAAFJQUiBR0FJQUmBSIFEQUEBQUFAgUIBQYF/gQJBQ4FCwUoBXAFAgUDBRIFBwUIBQoFCQUPBQ4FCAUSBRMF/wQKBRQFAwUEBRIFDQUPBQwFCQUUBRYFCgUTBRUFBAUaBRIFFgUZBQ8FFAUVBRcFEQUkBRgFEAUcBQQFEwUbBRUFFwUbBSEFEwUeBR0FDAUZBSoFGwUdBSIFEAUYBR8FGQUXBSkFGgUcBR4FDAUqBSAFIQUpBRcFGQUpBSoFhgUlBScFhgUtBSUFIAVABSgFJgUxBSkFHgUfBScFMQUrBSkFKgUrBSwFHwUYBS4FOQUyBS0FOQU0BTIFLgUwBR8FJgUtBTIFJwUwBYYFKwUzBToFMQUzBSsFKwU6BSwFMgUzBTEFIAVCBUAFLAVCBSAFNgUtBYYFNgU5BS0FRAVCBToFRAVBBUIFMAU2BYYFLAU6BUIFMAUvBTcFLgUvBTAFOAU1BTQFOwVEBToFNwU8BTYFMwU1BTsFLwUjBUMFVgU9BU0FVgU+BT0FPgVFBTsFPQU+BTUFIwVIBUoFPgVUBUUFPgVWBVQFTwVHBUkFTwVOBUcFQwVLBT8FRwVNBT0FRQVUBUYFZwVdBVsFZwVkBV0FQAVBBUwFSQVLBU8FVgVTBVQFTQVVBVYFRgVTBVEFVgVVBVcFTgVPBVkFUQVYBUEFTwVQBVsFUwVaBVEFVwVaBVMFVQVZBV0FWQVbBV0FXAVhBVoFSAVfBUoFWwVeBWcFXAVjBWIFWAVmBUwFXQVjBVwFgQV4BXUFgQV9BXgFZAVnBWoFXwVoBV4FZQVtBWAFbQVrBWAFYgV0BWUFYgVpBXQFXwV7BWgFDgWCBYMFDgUNBYIFagVyBWkFSAUkBWwFdAVuBWUFaQVyBXUFXwVsBXsFawVzBWYFewVxBWgFbgV2BW0FdAV1BXgFcgVvBXcFbwVxBXkFfwV1BXcFfwWBBXUFdgWCBXMFeAV8BXYFdwV5BX8FfAWCBXYFfAV9BYUFbAUkBREFegUFBX4FbAUFBXoFgQV/BYAFfQWABQAFhQWDBXwFcAVzBQsFfgUFBQEFAQUCBYQFggUNBXMFgAUGBQcFhAUGBYAFhQX+BA4FhwWJBYgFiAWJBYoFiwWNBYwFjgWIBY8FkAWLBZEFjwWIBZIFkwWOBZQFlQWSBZYFlAWPBZcFmAWQBZkFmgWbBZgFlwWPBZUFnAWUBZcFnQWYBZkFmgWYBZ0FlwWVBZ4FnwWMBaAFoQWjBaIFpAWgBZwFpQWdBaYFpwWdBaUFngWhBagFqQWmBaoFqwWnBawFogWrBa0FrgWwBa8FrQWsBbEFrwWzBbIFjgW0BYcFjgWTBbQFtQW3BbYFuAW1BbYFhwWIBY4FkwWNBbQFkwWMBY0FkAW2BbcFkAW5BbYFtwWLBZAFtgWbBbgFtgW5BZsFuAW7BboFuAWbBbsFugWjBbwFugW7BaMFvAWWBb0FvAWjBZYFvQWSBYoFvQWWBZIFvgWQBZEFvgWZBZAFiAWKBZIFiwWMBZEFjgWPBZQFuQWQBZgFmwW5BZgFjwWSBZUFkQWMBb4FmwW/BbsFmwWaBb8FlAWgBZMFlAWcBaAFowW7Bb8FoQWVBZYFoQWeBZUFjAWTBaAFlgWjBaEFjAWqBb4FjAWfBaoFnAWXBcAFvgWmBZkFvgWqBaYFpwW/BZoFpwWrBb8FnQWZBaYFmgWdBacFqwWjBb8FqwWiBaMFwAWwBZwFwAXBBbAFlwWeBcAFnwWgBaQFoQWiBagFswXABZ4FswXBBcAFpAWcBbAFpQWmBakFpwWlBawFngWoBbMFsAXCBaQFsAWuBcIFsAXBBa8FqwWsBa0FwQWzBa8FpAXDBZ8FpAXCBcMFnwXEBaoFnwXDBcQFqgXFBakFqgXEBcUFqQXGBaUFqQXFBcYFxgWsBaUFxgWxBawFxwWoBaIFxwXIBagFogWtBccFyAWzBagFyAWyBbMFrgWvBckFrwWyBckFygXMBcsFzQXPBc4F0AXNBdEF0gXMBcoF0gXPBcwF0gXTBc8F1AXRBdUF1gXTBdcF2AXOBdYF2QXOBdgF2gXXBdsF2wXUBdwF1QXZBd0F3gXaBdsF3QXYBd8F4AXaBd4F4QXeBeIF4wXgBeQF5QXdBeYF5wXiBeUF6AXjBeQF4QXiBekF6gXfBegF5wXmBesF7AXkBe0F6AXkBewF6gXoBewF6QXrBe4F7AXtBe8F8AXqBewF8QXzBfIF8gXuBfEF9AXpBe4F9QXvBfYF8AXvBfUF9wX1BfgF+AX2BfkF+gX8BfsF9wX4Bf0F/gX3Bf8F+QUBBgAGAgb+Bf8F/QX5BQMGBAb6BQIGBQb6BQQGAwYABgYGBwb/BQgGBQYEBgkGAAYFBgkG3AXeBdsF3AXiBd4FzwXTBc4FzQXOBdEFCgbQBdEFywXQBQoGygXLBdQF1AXLBQoG0gXKBdcF0wXSBdcFygXUBdsFCgbRBdQF1wXKBdsF0QXOBdkF0QXZBdUFzgXTBdYF1AXVBQsG1gXXBdoF1AULBtwF3QXZBdgF4AXYBdYF4AXjBdgF1gXaBeAF3QULBtUF3QXlBQsG2AXjBd8FCwbiBdwFCwblBeIF9wUMBvAF9wX+BQwGDQbeBeEF4AXeBQ0G3QXfBeYF5AXgBQ0G5QXmBecF3wXjBegFDQbhBe0FDQbtBeQF5gXfBeoF4gXnBekF7QXhBekF6wXmBfEF5gXqBfEF6QXnBesF8QXqBfMF6wXxBe4F8wXqBQwG7QXpBe8FDAbqBfAF9gXpBfQF7wXpBfYF7AXvBfAF8wUMBvIF9AXuBfIF8gUMBvsF/AXyBfsF9AXyBfwF9gX0BQEG8AX1BfcF/wUOBgIG/wUHBg4G+wUMBv4F9QX2BfgF9gUBBvkF9AX8BQEG/QX4BfkF9wX9Bf8F+wX+BfoFAQb8BfoF+gX+BQIGAQb6BQUGAAYBBgUG+QUABgMG/QUDBggG/wX9BQgGAAYJBgYGAgYPBgQGAgYOBg8GBgYIBgMGBgYHBggGBAYPBgkGEAYSBhEGEwYVBhQGFgYQBhcGEQYZBhgGFwYRBhoGGgYRBhgGGwYXBhoGFgYXBhwGHQYWBhwGHgYaBhgGHwYhBiAGHgYYBiIGIwYcBhsGIAYlBiQGJQYdBiYGJAYlBiYGHwYgBiQGIwYeBicGKAYjBicGKQYiBh8GJwYiBikGKgYnBikGHwYsBisGLQYpBisGKgYpBi0GLgYwBi8GMQYqBi0GMgYqBjEGKwYuBjMGLwYwBjQGMQYtBjUGNgYxBjUGLwY0BjcGNQYrBjgGOQY4BjoGOwY6BjwGPQY1Bj4GPwZBBkAGQgY3Bj8GQwY5BjsGPgY5BkMGQQY9Bj4GQgY/BkQGRQZABkEGRgZCBkQGRwZDBjsGPgZDBkgGSAZDBkkGRQY+BkoGSgZIBksGTAZEBk0GTgZGBkQGTwZHBkYGSQZHBlAGSwZJBlAGEgYZBhEGEAYRBhcGFAYQBhYGFAYWBhMGUQYVBhMGUgYVBlEGGgYjBhsGGgYeBiMGIQZSBlEGGQYhBhgGEwYWBh0GUQYTBiUGEwYdBiUGUQYlBiAGIQZRBiAGFwYbBhwGGAYhBh8GGAYfBiIGKAYdBhwGKAYmBh0GHAYjBigGJwZTBigGJwYqBlMGHgYiBicGJAYmBiwGHwYkBiwGJgYoBlQGLAYmBlQGUwY0BjAGUwYyBjQGMAYoBlMGVAYoBjAGLAZUBjAGKQYfBisGLAYwBi4GKwYsBi4GUwYqBjIGLgYvBjMGNgYyBjEGNgZVBjIGLQYrBjUGKwYzBjgGNwYzBi8GNwY6BjMGUgYZBhIGUgYhBhkGPwY0BjIGPwY3BjQGOAYzBjoGMgZVBj8GQQZVBjYGQQY/BlUGNgY1Bj0GNQY4BjkGNgY9BkEGQgZHBjsGQgZGBkcGOgY3BjwGOQY6BjsGNQY5Bj4GPAY3BkIGOwY8BkIGPwZABkQGQQY+BkUGQAZFBkQGQwZHBkkGPgZIBkoGRAZFBk0GSAZJBksGRQZKBk0GTgZEBkwGTwZGBk4GUAZHBk8GSgZLBk0GVgZYBlcGWQZYBloGWwZdBlwGXgZbBl8GWgZdBlkGWgZcBl0GWgZWBmAGYQZaBmAGYgZeBmMGZAZWBmUGYAZWBmQGYwZcBmYGYQZgBmcGaAZjBmYGYgZjBmgGaQZqBmIGZgZhBmsGbAZiBmgGaAZmBm0GbQZmBmsGawZnBm4GaQZiBmwGbwZwBmkGbgZnBnAGbAZoBm0GcQZtBmsGcgZsBm0GaQZsBnIGcwZxBmsGcwZ1BnQGdgZyBnEGdwZ5BngGdAZ3BnoGewZxBnMGfAZ9BnYGeQZ9Bn4GeAZ5Bn4GfwZ0BnoGgAZ4Bn4GgAZ6BngGgQZ+BoIGgwZ/BoAGhAZ/BoMGhQaEBoYGhwaABogGiQaEBoMGigaGBosGgQaKBowGjAaKBosGjQaIBoEGjQaBBo4GjwaRBpAGkgaJBo8GkwaLBpQGlQaPBpAGjQaOBpYGlwaNBpgGmQaSBpUGmgaUBpkGmwZbBl4GVwabBmUGWgZYBlYGfQZvBmkGfQZ5Bm8GZQabBl4GVgZXBmUGWwZcBl8GXAZaBmEGZQZeBmoGXgZfBmMGXwZcBmMGagZeBmIGXAZhBmYGZAZlBmoGZAZqBnAGYAZkBmcGcAZqBmkGYQZnBmsGZwZkBnAGawZuBnUGbgZwBm8GcgZtBnEGeQZuBm8GeQZ3Bm4GhwaPBoMGhwaRBo8GdQZuBncGaQZyBn0GawZ1BnMGdQZ3BnQGfQZyBnYGdgZxBnsGdwZ4BnoGfAZ2BnsGfQZ8Bn4GcwZ0Bn8GewZzBoQGfAZ7BoIGegaABn8GcwZ/BoQGewaEBoUGggZ7BoUGfgZ8BoIGiAZ+BoEGgAZ+BogGggaFBooGgwaABocGggaKBoEGhQaGBooGhgaEBokGhwaIBpEGiQaUBosGiQaSBpQGiwaGBokGiQaDBo8GkQaIBo0GkAaRBo0GkwaBBowGkwaOBoEGjAaLBpMGmgaTBpQGmgacBpMGkgaPBpUGkAaNBpcGlAaSBpkGjgaTBpwGjQaWBpgGlQaQBpcGjgacBpYGmQaVBpcGnQafBp4GoAaiBqEGowaeBqQGoQaiBqUGpgagBqcGpwahBqgGqQajBqYGqgadBqsGrAadBqoGqAauBq0GrwanBqgGrQasBrAGsQazBrIGtAaqBqkGtQatBrAGtgawBrQGtAa3BrIGuAayBrkGuga5BrsGuga4BrkGvAa9BrgGuga7Br4Gvwa9BrwGwAbCBsEGwwa8BroGvwa8BsQGwga/BsQGwQbCBsUGwwa6BsYGxwbJBsgGygbHBssGzAbHBsoGzQbPBs4G0AbLBs0G0QbKBssGzAbKBtIG0AbNBtMG1AbMBtIG1QbQBtYG1wbUBtIG2AbZBtQG2gafBp0GtQaoBq0GtQa7BqgGoAahBqcGpAagBqYGpAamBqMGnQaeBqMGoQalBq4GpQbaBqwGrgalBqwGpganBrMGnQajBqsGoQauBqgGqwajBqkGqQamBrMG2gadBqwGrgasBq0GswanBq8GqQazBrEGqwapBqoGrAaqBrAGsAaqBrQGuwavBqgGuwa5Bq8GuQazBq8GuQayBrMGsAbbBrUGsAa2BtsGtwaxBrIGqQaxBrcGtAapBrcGtAayBr0GwAbbBrYGwAbcBtsGuwa1BtsGvQayBrgGtga0BsIGtgbCBsAGwQbcBsAGwQbdBtwGuwbbBtwGvAa4BroGtAa9Br8GtAa/BsIGuwbcBr4GvgbcBt0GwQbJBt0GwQbIBskGxAa8BsMGnwalBqIGnwbaBqUGwgbEBsUGvgbdBskGwQbFBsgGxwa6Br4GxwbGBroGvgbJBscG3gbEBsMG3gbPBsQGwwbGBt4GxQbLBsgGxQbNBssGxQbEBs8GzwbeBt8G3gbGBt8GzgbTBs0GzgbgBtMGxwbIBssGxgbHBswGxQbPBs0G3wbGBswGzwbfBs4G0QbLBtAGygbRBtIG3wbMBs4G2QbMBtQGzgbMBtkG4QbQBtMG4QbWBtAG4AbOBtkG0QbQBtUG0gbRBtUG2QbiBuAG2QbYBuIG2AbUBtcG4gbTBuAG4gbhBtMG1QbXBtIG1QbWBtcG4wblBuQG5gbnBuUG6AbnBukG6gboBusG7AbqBu0G7gbsBu0G7QbqBusG4wbkBu4G7gbtBu8G8AbjBvEG8AbmBuMG8gbuBu8G8wbwBvQG9QbvBvYG8AbxBvcG+AbzBvQG9wbxBvkG9gbzBvgG+gb0BvAG+wb2BvwG/Qb5Bv4G/wb6BvcGAAf6Bv8GAQf7BvwGAgf4BgAHAwf+BgEH/Qb+BgMH/wb3BgQHAAf/BgQHBQf9BgMHBgcABwQHBQcDBwcHCAcEBwkHCgcLBwYHDAcCBwsHDQcCBwwHBQcHBw4HBwcNBwwH6wbvBu0G6wb2Bu8GDwcIBwkHEAcIBw8HBwcMBxEHEgcOBwcHEgcHBxEHEwcJBxIHDAcKBxQHEQcMBxUHFgcJBxMHFAcQBxcHGAcXBxkHGgcTBxsHFgcTBxoHHAcbBxUHGgcbBxwHGQcWBx0HHgcYBx8HHgcVBxgHIAccBxUHIQccByAHHwcdByIHHQckByMHJQcfByYHIwchBycH5AbsBu4G5gblBuMG5wbmBukG6AbpBusG6QbmBvAG6wbpBvMG/gbyBvUG/gb5BvIG4wbuBvEG6QbwBvMG6wbzBvYG8QbuBvIG8gbvBvUG8QbyBvkG+Ab0BvoG9Qb2BvsG9Qb7Bv4G/AYNBwEH/AYCBw0H+gbwBvcG9gb4BvwG+Ab6BgAH9wb5Bv0G/gb7BgEH/Ab4BgIH9wYJBwQHAgcABwsHBQf3Bv0GBQcJB/cGAwcBBw0HHgcoByAHHgcpBygHCwcABwYHAwcNBwcHBgcEBwgHBQcOBwkHDAcLBwoHBgcIBxAHCgcGBxAHCgcQBxQHCQcOBxIHDwcJBxYHDAcUBxUHEAcPBxcHEgcRBxsHDwcWBxcHGwcRBxUHEwcSBxsHFAcXBxgHFQcUBxgHFwcWBxkHFgcaByQHGAcZBx8HFgckBx0HGQcdBx8HIAcVBx4HGgccByEHGgchByQHHwciByYHHwcpBx4HHwclBykHJAchByMHIgcdByYHIAcnByEHIAcoBycHHQcjByYHKgcsBysHLQcvBy4HMAcsByoHMQczBzIHNAcrBzUHMgcwBzYHNwcyBzYHOAc2BzkHOAc5BzoHOgc5BzsHNgc4BzwHNwc2Bz0HPgc7Bz8HQAc3B0EHQgdAB0MHRAc8B0UHPQc8B0QHPgc/B0YHRQc6B0cHRgdCB0MHSAdEB0UHSAc9B0QHSAdFB0kHSgdMB0sHTQdHB04HTwdIB1AHUQdLB08HTgdHB0wHTgdMB0oHSQdNB04HUgdPB1AHUwdJB04HVAdQB1UHUgdQB1QHSgdRB1YHVwdKB1YHWAdOB1cHWQdVB1MHVgdSB1oHWgdUB1sHVwdWB1wHXQdZB14HXgdYB18HWAdXB2AHYQdaB1sHXAdaB2IHYAdcB2IHYwdeB2QHZQdbB10HWAdgB2YHXwdYB2YHZwdgB2IHZgdgB2cHZAdfB2gHaQdiB2EHagdkB2sHaQdhB2UHbAdnB2kHKgcrBzQHMwcsBzAHMwcwBzIHLwczBzEHLwcxBy4HNQctBy4HKwctBzUHKgc0BzkHMAcqBzYHMQcyBzcHNQcuB20HNwcuBzEHNwduBy4HOQc0BzsHNgcqBzkHbgc/B20HbgdCBz8HbQcuB24Hbgc3B0AHOAc6BzwHQgduB0AHPQdPB0EHPQdIB08HOwdtBz8HOgc7Bz4HNgc8Bz0HNwc9B0EHPAc6B0UHQAdBB0MHPwdCB0YHOgc+B0cHRQdHB00HTAc+B0YHTAdHBz4HQwdBB08HRgdDB0wHbwdfB2YHbwdoB18HQwdPB0sHRQdNB0kHTAdDB0sHSAdJB1AHSgdLB1EHUQdPB1IHUAdJB1UHVQdJB1MHUQdSB1YHTgdKB1cHUwdOB1gHUgdUB1oHVAdVB1kHWwdUB1kHVgdaB1wHUwdYB14HWQdTB14HWwdZB10HVwdcB2AHXQdeB2MHWgdhB2IHXgdfB2QHZQddB2MHYQdbB2UHbQc0BzUHbQc7BzQHYwdkB2oHZwdiB2kHbAdmB2cHbAdvB2YHZAdoB2sHZQdjB2oHaQdlB2oHcAdyB3EHcwd1B3QHdgd4B3cHeQd7B3oHfAd+B30HfweAB3YHgQd2B3kHggd5B3wHgwd8B4QHhQeEB4YHhweGB4gHiQeKB38Hiwd/B4EHjAeBB4IHjQeCB4MHjgeDB4UHjweFB4cHkAeJB4sHkQeQB5IHkweSB5QHlQeUB5YHlweWB5gHmQeYB5oHmwecB5EHnQeRB5MHngeTB5UHnweVB5cHoAeXB5kHoQebB50HogedB54HoweeB58HpAefB6AHpQegB6YHpwepB6gHqgesB6sHrQevB64HsAeyB7EHsAezB7IHtAe2B7UHtwe5B7gHuge8B7sHvQe/B74HwAfCB8EHwAfBB8MHxAfGB8UHxgfIB8cHyAfKB8kHygfMB8sHzAfDB80HzQfPB84H0AfSB9EH0gfUB9MH1AfWB9UH1gfYB9cH2AfaB9kH2gfcB9sH3QfRB94H0QfTB98H0wfVB+AH1QfXB+EH1wfZB+IH2QfbB+MH3wfgB+QH4AfhB+UH4QfiB+YH4gfjB+cH4wfpB+gH5AflB+oH5QfmB+sH5gfnB+wH5wfoB+0H7gfwB+8H8QfzB/IH9Af2B/UH9wf5B/gH+gf8B/sH9Qf+B/0H+Af1B/8H+wf4BwAIAQj7BwIIAwgBCAQIBQgDCAYI/QcICAcI/wf9BwkIAAj/BwoIAggACAsIBAgCCAwIBggECA0ICQgHCA4IDwgOCBAIEQgPCBIIEwgRCBQIFQgTCBYIFwgVCBgIEAgaCBkIEggQCBsIFAgSCBwIFggUCB0IGAgWCB4IGwgZCB8IHAgbCCAIHQgcCCEIHggdCCIIIwgeCCQIJQgnCCYIKAgqCCkIKwgtCCwILggwCC8IMQgzCDIINAg2CDUINwg4CDQIOQg7CDoIPAg0CD0IPghACD8IQQhDCEIIRAg+CD8IRQhBCEIIRghHCEEISAhJCEcISghLCEkITAhNCEsITghECE0ITwhQCE4IUQhTCFIIVAhVCFMIVghXCFUIWAhZCFcIWghOCFkIWwhRCFwIXQhfCF4IYAhbCFwIYQhiCFsIYwhkCGIIZQhmCGQIZwhoCGYIaQheCGgIaghjCGEIawhlCGMIbAhnCGUIbQhpCGcIbghvCGkIcAhrCGoIcQhsCGsIcghtCGwIcwhuCG0IdAh1CDUIvQd0CD0Idgi9B0II3QfQB1wIsQd4CHcIsAd3CHkIegh5CHsIfAh7CH0Ifgh9CH8IgAh/CIEIggiBCIMIhAiDCPAHcgfwB+4HcQfuB/MHdQfzB/EHdAfxB4UIhgiICIcIiQiHCIoIiwiKCIwIjQiMCI4IjwiOCJAIkQiQCJIIkwiSCJQIlQiUCJYIlwiWCJgImQiYCJoImwiaCJwInQicCJ4IegizB7AHegh4B7MHfAh4B3oIfAh3B3gHfgh3B3wIfgh7B3cHgAh7B34IgAh6B3sHggh6B4AIggh+B3oHhAh+B4IIhAh9B34Hcgd9B4QIcgdwB30HdQdwB3EHdQdzB3AHnwhzB3QHnwigCHMHswehCLIHsweAB6EIeAeAB7MHeAd2B4AHewd2B3cHewd5B3YHfgd5B3oHfgd8B3kHcAd8B30HcAeEB3wHcweEB3AHcweGB4QHoAiGB3MHoAiIB4YHgAeKB6EIgAd/B4oHjAeQB4sHjAeSB5AHfwd2B4EHgQd5B4IHggd8B4MHgweEB4UHhQeGB4cHiQd/B4sHiweBB4wHjAeCB40HjQeDB44HjgeFB48HjweHB6IIowiJB5AHjQeSB4wHjQeUB5IHjgeUB40HjgeWB5QHjweWB44HjweYB5YHogiYB48HogiaB5gHnAekCKMInAebB6QIowiQB5wHnAeQB5EHkQeSB5MHkweUB5UHlQeWB5cHlweYB5kHpQimCKQIpQinCKYImweRB50HnQeTB54HngeVB58HnweXB6AHoAeZB6YHpAibB6UIpQibB6EHoQedB6IHogeeB6MHowefB6QHpAegB6UHoQenCKUIoQeoCKcIogeoCKEHogepCKgIowepCKIHowepB6kIpAepB6MHpAeoB6kHpQeoB6QHpQeqCKgHqAirCKcIqAisCKsIqgilB60IpginCKsIqQisCKgIqQiuCKwIqQeuCKkIqQenB64IqwivCKYIqwiwCK8IqgitCLEIrAiwCKsIrAiyCLAIrgiyCKwIrgizCLIIpwezCK4IpwesB7MIqAesB6cHqAerB6wHqgirB6gHqgi0CKsHsQi0CKoIsQi1CLQIsgi2CLAIsgi3CLYIrwiwCLYIswi3CLIIswi4CLcIrAe4CLMIrAeqB7gItgi5CK8Itgi6CLkItAi1CLsItwi6CLYItwi8CLoIuAi8CLcIuAivB7wIqgevB7gIqgeuB68HqweuB6oHqwe9CK4HtAi9CKsHtAi+CL0Iuwi+CLQIuwi/CL4IvAjACLoIvAjBCMAIuQi6CMAIrwfBCLwIrwetB8EIwAh1CLkIwAjCCHUIvgi/CMMIwQjCCMAIwQjECMIIrQfECMEIrQfFCMQIrgfFCK0HrgfGCMUIvQjGCK4HvQjHCMYIvgjHCL0Ivgi0B8cIwwi0B74Iwwi2B7QHtwd1CMIItwd0CHUIuQfCCMQIuQe3B8IIyAjECMUIyAi5B8QIyQjFCMYIyQjICMUIygjGCMcIygjJCMYIugfHCLQHugfKCMcIvAe0B7UHvAe6B7QHywi5B8gIywi4B7kHvwd0CLcHvwe9B3QIyAjJCMsIzAi3B7gHzAi/B7cHzQi4B8sIzQjMCLgHzgjLCMkIzgjNCMsIzwjJCMoIzwjOCMkIwAfKCLoHwAfPCMoIwge6B7sHwgfAB7oH0Ai/B8wI0Ai+B78H0QjMCM0I0QjQCMwI0gjNCM4I0gjRCM0IxAe9B74HxAd2CL0HzgjPCNIIxge+B9AIxgfEB74HyAfQCNEIyAfGB9AIygfRCNIIygfIB9EIzAfSCM8IzAfKB9IIwwfPCMAHwwfMB88I0wh2CMUH0wjUCHYIxAfFB3YIxgfHB8UHyAfJB8cHygfLB8kHzAfNB8sHwwfPB80H1QjFB8cH1QjTCMUH1gjHB8kH1gjVCMcH1wjJB8sH1wjWCMkH0gfUCNMI0gfQB9QIywfNB9cI1AfTCNUI1AfSB9MI1gfVCNYI1gfUB9UI2AfWCNcI2AfWB9YI2gfXCM0H2gfYB9cI3AfNB84H3AfaB80H2AjeB98H2AjZCN4H0AfRB90H0gfTB9EH1AfVB9MH1gfXB9UH2AfZB9cH2gfbB9kH0QffB94H0wfgB98H1QfhB+AH1wfiB+EH2QfjB+IH2wfpB+MH2gjZCNgI2gjbCNkI3wfkB9gI4AflB+QH4QfmB+UH4gfnB+YH4wfoB+cH2QjbCNwI3QjYCOQH3QjaCNgI3gjcCNsI3gjfCNwI5AfqB90I5QfrB+oH5gfsB+sH5wftB+wH6AfgCO0H4QjbCNoI4QjeCNsI4gjaCN0I4gjhCNoI4wjdCOoH4wjiCN0I5AjqB+sH5AjlCOoH6gflCOMI5gjrB+wH5gjnCOsH6wfnCOQI6AjsB+0H6AjpCOwH7AfpCOYI6gjtB+AI6gjrCO0H7QfrCOgIiQjfCN4IiQiGCN8IiwjeCOEIiwiJCN4IjQjhCOIIjQiLCOEIjwjiCOMIjwiNCOIIkQjjCOUIkQiPCOMIkwjlCOQIkwiRCOUIlQjkCOcIlQiTCOQIlwjnCOYIlwiVCOcImQjmCOkImQiXCOYImwjpCOgImwiZCOkInQjoCOsInQibCOgI7AjrCOoI7AidCOsI7Qh3CHgI7QjuCHcI7gh5CHcI7gj2B3kI9gd7CHkI9gf0B3sI9Ad9CHsI9Af5B30I+Qd/CH0I+Qf3B38I9weBCH8I9wf8B4EI/AeDCIEI/Af6B4MI+gfwB4MI+gfvB/AH7wfzB+4H7wfyB/MH8geFCPEH8gfvCIUI8AjuCO0I8Aj+B+4I/gf2B+4I/gf1B/YH9Qf5B/QH9Qf4B/kH+Af8B/cH+Af7B/wH+wfvB/oH+wcBCO8HAQjyB+8HAQgDCPIHAwjvCPIHAwgFCO8ICAj+B/AICAj9B/4HDggKCAkIDggPCAoI9Qf9B/8H+Af/BwAI+wcACAIIAQgCCAQIAwgECAYI/QcHCAkI/wcJCAoIAAgKCAsIAggLCAwIBAgMCA0IBggNCPEIBwjyCA4IDwgLCAoIDwgRCAsIEQgMCAsIEQgTCAwIEwgNCAwIEwgVCA0IFQjxCA0IFQgXCPEI8wgaCPII8wgZCBoIDgjyCBoIDggaCBAIDwgQCBIIEQgSCBQIEwgUCBYIFQgWCBgI9Aj1CPMI9Aj2CPUIEAgZCBsIEggbCBwIFAgcCB0IFggdCB4IGAgeCCMIGQjzCPUIGQj1CB8IGwgfCCAIHAggCCEIHQghCCIIHggiCCQI9ggfCPUI9gj3CB8I9wggCB8I9wj4CCAI+AghCCAI+AgnCCEIJwgiCCEIJwglCCIIJQgkCCIIJQj5CCQI+gj3CPYI+gj7CPcIJAj5CPwI9gj0CPoI+wj4CPcI+wj9CPgI/QgnCPgI/QgmCCcI/gj6CPQI/gj/CPoI/Aj5CAAJ/wj7CPoI/wgBCfsIAQn9CPsIAQkCCf0IAgkmCP0IAgkqCCYIKgglCCYIKggoCCUIKAj5CCUIKAgDCfkIAwkACfkIAwkECQAJBQkBCf8IBQkGCQEJ/wj+CAUJBgkCCQEJBgkHCQIJBwkqCAIJBwkpCCoICAkFCf4ICAkJCQUJBAkDCQoJCQkGCQUJCQkLCQYJCwkHCQYJCwktCAcJLQgpCAcJLQgrCCkIKwgoCCkIKwgMCSgIDAkDCSgIDAkNCQMJDQkKCQMJDQkOCQoJDwkLCQkJDwkQCQsJCQkICQ8JEAktCAsJEAksCC0IEQkPCQgJEQk2CA8JDgkNCRIJNggQCQ8JNggvCBAJLwgsCBAJLwgwCCwIMAgrCCwIMAgTCSsIEwkMCSsIEwkUCQwJFAkNCQwJFAkyCA0JMggSCQ0JMggzCBIJNgg4CC8INgg0CDgINggRCTUIEwkwCC4ILwgVCS4ILwg4CBUJLggWCRMJLggVCRYJEwkXCRQJEwkWCRcJFAk6CDIIFAkXCToIMgg7CDEIMgg6CDsIOAgYCRUJOAg3CBgJNAg1CD0INAgZCTcINAg8CBkJFgkVCRgJNwgaCRgJNwgZCRoJGAkbCRYJGAkaCRsJFgkcCRcJFgkbCRwJFwk/CDoIFwkcCT8IOghACDkIOgg/CEAIPQhDCDwIPQhCCEMIPAgdCRkJPAhDCB0JGQkeCRoJGQkdCR4JGgkfCRsJGgkeCR8JQwhHCB0JQwhBCEcIHAkbCR8JHQlJCB4JHQlHCEkIHglLCB8JHglJCEsIHwlNCBwJHwlLCE0IHAlECD8IHAlNCEQIRQhTCEYIRQhSCFMIRghBCEUISAhHCEYISghJCEgITAhLCEoITghNCEwIUAhECE4IRghVCEgIRghTCFUISAhXCEoISAhVCFcISghZCEwISghXCFkITghfCE8ITgheCF8ITghMCFkIUQhSCFwIVAhTCFEIVghVCFQIWAhXCFYIWghZCFgIXghOCFoIUQhiCFQIUQhbCGIIVAhkCFYIVAhiCGQIVghmCFgIVghkCGYIWAhoCFoIWAhmCGgIXghvCF0IXghpCG8IXghaCGgIYQhbCGAIYwhiCGEIZQhkCGMIZwhmCGUIaQhoCGcIYAggCWEIYAghCSAJIQkiCSAJIQkjCSIJaghhCCAJawhjCGoIbAhlCGsIbQhnCGwIbghpCG0IIwkhCSQJIAklCWoIIAkiCSUJJAkmCSMJJAknCSYJcAhqCCUJcQhrCHAIcghsCHEIcwhtCHIIKAluCHMIIwkpCSIJIwkmCSkJIgkqCSUJIgkpCSoJJQkrCXAIJQkqCSsJcAgsCXEIcAgtCSwJLQlwCCsJcQguCXIIcQgvCS4JLwlxCCwJcggwCXMIcggxCTAJMQlyCC4JcwgyCSgJcwgzCTIJMwlzCDAJJwmHCCYJJwmICIcIJgmKCCkJJgmHCIoIKQmMCCoJKQmKCIwIKgmOCCsJKgmMCI4IKwmQCC0JKwmOCJAILQmSCCwJLQmQCJIILAmUCC8JLAmSCJQILwmWCC4JLwmUCJYILgmYCDEJLgmWCJgIMQmaCDAJMQmYCJoIMAmcCDMJMAmaCJwIMwmeCDIJMwmcCJ4I7QixB3gI7QiyB7EH7wifCIUI7wigCJ8I8AiyB+0I8AihCLIHBQigCO8IBQiIB6AICAihCPAICAiKB6EIBgiIBwUIBgiHB4gHBwiKBwgIBwiJB4oH8QiHBwYI8QiiCIcH8giJBwcI8gijCIkHFwiiCPEIFwiaB6IIGAiaBxcIGAiZB5oH8wijCPII8wikCKMIIwiZBxgIIwimB5kHJAimByMIJAilB6YH9AikCPMI9AimCKQI/AilByQI/AitCKUHAAmtCPwIAAmxCK0I/gimCPQI/givCKYIBAmxCAAJBAm1CLEICgm1CAQJCgm7CLUICAmvCP4ICAm5CK8IDgm7CAoJDgm/CLsIEgm/CA4JEgnDCL8IEQm5CAgJEQl1CLkIMwjDCBIJMwi2B8MIMwi1B7YHMwgxCLUHdQgRCTUIMQi8B7UHMQg7CLwHOwi7B7wHOwg5CLsHdAg1CD0IOQjCB7sHOQhACMIHQAjBB8IHQAg+CMEHvQc9CEIIPgjDB8EHPghECMMHRAjPB8MHRAhQCM8HdghCCEUIRQjUCHYIRQhSCNQIUAjOB88HUAhPCM4HUgjQB9QIUghcCNAHTwjcB84HTwhfCNwHXwjbB9wHXwhdCNsHXAjeB90HXAhgCN4HXQjpB9sHXQhvCOkHYAjZCN4HYAghCdkIbwjoB+kHbwhuCOgHIQncCNkIIQkkCdwIbgjgCOgHbggoCeAIJAnfCNwIJAknCd8IKAnqCOAIKAkyCeoIJwmGCN8IJwmICIYIMgnsCOoIMgmeCOwIsQd3CLAHsAd5CHoIegh7CHwIfAh9CH4Ifgh/CIAIgAiBCIIIggiDCIQIhAjwB3IHcgfuB3EHcQfzB3UHdQfxB3QHdAeFCJ8IhgiHCIkIiQiKCIsIiwiMCI0IjQiOCI8IjwiQCJEIkQiSCJMIkwiUCJUIlQiWCJcIlwiYCJkImQiaCJsImwicCJ0InQieCOwINAk2CTUJNAk1CTcJNwk1CTgJNAk3CTkJOgk3CTgJNAk5CTsJOwk5CToJOwk6CTwJPAk6CTgJNAk7CT0JPgk8CTgJPwlBCUAJPwlCCUEJQglDCUEJPwlECUIJRQlDCUIJPwlGCUQJRglFCUQJRglHCUUJRwlDCUUJPwlICUYJSQlDCUcJSglMCUsJSglNCUwJTglLCU8JTglKCUsJUAlPCVEJUAlOCU8JUglRCVMJUglQCVEJVAlTCVUJVAlSCVMJVglVCVcJVglUCVUJWAlXCVkJWAlWCVcJWglZCVsJWglYCVkJXAlbCV0JXAlaCVsJXgldCV8JXglcCV0JYAlfCWEJYAleCV8JSwljCWIJSwlMCWMJTwliCWQJTwlLCWIJUQlkCWUJUQlPCWQJUwllCWYJUwlRCWUJVQlmCWcJVQlTCWYJVwlnCWgJVwlVCWcJWQloCWkJWQlXCWgJWwlpCWoJWwlZCWkJXQlqCWsJXQlbCWoJXwlrCWwJXwldCWsJYQlsCW0JYQlfCWwJYglvCW4JYgljCW8JZAluCXAJZAliCW4JZQlwCXEJZQlkCXAJZglxCXIJZgllCXEJZwlyCXMJZwlmCXIJaAlzCXQJaAlnCXMJaQl0CXUJaQloCXQJagl1CXYJaglpCXUJawl2CXcJawlqCXYJbAl3CXgJbAlrCXcJbQl4CXkJbQlsCXgJbgl7CXoJbglvCXsJcAl6CXwJcAluCXoJcQl8CX0JcQlwCXwJcgl9CX4JcglxCX0Jcwl+CX8JcwlyCX4JdAl/CYAJdAlzCX8JdQmACYEJdQl0CYAJdgmBCYIJdgl1CYEJdwmCCYMJdwl2CYIJeAmDCYQJeAl3CYMJeQmECYUJeQl4CYQJegmHCYYJegl7CYcJfAmGCYgJfAl6CYYJfQmICYkJfQl8CYgJfgmJCYoJfgl9CYkJfwmKCYsJfwl+CYoJgAmLCYwJgAl/CYsJgQmMCY0JgQmACYwJggmNCY4JggmBCY0JgwmOCY8JgwmCCY4JhAmPCZAJhAmDCY8JhQmQCZEJhQmECZAJhgmTCZIJhgmHCZMJiAmSCZQJiAmGCZIJiQmUCZUJiQmICZQJigmVCZYJigmJCZUJiwmWCZcJiwmKCZYJjAmXCZgJjAmLCZcJjQmYCZkJjQmMCZgJjgmZCZoJjgmNCZkJjwmaCZsJjwmOCZoJkAmbCZwJkAmPCZsJkQmcCZ0JkQmQCZwJkgmfCZ4JkgmTCZ8JlAmeCaAJlAmSCZ4JlQmgCaEJlQmUCaAJlgmhCaIJlgmVCaEJlwmiCaMJlwmWCaIJmAmjCaQJmAmXCaMJmQmkCaUJmQmYCaQJmgmlCaYJmgmZCaUJmwmmCacJmwmaCaYJnAmnCagJnAmbCacJnQmoCakJnQmcCagJnglNCUoJngmfCU0JoAlKCU4JoAmeCUoJoQlOCVAJoQmgCU4JoglQCVIJogmhCVAJowlSCVQJowmiCVIJpAlUCVYJpAmjCVQJpQlWCVgJpQmkCVYJpglYCVoJpgmlCVgJpwlaCVwJpwmmCVoJqAlcCV4JqAmnCVwJqQleCWAJqQmoCV4JqgmsCasJqgmtCawJrgmrCa8JrgmqCasJsAmvCbEJsAmuCa8JsgmxCbMJsgmwCbEJtAmzCbUJtAmyCbMJtgm1CbcJtgm0CbUJuAm3CbkJuAm2CbcJugm5CbsJugm4CbkJvAm7Cb0JvAm6CbsJvgm9Cb8Jvgm8Cb0JwAm/CcEJwAm+Cb8JqwnDCcIJqwmsCcMJrwnCCcQJrwmrCcIJsQnECcUJsQmvCcQJswnFCcYJswmxCcUJtQnGCccJtQmzCcYJtwnHCcgJtwm1CccJuQnICckJuQm3CcgJuwnJCcoJuwm5CckJvQnKCcsJvQm7CcoJvwnLCcwJvwm9CcsJwQnMCc0JwQm/CcwJwgmtCaoJwgnDCa0JxAmqCa4JxAnCCaoJxQmuCbAJxQnECa4JxgmwCbIJxgnFCbAJxwmyCbQJxwnGCbIJyAm0CbYJyAnHCbQJyQm2CbgJyQnICbYJygm4CboJygnJCbgJywm6CbwJywnKCboJzAm8Cb4JzAnLCbwJzQm+CcAJzQnMCb4JzgnQCc8JzgnPCdEJzgnRCdIJzgnSCdMJ1AnWCdUJ1AnXCdYJ1AnYCdcJ1AnZCdgJ2gncCdsJ2gndCdwJ3gnbCd8J3gnaCdsJ4AnfCeEJ4AneCd8J4gnhCeMJ4gngCeEJ5AnjCeUJ5AniCeMJ5gnlCecJ5gnkCeUJ6AnnCekJ6AnmCecJ6gnpCesJ6gnoCekJ7AnrCe0J7AnqCesJ7gntCe8J7gnsCe0J8AnvCfEJ8AnuCe8J2wnzCfIJ2wncCfMJ3wnyCfQJ3wnbCfIJ4Qn0CfUJ4QnfCfQJ4wn1CfYJ4wnhCfUJ5Qn2CfcJ5QnjCfYJ5wn3CfgJ5wnlCfcJ6Qn4CfkJ6QnnCfgJ6wn5CfoJ6wnpCfkJ7Qn6CfsJ7QnrCfoJ7wn7CfwJ7wntCfsJ8Qn8Cf0J8QnvCfwJ8gn/Cf4J8gnzCf8J9An+CQAK9AnyCf4J9QkACgEK9Qn0CQAK9gkBCgIK9gn1CQEK9wkCCgMK9wn2CQIK+AkDCgQK+An3CQMK+QkECgUK+Qn4CQQK+gkFCgYK+gn5CQUK+wkGCgcK+wn6CQYK/AkHCggK/An7CQcK/QkICgkK/Qn8CQgK/gkLCgoK/gn/CQsKAAoKCgwKAAr+CQoKAQoMCg0KAQoACgwKAgoNCg4KAgoBCg0KAwoOCg8KAwoCCg4KBAoPChAKBAoDCg8KBQoQChEKBQoEChAKBgoRChIKBgoFChEKBwoSChMKBwoGChIKCAoTChQKCAoHChMKCQoUChUKCQoIChQKCgoXChYKCgoLChcKDAoWChgKDAoKChYKDQoYChkKDQoMChgKDgoZChoKDgoNChkKDwoaChsKDwoOChoKEAobChwKEAoPChsKEQocCh0KEQoQChwKEgodCh4KEgoRCh0KEwoeCh8KEwoSCh4KFAofCiAKFAoTCh8KFQogCiEKFQoUCiAKFgrdCdoJFgoXCt0JGAraCd4JGAoWCtoJGQreCeAJGQoYCt4JGgrgCeIJGgoZCuAJGwriCeQJGwoaCuIJHArkCeYJHAobCuQJHQrmCegJHQocCuYJHgroCeoJHgodCugJHwrqCewJHwoeCuoJIArsCe4JIAofCuwJIQruCfAJIQogCu4JIgokCiMKIwokCiUKIwolCiYKIwomCicKIwonCigKIwooCikKIwopCioKIwoqCisKIworCiwKIwosCi0KLQosCi4KIgojCi8KMAotCi4KMQowCi4KMgoxCi4KMgouCjMKNAoyCjMKNQo0CjMKNgo1CjMKNgozCjcKOAo2CjcKOQo4CjcKOgo5CjcKOgo3CjsKPAo6CjsKPQo8CjsKPQo7Cj4KPwo9Cj4KQAo/Cj4KQAo+CkEKQgpACkEKQgpBCkMKRApCCkMKRQpECkMKRQpDCkYKRwpFCkYKSApHCkYKSApGCkkKSgpICkkKSwpKCkkKTApLCkkKTQpMCkkKTQpJCk4KTwpNCk4KUApPCk4KIgovClEKUQovClAKUQpQCk4KUQpOClIKUQpSClMKUQpTClQKUQpUClUKUQpVClYKUQpWClcKUQpXClgKIgpRClkKWgpcClsKXApdClsKXApeCl0KXApfCl4KXApgCl8KXAphCmAKXApiCmEKXApjCmIKXApkCmMKXAplCmQKZQpmCmQKWgpnClwKaApmCmUKaQpmCmgKagpmCmkKagprCmYKbAprCmoKbQprCmwKbgprCm0KbgpvCmsKcApvCm4KcQpvCnAKcgpvCnEKcgpzCm8KdApzCnIKdQpzCnQKdQp2CnMKdwp2CnUKeAp2CncKeAp5CnYKegp5CngKegp7CnkKfAp7CnoKfQp7CnwKfQp+CnsKfwp+Cn0KgAp+Cn8KgAqBCn4KggqBCoAKgwqBCoIKhAqBCoMKhQqBCoQKhQqGCoEKhwqGCoUKiAqGCocKWgqJCmcKiQqICmcKiQqGCogKiQqKCoYKiQqLCooKiQqMCosKiQqNCowKiQqOCo0KiQqPCo4KiQqQCo8KWgqRCokKkgqUCpMKlQqXCpYKmAqZCpUKmAqaCpkKmwqdCpwKkgqTCp4KlgqSCp8KoAqYCpYKoQqcCpgKogqbCpwKnwqeCqMKpAqfCqUKpgqgCqQKpwqhCqAKqAqiCqEKpQqjCqkKqgqmCqsKrAqoCqcKpQqpCq0KrgqlCq8KsAqqCq4KsAqnCqoKsQqsCqcKsgqvCq0KswqwCq8KsQqwCrQKtQq2CrIKtwqzCrYKtAqzCrcKuAqyCrkKugq1CrIKuwq3CrUKtAq3CrsKvAq0Cr0Kvgq6CrgKvwq7CroKvQq7Cr8KwAq4CsEKwgq+CrgKwwq/Cr4KvQq/CsMKxAq9CsUKxgrDCsIKwArICscKyQrACsoKywrGCskKywrFCsYKzArNCsUKzgrHCs8K0ArLCsoK0QrMCtIKzgrPCtMK1ArOCtUK1grQCtQK1wrSCtAK2ArRCtIK1QrTCtkK2grWCtsK3ArYCtcK1QrZCt0K3grVCt8K4AraCt4K4QrXCtoK4grcCtcK4wrfCt0K5ArgCt8K4QrgCuQK5QrjCuYK5wroCuMK6QrkCugK4QrkCukK6grhCusK7ArnCuUK7QrpCucK6wrpCu0K7grlCu8K8ArsCuUK8QrtCuwK6wrtCvEK8grrCvMK9ArwCu4K9QrxCvAK8wrxCvUK9gruCvcK9gr0Cu4K+Ar1CvQK8wr1CvkK+grzCvkK+wr2CvwK/Qr+CvYK+Qr4Cv8KAAv5CgEL/Qr7CgILAwsBC/8KBAsFCwILBgsDCwcLCAsECwkLCgsLCwQLDAsGCw0LDgsGCw8LkgoICxALlwoKCwgLDwsMC5oKkgoRC5QKnQoSC5wKEwsVCxQLFgsXCxULGAsXCxYLGQsUCxoLGwsTCxQLHAsWCxMLGAsWCx0LHgsYCx8LIAsZCyELIgsbCxkLIwskCxsLJQscCyQLHQscCyULHwsdCyYLJwsfCygLIgsgCykLIwsiCyoLKwslCyMLLAsmCyULLQsoCyYLKgspCy4LLwsqCzALMQsrCy8LMgssCysLMwstCywLMAsuCzQLNQswCzYLNwsxCzULNwsyCzELOAszCzILNAs6CzkLOws8CzgLPQs0CzkLPgs2CzQLPws3CzYLOAs3Cz8LOws4C0ALQQs9C0ILQws+Cz0LRAs/Cz4LQAs/C0QLRQtAC0YLRwtBC0gLSQtDC0ELSgtEC0MLRgtEC0sLTAtGC00LSQtHC04LTwtJC1ALUQtKC08LUgtLC0oLUwtNC0sLUAtOC1QLVQtQC1YLVwtRC1ULVwtSC1ELWAtTC1ILVAtaC1kLWwtXC1YLXAtdC1gLVAtZC14LXwtcC1gLYAtUC14LYQtiC1QLWAtbC2MLXwtYC2QLZQtgC2YLZwthC2ALaAtkC2MLZQtqC2kLZwtlCxQLGAtoC2sLbAttC2gLlwqSCpYKmAqVCpYKnAqaCpgKkgqeCp8KlgqfCqQKoAqWCqQKoQqYCqAKogqcCqEKnwqjCqUKpAqlCqsKpgqkCqsKpwqgCqYKqAqhCqcKqwqlCq4KqgqrCq4KpwqmCqoKpQqtCq8KsAquCq8KsQqnCrAKsgqtCm4LtgqvCrIKswqvCrYKsAqzCrQKsQq0Cm8LsgpuC7kKtwq2CrUKbwu0CrwKuAq5CnALugqyCrgKuwq1CroKtAq7Cr0KvAq9CnELuApwC8EKvwq6Cr4KcQu9CsQKwArBCnILwgq4CsAKwwq+CsIKvQrDCsUKxArFCnMLwApyC8gKyQrCCsAKxgrCCskKwwrGCsUKcwvFCs0KwArHCs4KwArOCsoKywrJCsoK0grFCssKzArFCtIKygrOCtQK0ArKCtQK0grLCtAKzgrTCtUK1ArVCtsK1grUCtsK1wrQCtYK2ArSCtcK2wrVCt4K2grbCt4K1wrWCtoK1QrdCt8K4AreCt8K4QraCuAK4grXCuEK4wrdCuYK6ArfCuMK5ArfCugK4grhCuoK5QrmCnQL5wrjCuUK6QroCucK4QrpCusK6grrCnUL5Qp0C+8K7QrnCuwKdQvrCvIK7grvCnYL8ArlCu4K8QrsCvAK6wrxCvMK8grzCncL7gp2C/cK9QrwCvQKdwvzCvoK9gr3CngL/gr0CvYK+Ar0Cv4K9Qr4CvkK+gr5CnkL9gp4C/wKeQv5CgAL/Qr2CvsK/QoHC/8K/QoFCwcL+Qr/CgEL/QoCCwULBQsNCwcLBQsLCw0LAwv/CgcLBAsCCwkLCwsFCwQLCwsMCw0LCwsKCwwLBwsNCwYLDgsDCwYLCAsJCxALCgsECwgLCguZCgwLCguVCpkKDwsGCwwLkgoQCxELlwoIC5IKlQoKC5cKYgtjC1sLYgthC2MLDAuZCpoKDwuaCpwKDwucChILFAtpC3oLbAsYC3sLFAt6C3wLFgsVCxML/gr/CvgK/gr9Cv8KewsYC30LFAt8CxoLfQsYCx4LGwsUCxkLJAsTCxsLHAsTCyQLFgscCx0LGAsdCx8LIAshC34LIgsZCyALIwsbCyILJQskCyMLHQslCyYLHwsmCygLJwsoC38LIAuACykLIgspCyoLIwsqCy8LKwsjCy8LLAslCysLLQsmCywLgQsoCy0LKQuCCy4LKgsuCzALLwswCzULMQsvCzULMgsrCzELMwssCzILgwstCzMLLgs6CzQLMAs0CzYLNws1CzYLOAsyCzcLPAszCzgLPQs5C4QLPgs0Cz0LPws2Cz4LOAs/C0ALOwtAC4ULPQuEC0ILhQtAC0ULQQtCC4YLQws9C0ELRAs+C0MLQAtEC0YLRQtGC4cLQQuGC0gLhwtGC0wLRwtIC4gLSQtBC0cLTwtDC0kLSgtDC08LRAtKC0sLRgtLC00LTAtNC4kLRwuKC04LSQtOC1ALTwtQC1ULUQtPC1ULUgtKC1ELUwtLC1ILiwtNC1MLTgtaC1QLUAtUC1YLVwtVC1YLWAtSC1cLXQtTC1gLVgtUC2ILWwtWC2ILWAtXC1sLYAteC2YLYQtUC2ALYQtrC2MLYQtnC2sLWAtjC2QLZQtmC2oLZwtgC2ULZwsXC2sLZwsVCxcLaAtjC2sLbQtkC2gLZQtpCxQLZwsUCxULGAtrCxcLbAtoCxgLjAuOC40LjQuOC48LjQuPC5ALjQuQC5ELjQuRC5ILjQuSC5MLjQuTC5QLjQuUC5ULjQuVC5YLjQuWC5cLlwuWC5gLjAuNC5kLmguXC5gLmwuaC5gLmwuYC5wLnQubC5wLngudC5wLnwueC5wLnwucC6ALoQufC6ALoguhC6ALowuiC6ALowugC6QLpQujC6QLpgulC6QLpgukC6cLqAumC6cLqAunC6kLqguoC6kLqgupC6sLrAuqC6sLrQusC6sLrQurC64LrwutC64LrwuuC7ALsQuvC7ALsQuwC7ILswuxC7ILtAuzC7ILtAuyC7ULtgu0C7ULtwu2C7ULtwu1C7gLuQu3C7gLjAuZC7oLuguZC7kLugu5C7gLugu4C7sLugu7C7wLugu8C70Lugu9C74Lugu+C78Lugu/C8ALugvAC8ELugvBC8ILjAu6C8MLxAvCC8ELxQvEC8ELxQvBC8YLxwvFC8YLyAvHC8YLyQvIC8YLyQvGC8oLywvJC8oLywvKC8wLzQvLC8wLzQvMC84LzwvNC84LzwvOC9ALzwvQC9EL0gvUC9ML1AvVC9ML1AvWC9UL1AvXC9YL1AvYC9cL1AvZC9gL1AvaC9kL1AvbC9oL1AvcC9sL1AvdC9wL3QveC9wL0gvfC9QL4AveC90L4QveC+AL4QviC94L4wviC+EL5AviC+ML5QviC+QL5QvmC+IL5wvmC+UL6AvmC+cL6QvmC+gL6QvqC+YL6wvqC+kL7AvqC+sL7AvtC+oL7gvtC+wL7gvvC+0L8AvvC+4L8AvxC+8L8gvxC/AL8wvxC/IL8wv0C/EL9Qv0C/ML9Qv2C/QL9wv2C/UL9wv4C/YL+Qv4C/cL+gv4C/kL+gv7C/gL/Av7C/oL/Qv7C/wL/Qv+C/sL/wv+C/0L0gsADN8LAAz/C98LAAz+C/8LAAwBDP4LAAwCDAEMAAwDDAIMAAwEDAMMAAwFDAQMAAwGDAUMAAwHDAYMAAwIDAcM0gsJDAAMCgwHDAgMCwwHDAoMCwwMDAcMDQwMDAsMDgwMDA0MDwwMDA4MDwwQDAwMEQwQDA8MEQwSDBAMEwwSDBEMEwwUDBIMFQwUDBMMFQwWDBQMFQwXDBYMGAwaDBkMGwwYDBwMHQweDBsMHQwfDB4MIAwhDB8MGAwZDCIMHAwYDCMMJAwfDB0MJQwgDB8MIwwiDCYMJwwdDBwMKAwlDCQMIwwmDCkMKgwjDCsMLAwkDCcMLQwoDCQMKwwpDC4MLwwnDCoMMAwtDCwMKwwuDDEMMgwrDDEMMwwsDC8MMwwwDCwMMgwxDDQMNQwvDDIMNQwzDC8MNgw0DDcMOAw1DDQMOQw1DDoMOww0DDYMPAw2DD0MPgw4DDsMOgw4DD4MPww6DEAMQQw7DDwMQgw+DEEMPAxEDEMMRQxGDEAMPAxDDEcMQQw8DEgMSQxBDEgMSgxCDEkMSwxADEIMTAxFDEAMSAxHDE0MTgxMDEsMSAxNDE8MUAxKDFEMUAxLDEoMUgxODEsMSAxPDFMMUQxIDFQMVQxSDEsMVgxQDFcMVwxQDFgMWQxYDFQMWgxXDFgMVgxXDFsMXAxUDF0MXgxWDFsMXwxZDFwMYAxaDFkMWwxaDGAMYQxcDGIMYwxbDGQMYQxmDGUMZwxoDGQMaQxhDGUMaQxfDGEMZAxgDGoMZwxkDGoMawxsDGkMbQxgDGwMagxgDG0MbgxpDG8McAxqDHEMcgxtDGsMcwxuDHQMdQxxDHYMdwxuDHMMeAx5DG4McQxyDHoMdgxxDHsMeAx3DHwMfQx7DHoMcwx/DH4MgAyBDHYMggx8DH4MgAx9DIMMhAyFDIIMgwyHDIYMiAyEDIkMigyLDIQMjAyNDIsMhgyNDIwMjgyGDI8MkAyIDJEMkgyKDIgMkwyMDIoMjwyMDJMMlAyPDJUMkgyQDJYMlwyTDJIMmAyVDJMMmQybDJoMmQyWDJsMnAydDJYMngyXDJ0MmAyXDJ4MnwyYDJ4MoAyfDKEMnAyZDKIMowyhDJ4MpAyiDKUMpgyjDKcMqAylDKkMqgymDKsMGAysDKgMrQyqDB8MGAyuDBoMIQyvDB8MsAyyDLEMswy0DLIMtQy0DLMMtgywDLEMtwyzDLAMtQyzDLgMuQy2DLoMuwy8DLYMvQy3DLwMuAy3DL0Mvgy4DL8Muwy5DMAMwQy9DLsMwgy/DL0MwwzADMQMxQzBDMMMxgzCDMEMeQx6DHIMeQx4DHoMxwzFDMgMyQzEDMoMywzMDMQMzQzHDMwMxgzHDM0MzgzGDM8M0AzJDNEM0gzLDMkM0wzNDMsMzwzNDNMM1AzPDNUM0gzQDNYM1wzTDNIM2AzVDNMM2QzWDNoM2wzXDNkM2wzYDNcM2gzdDNwM3gzbDNoM3wzgDNsM4QzeDOIM4wzcDOQM5QzmDNwM5wzhDOYM3wzhDOcM6AzfDOkM6gzlDOMM6QznDOsM6gzsDLEMtAztDOoMtQzrDO0MHQwbDBwMGAwiDCMMJQwfDCQMHAwjDCoMJwwcDCoMJAwdDCcMIwwpDCsMLQwkDCwMKgwrDDIMLwwqDDIMLAwnDC8MMQw3DDQMNQwyDDQMOQwzDDUMNgw3DO4MNQw4DDoMOQw6DO8MNgzuDD0MOAw0DDsM7ww6DD8MPAw9DPAMOww2DDwMOgw+DEAMPwxADPEMPAzwDPIMPgw7DEEM8QxADPMMPAzyDEQMPgxCDEAM8wxADEYMQgxBDEkMPAxHDEgMSwxCDEoMTAxADEsMSQxIDFEMSgxJDFEMSAxTDFQMUQxUDFgMUAxRDFgMVgxLDFAMVQxLDFYMVAxTDPQMVQxWDPUMVAz0DPYM9QxWDPcMVAz2DF0MWQxUDFwMWgxYDFkMVwxaDFsM9wxWDF4MXwxcDGEMYAxZDF8MWwxgDGQMYQxiDGYMYwxkDGgMaQxlDPgMbAxfDGkMYAxfDGwMZwxqDPkMaQz4DG8MbQxsDGsM+QxqDHAMbgxvDPoMawxpDG4MagxtDHEMcAxxDPsMbgz6DHQMeQxrDG4McgxrDHkMbQxyDHEM+wxxDHUMeAxuDHcMeAx9DHoMeAx8DH0McQx6DHsMdwxzDHwMdgx7DH0Mcwx+DHwMfAyHDH0MfAyFDIcMgAx2DH0MhQx8DIIMhQyNDIcMhQyLDI0MfQyHDIMMiQyCDPwMhAyCDIkMiwyFDIQMnAynDJ4MnAykDKcMhwyNDIYMgwyGDI4MgwyODP0MiAyJDP4MigyEDIgMjAyLDIoMhgyMDI8MjgyPDP8MkAyRDAANkgyIDJAMkwyKDJIMjwyTDJUMlAyVDAENkAwADQINAQ2VDAMNkAybDJYMkgyWDJ0MlwySDJ0MmAyTDJcMnwyVDJgMnAyWDJkMngydDJwMnwyeDKEMnAyiDKQMpAyrDKcMpAylDKsMowyeDKcMpQyiDKkMpQyqDKsMpQysDKoMpgynDKsMrAylDKgMrAweDKoMrAwbDB4MrQymDKoMGAyoDK4MGwysDBgM5QztDOcM5QzqDO0MqgweDB8MrQwfDK8MswyyDLAMvAywDLYMtwywDLwMswy3DLgMuQy6DAQNuwy2DLkMvQy8DLsMuAy9DL8Mvgy/DAUNuQwGDcAMuwzADMMMwQy7DMMMwgy9DMEMBw2/DMIMwAwIDcQMwwzEDMgMxQzDDMgMxgzBDMUMCQ3CDMYMyAzEDMwMxwzIDMwMxgzFDMcMyQzKDAoNywzEDMkMzQzMDMsMxgzNDM8MzgzPDAsN0AzRDAwN0gzJDNAM0wzLDNIMzwzTDNUM1AzVDA0N0AwODdYM0gzWDNkM1wzSDNkM2AzTDNcMDw3VDNgM1gzdDNoM2wzZDNoM4AzYDNsM3QwQDdwM2gzcDOIM3gzaDOIM3wzbDN4MEQ3gDN8M4gzcDOYM4QziDOYM3wzeDOEM5QzcDOMM5wzmDOUM3wznDOkM6gzjDOwM6wznDO0M7AwSDbEM6gyxDLIMtAzqDLIMtQztDLQMEw3rDLUMFA0WDRUNFw0ZDRgNGg0UDRsNHA0YDR0NHg0gDR8NIQ0gDR4NIg0WDSMNIg0VDRYNJA0fDSUNJg0bDRUNJw0aDSgNKQ0nDSgNHA0dDSoNJA0lDSsNLA0XDRwNKQ0oDS0NLg0cDSoNLw0kDSsNMA0xDS8NMg0pDTMNNA0rDSwNNQ02DTANNw0vDTQNOA05DTUNLA0uDToNOw0wDTcNPA09DTgNPg0zDT8NQA0zDT4NPg0/DUENQg0sDToNPA04DUMNQg06DUQNQw01DUUNRg1BDUcNSA0+DUYNSQ0+DUgNSg1HDTwNQg1EDUsNTA1GDUoNSw1JDU0NTg1QDU8NUQ1FDU4NGg1TDVINGg1UDVMNUg0UDRoNUw0dDVUNUw1UDR0NGQ0lDVYNGQ0XDSUNGA1VDR0NVg0fDVcNVg0lDR8NIQ0jDVgNIQ0iDSMNIA1XDR8NWA0gDSENJg0aDRsNJg0oDRoNFA0VDRsNFw0YDRwNVA0aDScNHQ1UDScNHg0fDSQNKQ0dDScNKQ0qDR0NFQ0iDTkNHg02DSENHg0xDTYNJQ0XDSsNHg0kDTENIQ05DSINIQ02DTkNPQ0mDRUNPQ1ZDSYNKw0XDSwNFQ05DT0NWQ0oDSYNWQ0tDSgNPw0pDS0NPw0zDSkNLA0cDS4NMQ0kDS8NKg0pDTINLg0qDTINNg0xDTANLQ1ZDT8NQA0uDTINQA06DS4NLw0rDTQNOQ02DTUNMA0vDTcNPQ05DTgNMg0zDUANRw0/DVkNRw1BDT8NNQ0wDTsNWQ09DTwNWQ08DUcNLA1aDTQNLA1CDVoNNA1QDTcNNA1aDVANSQ06DUANSQ1EDToNOw03DVANOA01DUMNQA0+DUkNWw01DTsNWw1FDTUNOw1QDVsNQw1cDTwNQw1dDVwNPg1BDUYNRg1HDUoNRA1JDUsNWw1QDU4NRQ1bDU4NRg1eDUgNRg1MDV4NSg08DVwNXg1JDUgNXg1NDUkNXw1aDUINXw1gDVoNQg1LDV8NYA1QDVoNYA1PDVANRQ1dDUMNRQ1RDV0NYQ1jDWINZA1mDWUNZw1hDWgNaQ1lDWoNaw1qDWwNbQ1jDW4NbQ1iDWMNbw1xDXANcg1nDXMNdA1yDXMNZA1pDXUNbw1wDXYNdw1kDXUNdA1zDXgNeQ1vDXYNeg17DXkNfA10DX0Ndw11DX4Nfw12DXcNgA2BDXoNgg15DX8Ngw2EDYANhQ14DYYNfQ14DYUNfg18DYcNfw13DYgNiQ2KDYMNiw19DYUNhw19DYsNhQ2GDYwNjQ1/DYgNgA16DY4Njw2FDYwNiA1+DZANkQ2ADY4Nkg2LDY8Nkw2LDZINlA2DDZENlQ2MDYkNiA2QDZYNlw2PDZUNlg2TDZgNmQ2bDZoNnA2RDZkNZw2eDZ0NZw1sDZ4NnQ1hDWcNng1qDZ8Nng1sDWoNZg1wDaANZg1kDXANZQ2fDWoNoA1xDaENoA1wDXENoQ2jDaINoQ1xDaMNow2kDaINow2lDaQNpQ1uDaQNpQ1tDW4Npg1nDWgNpg1zDWcNYQ1iDWgNZA1lDWkNaQ1qDWsNbA1nDXINaw1sDXINow1xDW8NaA1iDaYNdA1rDXINdA2nDWsNYg1tDYQNpw1pDWsNpw11DWkNow2BDaUNow17DYENcA1kDXYNow1vDXsNpQ2EDW0NpQ2BDYQNig2mDWINig2GDaYNdg1kDXcNYg2EDYoNhg1zDaYNhg14DXMNfw2bDYINfw2NDZsNew1vDXkNpw10DXwNdQ2nDXwNgQ17DXoNdA14DX0NdQ18DX4NeQ12DX8NhA2BDYANeg15DYINig2EDYMNfA19DYcNdw1+DYgNhg2KDYkNhg2JDYwNgg2ODXoNgg2bDY4Nkw1+DYcNkw2QDX4Niw2FDY8Nhw2LDZMNlA2oDYkNlA2pDagNgw2ADZENiQ2DDZQNjg2bDaoNkQ2ODaoNjw2MDZUNkA2TDZYNqg2bDZkNkQ2qDZkNjw2rDZINjw2XDasNlQ2JDagNqw2TDZINqw2YDZMNrA2NDYgNrA2tDY0NiA2WDawNrQ2bDY0NrQ2aDZsNkQ2pDZQNkQ2cDakNrg2wDa8NsQ2zDbINtA22DbUNtg24DbcNrw25DbINsQ2yDboNsA21DbsNvA2+Db0Nvw3ADb4Ntw3CDcENuQ2wDcMNsg3EDboNug3FDcANxA25DcYNxA3HDcUNxw3GDcgNtw3KDckNvQ3ADcsNwg3MDcENxQ3HDcsNww27DckNww3NDcgNww3JDc4NvQ3PDbwN0A3IDdENwQ3SDcoNzQ3ODdMNzA3VDdQN0w3ODdYNvA3PDdcN0A3ZDdgNzg3KDdIN0A3RDdkN2g3bDc8N2g3YDdwN2Q3TDd0N1g3SDd4N3w3ZDeAN4Q3MDeINzA3UDeIN4w3gDeQN5A3mDeUN4w3oDecN5g3pDeUN5A3qDeMN6Q3eDesN5Q3pDewN6g3tDegN6w3iDe4N5Q3vDeoN5Q3sDe8N4g3wDe4N8Q3oDfIN6w3uDewN8w31DfQN1Q32DdQN7g33DewN9A3xDfgN7A35De8N9w3uDfoN1A37DfAN+Q3sDfcN8Q3yDfgN8w38DdcN7Q3+Df0N+Q0ADv8N/w0BDv4N9A34DQIO8A0DDvoN+A39DQQOBQ76DQYO/g0HDgQOBg76DQMOAQ7/DQAOAw7wDfsN9A0IDvwNAQ4ADgkOAg4KDggOCQ4FDgsOBw4MDgoOBw4BDgwOAQ4NDgwOBg4DDg4OAw4PDg4OCg4QDggOAw77DQ8OCg4RDhAOCw4GDg4ODA4SDhEOEQ4SDhMOCA4QDhQOFQ4NDhYOEQ4TDhAOFw4ODhgOGQ4XDhgOEA4aDhQOFQ4bDhIOFQ4WDhsOFg4ZDhsO9g0cDg8OHQ4TDh4OGQ4YDh8OFA4gDvwNGA4hDh8OIA4UDiIOIw4bDiQOJQ4ZDh8OGg4dDiYO/A0gDtcNHg4jDicOGg4mDiIOJA4lDigOHg4nDiYOIQ4qDikOKg4cDikOKA4fDisOJw4tDiwOIQ4pDisOKQ4uDisOLw4rDi4OLQ4xDjAOLw4yDjAOLw4uDjIOMw4sDjQOuA0cDsINLg60DTIOLQ6zDTUOvA0iDr4NtA24DbYNsw0wDq8NMg61Da4NNQ6zDbENNA41Dr8Nwg23DbgNtQ2wDa4Nrw2yDbMN0w3RDc0N0w3ZDdENrw2wDbkNsQ26Db8NvA3XDSAOtQ22DbsNsg25DcQNtg23DbsNvg3ADb0Nug3ADb8NsA27DcMNuQ3DDcYNug3EDcUNxA3GDccNtw3JDbsNxQ3LDcANwQ3KDbcNww3IDcYNwg3VDcwNww3ODc0Nxw3IDdANyQ3KDc4NvQ3aDc8NvQ3LDdoNyA3NDdENwQ3MDdINyw3HDdgNyw3YDdoN0A3YDccNNg7TDdYNNg7dDdMNzw3zDdcN2Q3fDdgNzg3SDdYN2g3cDdsN0g3MDeEN6Q3dDTYO6Q3mDd0N3w3cDdgN1g3eDTYO4Q3eDdIN2Q3dDeAN3A3nDdsN3A3jDecN3w3jDdwN5g3gDd0N5g3kDeAN3g3pDTYO4A3jDd8Nzw31DfMN2w31Dc8N8Q31DecN8Q30DfUN2w3nDfUN3g3iDesN4Q3iDd4N6A3xDecN6w3sDekN4w3qDegN5Q3qDeQN/g3vDf8N/g3tDe8N4g3UDfAN7Q3yDegN7w3tDeoN1A32DfsN7Q39DfIN+Q3/De8N8g39DfgNBQ75DfcNBQ4ADvkN8A36De4N8w30DfwN9w36DQUOFw4NDgsOFw4WDg0O+A0EDgIO/g0EDv0N/g0BDgcOAg4IDvQNAA4FDgkOBA4KDgIOBw4KDgQOBQ4GDgsOCQ4LDg0OAQ4JDg0O9g0PDvsNDA4RDgoOLw4kDigOLw4xDiQOCw4ODhcODA4VDhIOCA4UDvwNDQ4VDgwODw4YDg4OEw4dDhAOFg4XDhkOvw0zDjQOvw2+DTMOHQ4aDhAOEg4bDiMODw4qDhgOEg4jDhMOGQ4lDhsO9g3VDRwOIw4eDhMOGg4iDhQOKg4hDhgOGw4lDiQODw4cDioOHg4mDh0OJQ4fDigOIw4kDicOHw4hDisOMQ4nDiQOMQ4tDicOJw4sDiYOKA4rDi8OJg4zDiIOLA4zDiYOKQ64DS4OHA64DSkOMQ4vDjAOLA4tDjUOHA7VDcINNQ40DiwOLQ4wDrMNIA4iDrwNLg64DbQNMA6uDa8NMg6uDTAOtA21DTIOMw6+DSIONQ6xDb8NNw45DjgOOQ47DjoOPA4+Dj0OPw5BDkAOPw5ADkIOPQ5DDkAORA5GDkUOOg5IDkcOPg44DkkOSg5FDksOQA5MDkIOQw4+Dk0OTA5DDk4OQg5PDkYOTA5QDk8OTw5QDlEOTQ5JDlIOUA5ODlMOOg5UDlIOSw5GDlEOSA5VDkcOTQ5WDlMOTQ5SDlcOSw5YDkoOWQ5TDloORw5bDlQOVg5XDlwOVQ5eDl0OXA5XDl8OSg5YDmAOWQ5iDmEOVw5UDlsOWQ5aDmIOYw5kDlgOYw5hDmUOYg5cDmYOZw5VDmgOXw5bDmkOag5iDmsOVQ5dDmgObA5rDm0ObQ5uDmwObw5pDnAObQ5yDnEObA50DnMOcg5vDnEOcQ5vDnUObg52DnQOcA5oDncOcQ54Dm4OcQ51DngOeQ57DnoOaA58DncOfQ50Dn4OcA53DnUOdQ5/DngOXg6ADl0Odw6BDnUOeg59DoIOfw51DoEOgQ53DoMOXQ6EDnwOfQ5+DoIOeQ6FDmAOfw6HDoYOiA6DDokOeg6CDooOfA6LDoMOgg6NDowOjg6GDocOiw58DoQOjw6QDowOiQ6DDosOeg6RDoUOjg6HDpIOig6TDpEOkg6IDpQOkA6VDpMOkA6ODpUOjg6WDpUOlA6JDpcOiQ6LDpcOiw6YDpcOkw6ZDpEOiw6EDpgOkw6aDpkOlQ6bDpoOmg6cDpkOmg6bDpwOkQ6ZDp0Ong6WDp8OoA6XDqEOmQ6iDp0Ong6jDpsOng6fDqMOnw6kDqMOpA6gDqEOpQ6cDqYOpA6hDqcOnQ6oDoUOoQ6pDqcOgA6qDpgOqw6jDqwOrQ6kDqcOqA6dDq4Oog6lDq8OhQ6oDmAOpg6rDrAOog6vDq4OrA6tDrEOpg6wDq8OqQ6zDrIOsw6qDrIOsQ6nDrQOsA62DrUOqQ6yDrQOsg63DrQOuA60DrcOtg66DrkOuA63DrsOvA61Dr0OOw6qDkgOuA67DrkOtg5BDr4Otw43DrsOSg6uDkUONw47DjkOQQ65Dj0Ovg5BDj8OvQ6+DkQOuw44DjwOPQ5ADkEOXA5aDlYOXA5iDloOSA46DjsOOA4+DjwOSg5gDqgOOA45DkkOPQ4+DkMOPw5CDkQOQg5GDkQOPg5JDk0OQA5DDkwOOQ46DkkORQ5GDksOQw5NDk4OQg5MDk8OTw5RDkYOTA5ODlAOOg5SDkkOSA5eDlUORw5UDjoOTQ5TDk4OUA5TDlkOTQ5XDlYORw5VDlsOUQ5QDmEOUg5UDlcOSw5jDlgOSw5RDmMOUw5WDloOWQ5hDlAOUQ5hDmMOvw5cDl8Ovw5mDlwOWA55DmAOYg5qDmEOVw5bDl8OYw5lDmQOWw5VDmcOcg5rDmYOcg5tDmsOag5lDmEOYg5mDmsOXw5pDr8OZw5pDlsOag5sDmUOZQ5zDmQOZQ5sDnMOZA57DlgObw5mDr8Obw5yDmYOfQ57DnMOfQ56DnsOaQ5vDr8Oaw5sDmoOWA57DnkOZA5zDnsOaQ5oDnAOZw5oDmkOcQ5uDm0OdA59DnMOcA51Dm8ObA5uDnQOaA5dDnwOjw54DoYOjw52DngOdg5+DnQOeA52Dm4OXQ6ADoQOdg6NDn4Odg6PDo0OiA5/DoEOiA6HDn8OfA6DDncOfw6GDngOfg6NDoIOoA6WDpQOoA6fDpYOeQ56DoUOgQ6DDogOhg6ODo8Ogg6MDooOjw6MDo0Ojw6ODpAOhw6IDpIOig6RDnoOiA6JDpQOjA6TDooOkA6TDowOjg6SDpYOkg6UDpYOlQ6aDpMOgA6YDoQOkQ6dDoUOlg6eDpUOug6wDqwOug62DrAOlA6XDqAOlQ6eDpsOmA6hDpcOnA6lDpkOnw6gDqQOpQ6iDpkOmA6zDqEOmw6rDpwOmw6jDqsOgA5eDqoOqw6mDpwORA68Dr0ORA5FDrwOpA6tDqMOog6uDp0Osw6pDqEOow6tDqwOmA6qDrMOpg6vDqUOqw6sDrAOrQ6nDrEOpw6pDrQOsA61Dq8OsQ60DrgOuA6sDrEOuA66DqwOrw68Dq4OtQ68Dq8Oqg47DrIOug64DrkOtQ62Dr4Oqg5eDkgOsg47DrcOtg65DkEOvg69DrUOtw47DjcOqA6uDkoOuw48DrkONw44DrsOvA5FDq4OuQ48Dj0Ovg4/DkQOwA7CDsEOww7FDsQOxQ7HDsYOyA7KDskOwA7BDssOyQ7MDsEOyg7EDs0Ozg7QDs8O0Q7SDtAOxg7UDtMOzA7KDtUOwQ7WDssOyw7XDtIO1g7MDtgO1g7ZDtcOxg7bDtoOzw7SDtwO1A7dDtMO1w7ZDtwO1Q7NDtoO2Q7YDt4O1Q7aDt8O1Q7gDt4Ozw7hDs4O4g7eDuMO0w7kDtsO4A7fDuUO3Q7nDuYO5Q7fDugOzg7hDukO4g7rDuoO3w7bDuQO4g7jDusO7A7tDuEO7A7qDu4O6w7lDu8O6A7kDvAO8Q7rDvIO8w7dDvQO3Q7mDvQO9Q7yDvYO9g74DvcO9Q76DvkO+A77DvcO9g78DvUO+w7wDv0O9w77Dv4O/Q70Dv8O9w4AD/wO9w7+DgAP/A4BD/oOAg/6DgMP/Q7/Dv4OBA8GDwUP9A4HD/8O5w4ID+YO/w4JD/4OBQ8CDwoP/g4LDwAP5g4MDwcPCw/+DgkPCQ//Dg0PBA8OD+kOAg8DDwoPCw8QDw8PCg8SDxEPEw8NDxQPBQ8KDxUPBw8WDw0PFw8YDxEPFA8NDxYPGQ8PDxAPFg8HDwwPBQ8aDw4PGw8TDxwPGQ8QDxsPFQ8dDxoPGA8eDx0PGA8ZDx4PGQ8fDx4PFg8hDyAPHQ8iDxoPFg8MDyEPHQ8jDyIPHA8UDyAPFA8WDyAPHg8kDyMPGg8iDyUPJg8fDycPIw8oDyIPIw8kDygPKQ8gDyoPIg8rDyUPJg8sDyQPJg8nDywPJw8tDywPLQ8pDyoPJQ8uDw4PKg8wDy8PCA8xDyEPMg8oDzMPLQ8qDy8PNA8tDy8PLg8lDzUPNg8sDzcPDg8uD+kOKw8yDzgPKw84DzUPNw80DzkPMw86DzgPMw82DzoPOw8xDzwPOQ8vDz0PMA87DzwPOg8/Dz4PMA88Dz0PPA9ADz0PQQ89D0APPw9DD0IPRA8+D0UPxw4xD9QOQQ9GD0IPQQ9AD0YPPw/CDkcPQA/DDkYPzg41D9AOww7HDsUOwg5CD8kORQ9HD9EORg/EDsgORw/CDsAOxA7KDsgOyQ7BDsIO5Q7jDuAO5Q7rDuMO1A7GDscOyQ7KDswOwA7LDtEOzg7pDi4PxA7FDs0OwQ7MDtYOxQ7GDs0O0A7SDs8Oyw7SDtEOyg7NDtUOzA7VDtgOyw7WDtcO1g7YDtkOxg7aDs0O1w7cDtIO0w7bDsYO1Q7eDtgO1A7nDt0O1Q7fDuAO2Q7eDuIO2g7bDt8Ozw7sDuEOzw7cDuwO3g7gDuMO0w7dDuQO3A7ZDuoO3A7qDuwO4g7qDtkOSA/lDugOSA/vDuUO3w7kDugO4Q4ED+kO6w7xDuoO7A7uDu0O5A7dDvMO+w7vDkgP+w74Du8O8Q7uDuoO6A7wDkgP8w7wDuQO6w7vDvIO7g75Du0O7g71DvkO8Q71Du4O+A7yDu8O+A72DvIO8A77DkgP8g71DvEO4Q4GDwQP7Q4GD+EOAg8GD/kOAg8FDwYP7Q75DgYP8w70DvAO8A70Dv0O/Q7+DvsO9Q78DvoO9w78DvYO+g4CD/kOFw8ADw8PFw8BDwAP9A7mDgcPAQ8DD/oOAA8BD/wO5g4IDwwPAQ8SDwMPAw8SDwoPAQ8XDxIPEw8LDwkPEw8QDwsPBw8ND/8OCw8PDwAPBA8FDw4PCQ8NDxMPKQ8fDxwPKQ8nDx8PCg8RDxUPFw8RDxIPDw8ZDxcPFw8ZDxgPFQ8aDwUPEA8TDxsPEQ8dDxUPGA8dDxEPEw8UDxwPGQ8bDx8PGw8cDx8PCA8hDwwPHg8jDx0PQw86DzcPQw8/DzoPHA8gDykPHg8mDyQPGg8lDw4PHw8mDx4PKA8yDyIPJw8pDy0PIQ8qDyAPMg8rDyIPJA82DygPJA8sDzYPIQ87DyoPNg8zDygP0Q5ED0UP0Q7QDkQPLQ80DywPCA/nDjEPOw8wDyoPLA80DzcPIQ8xDzsPKw81DyUPMw84DzIPNg83DzoPNA8vDzkPLw8wDz0PQQ83DzkPQQ9DDzcPOA9EDzUPOg8+DzgPOQ89D0EPPg9EDzgPPg8/D0cPMQ/nDtQOPA/HDkAPMQ/HDjwPQw9BD0IPPw9CD8IORw9FDz4PLg81D84OQA/HDsMOww7EDkYPRA/QDjUPQg/IDskORg/IDkIPRw/ADtEOSQ9LD0oPTA9OD00PTw9RD1APUg9JD1MPTQ9UD1APTw9QD1UPSg9XD1YPTg9TD1gPWQ9bD1oPXA9dD1sPUA9eD1UPVA9OD18PXg9UD2APVQ9hD10PXg9iD2EPYg9gD2MPSg9lD2QPWg9dD2YPVw9nD1YPYQ9iD2YPXw9YD2QPXw9oD2MPXw9kD2kPWg9qD1kPaw9jD2wPVg9tD2UPaA9pD24PZw9wD28Pbg9pD3EPWQ9qD3IPaw90D3MPaQ9lD20Paw9sD3QPdQ92D2oPdQ9zD3cPdA9uD3gPcQ9tD3kPeg90D3sPfA9nD30PZw9vD30Pfg97D38PgA95D4EPfw+DD4IPfg+FD4QPgw+AD4IPfw+GD34Pgg+AD4cPhg+ID4UPgQ99D4kPgg+KD4YPgg+HD4oPfQ+LD4kPjA+FD40PgQ+JD4cPjg+QD48Phw+RD4oPcA+SD28PiQ+TD4cPjw+MD5QPkw+JD5UPbw+WD4sPkQ+HD5MPjA+ND5QPjg+XD3IPkQ+ZD5gPmg+VD5sPjw+UD5wPiw+dD5UPlA+fD54PnQ+LD5YPoA+hD54Pmw+VD50Pog+YD5kPjw+jD5cPog+ZD6QPnA+lD6MPpA+aD6YPoQ+nD6UPoQ+iD6cPog+oD6cPpg+bD6kPmw+dD6kPnQ+qD6kPpQ+rD6MPnQ+WD6oPpQ+sD6sPpw+tD6wPrA+tD64Pow+rD68PsA+oD7EPrA+uD6sPsg+pD7MPqw+0D68PsA+1D60PsA+xD7UPsQ+2D7UPtg+yD7MPtg+zD7cPrw+4D5cPsw+5D7cPkg+6D6oPuw+uD7wPvQ+1D74Pvw+2D7cPuA+vD8APlw+4D3IPtA+7D8EPtA/BD8APvA/CD8EPvA+9D8IPww+6D8QPxQ+3D8YPuQ/DD8QPwg/ID8cPuQ/ED8YPyQ/FD8oPxA/LD8YPyg/GD8sPyA/JD8wPyg/LD80Pzg/HD88PSw+6D1cPyg/ND8wPyA9RD9APyw9SD80PWQ/AD1sPUg9LD0kPUQ/MD00Pzw/QD1wPzQ9TD0wP0A9RD08Pbg9sD2gPbg90D2wPVw9KD0sPUw9OD0wPTQ9QD1EPUw9JD1gPTQ9OD1QPTw9VD1wPWQ9yD7gPTg9YD18PUA9UD14PSQ9KD1gPWw9dD1oPVQ9dD1wPVA9fD2APVQ9eD2EPYQ9mD10PXg9gD2IPSg9kD1gPVg9lD0oPXw9jD2APVw9wD2cPXw9pD2gPYg9jD2sPZg9iD3MPZA9lD2kPWg91D2oPWg9mD3UPYw9oD2wPVg9nD20PZg9zD3UPaw9zD2IP0Q9uD3EP0Q94D24Pag+OD3IPdA96D3MPaQ9tD3EPdQ93D3YPbQ9nD3wPgw97D3gPgw9/D3sPeg93D3MPcQ95D9EPfA95D20PdA94D3sPdw+ED3YPdw9+D4QPeg9+D3cPgA94D9EPgA+DD3gPjA+QD4QPjA+PD5APeQ+AD9EPew9+D3oPag+QD44Pdg+QD2oPdg+ED5APeQ99D4EPfA99D3kPhQ+MD4QPgQ+HD4APfg+GD4UPgg+GD38PoA+KD5gPoA+ID4oPfQ9vD4sPig+ID4YPiA+ND4UPiA+fD40Pbw+SD5YPiw+VD4kPkQ+YD4oPjQ+fD5QPiA+gD58Pmg+RD5MPmg+ZD5EPsg+oD6YPsg+xD6gPjg+PD5cPkw+VD5oPmA+iD6APlA+eD5wPoA+eD58PoA+iD6EPmQ+aD6QPnA+jD48Png+lD5wPoQ+lD54Pmg+bD6YPpA+mD6gPog+kD6gPpw+sD6UPkg+qD5YPyQ+9D74PyQ/CD70Ppg+pD7IPpw+wD60Pow+vD5cPqA+wD6cPqg+zD6kPrg+7D6sPsQ+yD7YPuw+0D6sPrQ+9D64PrQ+1D70Pqg/DD7MPkg9wD7oPvQ+8D64PXA/OD88PXA9bD84Ptg+/D7UPtA/AD68Pww+5D7MPtQ+/D74Pqg+6D8MPvA/BD7sPxQ++D78PxQ/JD74Pvw+3D8UPtw+5D8YPxQ/GD8oPwg/JD8gPwQ/OD8APwg/HD8EPxw/OD8EPyQ/KD8wPxw/ID9APug9wD1cPxA9LD8sPug9LD8QPyA/MD1EP0A/PD8cPyw9LD1IPuA/AD1kPzQ9MD8wPUg9TD80Pzg9bD8APzA9MD00P0A9PD1wP0g/UD9MP1Q/XD9YP1w/ZD9gP2g/cD9sP0g/TD90P2w/eD9MP3w/hD+AP2A/jD+IP3A/WD+QP5Q/gD+YP3g/cD+cP0w/oD90P6A/eD+kP3Q/qD+EP6A/rD+oP4w/sD+IP6g/rD+0P5w/kD+4P6w/pD+8P2A/wD+4P5g/hD+0P5w/xD+8P5w/uD/IP5g/zD+UP9A/vD/UP4g/2D/AP7A/4D/cP8Q/yD/kP9A/1D/oP+Q/yD/sP5Q/zD/wP9A/6D/0P8g/wD/YP/g//D/MP/g/9DwAQ+g/5DwEQAhDsDwMQ+w/2DwQQBRD6DwYQ7A/3DwMQBxAGEAgQCBAJEAcQChAEEAsQCBANEAwQBxAPEA4QDRAKEAwQDBAKEBAQDBAQEBEQCRASEA8QCxADEBMQDBAREAkQCxATEBAQFBAWEBUQAxAXEBMQGBAPEBkQFRAYEBoQEBAbEBEQ+A8cEPcPExAdEBAQGxAQEB0QHRATEB4Q9w8fEBcQGBAZEBoQFBAgEPwPGxAiECEQIxAeECQQFRAaECUQFxAmEB4QGhAoECcQJBAeECYQKRAhECIQJhAXEB8QKhArECcQFRAsECAQKRAiEC0QJRAuECwQLRAjEC8QKxAwEC4QKxApEDAQKRAxEDAQLxAkEDIQJBAmEDIQJhAzEDIQLhA0ECwQJhAfEDMQLhA1EDQQMBA2EDUQNRA3EDQQNRA2EDcQLBA0EDgQORAxEDoQOxAyEDwQOhA+ED0QPhA7EDwQNBA/EDgQORA9EDYQORA6ED0QHBBAEDMQQRA3EEIQPhA8EEMQOBBEECAQPBBFEEMQRhA+EEMQRBA4EEcQSBA9EEkQPxBBEEoQIBBEEPwPQhBLEEoQQhBIEEsQPxBKEEcQRRBNEEwQTRBAEEwQThBDEE8QUBBOEFEQSxBTEFIQRRBMEE8QTBBUEE8QUxBQEFUQURBPEFQQVhBSEFcQ2Q9AEOMPURBYEFUQURBUEFgQUxDUD1kQVBDVD1gQ5Q9HEOAP1Q/ZD9cP1A9VENsPVxBZEN8PWBDWD9oPWRDUD9IP2w/TD9QP+Q/1D/EP+Q/6D/UP4w/YD9kP1g/cD9oP0g/dD98P5Q/8D0QQ1g/XD+QP2w/cD94P3Q/hD98P3A/kD+cP0w/eD+gP1w/YD+QP4A/hD+YP3Q/oD+oP3g/nD+kP6g/tD+EP6A/pD+sP2A/uD+QP4w/4D+wP4g/wD9gP5w/vD+kP6w/vD/QP5w/yD/EP7w/xD/UP4g/sD/YP7Q/rD/0P7g/wD/IP5g/+D/MP5g/tD/4P9A/9D+sP7Q/9D/4PWhD5D/sPWhABEPkP8w8UEPwP+g8FEP0P8g/2D/sP/g8AEP8P9g/sDwIQDRAGEAEQDRAIEAYQBRAAEP0P+g8BEAYQ+w8EEFoQAhAEEPYPBRAHEAAQABAOEP8PABAHEA4Q8w8WEBQQ/w8WEPMPChABEFoQChANEAEQGBAWEA4QGBAVEBYQBBAKEFoQBhAHEAUQ/w8OEBYQBBADEAsQAhADEAQQDBAJEAgQDxAYEA4QCxAQEAoQBxAJEA8QAxD3DxcQKhARECEQKhASEBEQEhAZEA8QERASEAkQ9w8cEB8QEhAoEBkQEhAqECgQIxAbEB0QIxAiEBsQFxAeEBMQGxAhEBEQGRAoEBoQOxAxEC8QOxA6EDEQFBAVECAQHRAeECMQKhAnECgQIRApECoQGhAnECUQKhApECsQIhAjEC0QJRAsEBUQIxAkEC8QJxAuECUQKxAuECcQKRAtEDEQLRAvEDEQMBA1EC4QHBAzEB8QLxAyEDsQMBA5EDYQLBA4ECAQMRA5EDAQThBJEEYQThBQEEkQMxA8EDIQNxBBEDQQOhA7ED4QQRA/EDQQNhBIEDcQNhA9EEgQMxBNEDwQPhBGED0QHBD4D0AQSBBCEDcQ3w9WEFcQ3w/gD1YQPxBHEDgQTRBFEDwQPRBGEEkQMxBAEE0QQhBKEEEQUBBIEEkQUBBLEEgQRhBDEE4QQxBFEE8QShBWEEcQSxBSEEoQThBPEFEQSxBQEFMQUhBWEEoQTBDZD1QQQBDZD0wQUBBREFUQUhBTEFkQQBD4D+MPWRBXEFIQUxBVENQPRBBHEOUPVBDZD9UPVhDgD0cQVRDaD9sPWBDaD1UQ1Q/WD1gQWRDSD98PWxBdEFwQXhBgEF8QYRBjEGIQZBBbEGUQXxBmEGIQYRBiEGcQXBBpEGgQYBBlEGoQaxBtEGwQbhBvEG0QYhBwEGcQZhBgEHEQZxByEG8QcBBmEHMQcBB0EHIQdBBzEHUQXBB3EHYQbBBvEHgQaRB5EGgQchB0EHgQcRBqEHYQcRB6EHUQcRB2EHsQbBB8EGsQfRB1EH4QaBB/EHcQehB7EIAQeRCCEIEQgBB7EIMQaxB8EIQQfRCGEIUQexB3EH8QfRB+EIYQhxCIEHwQhxCFEIkQhhCAEIoQgxB/EIsQjBCGEI0QjhB5EI8QeRCBEI8QkBCNEJEQkRCTEJIQkBCVEJQQkxCWEJIQkRCXEJAQlhCLEJgQkhCWEJkQlxCaEJUQmBCPEJsQkhCcEJcQkhCZEJwQjxCdEJsQnhCVEJ8QmBCbEJkQoBCiEKEQghCjEIEQmxCkEJkQoRCeEKUQmRCmEJwQpBCbEKcQgRCoEJ0QphCZEKQQnhCfEKUQoBCpEIQQmhCrEKoQphCtEKwQrBCuEKsQoRClEK8QnRCwEKcQpRCqELEQshCnELMQqxC0ELEQsxCnELAQrhCsEK0QsBCdEKgQoRC1EKkQrhCtELYQrxC3ELUQthCyELgQtBC5ELcQtBCuELkQrhC6ELkQuBCzELsQsxCwELsQsBC8ELsQtxC9ELUQsBCoELwQtxC+EL0QuRC/EL4QvhC/EMAQtRC9EMEQwhC6EMMQvhDAEL0QxBC7EMUQwhDGEL8QwhDDEMYQwxDHEMYQxxDEEMUQvRDIEMEQoxDJELwQyhDAEMsQxxDFEMwQwRDNEKkQxRDOEMwQzxDHEMwQzRDBENAQ0RDGENIQqRDNEIQQyBDKENMQyBDTENAQ0hDPENQQyxDVENMQyxDRENUQ1BDMENYQzhDYENcQ2BDJENcQzhDXENYQ1RDaENkQ1xDbENYQ3BDWENsQ2hDeEN0Q3xDZEOAQXRDJEGkQ3BDhEN0Q3BDbEOEQ2hBjEOIQ2xBkEOEQaxDQEG0QZBBdEFsQYxDdEF8Q4BDiEG4Q4RBlEF4Q4hBjEGEQaRBcEF0QZRBgEF4QXxBiEGMQgBB+EHoQgBCGEH4QXxBgEGYQYRBnEG4QaxCEEM0QZRBbEGoQYhBmEHAQWxBcEGoQbRBvEGwQZxBvEG4QYBBqEHEQZhBxEHMQZxBwEHIQcBBzEHQQXBB2EGoQchB4EG8QaBB3EFwQcRB1EHMQaRCCEHkQcRB7EHoQdBB1EH0QdhB3EHsQbBCHEHwQbBB4EIcQdRB6EH4QaBB5EH8QeBB0EIUQeBCFEIcQfRCFEHQQ4xCAEIMQ4xCKEIAQfBCgEIQQhhCMEIUQexB/EIMQhxCJEIgQfxB5EI4QkxCNEIoQkxCREI0QjBCJEIUQgxCLEOMQjhCLEH8QhhCKEI0QiRCUEIgQiRCQEJQQjBCQEIkQlhCKEOMQlhCTEIoQnhCiEJQQnhChEKIQixCWEOMQjRCQEIwQfBCiEKAQiBCiEHwQiBCUEKIQixCPEJgQjhCPEIsQlRCeEJQQmBCZEJYQkBCXEJUQkhCXEJEQqxCcEKwQqxCaEJwQjxCBEJ0QmhCfEJUQnBCaEJcQgRCjEKgQmhCqEJ8QphCsEJwQnxCqEKUQshCmEKQQshCtEKYQnRCnEJsQxBC6ELgQxBDDELoQoBChEKkQpBCnELIQpRCxEK8QqxCxEKoQqxCuELQQrxC1EKEQrRCyELYQsRC3EK8QtBC3ELEQshCzELgQthC4ELoQrhC2ELoQoxC8EKgQuRC+ELcQ3hDVENIQ3hDaENUQuBC7EMQQuRDCEL8QtRDBEKkQuhDCELkQvBDFELsQwBDKEL0QwxDEEMcQyhDIEL0QvxDREMAQvxDGENEQvBDYEMUQbhDfEOAQbhBtEN8QxxDPEMYQoxCCEMkQ0RDLEMAQxhDPENIQvBDJENgQyBDQEMEQ2BDOEMUQyxDTEMoQ0RDSENUQzxDMENQQzBDOENYQ3BDSENQQ3BDeENIQ0xDfENAQ1RDZENMQ1BDWENwQ2RDfENMQ2RDaEOIQyRCCEGkQ1xBdENsQyRBdENcQ3hDcEN0Q2hDdEGMQ4hDgENkQzRDQEGsQ2xBdEGQQZBBlEOEQ3xBtENAQ3RBeEF8Q4RBeEN0Q4hBhEG4Q5BDmEOUQ5xDpEOgQ5hDrEOoQ5RDsEOcQ5xDsEOkQ7BDmEO0Q7hDwEO8Q6hDxEO0Q6hDyEPEQ7xDzEPIQ7RD1EPQQ8RDyEPMQ9RDxEPYQ8xDwEPcQ9RD2EPgQ+RD1EPgQ+hDzEPsQ+BD8EPkQ+BD6EPwQ/RD5EP4Q7hD/EPAQ+hAAEfwQ8BD/EPcQABH6EPsQARECEegQ/BAAEf4QABH7EAMRABEEEf4QARH9EAUR9xAGEfsQ/RD+EAURAxH7EAYR/hAEEQURBBEAEQMRBhH3EP8QAREHEQIRBBEDEQgRBREJEQcRCBEDEQoRBhH/EAoRBBELEQkRCxEIEQwRCRELEQcRBxENEQIRCxEMEQ4RDBEKEQ8RDRELERARDBEPERERDhEMERERAhESEegQDRETERIREBEUERMREREWERUREREVERcRFBEXEeQQGBEWEe4QFxEZEeQQFxEVERkRFBHkEBoRFREYERkRGRHrEOQQGhHkEOUQ7hDvEBgRGhHnEOgQ5BDrEOYQ6xAYEeoQ5RDmEOwQGBHvEOoQ7xDyEOoQ6hDtEOYQ6BDpEBsR7xDwEPMQ6RDsEPQQ6RD0EBsR7RD0EOwQ7RDxEPUQGxEBEegQ8RDzEPYQ9BAcERsR9BD5EBwR9RD5EPQQ9hD6EPgQ8xD6EPYQGxEcEQER8xD3EPsQ+RD9EBwRHBH9EAER/BD+EPkQBREHEQERBBEJEQURAxEGEQoRCBEKEQwRCBELEQQR/xAPEQoRCxENEQcRCxEOERAR/xAWEQ8R/xDuEBYRDRESEQIRFhEREQ8REBETEQ0RDhERERcRExEaERIRExEUERoRFhEYERURFxEQEQ4RFxEUERARGBHrEBkRGhHoEBIRGhHlEOcQHREfER4RIBEiESERHhEjESARHxElESQRIBEjESIRIxEfESYRJxEpESgRJBEqESYRJBEoESoRJhEsESsRKhEoES0RLBEqES4RLREpES8RLBEuETARMREsETARMhEtETMRMRE1ETQRMBE2ETURMBEyETYRMhE3ETYRJxE4ESkRNxEyETMRKRE4ES8RNhE3ETkROhE7ESERNxEzETwRPBEzET0ROhE/ET4RLxE9ETMRPxE5ET4RQBE3ETwRPREvETgRORFAET4ROhFBETsRQBE8EUIRPhFDEUERQhE8EUQRPRE4EUQRQBFFEUMRQxFGEUERQxFFEUYRRRFCEUcRRxFEEUgRQRFGETsRRxFIEUkROxFKESERSxFNEUwRRhFMEUoRSxFJEU4RSBFQEU8RSBFPEU4RTRFLEVERUhFQEScRThEdEVERThFPER0RTxFSER0RUxFRER0RVBFTESARHREeEVMRVBEgESERJxEoEVIRJRFSESQRHRElER8RHhEfESMRUhEoESQRJBEmER8RKBEpES0RIhEjESsRIREiEVURJhErESMRIhErEVURJhEqESwRVRE6ESERKhEtES4RLBExESsRKxE0EVURKxExETQRLhEyETARLREyES4RVRE0EToRLREvETMRNRE/ETQRMREwETURNBE/EToRNhE5ETURNRE5ET8RNxFAETkRPhFBEToRPBE9EUQRQBFDET4RQhFFEUARQhFEEUcROBFIEUQROBFQEUgRRRFLEUYRRxFJEUUROBEnEVARRhFKETsRRRFJEUsRSxFMEUYRSRFIEU4RTBFUEUoRSxFOEVERUBFSEU8RTBFNEVMRUxFUEUwRTRFREVMRUhElER0RVBEhEUoRUxEeESARVhFYEVcRWRFbEVoRWBFdEVwRVxFeEVkRWRFeEVsRXxFhEWARXhFYEWIRXBFgEWMRXBFjEWIRYhFlEWQRYxFgEWYRZRFjEWcRZhFhEWgRZRFnEWkRahFlEWkRahFsEWsRbRFmEW4RaRFtEW8RaRFvEWwRbRFwEW8RXxFxEWERYRFxEWgRcBFtEW4RbxFwEXIRcxF0EVoRcBFuEXURdhFyEXcRdRFuEXgRcxF2EXcRaBF4EW4ReRFwEXUReBFoEXERchF5EXcRcxF6EXQRexF1EXwReRF1EXsRdxF9EXoReBFxEXwReRF+EX0RfhF7EX8RfRGAEXoRfRF+EYARfxF8EYERehGAEXQRfxGBEYIRdBGDEVoRhBGCEYURhBGHEYYRgBGGEYMRgRGJEYgRhxGEEYoRgRGIEYURixGJEV8RhRFWEYoRhRGIEVYRiBGLEVYRjBGKEVYRjRGMEVkRVhFXEYwRjRFZEVoRXxFgEYsRXRGLEVwRVhFdEVgRVxFYEV4RixFgEVwRXBFiEVgRWhFbEY4RYBFhEWYRWxFeEWQRYhFkEV4RWxFkEY4RYhFjEWURjhFzEVoRYxFmEWcRZBFrEY4RZBFqEWsRZRFqEWQRZhFtEWcRjhFrEXMRZxFtEWkRZhFoEW4RahFpEWwRbBF2EWsRaxF2EXMRbxFyEWwRbBFyEXYRcBF5EXIRdxF6EXMReRF9EXcRdRF4EXwRexF+EXkRexF8EX8RcRGBEXwRfhGEEYARcRGJEYERfxGCEX4RcRFfEYkRgBGDEXQRfhGCEYQRhBGGEYARghGBEYURhhGNEYMRhBGFEYoRiRGLEYgRhhGHEYwRjBGNEYYRhxGKEYwRjRFaEYMRixFdEVYRjBFXEVkRjxGREZARkhGUEZMRlBGWEZURlxGZEZgRjxGQEZoRmBGbEZARnBGeEZ0RnxGgEZ4RlRGiEaERmRGTEaMRmxGZEaQRkBGlEZoRpRGbEaYRmhGnEaARpRGoEacRohGpEaERpxGoEaoRpBGjEasRqBGmEawRlRGtEasRnRGgEaoRpBGuEawRpBGrEa8RoRGwEa0RnRGxEZwRshGsEbMRrhGvEbQRqRG2EbURrxGtEbARshGzEbcRtBGvEbgRnBGxEbkRshG3EboRuxG6EbwRuxG9EbERtxG0Eb4RvxGpEcARuBGwEcERwhG3EcMRqRG1EcARxBHDEcURxhHIEccRxRHJEcQRyBHBEcoRxRHGEccRxBHMEcsRxxHIEc0RxxHNEc4RyRHPEcwRyhHAEdARxxHOEckRyhHQEc0R0RHTEdIRwBHUEdAR1RHMEdYR0hHVEdcRzRHYEc4RthHZEbUR0BHaEc0RtRHbEdQR2BHNEdoR2hHQEdwR1RHWEdcR0RHdEbkR2BHfEd4R1xHhEeAR4hHcEeMR0hHXEeQR1BHlEdwR4xHcEeUR5hHeEd8R5RHUEdsR5xHoEeAR0hHpEd0R5hHfEeoR5BHrEekR6hHiEewR5hHuEe0R6BHtEesR6BHmEe0R6xHwEe8R7BHjEfER4xHlEfER5RHyEfER6xHvEekR5RHbEfIR7RHzEfAR9BHuEfUR8BH2Ee8R8BHzEfYR6RHvEfcR+BHxEfkR+hH4EfkR7xH7EfcR9BH8EfMR9BH1EfwR9RH6EfwR2RH9EfIR/hH2Ef8R+hH5EQAS9xEBEt0R+RECEgASARL3EQMSBBL8EQUSBhL6EQAS+xH+EQcS3REBErkR/xEEEggS+xEHEgMSBRIGEgkS/xEIEgcSAhILEgoSCxL9EQoSCRIAEgwSCBIOEg0SAhIKEgwSChIPEgwSDhIREhASEhIMEg8SEhITEhASEhIPEhMSFBINEhUSlhH9EaIRDxKSERMSDhKRERYSkREQEpgRnBEDEp4RkhGWEZQRExKTEZcRFhKREY8RFRIWEp8RmBGQEZERtBGzEa4RtBG3EbMRohGVEZYRkxGZEZcRjxGaEZ8RnBG5EQESkxGUEaMRmBGZEZsRmhGgEZ8RmRGjEaQRkBGbEaURlBGVEaMRnhGgEZ0RmhGlEacRmxGkEaYRpRGmEagRlRGrEaMRpxGqEaARpBGsEaYRohG2EakRoRGtEZURqBGsEbIRpBGvEa4RnRGqEbsRrBGuEbMRoRGpEbARqhGoEboRqxGtEa8RnRG7EbERshG6EagRqhG6EbsRFxK0EbgRFxK+EbQRsRHREbkRtxHCEboRrxGwEbgRwhG8EboRuxG8Eb0RsBGpEb8RxhHDEb4RxhHFEcMRvxHBEbARtxG+EcMRuBHBERcSvBHEEcsRwhHEEbwRvBHLEb0RwRHIERcSwxHEEcIRsRHTEdERvRHTEbERyBG+ERcSyBHGEb4R1RHTEcsR1RHSEdMRvRHLEdMRwRHAEcoRvxHAEcERxxHJEcURzBHVEcsRyhHNEcgRxBHJEcwRwBG1EdQR5xHOEd4R5xHPEc4RzxHWEcwRzhHPEckRtRHZEdsRzxHhEdYRzxHnEeER4hHYEdoR4hHfEdgR1BHcEdAR2BHeEc4R1hHhEdcR+BHuEewR+BH1Ee4R0RHSEd0R2hHcEeIR5xHgEeER3hHmEecR1xHgEeQR5xHmEegR3xHiEeoR5BHpEdIR6BHrEeAR4hHjEewR4BHrEeQR5hHqEe4R6hHsEe4R2RHyEdsR7RHwEesR7BHxEfgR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GBR3FY0VGBR4FXcVjhV4FRgUjhV5FXgVGhR5FY4VGhR6FXkVjxV6FRoUjxV7FXoVHBR7FY8VHBR8FXsVkBV9FRwUkBV+FX0VfBUcFH0VkBXvE38VkBXuE+8TfhWQFX8V7hPyE+0T7hPxE/IT8RP1E/AT8RP0E/UT9BP4E/MT9BP3E/gT/xMCFP4T/xMBFAIU9hP3E/oT+RP6E/wT+xP8E/0TxxP9E/8TARTKEwAUARSRFcoTkRXOE8oTkRUjFM4TIxTNE84TIxQhFM0TkhXNEyEUkhXQE80TJBTQE5IVJBTSE9ATkxXSEyQUkxXUE9ITJxTUE5MVJxTWE9QTlBXWEycUlBXYE9YTKRTYE5QVKRSAFdgTKxSBFSkUKxSCFYEVgBUpFIEVLRSDFSsULRSEFYMVghUrFIMVlRWFFS0UlRWGFYUVhBUtFIUVlhWHFZUVlhWIFYcVhhWVFYcVBBSJFZYVBBQFFIkViBWWFYkVBBSKFQMUBBSXFYoVMBQIFNoTMBQHFAgUBxQKFAYUBxQJFAoUCRTgE90TCRQxFOATMRTjE+ATMRQzFOMTMxTmE+MTMxQ0FOYTNBQNFOYTNBQMFA0UDBQQFAsUDBQPFBAUFRSLFRIUFRSMFYsVDhQPFOkT6RMRFOsT6xMRFOwT7BMSFIsVHRTuE5AVHRQ5FO4TjBUVFBMUExQUFBYUFhQXFI0VjRUXFBgUGBQZFI4VjhUZFBoUGhQbFI8VjxUbFBwUHBQdFJAVORTxE+4TORQ3FPETNxT0E/ETNxQeFPQTHhT6E/cTHhQfFPoTHxT9E/wTHxQgFP0TIBQBFP8TIBQ7FAEUOxSRFQEUOxQ9FJEVPRQjFJEVPRQiFCMUIhSSFSEUIhQmFJIVQRSVFS4UQRSWFZUVkhUmFCQUJBQlFJMVkxUlFCcUJxQoFJQVlBUoFCkUKRQqFCsUKxQsFC0ULRQuFJUVPxSWFUEUPxQEFJYVPxSXFQQUPxSYFZcVmRUUFDYUmRUXFBQUMBSaFS8UCRQvFDIUDBQyFDUUDxQ1FBEUERQ2FBIUEhQ2FBUUFRQ2FBQUmxUZFJkVmxUbFBkUFxSZFRkUnBUlFD4UnBUoFCUUGxSbFR0UHRSbFTkUORSbFTgUHxQ4FDoUIBQ6FDwUIhQ8FD4UJhQ+FCUUQBQsFJwVQBQuFCwUKBScFSoUKhScFSwUQBSYFT8UQBSdFZgVLhRAFEEUnBWaFUAUmhUyFC8UMhQ2FDUUNhSbFZkVmxU6FDgUOhQ+FDwUPhSaFZwVmhU2FDIUNhQ6FJsVOhSaFT4UmhU6FDYUnhWgFZ8VoRWiFaAVoxWiFaEVpBWmFaUVpxWpFagVqhWhFasVrBWhFaoVrRWnFa4VrxWlFbAVsRWrFbIVsxWqFasVrBWqFbMVtBWsFbUVthWtFbcVuBWwFbYVqBW0FbkVuhWyFaQVuxWxFbIVvBWzFbEVtRWzFbwVuRW1Fb0VtxWuFb4VvxW3FcAVwRW4Fb8VwhWvFbgVuhWkFcMVvBW7FcQVxRW9FbwVxhW+FccVyBXAFb4VyRXCFcEVxBW6FcoVyxW5FcUVzBW/FcgVzRW/FcwVwxXJFc4VzxXGFccV0BXIFc8VzhXNFdEVoRWgFZ4VphWyFZ8VphWkFbIV0hXUFdMV1RXSFdMVnxWrFZ4VnxWyFasVrBXWFaMVrBW0FdYVoRWeFasVoxWhFawVtBWpFdYVtBWoFakVrRXTFdQVrRW2FdMV1BWnFa0V0xWwFdUV0xW2FbAVqBW+Fa4VqBXHFb4VpRXVFbAVpBWlFa8VpxWoFa4VsxWrFbEVrBWzFbUVrRWuFbcVthW3FdcVuBW2FdcVrxWwFbgVtBW1FbkV1xW3Fb8VuBXXFb8VpBWvFcIVuxWyFboVvBWxFbsVtRW8Fb0VqBW5FccVyRWkFcIVyRXDFaQVtxW+FcAVwhW4FcEV2BXKFcMV2BXZFcoVuxW6FcQVvBXEFdoVxRW8FdoVuRW9FcUVyBW+FcYVvxXAFcgVwRW/Fc0VyRXBFc0VuhXDFcoVxxW5FcsVyBXGFc8VyRXNFc4VwxXOFdgV2RXEFcoV2RXbFcQV2xXaFcQV2xXcFdoV2hXdFcUV2hXcFd0VxRXeFcsVxRXdFd4VyxXfFccVyxXeFd8VyBXgFcwVyBXQFeAVzxXHFd8V4BXNFcwV4BXRFc0V4RXjFeIV5BXjFeEV5RXkFeYV5xXpFegV6hXhFesV7BXhFeoV7RXnFe4V7xXrFfAV8RXqFesV7BXqFfEV8hXsFfMV9BXtFfUV9hX3FfQV+BXwFfkV+hXvFfgV+xXxFe8V8xXxFfsV/BXyFfMV6BXyFfwV/RXuFegV9RXuFf0V/hX1Ff8VABb2Ff4VARb7FfoVAhYDFvsVBBboFfwV/xX9FQUW/hX/FQYWABb+FQcWCBYAFgkWChYIFgsWDBb4FQ0WDhb8FQIWDxbrFeIVDxbwFesVEBYFFgQWChYLFhEWEhYGFhAWERYJFhMW5BXhFeYVFBYWFhUWFxYUFhUW7BXlFeYV7BXyFeUV4RXiFesV5hXhFewV8hXpFeUV8hXoFekV7RUVFhYW7RX0FRUWFhbnFe0VFRb3FRcWFRb0FfcVFxYZFhgWFxb3FRkWGBb5FRoWGBYZFvkVGhbwFQ8WGhb5FfAV9hUIFhkW9hUAFggW5xXoFe4V8RXrFe8V7BXxFfMV7RXuFfUV9BX1FRsW9hX0FRsWGRb3FfYV7xXwFfgVGxb1Ff4V9hUbFv4V+xXvFfoV8xX7FQMW/BXzFQMW9RX9Ff8VGRYKFvkVGRYIFgoW6BUFFv0V6BUEFgUW+BX5FQoW+hX4FQwWARb6FQwWAhb7FQEW/BUDFgIWHBYMFg0WHBYdFgwW/xUFFgYW/hUGFgcWABYHFgkWCBYJFgsW+BUKFg0WBBb8FQ4WBhYFFhAWCxYJFhEWHRYBFgwWHRYeFgEWARYfFgIWARYeFh8WAhYgFg4WAhYfFiAWDhYhFgQWDhYgFiEWBhYiFgcWBhYSFiIWEBYEFiEWIhYJFgcWIhYTFgkWIxYNFgoWIxYcFg0WChYRFiMWJBYmFiUWJxYpFigWKhYsFisWKRYsFi0WKBYpFi4WLxYkFiUWMBYrFjEWLhYtFjIWMxYnFjQWNRYlFjMWNhYxFi8WNxYqFjgWNBYoFjkWOhYvFjsWPBYyFjcWPBY3Fj0WOBYwFj4WPxY8FkAWQRY1FjMWQRY6FjUWNhY6FkIWMxY0FkMWPhY2FkQWRRY4Fj4WQxY5FkYWRxZBFkMWSBZAFkkWShZCFksWRBZCFkoWSRZFFkwWRRZEFk0WSBZJFk4WTxZIFk4WRhZIFk8WUBZGFk8WRxZDFlEWUhZLFkcWThZJFlMWTRZKFlQWUxZJFkwWUhZHFlEWURZQFlUWVhZPFlcWWBZNFlQWVxZOFlMWTBZNFlkWWhZUFlIWWBZUFloWWhZSFlsWVxZTFlwWXBZTFkwWXRZXFlwWVhZXFl4WWxZRFl8WYBZMFlkWYRZWFl4WYhZYFloWYxZVFmEWWxZfFmQWXhZdFmUWZhZgFlkWZxZbFmQWWRZiFmgWZhZZFmgWZRZcFmYWaRZnFmQWaBZnFmkWJhYnFiUWLRYsFioWKRYtFi4WMRYkFi8WKxYkFjEWKhYrFjAWLRY3FjIWJRYnFjMWLxYlFjsWLRYqFjcWJxYoFjQWLhYyFj8WKBYuFj8WOxYlFjUWMBYxFjYWKhYwFjgWKBY/FjkWNhYvFjoWPxYyFjwWOxY1FjoWMBY2Fj4WNxY4Fj0WPBY9FkAWORY/FkAWQhY6FkEWNBY5FkMWQRYzFkMWNhZCFkQWPRY4FkUWORZAFkYWRhZAFkgWPhZEFkUWQxZGFlAWQBY9FkkWQRZHFksWQhZBFksWPRZFFkkWRBZKFk0WTBZFFk0WQxZQFlEWShZLFlIWShZSFlQWUBZPFlUWTxZOFlcWVRZPFlYWTRZYFlkWUhZRFlsWXhZXFl0WURZVFl8WXBZMFmAWVRZWFmEWWRZYFmIWXxZVFmMWXxZjFmQWWhZbFmcWYhZaFmcWXRZcFmUWXBZgFmYWXhZlFmoWYRZeFmoWYhZnFmgWYxZhFmoWaxZtFmwWbhZwFm8WbRZyFnEWbBZzFm4WbhZzFnAWdBZ2FnUWcxZtFncWcRZ5FngWcRZ4FncWdRZ6FnkWdxZ8FnsWeBZ5FnoWfBZ4Fn0WehZ2Fn4WfBZ9Fn8WgBZ8Fn8WgBaCFoEWgxZ6FoQWfxaDFoUWfxaFFoIWgxaGFoUWhxaIFnYWdhaIFn4WhhaDFoQWiRaLFooWhRaGFowWhhaEFo0WjhaMFo8WjRaEFpAWiRaOFo8WfhaQFoQWkRaGFo0WkBZ+FogWjBaRFo8WiRaSFosWkxaNFpQWkRaNFpMWjxaVFpIWkBaIFpQWkRaWFpUWlhaTFpcWlRaWFpIWlxaUFpgWkhaZFosWlhaXFpoWmxadFpwWnhagFp8WoRaeFp8WohakFqMWmxalFqQWnBamFqUWnxaoFqcWnxanFqkWphapFmsWqRZyFmsWqRanFnIWqhaoFnQWpxaqFnIWphZrFqsWqRacFqEWqRamFpwWqxZrFmwWqxZuFm8WdBZ1FqoWchaqFnEWaxZyFm0WqhZ1FnEWbBZtFnMWdRZ5FnEWcRZ3Fm0WbxZwFqwWdRZ2FnoWcBZzFnsWcBZ7FqwWdxZ7FnMWdxZ4FnwWrBaJFm8WeBZ6Fn0WexaBFqwWexaAFoEWfBaAFnsWehaDFn0WrBaBFokWfRaDFn8WehZ+FoQWgBZ/FoIWghaOFoEWgRaOFokWhRaMFoIWghaMFo4WhhaRFowWjxaSFokWkRaVFo8WjRaQFpQWkxaUFpcWkxaWFpEWlhaZFpIWiBaYFpQWlhaaFq0WiBauFpgWrxZ0FqgWmxakFqIWqBafFqAWnBalFpsWoRafFqkWpRarFqQWqBaqFqcWpRamFqsWqxZvFqQWqxZsFm4WsBayFrEWsxa1FrQWsha3FrYWsRa4FrMWsxa4FrUWuRa7FroWuBayFrwWtha9FrwWtha6Fr0WvRa6Fr4WvBbAFr8WwBa9FsEWvha7FsIWwBbBFsMWxBbAFsMWxRa+FsYWxBbIFscWwxbFFskWwxbJFsgWxRbKFskWuRbLFrsWuxbLFsIWyhbFFsYWyRbKFswWzRbOFrQWyhbGFs8W0BbMFtEWzxbGFtIWzRbQFtEWwhbSFsYW0xbKFs8W0hbCFssWzBbTFtEWzRbUFs4W0xbPFtUW0RbWFtQW1RbPFtcW0hbLFtcW0xbYFtYW2BbVFtkW1hbaFtQW1hbYFtoW2RbXFtsW1BbaFs4W2RbbFtwWzhbdFrQW2hbeFt0W3xbcFuAW3xbhFt4W2xbjFuIW2xbiFuAW4RbfFuQW4BbiFrAW5RbjFrkW4BawFuQW4hblFrAW5hbkFrAW5xbmFrMWsBaxFuYW5xazFrQWuRa6FuUWtxblFrYWsBa3FrIWsRayFrgW5Ra6FrYWtha8FrIWtBa1FugWuha7Fr4WtRa4Fr8WvBa/FrgWtRa/FugWvBa9FsAW6BbNFrQWvRa+FsEWvxbEFscWwBbEFr8WvxbHFugWvhbFFsEW6BbHFs0WwRbFFsMWvhbCFsYWyBbQFscWxBbDFsgWxxbQFs0WyRbMFsgWyBbMFtAWyhbTFswW0RbUFs0W0xbWFtEWzxbSFtcW1RbYFtMW1RbXFtkWyxbbFtcWyxbjFtsW2BbfFtoWyxa5FuMW2RbcFtgW2hbdFs4W2BbcFt8W3xbeFtoW3BbbFuAW3hbnFt0W3xbgFuQW4xblFuIW3hbhFuYW5hbnFt4W4RbkFuYW5Ra3FrAW5xa0Ft0W5haxFrMW6RbrFuoW7BbuFu0W6xbwFu8W6hbxFuwW7BbxFu4W8RbrFvIW8xb1FvQW7xb2FvIW7xb3FvYW9Bb4FvcW8hb6FvkW9hb3FvgW+hb2FvsW+Bb1FvwW+hb7Fv0W/hb6Fv0W/xb4FgAX/RYBF/4W/Rb/FgEXAhf+FgMX8xYEF/UW/xYFFwEX9RYEF/wWBRf/FgAXBhcHF+0WARcFFwMXBRcAFwgXBRcJFwMXBhcCFwoX/BYLFwAXAhcDFwoXCBcAFwsXAxcJFwoXCRcFFwgXCxf8FgQXBhcMFwcXCRcIFw0XChcOFwwXDRcIFw8XCxcEFw8XCRcQFw4XDhcQFxEXEBcNFxIXDhcRFwwXDBcRFwcXEhcPFxMXEhcTFxQXBxcVF+0WERcWFxUXFxcUFxgXFxcZFxYXExcbFxoXExcaFxgXGRcXFxwXHRcbF/MWGBfpFhwXGBcaF+kWGhcdF+kWHhccF+kWHxceF+wW8xb0Fh0X6RbqFh4XHxfsFu0W6RbwFusW8BYdF+8W6hbrFvEWHRf0Fu8W9Bb3Fu8W7xbyFusW7RbuFiAX9Bb1FvgW7hbxFvkW7hb5FiAX8hb5FvEW8hb2FvoWIBcGF+0W9hb4FvsW+RYhFyAX+Rb+FiEX+hb+FvkW+xb/Fv0W+Bb/FvsWIBchFwYX+Bb8FgAX/hYCFyEXIRcCFwYXARcDF/4WChcMFwYXCRcOFwoXCBcLFw8XDRcPFxIXDRcQFwkXBBcTFw8XEBcXFxEXBBcbFxMXEhcUFxAXBBfzFhsXEBcUFxcXERcVFwcXFxcWFxEXFBcTFxgXFhcfFxUXFxcYFxwXFhcZFx4XGxcdFxoXGRccFx4XHhcfFxYXHRfwFukWHxftFhUXHhfqFuwWIhckFyMXJRcnFyYXJBcpFygXIxcqFyUXJRcqFycXKxctFywXKhckFy4XKBcvFy4XKBcwFy8XLBcxFzAXLhczFzIXLxcwFzEXMxcvFzQXMRctFzUXMxc0FzYXNxczFzYXOBcxFzkXNxc7FzoXNhc4FzwXNhc8FzsXOBc9FzwXKxc+Fy0XLRc+FzUXPRc4FzkXPBc9Fz8XQBdBFyYXPRc5F0IXQxc/F0QXQhc5F0UXQBdDF0QXNRdFFzkXRhc9F0IXRRc1Fz4XPxdGF0QXQBdHF0EXSBdCF0kXRhdCF0gXRBdKF0cXRRc+F0kXRhdLF0oXSxdIF0wXShdLF0cXTBdJF00XRxdOF0EXSxdMF08XThdLF1AXTBdNF1EXTxdMF1EXQRdSFyYXUBdUF1MXThdTF1IXURdWF1UXURdVF1cXVBdXFyIXWBdWFysXVxcpFyIXVxdVFykXVBciF1kXVRdYFykXVxdQF08XVxdUF1AXWRciFyMXWRclFyYXKxcsF1gXKRdYFygXIhcpFyQXIxckFyoXWBcsFygXLBcwFygXKBcuFyQXJhcnF1oXLBctFzEXJxcqFzIXLhcyFyoXJxcyF1oXLhcvFzMXWhdAFyYXLxcxFzQXMhc3FzoXMxc3FzIXMhc6F1oXMRc4FzQXWhc6F0AXNBc4FzYXMRc1FzkXOxdDFzoXNxc2FzsXOhdDF0AXPBc/FzsXOxc/F0MXPRdGFz8XRBdHF0AXRhdKF0QXQhdFF0kXSBdLF0YXSBdJF0wXPhdNF0kXSxdOF0cXSxdPF1AXPhdWF00XPhcrF1YXThdSF0EXVhdRF00XUBdTF04XTxdRF1cXUxdZF1IXVhdYF1UXUxdUF1kXWRcmF1IXWRcjFyUXWxddF1wXXhdgF18XXBdhF14XXRdjF2IXXhdhF2AXYRddF2QXZRdnF2YXYhdoF2QXYhdpF2gXZhdqF2kXZBdsF2sXaBdpF2oXbBdoF20XahdnF24XbBdtF28XcBdsF28XcRdqF3IXbxdzF3AXbxdxF3MXdBdwF3UXcRd2F3MXZRd3F2cXdhdxF3IXZxd3F24Xcxd2F3UXeBd5F18XdhdyF3oXehdyF3sXdhd8F3UXeBd0F30Xbhd7F3IXdBd1F30XfBd2F3oXexduF3cXdRd8F30XeBd+F3kXfBd6F38XfReAF34Xfxd6F4EXexd3F4EXfBeCF4AXgBeDF34XgBeCF4MXghd/F4QXfheDF3kXhBeBF4UXhBeFF4YXeReHF18XgxeIF4cXiReGF4oXiReLF4gXhReNF4wXhReMF4oXixeJF44XjxeNF2UXihdbF44XiheMF1sXjBePF1sXkBeOF1sXkReQF14XWxdcF5AXkRdeF18XZRdmF48XYxePF2IXWxdjF10XXBddF2EXjxdmF2IXZhdpF2IXYhdkF10XZhdnF2oXYBdhF2sXXxdgF5IXZBdrF2EXYBdrF5IXZBdoF2wXkhd4F18XaBdqF20XbBdwF2sXaxeTF5IXaxdwF5MXbRdxF28XahdxF20XkheTF3gXahduF3IXcBd0F5MXkxd0F3gXcxd1F3AXfRd+F3gXehd7F4EXfBeAF30XfxeCF3wXfxeBF4QXdxeFF4EXgheJF4MXdxeNF4UXhBeGF4IXdxdlF40XgheGF4kXgxeHF3kXiReIF4MXhheFF4oXiBeRF4cXiReKF44XiBeLF5AXjRePF4wXixeOF5AXkBeRF4gXjxdjF1sXkRdfF4cXkBdcF14XlBeWF5UXlxeZF5gXlReaF5cXlhecF5sXlxeaF5kXmheWF50XnhegF58XmxehF50XmxeiF6EXnxejF6IXnRelF6QXoReiF6MXpRehF6YXoxegF6cXpRemF6gXqRelF6gXqhejF6sXqBesF6kXqBeqF6wXrRepF64XnhevF6AXqhewF6wXoBevF6cXsBeqF6sXsReyF5gXrBewF64XsBerF7MXsBe0F64XsRetF7UXpxe2F6sXrReuF7UXsxerF7YXrhe0F7UXtBewF7MXthenF68XsRe3F7IXtBezF7gXtRe5F7cXuBezF7oXthevF7oXtBe7F7kXuRe7F7wXuxe4F70XuRe8F7cXtxe8F7IXvRe6F74XvRe+F78XshfAF5gXvBfBF8AXwhe/F8MXwhfEF8EXvhfGF8UXvhfFF8MXxBfCF8cXwxfFF5QXyBfGF54XwxeUF8cXxRfIF5QXyRfHF5QXyhfJF5cXyheXF5gXnhefF8gXlBeVF8kXnBfIF5sXlBecF5YXlReWF5oXyBefF5sXnxeiF5sXmxedF5YXmReaF6QXmBeZF8sXnxegF6MXmRekF8sXnRekF5oXnRehF6UXyxexF5gXoRejF6YXpBfMF8sXpBepF8wXpRepF6QXpheqF6gXoxeqF6YXyxfMF7EXoxenF6sXqRetF8wXzBetF7EXrBeuF6kXtRe3F7EXtBe5F7UXsxe2F7oXuBe6F70XuBe7F7QXrxe+F7oXrxfGF74XuxfCF7wXrxeeF8YXvRe/F7sXvBfAF7IXuxe/F8IXwhfBF7wXvxe+F8MXwRfKF8AXwhfDF8cXxhfIF8UXwRfEF8kXxBfHF8kXyRfKF8EXyBecF5QXyheYF8AXyReVF5cXzRfPF84X0BfSF9EXzxfUF9MXzhfVF9AX0BfVF9IX1RfPF9YX1xfZF9gX0xfaF9YX0xfYF9oX1hfcF9sX2hfYF90X3BfaF94X3RfZF98X3BfeF+AX4RfcF+AX4hfdF+MX4RflF+QX4BfmF+UX4BfiF+YX4hfnF+YX1xfoF9kX5xfiF+MX2RfoF98X5hfnF+kX6hfrF9EX5xfjF+wX7BfjF+0X6hfvF+4X3xftF+MX7xfpF+4X8BfnF+wX7RffF+gX6RfwF+4X6hfxF+sX8BfsF/IX7hfzF/EX8hfsF/QX7RfoF/QX8Bf1F/MX8xf2F/EX8xf1F/YX9RfyF/cX9xf0F/gX8Rf2F+sX9xf4F/kX6xf6F9EX9hf7F/oX/Bf5F/0X/Bf+F/sX+BcAGP8X+Bf/F/0X/hf8FwEYAhgAGNcX/RfNFwEY/Rf/F80X/xcCGM0XAxgBGM0XBBgDGNAXzRfOFwMYBBjQF9EX1xfYFwIY1BcCGNMXzRfUF88XzhfPF9UXAhjYF9MX0xfWF88X2BfZF90X0hfVF9sX0RfSFwUY1hfbF9UX0hfbFwUY1hfaF9wXBRjqF9EX2hfdF94X3BfhF9sX2xfkFwUY2xfhF+QX3hfiF+AX3RfiF94XBRjkF+oX3RffF+MX5RfvF+QX4RfgF+UX5BfvF+oX5hfpF+UX5RfpF+8X5xfwF+kX7hfxF+oX7BftF/QX8BfzF+4X8hf1F/AX8hf0F/cX6Bf4F/QX9Rf8F/YX6BcAGPgX9xf5F/UX6BfXFwAY9hf6F+sX9Rf5F/wX/Bf7F/YX+Rf4F/0X+xcEGPoX/Bf9FwEY+xf+FwMYABgCGP8X/hcBGAMYAxgEGPsXAhjUF80XBBjRF/oXAxjOF9AXBhgIGAcYCRgLGAoYCBgNGAwYBxgOGAkYCRgOGAsYDhgIGA8YEBgSGBEYDBgTGA8YDBgUGBMYERgVGBQYDxgXGBYYExgUGBUYFxgTGBgYFRgSGBkYFxgYGBoYGxgXGBoYHBgVGB0YGhgeGBsYGhgcGB4YHxgbGCAYEBghGBIYHBgiGB4YEhghGBkYIhgcGB0YIxgkGAoYHhgiGCAYIhgdGCUYIhgmGCAYIxgfGCcYGRgoGB0YHxggGCcYJRgdGCgYIBgmGCcYJhgiGCUYKBgZGCEYIxgpGCQYJhglGCoYJxgrGCkYKhglGCwYKBghGCwYJhgtGCsYLRgqGC4YKxgvGCkYKxgtGC8YLhgsGDAYKRgvGCQYLhgwGDEYJBgyGAoYMxgxGDQYMxg2GDUYLxg1GDIYMBg4GDcYMBg3GDQYNhgzGDkYOhg4GBAYNBgGGDkYNBg3GAYYNxg6GAYYOxg5GAYYPBg7GAkYEBgRGDoYBhgHGDsYPBgJGAoYBhgNGAgYDRg6GAwYBxgIGA4YOhgRGAwYERgUGAwYDBgPGAgYChgLGD0YERgSGBUYCxgOGBYYCxgWGD0YDxgWGA4YDxgTGBcYPRgjGAoYExgVGBgYFhg+GD0YFhgbGD4YFxgbGBYYGBgcGBoYFRgcGBgYPRg+GCMYFRgZGB0YGxgfGD4YPhgfGCMYHhggGBsYJxgpGCMYJhgrGCcYJRgoGCwYKhgsGC4YKhgtGCYYIRgwGCwYLRgzGC8YIRg4GDAYLhgxGC0YIRgQGDgYLxgyGCQYLRgxGDMYMxg1GC8YMRgwGDQYNRg8GDIYMxg0GDkYOBg6GDcYNRg2GDsYOxg8GDUYNhg5GDsYPBgKGDIYOhgNGAYYOxgHGAkYPxhBGEAYQhhEGEMYQRhGGEUYQBhHGEIYQhhHGEQYSBhKGEkYRxhBGEsYRRhNGEwYRRhMGEsYSRhOGE0YSxhQGE8YTBhNGE4YUBhMGFEYThhKGFIYUBhRGFMYVBhQGFMYVRhOGFYYUxhVGFcYUxhXGFQYWBhUGFkYVRhaGFcYSBhbGEoYShhbGFIYWhhVGFYYXBhdGEMYVxhaGFkYWhhWGF4YWBhZGF8YXhhWGGAYWhhhGFkYXBhYGF8YUhhgGFYYYRhaGF4YYBhSGFsYWRhhGF8YXBhiGF0YYxheGGQYYRheGGMYXxhlGGIYYBhbGGQYYRhmGGUYZhhjGGcYZRhoGGIYZRhmGGgYYhhoGF0YZxhkGGkYZxhpGGoYXRhrGEMYaBhsGGsYbRhqGG4YbRhvGGwYaRhxGHAYaRhwGG4YbxhtGHIYbhhwGD8YcxhxGEgYbhg/GHIYcBhzGD8YdBhyGD8YdRh0GEIYPxhAGHQYdRhCGEMYSBhJGHMYRhhzGEUYPxhGGEEYcxhJGEUYQBhBGEcYSRhNGEUYRRhLGEEYQxhEGHYYSRhKGE4YRBhHGE8YRBhPGHYYSxhPGEcYSxhMGFAYdhhcGEMYTBhOGFEYTxh3GHYYTxhUGHcYUBhUGE8YThhVGFEYdhh3GFwYURhVGFMYThhSGFYYVBhYGHcYdxhYGFwYVxhZGFQYXxhiGFwYYRhlGF8YXhhgGGQYYxhkGGcYYxhmGGEYWxhpGGQYWxhxGGkYZhhtGGgYWxhIGHEYZxhqGGYYaBhrGF0YZhhqGG0YbRhsGGgYahhpGG4YbBh1GGsYbRhuGHIYbBhvGHQYcRhzGHAYbxhyGHQYdBh1GGwYcxhGGD8YdRhDGGsYdBhAGEIYeBh6GHkYexh9GHwYehh/GH4YeRiAGHsYexiAGH0YgRiDGIIYgBh6GIQYfhiCGIUYfhiFGIQYhBiHGIYYhRiCGIgYhxiFGIkYiBiDGIoYhxiJGIsYjBiHGIsYjBiOGI0YjxiIGJAYixiPGJEYixiRGI4YjxiSGJEYgRiTGIMYgxiTGIoYkhiPGJAYkRiSGJQYlRiWGHwYkhiQGJcYmBiUGJkYlxiQGJoYlRiYGJkYihiaGJAYmxiSGJcYmhiKGJMYlBibGJkYlRicGJYYnRiXGJ4YmxiXGJ0YmRifGJwYmhiTGJ4YmxigGJ8YoBidGKEYnxiiGJwYnxigGKIYoRieGKMYnBiiGJYYoRijGKQYlhilGHwYohimGKUYpxikGKgYpxipGKYYoxirGKoYqRinGKwYoxiqGKgYrRirGIEYqBh4GKwYqBiqGHgYqhitGHgYrhisGHgYrxiuGHsYeBh5GK4Yrxh7GHwYgRiCGK0YfxitGH4YeBh/GHoYeRh6GIAYrRiCGH4YfhiEGHoYfBh9GLAYghiDGIgYfRiAGIYYhBiGGIAYfRiGGLAYhBiFGIcYsBiVGHwYhRiIGIkYhhiNGLAYhhiMGI0YhxiMGIYYiBiPGIkYsBiNGJUYiRiPGIsYiBiKGJAYjBiLGI4YjhiYGI0YjRiYGJUYkRiUGI4YjhiUGJgYkhibGJQYmRicGJUYmxifGJkYlxiaGJ4YnRigGJsYnRieGKEYkxijGJ4YoBinGKIYkxirGKMYoRikGKAYkxiBGKsYohilGJYYoBikGKcYpximGKIYpBijGKgYphivGKUYpxioGKwYqxitGKoYphipGK4YqRisGK4YrhivGKYYrRh/GHgYrxh8GKUYrhh5GHsY"},{"name":"UpperArm.R","center":[-0.273767,0.0797,-0.008397],"size":[0.179677,0.27837,0.092732],"nv":164,"nf":254,"v":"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","f":"AAACAAEAAAADAAIAAQAFAAQAAQACAAUABAAHAAYABAAFAAcABgAJAAgABgAHAAkACAALAAoACAAJAAsACgANAAwACgALAA0ADAAPAA4ADAANAA8ADgARABAADgAPABEAEAATABIAEAARABMAEgAVABQAEgATABUAFAAXABYAFAAVABcAFgAZABgAFgAXABkAGAAbABoAGAAZABsAGgAdABwAGgAbAB0AHAAfAB4AHAAdAB8AHgAhACAAHgAfACEAIAAjACIAIAAhACMAIgAlACQAIgAjACUAJAAnACYAJAAlACcAJgApACgAJgAnACkAKAArACoAKAApACsAKgAtACwAKgArAC0ALAAvAC4ALAAtAC8ALgAxADAALgAvADEAMAAzADIAMAAxADMAMgA1ADQAMgAzADUANAA3ADYANAA1ADcANgA5ADgANgA3ADkAOAA7ADoAOAA5ADsAOgA9ADwAOgA7AD0APAA/AD4APAA9AD8APgBBAEAAPgA/AEEAAwBCAAIAAwBDAEIAAgBEAAUAAgBCAEQABQBFAAcABQBEAEUABwBGAAkABwBFAEYACQBHAAsACQBGAEcACwBIAA0ACwBHAEgADQBJAA8ADQBIAEkADwBKABEADwBJAEoAEQBLABMAEQBKAEsAEwBMABUAEwBLAEwAFQBNABcAFQBMAE0AFwBOABkAFwBNAE4AGQBPABsAGQBOAE8AGwBQAB0AGwBPAFAAHQBRAB8AHQBQAFEAHwBSACEAHwBRAFIAIQBTACMAIQBSAFMAIwBUACUAIwBTAFQAJQBVACcAJQBUAFUAJwBWACkAJwBVAFYAKQBXACsAKQBWAFcAKwBYAC0AKwBXAFgALQBZAC8ALQBYAFkALwBaADEALwBZAFoAMQBbADMAMQBaAFsAMwBcADUAMwBbAFwANQBdADcANQBcAF0ANwBeADkANwBdAF4AOQBfADsAOQBeAF8AOwBgAD0AOwBfAGAAPQBhAD8APQBgAGEAPwBiAEEAPwBhAGIAQwBjAEIAQwBkAGMAQgBlAEQAQgBjAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAYQCDAGIAYQCCAIMAZACEAGMAYwCFAGUAZQCGAGYAZgCHAGcAZwCIAGgAaACJAGkAaQCKAGoAagCLAGsAawCMAGwAbACNAG0AbQCOAG4AbgCPAG8AbwCQAHAAcACRAHEAcQCSAHIAcgCTAHMAcwCUAHQAdACVAHUAdQCWAHYAdgCXAHcAdwCYAHgAeACZAHkAeQCaAHoAegCbAHsAewCcAHwAfACdAH0AfQCeAH4AfgCfAH8AfwCgAIAAgAChAIEAgQCiAIIAggCjAIMAAAA8AD4APAA4ADoAOAA0ADYANAAwADIAMAAsAC4ALAAoACoAKAAkACYAJAAgACIAIAAcAB4AHAAYABoAGAAUABYAFAAQABIAEAAMAA4ADAAIAAoACAAEAAYABAAAAAEAAAA4ADwAOAAwADQAMAAoACwAKAAgACQAIAAYABwAGAAQABQAEAAIAAwACAAAAAQAAAAwADgAMAAgACgAIAAQABgAEAAAAAgAAAAgADAAIAAAABAA"},{"name":"Forearm.R","center":[-0.412764,-0.262081,-0.06423],"size":[0.260727,0.619361,0.161194],"nv":1312,"nf":1458,"v":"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","f":"AAACAAEAAwABAAQABQAEAAYABwAGAAgACQAIAAoACwAKAAwADQAMAA4ADwAOABAAEQAQABIAEwASABQAFQAUABYAFwAWABgAGQAYABoAGwAaABwAHQAcAB4AHwAeACAAIQAgACIAIwAiACQAJQAkACYAJwAmACgAKQAoACoAKwAqACwALQAsAC4ALwAuADAAMQAwADIAMwAyADQANQA0ADYANwA2ADgAOQA4ADoAOwA6ADwAPQA8AD4APwA+AEAAAgBBAAEAAgBCAEEAAQBDAAQAAQBBAEMABABEAAYABABDAEQABgBFAAgABgBEAEUACABGAAoACABFAEYACgBHAAwACgBGAEcADABIAA4ADABHAEgADgBJABAADgBIAEkAEABKABIAEABJAEoAEgBLABQAEgBKAEsAFABMABYAFABLAEwAFgBNABgAFgBMAE0AGABOABoAGABNAE4AGgBPABwAGgBOAE8AHABQAB4AHABPAFAAHgBRACAAHgBQAFEAIABSACIAIABRAFIAIgBTACQAIgBSAFMAJABUACYAJABTAFQAJgBVACgAJgBUAFUAKABWACoAKABVAFYAKgBXACwAKgBWAFcALABYAC4ALABXAFgALgBZADAALgBYAFkAMABaADIAMABZAFoAMgBbADQAMgBaAFsANABcADYANABbAFwANgBdADgANgBcAF0AOABeADoAOABdAF4AOgBfADwAOgBeAF8APABgAD4APABfAGAAPgBhAEAAPgBgAGEAQgBiAEEAQgBjAGIAQQBkAEMAQQBiAGQAQwBlAEQAQwBkAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAgQBiAGMAYgBlAGQAZQBnAGYAZwBpAGgAaQBrAGoAawBtAGwAbQBvAG4AbwBxAHAAcQBzAHIAcwB1AHQAdQB3AHYAdwB5AHgAeQB7AHoAewB9AHwAfQB/AH4AfwCBAIAAgQBlAGIAZQBpAGcAaQBtAGsAbQBxAG8AcQB1AHMAdQB5AHcAeQB9AHsAfQCBAH8AgQBpAGUAaQBxAG0AcQB5AHUAeQCBAH0AgQBxAGkAcQCBAHkAgwCFAIQAhgCIAIcAhQCKAIkAhACLAIYAhgCLAIgAjACOAI0AiwCFAI8AiQCQAI8AiQCRAJAAjQCSAJEAkACRAJIAjwCUAJMAlACQAJUAkgCOAJYAlACVAJcAmACUAJcAmQCSAJoAmACcAJsAlwCZAJ0AlwCdAJwAmQCeAJ0AnwCgAI4AjgCgAJYAngCZAJoAnQCeAKEAogCkAKMAngCaAKUApgChAKcApQCaAKgAogCmAKcAlgCoAJoAqQCeAKUAqACWAKAAoQCpAKcAogCqAKQAqQClAKsApwCsAKoAqwClAK0AqACgAK0AqQCuAKwArgCrAK8ArACuAKoAqgCwAKQArgCvALEArwCtALIAswC1ALQAtgC4ALcAuQC2ALcAugC8ALsAswC9ALwAtAC+AL0AtwDAAL8AtwC/AMEAvgDBAIMAwQC/AIoAwgDAAIwAwQCKAIMAvgCDAMMAvwDCAIoAwwCDAIQAwQC0ALkAwQC+ALQAwwCGAIcAjACNAMIAigDCAIkAgwCKAIUAhACFAIsAwgCNAIkAjQCRAIkAiQCPAIUAhwCIAMQAjQCOAJIAiACLAJMAjwCTAIsAiACTAMQAjwCQAJQAxACiAIcAkACSAJUAkwCYAJsAlACYAJMAkwCbAMQAkgCZAJUAxACbAKIAlQCZAJcAkgCWAJoAnACmAJsAmACXAJwAmwCmAKIAnQChAJwAnAChAKYAngCpAKEApwCqAKIAqQCsAKcApQCoAK0AqwCuAKkAqwCtAK8AoACyAK0ArgCwAKoAoADFALIArgCxAMYAxwCMAMAAswC8ALoAwAC3ALgAtAC9ALMAuQC3AMEAvQDDALwAwADCAL8AvQC+AMMAwwCHALwAwwCEAIYAyADKAMkAywDNAMwAygDPAM4AyQDQAMsAywDQAM0A0ADKANEA0gDUANMAzgDVANEAzgDTANUA0QDXANYA1QDTANgA1wDVANkA2ADUANoA1wDZANsA3ADXANsA3QDYAN4A3ADgAN8A2wDhAOAA2wDdAOEA3QDiAOEA4wDkANQA4gDdAN4A1ADkANoA4QDiAOUA5gDoAOcA4gDeAOkA6QDeAOoA5gDsAOsA2gDqAN4A7ADlAOsA7QDiAOkA6gDaAOQA5QDtAOsA5gDuAOgA7QDpAO8A6wDwAO4A7wDpAPEA6gDkAPEA7QDyAPAA8ADzAO4A8ADyAPMA8gDvAPQA7gDzAOgA9ADxAPUA9gD4APcA+QD7APoA/AD9APsA/gD3AP8A/gAAAf0A+AACAQEB+AABAf8AAAH+AAMBBAECAdIA/wDIAAMB/wABAcgAAQEEAcgABQEDAcgABgEFAcsAyADJAAUBBgHLAMwA0gDTAAQBzwAEAc4AyADPAMoAyQDKANAABAHTAM4AzgDRAMoA0wDUANgAzQDQANYAzADNAAcB0QDWANAAzQDWAAcB0QDVANcABwHmAMwA1QDYANkA1wDcANYA1gDfAAcB1gDcAN8ABwHfAOYA2QDdANsA2ADdANkA2ADaAN4A4ADsAN8A3ADbAOAA3wDsAOYA4QDlAOAA4ADlAOwA4gDtAOUA6wDuAOYA6QDqAPEA7QDwAOsA7wDyAO0A7wDxAPQA5AD1APEA8gAIAfMA5AAJAfUA9gD3AAoBCwHSAAIBCgH3AP4A/AD7APkA/gD9APwA9wD4AP8A/QAGAfsA/gD/AAMB/QAAAQUBAgEEAQEBAAEDAQUBBQEGAf0ABAHPAMgABgHMAPsABQHJAMsADAEOAQ0BDwERARABDgETARIBDQEUAQ8BDwEUAREBFQEXARYBFAEOARgBEgEZARgBEgEWARkBGAEbARoBGQEWARwBGwEZAR0BHAEXAR4BGwEdAR8BIAEbAR8BIAEiASEBIwEcASQBHwEjASUBHwElASIBJgEnARcBIwEoASUBFwEnAR4BKAEjASQBKQErASoBJQEoASwBKAEkAS0BHgEuASQBLwEsATABLQEkAS4BKQEvATABLAExATABMQEoAS0BLgEeAScBKQEyASsBMwEtATQBMQEtATMBMAE1ATIBLgEnATQBMQE2ATUBNgEzATcBNQE4ATIBNQE2ATgBNwE0ATkBMgE4ASsBOgE8ATsBPQE/AT4BQAFBAT8BQgE7AUMBQgFEAUEBPAFGAUUBRAFCAUcBPAFFAUMBSAFGARUBQwEMAUcBQwFFAQwBRQFIAQwBSQFHAQwBSgFJAQ8BDAENAUkBSgEPARABFQEWAUgBDAETAQ4BEwFIARIBDQEOARQBSAEWARIBEgEYAQ4BEAERAUsBFgEXARwBEQEUARoBEQEaAUsBGAEaARQBGAEZARsBSwEpARABGQEcAR0BGgEhAUsBGgEgASEBGwEgARoBHQEjAR8BHAEjAR0BSwEhASkBHAEeASQBIAEfASIBIgEvASEBIQEvASkBJQEsASIBIgEsAS8BKAExASwBMAEyASkBMQE1ATABLQEuATQBMwE0ATcBMwE2ATEBJwE5ATQBNgFMATgBJwFNATkBOgE7AU4BTwFQAUYBQAE/AT0BTgE7AUIBQgFBAUABOwE8AUMBQQFKAT8BQgFDAUcBRgFIAUUBQQFEAUkBSQFKAUEBRAFHAUkBSAETAQwBSgEQAT8BSQENAQ8BUQFTAVIBVAFWAVUBVgFYAVcBWQFbAVoBUQFSAVwBWgFdAVIBWwFVAV4BXwFhAWABYgFjAWEBVwFlAWQBXQFbAWYBUgFnAVwBXAFoAWMBZwFdAWkBZwFqAWgBYAFjAWsBZQFsAWQBaAFqAWsBZgFeAW0BagFpAW4BVwFvAW0BZgFtAXABZgFxAW4BcgFuAXMBZAF0AW8BYAF1AV8BcQFwAXYBbAF4AXcBXwF1AXkBcgF7AXoBcAFvAXQBcgFzAXsBdgFwAXwBfQF6AX4BfQF/AXUBewF2AYABfAF0AYEBggF7AYMBhAFsAYUBbAF3AYUBhgGDAYcBhgGJAYgBigGMAYsBhwGNAYYBjAGBAY4BhwGKAYsBiwGMAY8BiwGQAY0BiwGPAZABjQGRAYkBjgGFAZIBkwGJAZQBjgGSAY8BlQGXAZYBhQGYAZIBlgGTAZkBjwGaAZABmwGcAXcBkgGdAY8BdwGeAZgBmgGPAZ0BnQGSAZ8BlQGhAaABkwGUAZkBmgGjAaIBmQGlAaQBpgGfAacBlgGZAagBmAGpAZ8BpwGfAakBqgGiAaMBqQGYAZ4BqwGsAaQBlgGtAaEBrgGmAa8BqgGjAa4BqAGwAa0BrAGqAbEBqgGyAbEBrAGxAbABsAGzAa0BqQGeAbQBsAG1AbMBrwGnAbYBpwGpAbYBqQG0AbYBsQG3AbUBrQGzAbgBuQGyAboBtQG7AbMBtQG3AbsBvAG2Ab0BswG+AbgBuQG/AbcBuQG6Ab8BugHAAb8BwAG8Ab0BwQHDAcIBxAHGAcUBxwHJAcgBygHMAcsByQHNAcgBzAHKAc4BzwHRAdAB0gHHAcgB0wHEAdQBywHMAdUBxQHPAdYB0wHUAc4BxQHWAdQBzQHYAdcB2AHDAdcB2QHIAdoB1gHcAdsBzQHXAdoB3QHZAd4B1wHfAdoB3gHaAd8B3AHdAeAB3gHfAeEB4gHbAeMBWAHDAWUB3gHhAeAB3AFTAeQB3wFUAeEBXwHOAWEBVAFYAVYBUwHgAVoB5AFTAVEB4wHkAWIB4QFVAVkBVQFbAVkBWgFSAVMBdgFzAXEBdgF7AXMBZQFXAVgBUQFcAWIBXwF5AcwBVQFWAV4BWgFbAV0BVgFXAV4BYQFjAWABXAFjAWIBWwFeAWYBUgFdAWcBXAFnAWgBXQFmAWkBZwFpAWoBVwFtAV4BaAFrAWMBZAFvAVcBZgFuAWkBZQF4AWwBagFuAXIBZgFwAXEBbQFvAXABYAF9AXUBYAFrAX0BbgFxAXMBZAFsAXQBawFqAXoBawF6AX0BcgF6AWoB5QF2AXwB5QGAAXYBdQGVAXkBewGCAXoBcAF0AXwBigGDAYABigGHAYMBggF+AXoBfQF+AX8BdAFsAYQBhAGBAXQBewGAAYMBfAGBAeUBfgGIAX8BfgGGAYgBggGGAX4BgQGMAeUBgwGGAYIBdQGXAZUBfwGXAXUBjAGAAeUBjAGKAYABkwGXAYgBkwGWAZcBfwGIAZcBgQGFAY4BhAGFAYEBjgGPAYwBhgGNAYkBiwGNAYcBiQGTAYgBqwGQAaIBqwGRAZABhQF3AZgBkQGUAYkBkAGRAY0BdwGcAZ4BkQGlAZQBkQGrAaUBpgGaAZ0BpgGjAZoBmAGfAZIBmgGiAZABlAGlAZkBvAGyAa8BvAG6AbIBlQGWAaEBnQGfAaYBmQGkAagBqwGkAaUBogGqAasBqwGqAawBqAGtAZYBowGmAa4BrAGwAaQBpgGnAa8BpAGwAagBqgGuAbIBrgGvAbIBnAG0AZ4BsQG1AbAB3QHPAdAB3QHWAc8BrwG2AbwBsQG5AbcBrQG4AaEBsgG5AbEBuwHmAbMBugG8AcABtAG9AbYB5gG+AbMBtAHnAb0BtwHoAbsBtwG/AegBwQHpAcMBzwHFAcYBYgHiAeMBYgFhAeIBxwHSAdEB0wHOAcoB2AHNAckB0QHSAdABwgHDAdgBxQHUAcQB2QHQAdIB2QHdAdAB0gHIAdkByAHNAdoB1gHbAdQB2QHaAd4B1gHdAdwB1AHiAc4B2wHiAdQBwwFYAdcB3QHeAeAB2wHcAeQBwwHpAWUB1wFYAd8B3AHgAVMB5AHjAdsBzAHOAV8B3wFYAVQB4AFZAVoB4QFZAeABVAFVAeEB4gFhAc4B5AFRAWIB6gHsAesB7QHvAe4B7AHxAfAB6wHyAe0B7QHyAe8B8gHsAfMB9AH2AfUB8AH3AfMB8AH4AfcB9QH5AfgB8wH7AfoB9wH4AfkB+wH3AfwB+QH2Af0B+wH8Af4B/wH7Af4BAAL5AQEC/gECAv8B/gEAAgICAwL/AQQCBQIGAvYBAAIHAgIC9gEGAv0BBwIAAgECCAIKAgkCAgIHAgQCBwIBAgsCBwIMAgQCCAIDAg0C/QEOAgECAwIEAg0CCwIBAg4CBAIMAg0CDAIHAgsCDgL9AQYCCAIPAgoCDAILAhACDQIRAg8CEAILAhICDgIGAhICDAITAhECEwIQAhQCEQITAg8CFAISAhUCDwIWAgoCEwIUAhcCGAIaAhkCGwIdAhwCHgIbAhwCHwIhAiACGQIjAiICGAIiAiECHAIlAiQCHAIkAiYCIwImAuoBJwIlAvQBJgIoAuoBJgIkAigCIwLqASkCJAInAigCKALxAeoBKQLqAesB9AH1AScCKQLtAe4B6gHxAewB8QEnAvAB6wHsAfIBJwL1AfAB9QH4AfAB8AHzAewB7gHvASoC9QH2AfkB7wHyAfoB7wH6ASoC8wH6AfIB8wH3AfsBKgIIAu4B9wH5AfwB+gErAioC+gH/ASsC+wH/AfoB/AEAAv4B+QEAAvwBKgIrAggC+QH9AQEC/wEDAisCKwIDAggCAgIEAv8BDQIPAggCDAIRAg0CCwIOAhICEAISAhQCEAITAgwCBgIVAhICEwIWAg8CEwIXAiwCBgItAhUCLgL0ASUCGAIhAh8CJQIcAh0CGQIiAhgCHgIcAiYCIgIpAiECJQInAiQCJgIZAh4CJgIjAhkCIgIjAikCKQLuASECJwLxASgCKQLrAe0BLwIxAjACLwIyAjECMwI1AjQCNgIzAjQCNgI0AjcCOAI6AjkCOwI4AjwCPQI/Aj4CQAI9AkECQAJBAkICQwJAAkICMAJDAkICMgJFAkQCNQIyAkQCNwI0AkYCRwJGAkgCOQJKAkkCSwJJAkwCPAJLAkwCPAJMAk0CTgJNAk8CQgJBAlACQgJQAlECUgJCAlECRgJEAlMCSAJVAlQCTQJMAlYCVwJZAlgCUAJYAloCUQJQAloCUQJaAlsCUwJdAlwCVQJfAl4CVAJVAl4CYAJUAmECYAJhAmICYAJiAmMCVgJgAmMCVgJjAmQCZQJkAmYCWQJoAmcCYQJeAmkCYQJpAmICZwJoAmoCawJtAmwCbgJrAmwCXQJwAm8CXAJdAnECXwJzAnICaQJeAnQCYgJpAnUCYwJiAnYCaAJ3AmoCZwJqAngCbwJ6AnkCcQJ5AnsCcgJzAnwCcgJ8An0CdQJ0An4CdQJ+An8CdgJ/AoACgQKDAoICgQKCAoQCagJ3AoUCeAKHAoYCeAKGAogCbAJ4AogCewJ5AokCewKJAooCiwJ9AowCiwKMAo0CfgKLAo0CfgKNAo4CfwJ+Ao4CfwKOAo8ChgKHApACiAKGApECkgKIApMCigKJApQCjAKWApUCjAKVApcCjgKNApgCmQKbApoCnAKaAp0CkwKRAp4CkwKeAp8CkgKTAp8ClAKhAqAClAKgAqICmAKXAqMCmAKjAqQCpQKYAqQCpgKkAqcCmwKmAqcCnQKaAqgCnwKeAqkCNwKqAjYCNwJHAqoCMQIyAjMCMwIyAjUCqwI6AqwCqwI5AjoCqgJHAqwCrAJHAqsCPAI/AjsCPAJOAj8COAI5AksCOAJLAjwCRQIvAq0CRQIyAi8CPwJOAj4CPQI+AkECMAJCAlICRAI0AjUCRAJGAjQCYAJKAlQCYAJJAkoCNwJGAkcCRwJIAqsCqwJIAkoCqwJKAjkCOQJJAksCPAJNAk4CTgJPAj4CPgJPAlcCPgJXAkECQQJXAlACrQKuAkUCRQKuAq8CRQKvAkQCRAKvAlMCRgJTAlUCRgJVAkgCSAJUAkoCYAJMAkkCYAJWAkwCWQJNAmUCWQJPAk0CTQJWAmUCXwJTAlwCXwJVAlMCTwJZAlcCVwJYAlACrgKwAnACrgJwAq8CrwJwAl0CrwJdAlMCawJYAm0CawJaAlgCVAJeAmECVgJkAmUCZQJmAlkCWQJmAmgCWQJnAlgCWAJnAm0CawJbAloCawJuAlsCbwKwArECbwJwArACXwJyAl4CcwJcAnECcwJfAlwCXQJvAnECdgJkAmMCdgKDAmQCXgJyAnQCaQJ0AnUCYgJ1AnYCgwJmAmQCgwKBAmYCdwJmAoECdwJoAmYCegKxArICegJvArECZwJ4Am0CbQJ4AmwCbAKzAm4CewJzAnECewK0AnMCbwJ5AnECggJ2AoACggKDAnYCcwK0AnwCcgJ9AnQCdAJ9AosCdAKLAn4CdQJ/AnYChAJ3AoEChAKFAncCkgJsAogCkgKzAmwCagKFAocCagKHAngCtQJ5AnoCtQK2AnkCegKyArUCtwJ7AooCtwK0AnsCeQK2AokCtwJ8ArQCtwKWAnwClgJ9AnwClgKMAn0CjwKAAn8CjwK4AoACuQKCAroCuQKEAoICgAK4AoICggK4AroCuQKFAoQCuQKZAoUCmQKHAoUCmQKcAocCuwK1ArICuwKhArUChwKcApAChgKQApECiAKRApMCoQKJArYCoQKUAokCtQKhArYClAK3AooClAK8ArcCvAKWArcCvAKVApYClwKNAowClwKYAo0CmAKPAo4CmAKlAo8CmwK6AqYCmwK5AroCjwKlArgCuAKlAqYCuAKmAroCnQKQApwCnQK9ApACuQKbApkCmQKaApwCoAK7Ar4CoAKhArsCkAK9ApECkQK9Ap4CowK8AqICowKVArwClAKiArwCqAKbAqcCqAKaApsClQKjApcCpQKkAqYCqQK9AqgCqQKeAr0CnQKoAr0CnwKpAr8CMQJDAjACQwI9AkACPQI7Aj8COwI6AjgCOgKqAqwCqgIzAjYCMwJDAjECQwI7Aj0COwKqAjoCqgJDAjMCQwKqAjsCpwKpAqgCqQKgAr4CoAKjAqICowKnAqQCpwKgAqkCoAKnAqMCwALCAsECwwLFAsQCxgLIAscCyQLLAsoCzALOAs0CzwLRAtAC0gLUAtMC1QLXAtYC2ALaAtkC2wLdAtwC3gLgAt8C4QLjAuIC5ALmAuUC5wLpAugC6gLsAusC7QLvAu4C8ALyAvEC8QLyAvMC9AL2AvUC9QL2AvcC+AL6AvkC+QL6AvsC/AL+Av0C/QL+Av8CAAMCAwEDAQMCAwMDBAMGAwUDBQMGAwcDCAMKAwkDCQMKAwsDDAMOAw0DDQMOAw8DEAMSAxEDEQMSAxMDFAMWAxUDFQMWAxcDGAMaAxkDGQMaAxsDHAMeAx0DHQMeAx8DIAMiAyEDIQMiAyMDJAMmAyUDJQMmAycDKAMqAykDKQMqAysDLAMuAy0DLQMuAy8DMAMyAzEDMQMyAzMDNAM2AzUDNQM2AzcDOAM6AzkDOQM6AzsDPAM+Az0DPQM+Az8DQANCA0EDQQNCA0MDRANGA0UDRQNGA0cDSANKA0kDSQNKA0sDTANOA00DTQNOA08DUANSA1EDUQNSA1MDVANWA1UDVQNWA1cDWANaA1kDWQNaA1sDXANeA10DXQNeA18DYANiA2EDYQNiA2MDZANmA2UDZQNmA2cDaANqA2kDaQNqA2sDbANuA20DbQNuA28DcANyA3EDcQNyA3MDdAN2A3UDdQN2A3cDeAN6A3kDeQN6A3sDfAN+A30DfQN+A38DgAOCA4EDgQOCA4MDhAOGA4UDhQOGA4cDiAOKA4kDiQOKA4sDjAOOA40DjQOOA48DkAOSA5EDkQOSA5MDlAOWA5UDlQOWA5cDmAOaA5kDmQOaA5sDnAOeA50DnQOeA58DoAOiA6EDoQOiA6MDpAOmA6UDpQOmA6cDqAOqA6kDqQOqA6sDrAOuA60DrQOuA68DsAOyA7EDsQOyA7MDtAO2A7UDtQO2A7cDuAO6A7kDuQO6A7sDvAO+A70DvQO+A78DwAPCA8EDwQPCA8MDxAPGA8UDxQPGA8cDyAPKA8kDyQPKA8sDzAPOA80DzQPOA88D0APSA9ED0QPSA9MD1APWA9UD1QPWA9cD2APaA9kD2QPaA9sD3APeA90D3QPeA98D4APiA+ED4QPiA+MD5APmA+UD5QPmA+cD6APqA+kD6QPqA+sD7APuA+0D7QPuA+8D8APyA/ED8QPyA/MD9AP2A/UD9QP2A/cD+AP6A/kD+QP6A/sD/AP+A/0D/QP+A/8DAAQCBAEEAQQCBAMEBAQGBAUEBQQGBAcECAQKBAkECQQKBAsEDAQOBA0EDQQOBA8EEAQSBBEEEQQSBBMEFAQWBBUEFQQWBBcEGAQaBBkEGQQaBBsEHAQeBB0EHQQeBB8EIAQiBCEEIQQiBCMEJAQmBCUEJQQmBCcEKAQqBCkEKQQqBCsELAQuBC0ELQQuBC8EMAQyBDEEMQQyBDMENAQ2BDUENQQ2BDcEOAQ6BDkEOQQ6BDsEPAQ+BD0EPQQ+BD8EQARCBEEEQQRCBEMERARGBEUERQRGBEcESARKBEkESQRKBEsETAROBE0ETQROBE8EUARSBFEEUQRSBFMEVARWBFUEVQRWBFcEWARaBFkEWQRaBFsEXAReBF0EXQReBF8EYARiBGEEYQRiBGMEZARmBGUEZQRmBGcEaARqBGkEaQRqBGsEbARuBG0EbQRuBG8EcARyBHEEcQRyBHMEdAR2BHUEdQR2BHcEeAR6BHkEeQR6BHsEfAR+BH0EfQR+BH8EgASCBIEEgQSCBIMEhASGBIUEhQSGBIcEiASKBIkEiQSKBIsEjASOBI0EjQSOBI8EkASSBJEEkQSSBJMElASWBJUElQSWBJcEmASaBJkEmQSaBJsEnASeBJ0EnQSeBJ8EoASiBKEEoQSiBKMEpASmBKUEpQSmBKcEqASqBKkEqQSqBKsErASuBK0ErQSuBK8EsASyBLEEsQSyBLMEtAS2BLUEtQS2BLcEuAS6BLkEuQS6BLsEvAS+BL0EvQS+BL8EwATCBMEEwQTCBMMExATGBMUExQTGBMcEyATKBMkEyQTKBMsEzATOBM0EzQTOBM8E0ATSBNEE0QTSBNME1ATWBNUE1QTWBNcE2ATaBNkE2QTaBNsE3ATeBN0E3QTeBN8E4ATiBOEE4QTiBOME5ATmBOUE5QTmBOcE6ATqBOkE6QTqBOsE7ATuBO0E7QTuBO8E8ATyBPEE8wT1BPQE9gT4BPcE+QT7BPoE/AT+BP0E/wQBBQAFAgUEBQMFBQUHBQYFCAUKBQkFCwUNBQwFDgUQBQ8FEQUTBRIFFAUWBRUFFwUZBRgFGgUcBRsFHQUfBR4F"},{"name":"UpperArm.L","center":[0.273767,0.0797,-0.008397],"size":[0.179677,0.27837,0.092732],"nv":164,"nf":254,"v":"Vf3oCIoA0HX/AdtK/eIIEQD2fvIJ2/kA6AXh/2ZH5wm3BgHrBWIAaEjzAbcw/coInv/ye+IR29cA2AVl/2BEzxG3CP2hCDT/7HXSGduhALoF8/5WPbkZt9T8aAjW/uRtxCHbWgCQBY/+SDWmIbeW/CMIiv7bY7kp2wUAXAU8/jgqlim3UfzSB1H+0VewMNuk/x8F//0nHoswtwb8egcu/sVKqzjbO//cBNr9ExCEOLe4+x4HIv66PKlA28/+lQTN/QACgUC3bPvCBi7+ri6rSNtj/k4E2v3s9INItyP7aAZR/qMhsFDb/P0JBP/92eWKULfg+hUGiv6ZFLhY2579yAM8/sjYlVi3p/rLBdb+kQnDYNtM/Y4Dj/65y6Vgt3j6jgU0/4r/0WjbCf1eA/P+rMG4aLdX+mAFnv+F+OFw29j8OQNl/6O5znC3RPpCBREAgvTxeNu7/CAD4f+etOZ4t0D6NgWKAILyA4DbtPwVA2IAnLEAgLdL+jwFAgGD8xSH28H8FwPjAJ+yGYe3ZfpUBXUBh/Ylj9vj/CgDXwGltjGPt436fQXgAY39NZfbGf1GA9IBr71Hl7fA+rYFPQKUBUOf22D9cAM2Ar3GW5+3/vr8BYkCnRBOp9u1/aQDiALM0Wqnt0T7TAbCAqccV6/bFv7hA8UC3t52r7eP+6QG5QKzKVy323/+JATrAvHsfbe33fsAB/ECvjdev9vr/moE+AIF+n+/tyn8XQflAspFXMfbV/+xBOsCGQl8x7dy/LYHwgLVUlfP277/9wTFAiwXdc+3tfwJCIkC315P1tscADgFiAI9JGnWt+78Uwg9AuhpQ97bbgBxBTYCTC9a3rcc/ZAI4AHvcjbm27EAogXSAVk5R+a3Pv2/CHUB9Hkm7tviAMcFXwFiQTHut1H93AgCAfd9Ffbb/gDgBeMAZ0YZ9rdV/egIigBQYg3+2wYB6wViAGlHDf63+wKs/8P/dC7oCZIHA6j/JwB2LvMBkt0CqP9i/20t0BGSrgKb/wn/YSu6GZJwAoj/uv5SJqchkiYCbv96/kAglymS0gFP/0v+KxiLMJJ4ASv/Lf4VD4Q4khoBBP8j/v4GgUCSvgDc/i3+5/uESJJlALT+S/7R8YtQkhQAjv56/r7nl1iSzv9q/rr+rN6nYJKV/0v+Cf+f1rpokmz/Mv5i/5XP0HCSVP8f/sP/j8vneJJO/xT+JwCOxwCAklr/EP6MAJLGGIeSef8U/u0Amccwj5Kn/yH+RgGlykaXkuX/NP6UAbTOWZ+SLwBO/tQBxtRop5KDAG3+BALb3HSvkt4Akf4hAvHle7eSOwG4/isCCO5+v5KYAeD+IQIf+HvHkvABCP8EAjQDdM+SQQIu/9QBSAxo1pKHAlL/lAFZFVjeksACcf9GAWYeRuaS6QKK/+0AcCQw7pIBA53/jAB2KRj2kgcDqP8nAHcrDP6SOQTR/EP/czDoCW5IBMb8pP92L/QBbhkE1vzm/msx0BFu6APS/JD+XzC6GW6pA8f8RP5PLachbl4DtfwH/jwomCluCgOc/Nn9JyKMMG6wAn78vP0RGoU4blQCXPyz/foRgkBu+QE2/Lz94wiFSG6iAQ/82f3N/oxQblQB6PsH/rr0l1huEAHC+0T+qeqnYG7bAJ/7kP6b4blobrUAgfvm/pHZz3BuoABn+0P/jNPneG6dAFX7pP+Lzv+AbqwASfsFAI/LGIduzABF+2MAl8ovj279AEj7uQCjy0WXbjwBU/sEAbPOWJ9uhwFl+0IBxtNop27bAX77cAHb2XOvbjUCnPuMAfLherdukQK/+5YBCep9v27sAuT7jAEf9HrHbkMDC/xwATX+c89ukQMy/EIBSQho1m7UA1j8BAFaEVjebgoEe/y5AGcaReZuMASa/GMAcSIw7m5FBLP8BQB2KBj2bkgExvyk/3crDP5uswVG+H7+eCLmCUqVBU34J/5vJM8RSmcFTvjX/WMluRlKKwVK+JD9UyOnIUrkBD/4V/1AIJcpSpMEL/gs/SocjDBKPQQa+BH9ExaEOErkAwH4CP38D4JASowD5vcR/eQIhEhKOQPI9yz9zQCLUErtAqr3V/2595dYSqsCi/eQ/afvp2BKdwJv99f9mei6aEpRAlX3J/6P4c9wSjsCPvd+/ona53hKNwIt99n+iNb/gEpFAiD3NP+M0hiHSmMCGfeL/5TQL49KkQIY99v/oNBFl0rMAhz3IgCx0lifShQDJ/dbAMTVZ6dKZAM394YA2tlzr0q6A0z3oQDx33q3ShMEZfeqAAnmfL9KawSA96EAIO15x0q+BJ73hgA39XLPSgoFvPdbAEv9Z9ZKTAXb9yIAXAZX3kqBBff32/9qDUTmSqYFEfiL/3QULu5KvAUo+DT/ehoX9krABTn42f57HQv+Sg==","f":"AAACAAEAAAADAAIAAQAFAAQAAQACAAUABAAHAAYABAAFAAcABgAJAAgABgAHAAkACAALAAoACAAJAAsACgANAAwACgALAA0ADAAPAA4ADAANAA8ADgARABAADgAPABEAEAATABIAEAARABMAEgAVABQAEgATABUAFAAXABYAFAAVABcAFgAZABgAFgAXABkAGAAbABoAGAAZABsAGgAdABwAGgAbAB0AHAAfAB4AHAAdAB8AHgAhACAAHgAfACEAIAAjACIAIAAhACMAIgAlACQAIgAjACUAJAAnACYAJAAlACcAJgApACgAJgAnACkAKAArACoAKAApACsAKgAtACwAKgArAC0ALAAvAC4ALAAtAC8ALgAxADAALgAvADEAMAAzADIAMAAxADMAMgA1ADQAMgAzADUANAA3ADYANAA1ADcANgA5ADgANgA3ADkAOAA7ADoAOAA5ADsAOgA9ADwAOgA7AD0APAA/AD4APAA9AD8APgBBAEAAPgA/AEEAAwBCAAIAAwBDAEIAAgBEAAUAAgBCAEQABQBFAAcABQBEAEUABwBGAAkABwBFAEYACQBHAAsACQBGAEcACwBIAA0ACwBHAEgADQBJAA8ADQBIAEkADwBKABEADwBJAEoAEQBLABMAEQBKAEsAEwBMABUAEwBLAEwAFQBNABcAFQBMAE0AFwBOABkAFwBNAE4AGQBPABsAGQBOAE8AGwBQAB0AGwBPAFAAHQBRAB8AHQBQAFEAHwBSACEAHwBRAFIAIQBTACMAIQBSAFMAIwBUACUAIwBTAFQAJQBVACcAJQBUAFUAJwBWACkAJwBVAFYAKQBXACsAKQBWAFcAKwBYAC0AKwBXAFgALQBZAC8ALQBYAFkALwBaADEALwBZAFoAMQBbADMAMQBaAFsAMwBcADUAMwBbAFwANQBdADcANQBcAF0ANwBeADkANwBdAF4AOQBfADsAOQBeAF8AOwBgAD0AOwBfAGAAPQBhAD8APQBgAGEAPwBiAEEAPwBhAGIAQwBjAEIAQwBkAGMAQgBlAEQAQgBjAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAYQCDAGIAYQCCAIMAZACEAGMAYwCFAGUAZQCGAGYAZgCHAGcAZwCIAGgAaACJAGkAaQCKAGoAagCLAGsAawCMAGwAbACNAG0AbQCOAG4AbgCPAG8AbwCQAHAAcACRAHEAcQCSAHIAcgCTAHMAcwCUAHQAdACVAHUAdQCWAHYAdgCXAHcAdwCYAHgAeACZAHkAeQCaAHoAegCbAHsAewCcAHwAfACdAH0AfQCeAH4AfgCfAH8AfwCgAIAAgAChAIEAgQCiAIIAggCjAIMAAAA8AD4APAA4ADoAOAA0ADYANAAwADIAMAAsAC4ALAAoACoAKAAkACYAJAAgACIAIAAcAB4AHAAYABoAGAAUABYAFAAQABIAEAAMAA4ADAAIAAoACAAEAAYABAAAAAEAAAA4ADwAOAAwADQAMAAoACwAKAAgACQAIAAYABwAGAAQABQAEAAIAAwACAAAAAQAAAAwADgAMAAgACgAIAAQABgAEAAAAAgAAAAgADAAIAAAABAA"},{"name":"Forearm.L","center":[0.344864,-0.109293,-0.037795],"size":[0.124928,0.313787,0.108324],"nv":1169,"nf":1188,"v":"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","f":"AAACAAEAAwABAAQABQAEAAYABwAGAAgACQAIAAoACwAKAAwADQAMAA4ADwAOABAAEQAQABIAEwASABQAFQAUABYAFwAWABgAGQAYABoAGwAaABwAHQAcAB4AHwAeACAAIQAgACIAIwAiACQAJQAkACYAJwAmACgAKQAoACoAKwAqACwALQAsAC4ALwAuADAAMQAwADIAMwAyADQANQA0ADYANwA2ADgAOQA4ADoAOwA6ADwAPQA8AD4APwA+AEAAAgBBAAEAAgBCAEEAAQBDAAQAAQBBAEMABABEAAYABABDAEQABgBFAAgABgBEAEUACABGAAoACABFAEYACgBHAAwACgBGAEcADABIAA4ADABHAEgADgBJABAADgBIAEkAEABKABIAEABJAEoAEgBLABQAEgBKAEsAFABMABYAFABLAEwAFgBNABgAFgBMAE0AGABOABoAGABNAE4AGgBPABwAGgBOAE8AHABQAB4AHABPAFAAHgBRACAAHgBQAFEAIABSACIAIABRAFIAIgBTACQAIgBSAFMAJABUACYAJABTAFQAJgBVACgAJgBUAFUAKABWACoAKABVAFYAKgBXACwAKgBWAFcALABYAC4ALABXAFgALgBZADAALgBYAFkAMABaADIAMABZAFoAMgBbADQAMgBaAFsANABcADYANABbAFwANgBdADgANgBcAF0AOABeADoAOABdAF4AOgBfADwAOgBeAF8APABgAD4APABfAGAAPgBhAEAAPgBgAGEAQgBiAEEAQgBjAGIAQQBkAEMAQQBiAGQAQwBlAEQAQwBkAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAgQBiAGMAYgBlAGQAZQBnAGYAZwBpAGgAaQBrAGoAawBtAGwAbQBvAG4AbwBxAHAAcQBzAHIAcwB1AHQAdQB3AHYAdwB5AHgAeQB7AHoAewB9AHwAfQB/AH4AfwCBAIAAgQBlAGIAZQBpAGcAaQBtAGsAbQBxAG8AcQB1AHMAdQB5AHcAeQB9AHsAfQCBAH8AgQBpAGUAaQBxAG0AcQB5AHUAeQCBAH0AgQBxAGkAcQCBAHkAgwCFAIQAhgCIAIcAhQCKAIkAhACLAIYAhgCLAIgAiwCFAIwAjQCPAI4AiQCQAIwAiQCRAJAAjgCSAJEAjACUAJMAkACRAJIAlACQAJUAkgCPAJYAlACVAJcAmACUAJcAmQCSAJoAlwCbAJgAlwCZAJsAnACYAJ0AngCfAI8AmQCgAJsAjwCfAJYAoACZAJoAoQCjAKIAmwCgAJ0AoACaAKQAoAClAJ0AoQCcAKYAlgCnAJoAnACdAKYApACaAKcAnQClAKYApQCgAKQApwCWAJ8AoQCoAKMApQCkAKkApgCqAKgAqQCkAKsApwCfAKsApQCsAKoArACpAK0AqgCsAKgAqACuAKMArACtAK8ArQCrALAAsQCzALIAtAC2ALUAtwC0ALUAuAC6ALkAsQC7ALoAsgC8ALsAtQC+AL0AtQC9AL8AvAC/AIMAvwC9AMAAwQC+AI0AvwDAAIMAvACDAMIAvQDBAMAAwgCDAIQAwACKAIMAjQCOAMEAwgCGAIcAgwCKAIUAigDBAIkAhACFAIsAwQCOAIkAjgCRAIkAiQCMAIUAhwCIAMMAjgCPAJIAiACLAJMAiACTAMMAjACTAIsAjACQAJQAwwChAIcAkACSAJUAkwDEAMMAkwCYAMQAlACYAJMAlQCZAJcAkgCZAJUAwwDEAKEAkgCWAJoAmACcAMQAxACcAKEAmwCdAJgApgCoAKEApQCqAKYApACnAKsAqQCrAK0AqQCsAKUAnwCwAKsArACuAKgAnwDFALAArACvAMYAxwCNAL4AsQC6ALgAvgC1ALYAsgC7ALEAtwC1AL8AuwDCALoAvgDBAL0AvwCyALcAvwC8ALIAuwC8AMIAwQCKAMAAwgCHALoAwgCEAIYAyADKAMkAywDNAMwAyQDOAMsAygDQAM8AywDOAM0AzgDKANEA0gDUANMAzwDVANEAzwDWANUA0wDXANYA0QDZANgA1QDWANcA2QDVANoA1wDUANsA2QDaANwA3QDZANwA3gDXAN8A3ADgAN0A3ADeAOAA4QDdAOIA3gDjAOAA5ADlANQA4wDeAN8A1ADlANsA4ADjAOIA5gDoAOcA4wDfAOkA6QDfAOoA4wDrAOIA5gDhAOwA2wDqAN8A4QDiAOwA6wDjAOkA6gDbAOUA4gDrAOwA5gDtAOgA6wDpAO4A7ADvAO0A7gDpAPAA6gDlAPAA6wDxAO8A7wDxAO0A8QDuAPIA8gDwAPMA7QD0AOgA8QDyAPUA9gD4APcA+QD7APoA/AD5APoA/QD/AP4A9wABAQAB9gAAAf8A+gADAQIB+gACAQQBAQEEAcgABQEDAdIABAEGAcgABAECAQYBAQHIAAcBAgEFAQYBBgHQAMgABwHIAMkABwHLAMwA0gDTAAUB0AAFAc8AyADQAMoAyQDKAM4ABQHTAM8A0wDWAM8AzwDRAMoA0wDUANcAzQDOANgAzADNAAgB0QDYAM4AzQDYAAgB0QDVANkACAHmAMwA1QDXANoA2QDdANgA2AAJAQgB2ADdAAkB2gDeANwA1wDeANoACAEJAeYA1wDbAN8A3QDhAAkBCQHhAOYA4ADiAN0A7ADtAOYA6QDqAPAA6wDvAOwA7gDxAOsA7gDwAPIA5QDzAPAA8QD0AO0A8QD1AAoB5QALAfMADAHSAAMB9gD/AP0AAwH6APsA9wAAAfYA/AD6AAQBAAEHAf8AAwEFAQIBBAH3APwABAEBAfcAAAEBAQcBBwHMAP8ABQHQAAYBBwHJAMsADQEPAQ4BEAESAREBDwEUARMBDgEVARABEAEVARIBFgEYARcBFQEPARkBEwEbARoBEwEaARkBFwEcARsBGQEeAR0BGgEbARwBHgEaAR8BHAEYASABHgEfASEBIgEeASEBIgEkASMBJQEcASYBIQElAScBIQEnASQBKAEpARgBJQEqAScBGAEpASABKgElASYBKwEtASwBJwEqAS4BKgEmAS8BMAEuATEBLwEmATIBKwEwATEBIAEyASYBLgEzATEBMwEqAS8BMgEgASkBKwE0AS0BNQEvATYBMwEvATUBMQE3ATQBMgEpATYBMwE4ATcBOAE1ATkBNwE4ATQBNAE6AS0BOAE5ATsBOQE2ATwBPQE/AT4BQAFCAUEBQwFAAUEBRAFGAUUBPQFHAUYBPgFIAUcBQQFKAUkBQQFJAUsBSAFLAQ0BSwFJARQBTAFKARYBSwEUAQ0BSAENAU0BSQFMARQBTQENAQ4BSwE+AUMBSwFIAT4BTQEQAREBFgEXAUwBDQEUAQ8BFAFMARMBDgEPARUBTAEXARMBFwEbARMBEwEZAQ8BEQESAU4BFwEYARwBEgEVAR0BEgEdAU4BGQEdARUBGQEaAR4BTgErAREBGgEcAR8BHQEjAU4BHQEiASMBHgEiAR0BHwElASEBHAElAR8BTgEjASsBHAEgASYBIgEhASQBJAEwASMBIwEwASsBJwEuASQBJAEuATABKgEzAS4BMQE0ASsBMwE3ATEBLwEyATYBNQE2ATkBNQE4ATMBOAE6ATQBKQE8ATYBKQFPATwBOAE7AVABUQFSAUoBPQFGAUQBSgFBAUIBPgFHAT0BQwFBAUsBRwFNAUYBSgFMAUkBRwFIAU0BTQERAUYBTQEOARABUwFVAVQBVgFYAVcBWQFbAVoBWwFdAVwBVAFeAVcBVgFXAV8BVQFaAWABYQFjAWIBZAFlAWMBXAFnAWYBXgFVAWgBVwFpAV8BXwFqAWUBaQFeAWsBaQFsAWoBbAFrAW0BXAFvAW4BYgFlAXABZwFxAWYBagFsAXABaAFgAW4BaAFyAW0BaAFuAXMBYgF0AWEBdQFtAXYBZgF3AW8BcgFzAXgBcQF6AXkBeAFzAXsBYQF0AXwBdQF+AX0BcwFvAXcBdQF2AX4BfwGAAXQBfwF9AYEBfgF4AYIBewF3AYMBhAF+AYUBhgFxAYcBcQF5AYcBiAGFAYkBiQGLAYoBiAGNAYwBiwGOAYoBiQGPAYgBjgGDAZABigGOAZEBjwGSAY0BkAGHAZMBigGUAY8BigGRAZQBhwGVAZMBlgGNAZcBkAGTAZEBmAGaAZkBmwGcAXkBkwGdAZEBmQGWAZ4BkQGfAZQBeQGgAZUBnwGRAZ0BnQGTAaEBlgGXAZ4BmAGjAaIBkgGlAaQBnwGnAaYBpgGoAaUBmQGeAakBlQGqAaEBngGkAasBrAGhAa0BpQGuAasBrQGhAaoBqAGmAacBqgGVAaABmQGvAaMBqAGnAbABqQGxAa8BsAGsAbIBrgGzAbEBrgGoAbMBqAG0AbMBrQGqAbUBqgG2AbUBsQG3Aa8BqgGgAbYBsQG4AbcBsgGtAbUBswG5AbgBrwG3AboBuwG0AbwBuAG9AbcBuAG5Ab0BvgG1Ab8BvAHBAcABwQG+Ab8BtwHCAboBuwHAAbkBuwG8AcABwwHFAcQBxgHIAccByQHLAcoBzAHOAc0BywHPAcoB0AHJAcoBzgHMAdEB0gHUAdMB1QHGAdYBzQHOAdcBxwHYAdYBxwHSAdgB1QHWAdEB0wHQAdkBzwHbAdoB2wHFAdoB2QHKAdwB2AHeAd0BzwHaAdwB2gHfAdwB3gHhAeAB4gHcAd8B4wHdAeQBXQHFAWcB4gHlAeAB4gHfAeUB3gFYAeYB3wFZAeUBWQFdAVsBWAHgAVQBYQHRAWMB5AHmAWQB5QFaAVMB5gFYAVYBZwFcAV0BWgFVAVMBVAFXAVgBeAF2AXIBeAF+AXYBVAFVAV4BVgFfAWQBYQF8Ac4BWgFbAWABVwFeAWkBWwFcAWABYwFlAWIBXwFlAWQBVQFgAWgBXgFoAWsBXwFpAWoBaQFrAWwBXAFuAWABagFwAWUBZgFvAVwBaAFtAWsBZwF6AXEBaAFzAXIBbAFtAXUBbgFvAXMBYgF/AXQBYgFwAX8BbQFyAXYBZgFxAXcBcAFsAX0BcAF9AX8BdQF9AWwB5wF4AXsB5wGCAXgBfgGEAX0BcwF3AXsBdAGYAXwBfwGBAYABdwFxAYYBjgGCAecBjgGLAYIBhAGBAX0BewGDAecBhgGDAXcBfgGCAYUBgQGMAYABgQGIAYwBhAGIAYEBiwGFAYIBiwGJAYUBgwGOAecBhQGIAYQBdAGaAZgBgAGaAXQBlgGaAYwBlgGZAZoBgAGMAZoBgwGHAZABhgGHAYMBjQGWAYwBkAGRAY4BiAGPAY0BigGPAYkBpQGUAaYBpQGSAZQBhwF5AZUBkgGXAY0BlAGSAY8BeQGcAaABkgGkAZcBnwGmAZQBlwGkAZ4BrAGfAZ0BrAGnAZ8BlQGhAZMBmAGZAaMBnQGhAawBvgG0AbIBvgG8AbQBngGrAakBpQGrAaQBpQGoAa4BqQGvAZkBpwGsAbABqwGxAakBrgGxAasBrAGtAbIBsAGyAbQBqAGwAbQBnAG2AaABswG4AbEB4gHTAdkB4gHhAdMBsgG1Ab4BswG7AbkBrwG6AaMBtAG7AbMBtgG/AbUBvQHoAbcBvAG+AcEB6AHCAbcBuQHpAb0BuQHAAekBtgHqAb8ByQHQAdQBwwHrAcUB0gHHAcgBZAHjAeQBZAFjAeMB1QHRAcwB2wHPAcsB1AHQAdMBxAHFAdsBxwHWAcYB0AHKAdkB0gHTAdgBygHPAdwB1gHjAdEB4QHYAdMB4QHeAdgB2AHdAdYB2QHcAeIB3QHjAdYB2gFdAd8BxQFdAdoB4QHiAeAB3QHeAeYBxQHrAWcB5gHkAd0B3gHgAVgBzgHRAWEB3wFdAVkB4wFjAdEB4AFTAVQB5QFTAeABWQFaAeUB5gFWAWQB7AHuAe0B7wHxAfAB7gHzAfIB7QH0Ae8B7wH0AfEB9QH3AfYB9AHuAfgB8gH2AfkB8gH5AfgB+AH7AfoB+QH2AfwB+wH5Af0B/AH3Af4B+wH9Af8BAAL7Af8BAAICAgECAwL8AQQC/wEDAgUC/wEFAgICAwIGAgUCBwIIAvcB9wEIAv4BBgIDAgQCCQILAgoCBQIGAgwCBgIEAg0CDgIMAg8CDQIEAhACCQIOAg8C/gEQAgQCDAIRAg8CEQIGAg0CEAL+AQgCCQISAgsCEwINAhQCEQINAhMCDwIVAhICEAIIAhQCEQIWAhUCFgITAhcCFQIYAhICFQIWAhgCFwIUAhkCEgIYAgsCGgIcAhsCHQIfAh4CIAIhAh8CIgIbAiMCIgIkAiECHAImAiUCHAIlAiMCJAIiAicCKAImAvUBIwLsAScCIwIlAuwBJQIoAuwBKQInAuwBKgIpAu8B7AHtASkCKgLvAfAB9QH2ASgC7AHzAe4B8wEoAvIB7QHuAfQBKAL2AfIB8gH4Ae4B8AHxASsC9gH3AfwB8QH0AfoB8QH6ASsC+AH6AfQB+AH5AfsBKwIJAvAB+QH8Af0B+gEBAisC+gEAAgEC+wEAAvoB/QEDAv8B/AEDAv0BKwIBAgkC/AH+AQQCAAL/AQICAgIOAgECAQIOAgkCBQIMAgICAgIMAg4CBgIRAgwCDwISAgkCEQIVAg8CDQIQAhQCEwIUAhcCEwIWAhECCAIZAhQCFgIsAhgCCAItAhkCGgIbAi4CLwIwAiYCLgIbAiICIAIfAh0CIgIhAiACGwIcAiMCIQIqAh8CIgIjAicCIQIkAikCJgIoAiUCJAInAikCKQIqAiECKALzAewBKgLwAR8CKQLtAe8BMQIzAjICNAI2AjUCNwI5AjgCOgI8AjsCPQI/Aj4CQAJCAkECQwJFAkQCRgJIAkcCSQJLAkoCTAJOAk0CTwJRAlACUgJUAlMCVQJXAlYCWAJaAlkCWwJdAlwCXgJgAl8CYQJjAmICYgJjAmQCZQJnAmYCZgJnAmgCaQJrAmoCagJrAmwCbQJvAm4CbgJvAnACcQJzAnICcgJzAnQCdQJ3AnYCdgJ3AngCeQJ7AnoCegJ7AnwCfQJ/An4CfgJ/AoACgQKDAoICggKDAoQChQKHAoYChgKHAogCiQKLAooCigKLAowCjQKPAo4CjgKPApACkQKTApICkgKTApQClQKXApYClgKXApgCmQKbApoCmgKbApwCnQKfAp4CngKfAqACoQKjAqICogKjAqQCpQKnAqYCpgKnAqgCqQKrAqoCqgKrAqwCrQKvAq4CrgKvArACsQKzArICsgKzArQCtQK3ArYCtgK3ArgCuQK7AroCugK7ArwCvQK/Ar4CvgK/AsACwQLDAsICwgLDAsQCxQLHAsYCxgLHAsgCyQLLAsoCygLLAswCzQLPAs4CzgLPAtAC0QLTAtIC0gLTAtQC1QLXAtYC1gLXAtgC2QLbAtoC2gLbAtwC3QLfAt4C3gLfAuAC4QLjAuIC4gLjAuQC5QLnAuYC5gLnAugC6QLrAuoC6gLrAuwC7QLvAu4C7gLvAvAC8QLzAvIC8gLzAvQC9QL3AvYC9gL3AvgC+QL7AvoC+gL7AvwC/QL/Av4C/gL/AgADAQMDAwIDAgMDAwQDBQMHAwYDBgMHAwgDCQMLAwoDCgMLAwwDDQMPAw4DDgMPAxADEQMTAxIDEgMTAxQDFQMXAxYDFgMXAxgDGQMbAxoDGgMbAxwDHQMfAx4DHgMfAyADIQMjAyIDIgMjAyQDJQMnAyYDJgMnAygDKQMrAyoDKgMrAywDLQMvAy4DLgMvAzADMQMzAzIDMgMzAzQDNQM3AzYDNgM3AzgDOQM7AzoDOgM7AzwDPQM/Az4DPgM/A0ADQQNDA0IDQgNDA0QDRQNHA0YDRgNHA0gDSQNLA0oDSgNLA0wDTQNPA04DTgNPA1ADUQNTA1IDUgNTA1QDVQNXA1YDVgNXA1gDWQNbA1oDWgNbA1wDXQNfA14DXgNfA2ADYQNjA2IDYgNjA2QDZQNnA2YDZgNnA2gDaQNrA2oDagNrA2wDbQNvA24DbgNvA3ADcQNzA3IDcgNzA3QDdQN3A3YDdgN3A3gDeQN7A3oDegN7A3wDfQN/A34DfgN/A4ADgQODA4IDggODA4QDhQOHA4YDhgOHA4gDiQOLA4oDigOLA4wDjQOPA44DjgOPA5ADkQOTA5IDkgOTA5QDlQOXA5YDlgOXA5gDmQObA5oDmgObA5wDnQOfA54DngOfA6ADoQOjA6IDogOjA6QDpQOnA6YDpgOnA6gDqQOrA6oDqgOrA6wDrQOvA64DrgOvA7ADsQOzA7IDsgOzA7QDtQO3A7YDtgO3A7gDuQO7A7oDugO7A7wDvQO/A74DvgO/A8ADwQPDA8IDwgPDA8QDxQPHA8YDxgPHA8gDyQPLA8oDygPLA8wDzQPPA84DzgPPA9AD0QPTA9ID0gPTA9QD1QPXA9YD1gPXA9gD2QPbA9oD2gPbA9wD3QPfA94D3gPfA+AD4QPjA+ID4gPjA+QD5QPnA+YD5gPnA+gD6QPrA+oD6gPrA+wD7QPvA+4D7gPvA/AD8QPzA/ID8gPzA/QD9QP3A/YD9gP3A/gD+QP7A/oD+gP7A/wD/QP/A/4D/gP/AwAEAQQDBAIEAgQDBAQEBQQHBAYEBgQHBAgECQQLBAoECgQLBAwEDQQPBA4EDgQPBBAEEQQTBBIEEgQTBBQEFQQXBBYEFgQXBBgEGQQbBBoEGgQbBBwEHQQfBB4EHgQfBCAEIQQjBCIEIgQjBCQEJQQnBCYEJgQnBCgEKQQrBCoEKgQrBCwELQQvBC4ELgQvBDAEMQQzBDIEMgQzBDQENQQ3BDYENgQ3BDgEOQQ7BDoEOgQ7BDwEPQQ/BD4EPgQ/BEAEQQRDBEIEQgRDBEQERQRHBEYERgRHBEgESQRLBEoESgRLBEwETQRPBE4ETgRPBFAEUQRTBFIEUgRTBFQEVQRXBFYEVgRXBFgEWQRbBFoEWgRbBFwEXQRfBF4EXgRfBGAEYQRjBGIEZARmBGUEZwRpBGgEagRsBGsEbQRvBG4EcARyBHEEcwR1BHQEdgR4BHcEeQR7BHoEfAR+BH0EfwSBBIAEggSEBIMEhQSHBIYEiASKBIkEiwSNBIwEjgSQBI8E"},{"name":"Thigh.R","center":[-0.1,-0.384612,-0.000427],"size":[0.088,0.233619,0.088743],"nv":164,"nf":254,"v":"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","f":"AAACAAEAAAADAAIAAQAFAAQAAQACAAUABAAHAAYABAAFAAcABgAJAAgABgAHAAkACAALAAoACAAJAAsACgANAAwACgALAA0ADAAPAA4ADAANAA8ADgARABAADgAPABEAEAATABIAEAARABMAEgAVABQAEgATABUAFAAXABYAFAAVABcAFgAZABgAFgAXABkAGAAbABoAGAAZABsAGgAdABwAGgAbAB0AHAAfAB4AHAAdAB8AHgAhACAAHgAfACEAIAAjACIAIAAhACMAIgAlACQAIgAjACUAJAAnACYAJAAlACcAJgApACgAJgAnACkAKAArACoAKAApACsAKgAtACwAKgArAC0ALAAvAC4ALAAtAC8ALgAxADAALgAvADEAMAAzADIAMAAxADMAMgA1ADQAMgAzADUANAA3ADYANAA1ADcANgA5ADgANgA3ADkAOAA7ADoAOAA5ADsAOgA9ADwAOgA7AD0APAA/AD4APAA9AD8APgBBAEAAPgA/AEEAAwBCAAIAAwBDAEIAAgBEAAUAAgBCAEQABQBFAAcABQBEAEUABwBGAAkABwBFAEYACQBHAAsACQBGAEcACwBIAA0ACwBHAEgADQBJAA8ADQBIAEkADwBKABEADwBJAEoAEQBLABMAEQBKAEsAEwBMABUAEwBLAEwAFQBNABcAFQBMAE0AFwBOABkAFwBNAE4AGQBPABsAGQBOAE8AGwBQAB0AGwBPAFAAHQBRAB8AHQBQAFEAHwBSACEAHwBRAFIAIQBTACMAIQBSAFMAIwBUACUAIwBTAFQAJQBVACcAJQBUAFUAJwBWACkAJwBVAFYAKQBXACsAKQBWAFcAKwBYAC0AKwBXAFgALQBZAC8ALQBYAFkALwBaADEALwBZAFoAMQBbADMAMQBaAFsAMwBcADUAMwBbAFwANQBdADcANQBcAF0ANwBeADkANwBdAF4AOQBfADsAOQBeAF8AOwBgAD0AOwBfAGAAPQBhAD8APQBgAGEAPwBiAEEAPwBhAGIAQwBjAEIAQwBkAGMAQgBlAEQAQgBjAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAYQCDAGIAYQCCAIMAZACEAGMAYwCFAGUAZQCGAGYAZgCHAGcAZwCIAGgAaACJAGkAaQCKAGoAagCLAGsAawCMAGwAbACNAG0AbQCOAG4AbgCPAG8AbwCQAHAAcACRAHEAcQCSAHIAcgCTAHMAcwCUAHQAdACVAHUAdQCWAHYAdgCXAHcAdwCYAHgAeACZAHkAeQCaAHoAegCbAHsAewCcAHwAfACdAH0AfQCeAH4AfgCfAH8AfwCgAIAAgAChAIEAgQCiAIIAggCjAIMAAAA8AD4APAA4ADoAOAA0ADYANAAwADIAMAAsAC4ALAAoACoAKAAkACYAJAAgACIAIAAcAB4AHAAYABoAGAAUABYAFAAQABIAEAAMAA4ADAAIAAoACAAEAAYABAAAAAEAAAA4ADwAOAAwADQAMAAoACwAKAAgACQAIAAYABwAGAAQABQAEAAIAAwACAAAAAQAAAAwADgAMAAgACgAIAAQABgAEAAAAAgAAAAgADAAIAAAABAA"},{"name":"Shin.R","center":[-0.114169,-0.526613,-0.052916],"size":[0.108712,0.258827,0.190831],"nv":1099,"nf":1078,"v":"9AISBrICfvTzAW5tAqkBjAJ77ugJSncCsQHtAn3v9AFK6QIUBkUCfPXnCW5QAqMBLwJ07NARSskCFwbdAXX1zxFuIQKfAdkBaOu6GUqWAhoGfQFp97kZbuMBnQGOAVjrpyFKUQIfBigBWfimIW6XAZ0BUAFF65cpSv0BJAbjAEb5liluQQGfASMBL+yMMEqdASkGrwAw+4swbuQAowEGARfthThKNAEvBpAAGPyDOG6DAKkB/QD/7oJASsgANQaFAAD9gUBuIgCxAQYB5vCFSEpbADoGkADn/oNIbsX/ugEjAc/yjFBK8/8/Bq8Az/+LUG5v/8QBUAG59ZdYSpP/RAbjALoAllhuJP/PAY4BpvinYEo+/0cGKAGmAaZgbuf+2gHZAZb6umhK+f5KBn0BlwG5aG66/uUBLwKL/dBwSsb+TAbdAYsBz3Bunv7vAYwCg//oeEqm/kwGRQKEAed4bpX++AHtAoECAIBKm/5MBrICgQD/gG6f/gACTgOEBBmHSqb+SgYfA4MAGIduvP4GAqsDiwUxj0rF/kcGhwOK/zCPbuv+CwIBBJcGR5dK+f5EBugDlv1Gl24p/w0CTASmB1qfSj7/PwY8BKb8WZ9udP8NAooEugdqp0qS/zoGgQS5+2mnbsv/CwK3BNAGda9K8v81BrUEz/l1r24oAAcC1AToBX23SlsALwbUBOf4fLduiQABAt0EAAR/v0rHACkG3wQA93+/buoA+QHUBBkCfMdKNAEkBtQEGfV8x25HAfABtwQx/3XPSpwBHwa1BDD1dc9unAHlAYoER/1p1kr8ARoGgQRG9GnWbucB2wFMBFr6Wt5KUQIXBjwEWvNZ3m4lAtABAQRp90bmSpYCFAboA2nzRuZuUgLFAasDdfUx7krJAhIGhwN18zDubm4CuwFOA3zyGfZK6QISBh8DfPMY9m53ArEB7QJ98Q3+SsMBD/0qA3zw6AklzAEW/X0DfvH0ASWrAQr92wJ18NARJYMBBv2SAmnvuhklTQEF/VECWe+nISUNAQX9HAJG8JcpJcMACP31ATDxizAlcwAM/d0BGPOEOCUgABP91QH/9YFAJc7/Gv3dAeb3hEglfv8j/fUBz/mLUCU1/y39HAK5/JdYJfX+N/1RAqb+p2Alwf5B/ZIClgG6aCWa/kv92wKKA9BwJYP+VP0qA4MF6Hgle/5d/X0DgQcBgCWE/mP90AOECBmHJZ3+af0gBIsJMY8lxP5s/WkElwlHlyX6/m39qQSnCVqfJTr/bf3eBLoJaqclhP9q/QUF0Ah1ryXU/2b9HQXoBn23JScAYP0lBQAEf78legBY/R0FGQJ9xyXJAE/9BQUx/3XPJRIBRv3eBEb9atYlUgE7/akEWfpa3iWGATH9aQRp+EfmJa0BJ/0gBHX1Me4lxQEe/dADfPMa9iXMARb9fQN+8w3+JaMBjfsqA1Oi7gkBqwGN+30DMov6AQGLAY/72gJOot0RAWQBk/uRAkWjzRkBLwGX+1ACOqS+IQHvAJz7GwIspbMpAaUAovv0ARymqjABVgCp+9sBC6ilOAEDALD70wH5qaNAAbD/t/vbAeerpUgBYP+9+/QB1qyqUAEX/8T7GwLGrrNYAdf+yftQArivvmABov7N+5ECrLDNaAF7/tH72gKksN1wAWL+0/sqA56x7ngBWv7T+30DnbEAgAFi/tP70AOesRKHAXv+0fsgBKSwI48Bov7N+2oErLAzlwHX/sn7qgS4r0KfARf/xPvfBMauTacBYP+9+wcF1qxWrwGw/7f7HwXnq1u3AQMAsPsnBfmpXb8BVgCp+x8FC6hbxwGlAKL7BwUcplbPAe8AnPvfBCylTdYBLwGX+6oEOqRC3gFkAZP7agRFozPmAYsBj/sgBE6iI+4BowGN+9ADU6IS9gGrAY37fQN+9gz+Aaj/mviDBPCPOMWhMAAG+UYFCZxNvJJYAFv4+wMMii25qeUAJvgNAx2JIKyxbP8k+DED7YchzLPK/+n5/AXxz3TBexMAifobBgYPfr5r4QCu+bUFMMBjtIA8AJ37cwUIXlW8Tu8AJ/urBTA/Y7RbWP8Z+9AF3D9ox1weAen7tgQuZD+vRX0BZPqPBU79ZK5vYwBV/EcEDXQzuThFANb8qAIGfBu4IEABefxOAylzJKcxEQH69/gBIocSobsWANP33gEDghK8xXIB0vhSBDecN6qZbwAK/UkBC34MqRMQAdj89QEieROgIDYCjPliBF7DPKKF3gFG+8cEVj5Gp1g6Amv6vgRpBEikbfEB6PvKA0heL6JFoQJ7+0sDZEIpmFIMAln8YgJEaBmXNyACsvj4AkqeIpqd2QJo+pYDdQEwmG4MAlv4xAFAlBKRqhAB1fdKAB+FA4TGKQPh+VECd90dj3zWAgX52QFhsRaOlCoB9fwHACF7AH0ZGgM7+yECcjIXjlhKA5X6/wF8CxeNaRkCPfhgAEGTA4SuWgOy+cgAedkHhYB/AMH3S/8Ogvhlzvb/uPeZAP+BBcPU/QIB+QMAY7D/f5Q3ABj9ZAAGfwKoBtUC9vvqAF9UCoZEewO4+hgAfhIBgGfmAan8oQA7cAaHKskBs/w0/zdy93UotgIY/Fv/V1z3eT9PA+H5hv564e11fMQBIvjj/jaN9nG0TwEF+Dr+JojsYrpCAn74Qv5Km+1upDcDXPv+/nE59HhWNwPE+sr9ehbkcGSHAsT7Hv1cUN1oSs4CvPqE/HMXz2ZmFALw+ln7YCm3W2B+Ag75EP1bsNtnkpMBoPhq/DqX1VugOwLg+YD7ZNm8XXzYAuH5xfxy3dZofNkBePzD/Ttu5mYz1gHE++P7SVjJW0p0AUn5H/tArLlTiwQBAPtk+jY0mUxg0QBs+C/8HY3TTqciATr6Tfo/8ZJNc2YADv0W/wt+9lsPFgDW/Ff9A3zlQiETAdj8O/4gee1gIDQA+Pd2/QeE5Ua89gBV/Br8JHHUUTjaAMX7BfsmYbdLSmcAifld+hGznEWF9v+495kA/4EFTduE/8D3Xf/xgvofzk4A3/gd+wuXuUSYFgBc/Nb7AXTMQDXt/2D4FPz7itI+qZT/1/dT/vKD7jHFNwAY/WQABn8CQwFn/wv9F//vffUjEab/LvoQ+u/thDx08/6x+Xv6y7+hNIIW/+X4R/vam70zl87+d/hi/NWQ1SukJP9z/Gj84nTYMDMB/yX4Pf3hiOQqsu3+7Ptp+9ZlwDBF/f98+4D6/1uoQFF3/pb6m/qsDqEuaZL/G/s8+uc7kztdVf5H+yD7skO2K1eh/qv8xf3ZducgKvn9tPll+6XKuSeADf71+2n8uF/TI0T5/ej4fvyyptQhl3T97/om/JMkyR5gYP3h+Tj8kt3MHXwb/lz48f3EkuoYqoX++vdk/9SJ+Q27Kv6S/EX+w27uEjCC/cP7Iv2jT90ZSsf8Gftc/oor7A1cF/3N++r+nU70Ckns/vf8lv/devwMGM/8j/qy/YUH4hJr5fyy+dv9jNPlEYBs/cn4Pf6mqekQmmn9mvh8/6yg/AWgxPxv+bL/jsj8BYcK/qL8bwDFcAQEKYX8ZPoKAIEA/wNuhP/A913/8YL6/s6F/vr3ZP/Uifn8uwL/4vdtAeKFDeTBdP1A/AoArmEA/Dsz/eH7cAGiVA/zRxf9zfvq/p1O9P5KxPxv+bL/jsj8/YUW/Sj51QGYuRTwjmn9mvh8/6yg/P2e7P73/Jb/3Xr8/Rhn/wv9F//vffX4CoL/Dv3iAPJ+CdwPjP20+BoCrqIW7J7p/uH8sQHfehDiH8P8RPs4AYsxDPZX4fyW+sAChw0k7GmF/GT6CgCBAP/9cLb84fmYAYbhEvN8Cv6i/G8AxXAE+SwS/nD8LALAbBfnMzcAGP1kAAZ/AvEBb/2c+y8Dnkgn5k4u/eH5WQOP3CzmfE/+cfj7AsiSIN6nHv4s+PMAxpAJ87DE/Tf50wOpsTDfjT7+G/ykA8JnKts/Kf5q+7MErUVE11S3/rr4OwTOmDXTnaf+a/qnBbYBZ89uuv2V+pgElRBD3Gn8/b35xgSjz0fYfhL/XvlrBdGuVcuJRv+2/P4C6Xkf0CiG/2/8+gPudS7HMyz/7vvcBN5nQstFCwNC+Zn+ar3vdIx0/UD8CgCuYQAFO8P8RPs4AYsxDAFYHv4s+PMAxpAJAa72/7j3mQD/gQXt1y0BP/qM/dwMecdpqAG0+mf9Hi9yt1YWAif6SP1T/mCpbrMBL/sN/SJZVLQ+mgGv+yP8FnobqRYNAlP7jfxNWy2eNBkCY/kE/VTHTaaQaQGP+Xb9/st0v4pBAtX63/xiM0CeUI0CWfqQ/HgLKZJnZwGa+BD8/YMX1c7EAcb4dvwuky2ntroBn/iY+yaH/XXKlQKC+Q38d9gSiIwyAhL5cfxariaXojEC4/h5+1mm8niscgIa+8H7bkAEgEKrAnH6Zvt9EvJ4YJYCrPk9+3jf6HWDqwGz+An7H4zWU7tYAhT6Zvpq/7thcVUC8frR+mg30GhK+wF7+x37RmTdZCrmAQT7T/pDQqpTSigCbvlo+lfGuFyOrwEI+W36IaOwTKPTAUH68/k5CY9NamcBmvgQ/P2DF03bFgGi+G7714ntHMVxAdL55fkC4YVBfXwBq/so+wZ63k8YmgGv+yP8FnobQwEjAa37dPvcefEbE1QBqvr3+fEtij1YAgGB+R36y8ibM4wQATP7bPrUWbEwPJ4BRftq+hVhsEk3CAHn+Lv60prDK626AG/6K/qrFqQpYdEAcfsX+7hi3RgtngAF+7H6oUDJH0aLAM35a/qY6LwhfZcAJfnp+qO20xicQQCm+ib7iB/kDVk8AKT5UvuG4uwKhHkAGvmI+5q0+QWglQBY+8D7olUBBDMnAAz6AfyC+hEDbpUAWPvA+6JVAfo0SwDR+hf8iioV9VBBAKb6JvuIH+T+SjwApPlS+4bi7P2FcwBA+U38lcIf7Zh5ABr5iPuatPn9nicADPoB/IL6EfdyIwGt+3T73Hnx+g6aAa/7I/wWehvxAR4BqfsP/Nh3Ft8XtgA7+5b8rFQs4TmdANb67PygLUfeUeEAEPnK/LysQ9ii6AC4+AX8wZQU6rqBAOH5//yY7UffeloB7Pjh/PmZSsSrIAFS++j83l9NzDX9AZL7qvtEawB9I0sA0foX/IoqFQFY6AC4+AX8wZQUAa4WAaL4bvvXie39x8X/P/rb/dwMecdpQAC0+rb9Hi9yt1atACf6l/1T/mCpbkoAL/tc/SJZVLQ+MgCv+3L8FnobqRakAFP73PxNWy2eNLEAY/lT/VTHTaaQAQCP+cX9/st0v4rYANX6Lv1iM0CeUP//mvhf/P2DF9XOXADG+MX8LpMtp7ZSAJ/45vsmh/11yiQBWfrf/HgLKZJnLAGC+Vv8d9gSiIzKABL5wPxariaXosgA4/jI+1mm8nisCQEa+xD8bkAEgEJDAXH6tft9EvJ4YC4BrPmM+3jf6HWDQwCz+Fj7H4zWU7vwABT6tPpq/7thce0A8fog+2g30GhKkwB7+2z7RmTdZCp+AAT7nfpDQqpTSsAAbvm3+lfGuFyORwAI+bv6IaOwTKNqAEH6Qvo5CY9NaggA0vkz+gLhhUF9//+a+F/8/YMXTdut/6L4vfvXie0cxRMAq/t3+wZ63k8YMgCv+3L8FnobQwG7/637w/vcefEbE+v/qvpG+vEtij1Ymv+B+Wv6y8ibM4w2AEX7ufoVYbBJN6j/M/u7+tRZsTA8n//n+Ar70prDK61S/2/6efqrFqQpYWn/cftm+7hi3RgtI//N+br6mOi8IX0u/yX5OPujttMYnDb/Bfv/+qFAyR9G2P6m+nX7iB/kDVnT/qT5ofuG4uwKhCz/WPsP/KJVAQQzv/4M+lD8gvoRA24R/xr51/uatPkFoCz/WPsP/KJVAfo04v7R+mb8iioV9VDY/qb6dfuIH+T+StP+pPmh+4bi7P2FC/9A+Zz8lcIf7ZgR/xr51/uatPn9nr/+DPpQ/IL6Efdyu/+t+8P73Hnx+g4yAK/7cvwWehvxAbX/qftd/Nh3Ft8XTf87++X8rFQs4Tk0/9b6O/2gLUfeUXj/EPkZ/bysQ9iif/+4+FP8wZQU6roY/+H5Tv2Y7UffevL/7Pgw/fmZSsSruP9S+zf93l9NzDWUAJL7+PtEawB9I3//uPhT/MGUFAGu4v7R+mb8iioVAVit/6L4vfvXie39x1z+P/op/twMecdp1/60+gT+Hi9yt1ZF/yf65f1T/mCpbuL+L/ur/SJZVLQ+yv6v+8D8FnobqRY8/1P7Kv1NWy2eNEn/Y/mi/VTHTaaQmf6P+RP+/st0v4pw/9X6ff1iM0CeUJb+mvit/P2DF9XO8/7G+BT9LpMtp7bp/p/4Nfwmh/11yrz/Wfot/XgLKZJnxP+C+ar8d9gSiIxh/xL5Dv1ariaXomD/4/gX/Fmm8nisof8a+1/8bkAEgELa/3H6A/x9EvJ4YMb/rPnb+3jf6HWD2/6z+Kf7H4zWU7uH/xT6A/tq/7thcYT/8fpv+2g30GhKKv97+7v7RmTdZCoV/wT77PpDQqpTSlj/bvkG+1fGuFyO3v4I+Qr7IaOwTKMC/0H6kPo5CY9NaqD+0vmC+gLhhUF9lv6a+K38/YMXTdtF/qL4DPzXie0cxYP+qvqV+vEtij1Yq/6r+8X7BnreTxjK/q/7wPwWehtDAVL+rfsR/Nx58RsTMf6B+br6y8ibM4zO/kX7CPsVYbBJNz/+M/sJ+9RZsTA8N/7n+Fn70prDK63p/W/6yPqrFqQpYQH+cfu0+7hi3Rgtuv3N+Qj7mOi8IX3G/SX5h/ujttMYnM39BftO+6FAyR9GcP2m+sP7iB/kDVlr/aT58PuG4uwKhFb9DPqe/IL6EQNuqf0a+Sb8mrT5BaDE/Vj7XfyiVQEEM8T9WPtd/KJVAfo0ev3R+rT8iioV9VBw/ab6w/uIH+T+Smv9pPnw+4bi7P2Fov1A+er8lcIf7Zip/Rr5JvyatPn9nlb9DPqe/IL6EfdyUv6t+xH83Hnx+g7K/q/7wPwWehvxAU3+qfus/Nh3Ft8X5f07+zP9rFQs4TnM/db6iv2gLUfeURD+EPln/bysQ9iiF/64+KL8wZQU6rqw/eH5nf2Y7Uffeon+7Ph+/fmZSsSrT/5S+4b93l9NzDUs/5L7R/xEawB9I3r90fq0/IoqFQFYF/64+KL8wZQUAa5F/qL4DPzXie39x20BLgiyAid5AAEBYQEuCPICJHkPAQHHAEgIsgIAfwABAWEBLgjyAiR5DxEBPQEuCCcDHHkcEQHHAEgIsgIAfwARAT0BLggnAxx5HCEBBwEuCEsDD3kkIQHHAEgIsgIAfwAhAQcBLghLAw95JDABxwAuCFgDAHknMAHHAEgIsgIAfwAwAccALghYAwB5J0ABiAAuCEsD8XkkQAHHAEgIsgIAfwBAAYgALghLA/F5JFABUgAuCCcD5HkcUAHHAEgIsgIAfwBQAVIALggnA+R5HGABLgAuCPIC3HkPYAHHAEgIsgIAfwBgAS4ALgjyAtx5D3ABIQAuCLIC2XkAcAHHAEgIsgIAfwBwASEALgiyAtl5AIABLgAuCHIC3HnxgAHHAEgIsgIAfwCAAS4ALghyAtx58Y8BUgAuCD0C5HnkjwHHAEgIsgIAfwCPAVIALgg9AuR55J8BiAAuCBkC8XncnwHHAEgIsgIAfwCfAYgALggZAvF53K8BxwAuCAwCAHnZrwHHAEgIsgIAfwCvAccALggMAgB52b8BBwEuCBkCD3ncvwHHAEgIsgIAfwC/AQcBLggZAg953M8BPQEuCD0CHHnkzwHHAEgIsgIAfwDPAT0BLgg9Ahx55N4BYQEuCHICJHnx3gHHAEgIsgIAfwDeAWEBLghyAiR58e4BbQEuCLICJ3kA7gHHAEgIsgIAfwDuAW0BLgiyAid5AAEXAwLiB7ICS2cAARdhAS4I8gIkeQ8BF+sB4gcrA0VnHQEXYQEuCPICJHkPERfrAeIHKwNFZx0RFz0BLggnAxx5HBEXpwHiB5EDNWc1ERc9AS4IJwMceRwhF6cB4geRAzVnNSEXBwEuCEsDD3kkIRdAAeIH1gMdZ0UhFwcBLghLAw95JDAXQAHiB9YDHWdFMBfHAC4IWAMAeScwF8cA4gfuAwBnSzAXxwAuCFgDAHknQBfHAOIH7gMAZ0tAF4gALghLA/F5JEAXTwDiB9YD42dFQBeIAC4ISwPxeSRQF08A4gfWA+NnRVAXUgAuCCcD5HkcUBfo/+IHkQPLZzVQF1IALggnA+R5HGAX6P/iB5EDy2c1YBcuAC4I8gLceQ9gF6T/4gcrA7tnHWAXLgAuCPIC3HkPcBek/+IHKwO7Zx1wFyEALgiyAtl5AHAXjP/iB7ICtWcAcBchAC4IsgLZeQCAF4z/4geyArVnAIAXLgAuCHIC3HnxgBek/+IHOQK7Z+OAFy4ALghyAtx58Y8XpP/iBzkCu2fjjxdSAC4IPQLkeeSPF+j/4gfTActny48XUgAuCD0C5Hnknxfo/+IH0wHLZ8ufF4gALggZAvF53J8XTwDiB44B42e7nxeIAC4IGQLxedyvF08A4geOAeNnu68XxwAuCAwCAHnZrxfHAOIHdgEAZ7WvF8cALggMAgB52b8XxwDiB3YBAGe1vxcHAS4IGQIPedy/F0AB4geOAR1nu78XBwEuCBkCD3nczxdAAeIHjgEdZ7vPFz0BLgg9Ahx55M8XpwHiB9MBNWfLzxc9AS4IPQIceeTeF6cB4gfTATVny94XYQEuCHICJHnx3hfrAeIHOQJFZ+PeF2EBLghyAiR58e4X6wHiBzkCRWfj7hdtAS4IsgIneQDuFwMC4geyAktnAO4XAwLiB7ICS2cAAS16AmsHsgJnSwABLesB4gcrA0VnHQEtWQJrB1gDX0snAS3rAeIHKwNFZx0RLVkCawdYA19LJxEtpwHiB5EDNWc1ES37AWsH5QNJS0kRLacB4geRAzVnNSEt+wFrB+UDSUtJIS1AAeIH1gMdZ0UhLW4BawdEBCdLXyEtQAHiB9YDHWdFMC1uAWsHRAQnS18wLccA4gfuAwBnSzAtxwBrB2UEAEtnMC3HAOIH7gMAZ0tALccAawdlBABLZ0AtTwDiB9YD42dFQC0hAGsHRATZS19ALU8A4gfWA+NnRVAtIQBrB0QE2UtfUC3o/+IHkQPLZzVQLZT/awflA7dLSVAt6P/iB5EDy2c1YC2U/2sH5QO3S0lgLaT/4gcrA7tnHWAtNv9rB1gDoUsnYC2k/+IHKwO7Zx1wLTb/awdYA6FLJ3AtjP/iB7ICtWcAcC0V/2sHsgKZSwBwLYz/4geyArVnAIAtFf9rB7ICmUsAgC2k/+IHOQK7Z+OALTb/awcMAqFL2YAtpP/iBzkCu2fjjy02/2sHDAKhS9mPLej/4gfTActny48tlP9rB38Bt0u3jy3o/+IH0wHLZ8ufLZT/awd/AbdLt58tTwDiB44B42e7ny0hAGsHIAHZS6GfLU8A4geOAeNnu68tIQBrByAB2Uuhry3HAOIHdgEAZ7WvLccAawf/AABLma8txwDiB3YBAGe1vy3HAGsH/wAAS5m/LUAB4geOAR1nu78tbgFrByABJ0uhvy1AAeIHjgEdZ7vPLW4BawcgASdLoc8tpwHiB9MBNWfLzy37AWsHfwFJS7fPLacB4gfTATVny94t+wFrB38BSUu33i3rAeIHOQJFZ+PeLVkCawcMAl9L2d4t6wHiBzkCRWfj7i1ZAmsHDAJfS9nuLQMC4geyAktnAO4tegJrB7ICZ0sA7i16AmsHsgJnSwABQsYC1QayAnknAAFCWQJrB1gDX0snAUKgAtUGdgNwJy4BQlkCawdYA19LJxFCoALVBnYDcCcuEUL7AWsH5QNJS0kRQjEC1QYbBFUnVRFC+wFrB+UDSUtJIUIxAtUGGwRVJ1UhQm4BawdEBCdLXyFCiwHVBooELidwIUJuAWsHRAQnS18wQosB1QaKBC4ncDBCxwBrB2UEAEtnMELHANUGsQQAJ3kwQscAawdlBABLZ0BCxwDVBrEEACd5QEIhAGsHRATZS19AQgQA1QaKBNIncEBCIQBrB0QE2UtfUEIEANUGigTSJ3BQQpT/awflA7dLSVBCXv/VBhsEqydVUEKU/2sH5QO3S0lgQl7/1QYbBKsnVWBCNv9rB1gDoUsnYELv/tUGdgOQJy5gQjb/awdYA6FLJ3BC7/7VBnYDkCcucEIV/2sHsgKZSwBwQsj+1QayAocnAHBCFf9rB7ICmUsAgELI/tUGsgKHJwCAQjb/awcMAqFL2YBC7/7VBu4BkCfSgEI2/2sHDAKhS9mPQu/+1QbuAZAn0o9ClP9rB38Bt0u3j0Je/9UGSQGrJ6uPQpT/awd/AbdLt59CXv/VBkkBqyern0IhAGsHIAHZS6GfQgQA1QbaANInkJ9CIQBrByAB2Uuhr0IEANUG2gDSJ5CvQscAawf/AABLma9CxwDVBrMAACeHr0LHAGsH/wAAS5m/QscA1QazAAAnh79CbgFrByABJ0uhv0KLAdUG2gAuJ5C/Qm4BawcgASdLoc9CiwHVBtoALieQz0L7AWsHfwFJS7fPQjEC1QZJAVUnq89C+wFrB38BSUu33kIxAtUGSQFVJ6veQlkCawcMAl9L2d5CoALVBu4BcCfS3kJZAmsHDAJfS9nuQqAC1QbuAXAn0u5CegJrB7ICZ0sA7kLGAtUGsgJ5JwDuQsYC1QayAnknAAFY4QIvBrICfwAAAVigAtUGdgNwJy4BWLgCLwaAA3UAMQFYoALVBnYDcCcuEVi4Ai8GgAN1ADERWDEC1QYbBFUnVRFYQwIvBi4EWgBaEVgxAtUGGwRVJ1UhWEMCLwYuBFoAWiFYiwHVBooELidwIViVAS8GowQxAHUhWIsB1QaKBC4ncDBYlQEvBqMEMQB1MFjHANUGsQQAJ3kwWMcALwbLBAAAfzBYxwDVBrEEACd5QFjHAC8GywQAAH9AWAQA1QaKBNIncEBY+v8vBqMEzwB1QFgEANUGigTSJ3BQWPr/LwajBM8AdVBYXv/VBhsEqydVUFhL/y8GLgSmAFpQWF7/1QYbBKsnVWBYS/8vBi4EpgBaYFjv/tUGdgOQJy5gWNf+LwaAA4sAMWBY7/7VBnYDkCcucFjX/i8GgAOLADFwWMj+1QayAocnAHBYrv4vBrICgQAAcFjI/tUGsgKHJwCAWK7+LwayAoEAAIBY7/7VBu4BkCfSgFjX/i8G5AGLAM+AWO/+1QbuAZAn0o9Y1/4vBuQBiwDPj1he/9UGSQGrJ6uPWEv/LwY2AaYApo9YXv/VBkkBqyern1hL/y8GNgGmAKafWAQA1QbaANInkJ9Y+v8vBsIAzwCLn1gEANUG2gDSJ5CvWPr/LwbCAM8Ai69YxwDVBrMAACeHr1jHAC8GmQAAAIGvWMcA1QazAAAnh79YxwAvBpkAAACBv1iLAdUG2gAuJ5C/WJUBLwbCADEAi79YiwHVBtoALieQz1iVAS8GwgAxAIvPWDEC1QZJAVUnq89YQwIvBjYBWgCmz1gxAtUGSQFVJ6veWEMCLwY2AVoApt5YoALVBu4BcCfS3li4Ai8G5AF1AM/eWKAC1QbuAXAn0u5YuAIvBuQBdQDP7ljGAtUGsgJ5JwDuWOECLwayAn8AAO5Y4QIvBrICfwAAAW7GAokFsgJ52QABbrgCLwaAA3UAMQFuoAKJBXYDcNkuAW64Ai8GgAN1ADERbqACiQV2A3DZLhFuQwIvBi4EWgBaEW4xAokFGwRV2VURbkMCLwYuBFoAWiFuMQKJBRsEVdlVIW6VAS8GowQxAHUhbosBiQWKBC7ZcCFulQEvBqMEMQB1MG6LAYkFigQu2XAwbscALwbLBAAAfzBuxwCJBbEEANl5MG7HAC8GywQAAH9AbscAiQWxBADZeUBu+v8vBqMEzwB1QG4EAIkFigTS2XBAbvr/LwajBM8AdVBuBACJBYoE0tlwUG5L/y8GLgSmAFpQbl7/iQUbBKvZVVBuS/8vBi4EpgBaYG5e/4kFGwSr2VVgbtf+LwaAA4sAMWBu7/6JBXYDkNkuYG7X/i8GgAOLADFwbu/+iQV2A5DZLnBurv4vBrICgQAAcG7I/okFsgKH2QBwbq7+LwayAoEAAIBuyP6JBbICh9kAgG7X/i8G5AGLAM+Abu/+iQXuAZDZ0oBu1/4vBuQBiwDPj27v/okF7gGQ2dKPbkv/LwY2AaYApo9uXv+JBUkBq9mrj25L/y8GNgGmAKafbl7/iQVJAavZq59u+v8vBsIAzwCLn24EAIkF2gDS2ZCfbvr/LwbCAM8Ai69uBACJBdoA0tmQr27HAC8GmQAAAIGvbscAiQWzAADZh69uxwAvBpkAAACBv27HAIkFswAA2Ye/bpUBLwbCADEAi79uiwGJBdoALtmQv26VAS8GwgAxAIvPbosBiQXaAC7ZkM9uQwIvBjYBWgCmz24xAokFSQFV2avPbkMCLwY2AVoApt5uMQKJBUkBVdmr3m64Ai8G5AF1AM/ebqACiQXuAXDZ0t5uuAIvBuQBdQDP7m6gAokF7gFw2dLubuECLwayAn8AAO5uxgKJBbICedkA7m7GAokFsgJ52QABhHoC8wSyAme1AAGEoAKJBXYDcNkuAYRZAvMEWANftScBhKACiQV2A3DZLhGEWQLzBFgDX7UnEYQxAokFGwRV2VURhPsB8wTlA0m1SRGEMQKJBRsEVdlVIYT7AfME5QNJtUkhhIsBiQWKBC7ZcCGEbgHzBEQEJ7VfIYSLAYkFigQu2XAwhG4B8wREBCe1XzCExwCJBbEEANl5MITHAPMEZQQAtWcwhMcAiQWxBADZeUCExwDzBGUEALVnQIQEAIkFigTS2XBAhCEA8wREBNm1X0CEBACJBYoE0tlwUIQhAPMERATZtV9QhF7/iQUbBKvZVVCElP/zBOUDt7VJUIRe/4kFGwSr2VVghJT/8wTlA7e1SWCE7/6JBXYDkNkuYIQ2//MEWAOhtSdghO/+iQV2A5DZLnCENv/zBFgDobUncITI/okFsgKH2QBwhBX/8wSyApm1AHCEyP6JBbICh9kAgIQV//MEsgKZtQCAhO/+iQXuAZDZ0oCENv/zBAwCobXZgITv/okF7gGQ2dKPhDb/8wQMAqG12Y+EXv+JBUkBq9mrj4SU//MEfwG3tbePhF7/iQVJAavZq5+ElP/zBH8Bt7W3n4QEAIkF2gDS2ZCfhCEA8wQgAdm1oZ+EBACJBdoA0tmQr4QhAPMEIAHZtaGvhMcAiQWzAADZh6+ExwDzBP8AALWZr4THAIkFswAA2Ye/hMcA8wT/AAC1mb+EiwGJBdoALtmQv4RuAfMEIAEntaG/hIsBiQXaAC7ZkM+EbgHzBCABJ7Whz4QxAokFSQFV2avPhPsB8wR/AUm1t8+EMQKJBUkBVdmr3oT7AfMEfwFJtbfehKACiQXuAXDZ0t6EWQLzBAwCX7XZ3oSgAokF7gFw2dLuhFkC8wQMAl+12e6ExgKJBbICedkA7oR6AvMEsgJntQDuhHoC8wSyAme1AAGaAwJ8BLICS5kAAZpZAvMEWANftScBmusBfAQrA0WZHQGaWQLzBFgDX7UnEZrrAXwEKwNFmR0RmvsB8wTlA0m1SRGapwF8BJEDNZk1EZr7AfME5QNJtUkhmqcBfASRAzWZNSGabgHzBEQEJ7VfIZpAAXwE1gMdmUUhmm4B8wREBCe1XzCaQAF8BNYDHZlFMJrHAPMEZQQAtWcwmscAfATuAwCZSzCaxwDzBGUEALVnQJrHAHwE7gMAmUtAmiEA8wREBNm1X0CaTwB8BNYD45lFQJohAPMERATZtV9Qmk8AfATWA+OZRVCalP/zBOUDt7VJUJro/3wEkQPLmTVQmpT/8wTlA7e1SWCa6P98BJEDy5k1YJo2//MEWAOhtSdgmqT/fAQrA7uZHWCaNv/zBFgDobUncJqk/3wEKwO7mR1wmhX/8wSyApm1AHCajP98BLICtZkAcJoV//MEsgKZtQCAmoz/fASyArWZAICaNv/zBAwCobXZgJqk/3wEOQK7meOAmjb/8wQMAqG12Y+apP98BDkCu5njj5qU//MEfwG3tbePmuj/fATTAcuZy4+alP/zBH8Bt7W3n5ro/3wE0wHLmcufmiEA8wQgAdm1oZ+aTwB8BI4B45m7n5ohAPMEIAHZtaGvmk8AfASOAeOZu6+axwDzBP8AALWZr5rHAHwEdgEAmbWvmscA8wT/AAC1mb+axwB8BHYBAJm1v5puAfMEIAEntaG/mkABfASOAR2Zu7+abgHzBCABJ7Whz5pAAXwEjgEdmbvPmvsB8wR/AUm1t8+apwF8BNMBNZnLz5r7AfMEfwFJtbfemqcBfATTATWZy96aWQLzBAwCX7XZ3prrAXwEOQJFmePemlkC8wQMAl+12e6a6wF8BDkCRZnj7pp6AvMEsgJntQDumgMCfASyAkuZAO6aAwJ8BLICS5kAAa9tATAEsgInhwABr+sBfAQrA0WZHQGvYQEwBPICJIcPAa/rAXwEKwNFmR0Rr2EBMATyAiSHDxGvpwF8BJEDNZk1Ea89ATAEJwMchxwRr6cBfASRAzWZNSGvPQEwBCcDHIccIa9AAXwE1gMdmUUhrwcBMARLAw+HJCGvQAF8BNYDHZlFMK8HATAESwMPhyQwr8cAfATuAwCZSzCvxwAwBFgDAIcnMK/HAHwE7gMAmUtAr8cAMARYAwCHJ0CvTwB8BNYD45lFQK+IADAESwPxhyRAr08AfATWA+OZRVCviAAwBEsD8YckUK/o/3wEkQPLmTVQr1IAMAQnA+SHHFCv6P98BJEDy5k1YK9SADAEJwPkhxxgr6T/fAQrA7uZHWCvLgAwBPIC3IcPYK+k/3wEKwO7mR1wry4AMATyAtyHD3CvjP98BLICtZkAcK8hADAEsgLZhwBwr4z/fASyArWZAICvIQAwBLIC2YcAgK+k/3wEOQK7meOAry4AMARyAtyH8YCvpP98BDkCu5njj68uADAEcgLch/GPr+j/fATTAcuZy4+vUgAwBD0C5Ifkj6/o/3wE0wHLmcufr1IAMAQ9AuSH5J+vTwB8BI4B45m7n6+IADAEGQLxh9yfr08AfASOAeOZu6+viAAwBBkC8Yfcr6/HAHwEdgEAmbWvr8cAMAQMAgCH2a+vxwB8BHYBAJm1v6/HADAEDAIAh9m/r0ABfASOAR2Zu7+vBwEwBBkCD4fcv69AAXwEjgEdmbvPrwcBMAQZAg+H3M+vpwF8BNMBNZnLz689ATAEPQIch+TPr6cBfATTATWZy96vPQEwBD0CHIfk3q/rAXwEOQJFmePer2EBMARyAiSH8d6v6wF8BDkCRZnj7q9hATAEcgIkh/HurwMCfASyAkuZAO6vbQEwBLICJ4cA7q9tATAEsgInhwABxccAFgSyAgCBAAHFYQEwBPICJIcPAcVhATAE8gIkhw8RxccAFgSyAgCBABHFPQEwBCcDHIccEcU9ATAEJwMchxwhxccAFgSyAgCBACHFBwEwBEsDD4ckIcUHATAESwMPhyQwxccAFgSyAgCBADDFxwAwBFgDAIcnMMXHADAEWAMAhydAxccAFgSyAgCBAEDFiAAwBEsD8YckQMWIADAESwPxhyRQxccAFgSyAgCBAFDFUgAwBCcD5IccUMVSADAEJwPkhxxgxccAFgSyAgCBAGDFLgAwBPIC3IcPYMUuADAE8gLchw9wxccAFgSyAgCBAHDFIQAwBLIC2YcAcMUhADAEsgLZhwCAxccAFgSyAgCBAIDFLgAwBHIC3IfxgMUuADAEcgLch/GPxccAFgSyAgCBAI/FUgAwBD0C5Ifkj8VSADAEPQLkh+SfxccAFgSyAgCBAJ/FiAAwBBkC8Yfcn8WIADAEGQLxh9yvxccAFgSyAgCBAK/FxwAwBAwCAIfZr8XHADAEDAIAh9m/xccAFgSyAgCBAL/FBwEwBBkCD4fcv8UHATAEGQIPh9zPxccAFgSyAgCBAM/FPQEwBD0CHIfkz8U9ATAEPQIch+TexccAFgSyAgCBAN7FYQEwBHICJIfx3sVhATAEcgIkh/HuxccAFgSyAgCBAO7FbQEwBLICJ4cA7sU=","f":"AAACAAEAAwABAAQABQAEAAYABwAGAAgACQAIAAoACwAKAAwADQAMAA4ADwAOABAAEQAQABIAEwASABQAFQAUABYAFwAWABgAGQAYABoAGwAaABwAHQAcAB4AHwAeACAAIQAgACIAIwAiACQAJQAkACYAJwAmACgAKQAoACoAKwAqACwALQAsAC4ALwAuADAAMQAwADIAMwAyADQANQA0ADYANwA2ADgAOQA4ADoAOwA6ADwAPQA8AD4APwA+AEAAAgBBAAEAAgBCAEEAAQBDAAQAAQBBAEMABABEAAYABABDAEQABgBFAAgABgBEAEUACABGAAoACABFAEYACgBHAAwACgBGAEcADABIAA4ADABHAEgADgBJABAADgBIAEkAEABKABIAEABJAEoAEgBLABQAEgBKAEsAFABMABYAFABLAEwAFgBNABgAFgBMAE0AGABOABoAGABNAE4AGgBPABwAGgBOAE8AHABQAB4AHABPAFAAHgBRACAAHgBQAFEAIABSACIAIABRAFIAIgBTACQAIgBSAFMAJABUACYAJABTAFQAJgBVACgAJgBUAFUAKABWACoAKABVAFYAKgBXACwAKgBWAFcALABYAC4ALABXAFgALgBZADAALgBYAFkAMABaADIAMABZAFoAMgBbADQAMgBaAFsANABcADYANABbAFwANgBdADgANgBcAF0AOABeADoAOABdAF4AOgBfADwAOgBeAF8APABgAD4APABfAGAAPgBhAEAAPgBgAGEAQgBiAEEAQgBjAGIAQQBkAEMAQQBiAGQAQwBlAEQAQwBkAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAgQBiAGMAYgBlAGQAZQBnAGYAZwBpAGgAaQBrAGoAawBtAGwAbQBvAG4AbwBxAHAAcQBzAHIAcwB1AHQAdQB3AHYAdwB5AHgAeQB7AHoAewB9AHwAfQB/AH4AfwCBAIAAgQBlAGIAZQBpAGcAaQBtAGsAbQBxAG8AcQB1AHMAdQB5AHcAeQB9AHsAfQCBAH8AgQBpAGUAaQBxAG0AcQB5AHUAeQCBAH0AgQBxAGkAcQCBAHkAgwCFAIQAhQCHAIYAiACKAIkAiwCNAIwAiwCMAI4AiQCPAIwAkACSAJEAhgCUAJMAigCEAJUAlgCRAJcAjwCKAJgAjACZAI4AmQCPAJoAjgCbAJIAmQCcAJsAmwCcAJ0AmACVAJ4AnACaAJ8AhgCgAJ4AlwCSAJ0AlAChAJMAmACiAJ8AmACeAKMAlwCkAJYApQCfAKYAkwCnAKAAogCjAKgAoQCqAKkAqACjAKsAlgCkAKwApQCuAK0AowCgAKcApQCmAK4ArwCwAKQArwCtALEArgCoALIAswChALQAqwCnALUAtgCuALcAoQCpALQAuAC3ALkAuQC6ALgAuwC1ALwAuQC+AL0AuADAAL8AvgC7AL0AvQC7AMEAugDCAMAAvAC0AMMAvQDEALoAvQDBAMQAxQDHAMYAtADIAMMAyQDAAMoAvADDAMEAwQDLAMQAzADNAKkAwwDOAMEAxgDJAM8AywDBAM4AzgDDANAAqQDRAMgAyQDKAM8AxQDTANIAywDVANQA1gDQANcAxgDPANgAyADZANAAzwDbANoA3ADUANUA2QDIANEA3QDeANoA1wDQANkAxgDfANMA3ADVAOAA2ADhAN8A4ADWAOIA3gDjAOEA3gDcAOMA3ADkAOMA4gDXAOUA1wDZAOUA2QDmAOUA4QDnAN8A2QDRAOYA4QDoAOcA4wDpAOgA6ADqAOcA6ADpAOoA3wDnAOsA7ADkAO0A7gDlAO8A8ADuAO8A5wDxAOsA7ADyAOkA7ADtAPIA7QDwAPIA8wD1APQA9gD4APcA+QD7APoA/AD+AP0A+wD/APoA/gD8AAABAQEDAQIBBAH5APoABQH2AAYB/QD+AAcB9wABAQgBBQEGAQABAgEEAQkB9wAIAQYB/wALAQoBCwH1AAoBCQH6AAwBCAEOAQ0B/wAKAQwBCgEPAQwBDgERARABEgEMAQ8BEgETARABEgEPARMBFAENARUBhwD1AJQADwGDABMBDgGNABYBjQAQAYkAlgAAAZEAgwCHAIUAEwGEAIgAFgGNAIsAFQEWAZAAiQCMAI0AqACmAKIAqACuAKYAlACGAIcAhACKAIgAlgCsAP4AhACFAJUAiQCKAI8AiwCOAJAAjgCSAJAAigCVAJgAjACPAJkAhQCGAJUAkQCSAJcAjwCYAJoAjgCZAJsAmwCdAJIAmQCaAJwAhgCeAJUAlACqAKEAkwCgAIYAmACfAJoAnACfAKUAmACjAKIAkwChAKcAnQCcAK0AngCgAKMAlwCvAKQAlwCdAK8AnwCiAKYApQCtAJwAnQCtAK8AFwGoAKsAFwGyAKgApADFAKwArgC2AK0AowCnAKsArwCxALAApwChALMAvgC3ALIAvgC5ALcAtgCxAK0ArgCyALcAqwC1ABcBswC1AKcAtgC4ALEAsQC/ALAAsQC4AL8AsADHAKQAuwCyABcBuwC+ALIAyQDHAL8AyQDGAMcAtQC7ABcBtwC4ALYApADHAMUAsAC/AMcAtQC0ALwAswC0ALUAvQC6ALkAwADJAL8AvADBALsAuAC6AMAAtACpAMgA3QDEANQA3QDCAMQAwgDKAMAAxADCALoAqQDNANEAwgDbAMoAwgDdANsA1gDLAM4A1gDVAMsAyADQAMMAywDUAMQAygDbAM8A7gDkAOIA7gDtAOQAxQDGANMAzgDQANYA3QDaANsA1ADcAN0AzwDaANgA3QDcAN4A1QDWAOAA2ADfAMYA1gDXAOIA2gDhANgA3gDhANoA3ADgAOQA4ADiAOQA4wDoAOEAzQDmANEA4wDsAOkA3wDrANMA5ADsAOMAEgECAQkBEgERAQIB4gDlAO4A5gDvAOUA6gAYAecA7QDuAPAAkAAUARUBkACRABQBGAHxAOcA6QDyABkB5gAaAe8A6QAZAeoA+QAEAQMB8wAbAfUAAQH3APgABQEAAfwACwH/APsAAwEEAQIB9AD1AAsB9wAGAfYABAH6AAkBAQECAQgB+gD/AAwBEQEIAQIBEQEOAQgBCAENAQYBCQEMARIBBgEUAQABDQEUAQYBCgGHAA8B9QCHAAoBEQESARABDQEOARYB9QAbAZQAFgEVAQ0BDgEQAY0A/gAAAZYADwGHAIMAEAGIAIkAEwGIABABgwCEABMBFAGRAAABFgGLAJAAHAEeAR0BHwEhASABHgEjASIBHQEkAR8BHwEkASEBJAEeASUBJgEoAScBIgEpASUBIgEqASkBJwErASoBJQEtASwBKQEqASsBLQEpAS4BKwEoAS8BLQEuATABMQEtATABMQEzATIBNAErATUBMAE0ATYBMAE2ATMBNwE4ASgBNAE5ATYBKAE4AS8BOQE0ATUBOgE8ATsBNgE5AT0BOQE1AT4BOgFAAT8BLwFBATUBQAE9AT8BPgE1AUEBPQFCAT8BQgE5AT4BQQEvATgBOgFDATwBPwFEAUMBRQE+AUYBQgE+AUUBQQE4AUYBQgFHAUQBRwFFAUgBRAFHAUMBSAFGAUkBQwFKATwBRwFIAUsBTAFOAU0BTwFRAVABUgFPAVABUwFVAVQBTQFXAVYBTAFWAVUBUAFZAVgBUAFYAVoBVwFaARwBWwFZASYBWgEjARwBWgFYASMBVwEcAVwBWAFbASMBWgFNAVIBWgFXAU0BXAEcAR0BJgEnAVsBXAEfASABHAEjAR4BIwFbASIBHQEeASQBWwEnASIBJwEqASIBIgElAR4BIAEhAV0BJwEoASsBIQEkASwBIQEsAV0BJQEsASQBJQEpAS0BXQE6ASABKQErAS4BLAEyAV0BLAExATIBLQExASwBLgE0ATABKwE0AS4BXQEyAToBKwEvATUBMQEwATMBMwFAATIBMgFAAToBNgE9ATMBMwE9AUABOQFCAT0BPwFDAToBQgFEAT8BPgFBAUYBRQFGAUgBRQFHAUIBOAFJAUYBRwFKAUMBRwFLAV4BOAFfAUkBYAEmAVkBTAFVAVMBWQFQAVEBTQFWAUwBUgFQAVoBVgFcAVUBWQFbAVgBVgFXAVwBXAEgAVUBXAEdAR8BYQFjAWIBZAFmAWUBYwFoAWcBYgFpAWQBZAFpAWYBagFsAWsBaQFjAW0BZwFvAW4BZwFuAW0BawFwAW8BbQFyAXEBbgFvAXABcgFuAXMBcAFsAXQBcgFzAXUBdgFyAXUBdgF4AXcBeQFwAXoBdQF5AXsBdQF7AXgBeQF8AXsBfQF+AWwBbAF+AXQBfAF5AXoBfwGBAYABewF8AYIBfAF6AYMBhAGCAYUBgwF6AYYBfwGEAYUBdAGGAXoBhwF8AYMBhgF0AX4BggGHAYUBfwGIAYEBiQGDAYoBhwGDAYkBhQGLAYgBhgF+AYoBhwGMAYsBjAGJAY0BiwGMAYgBiAGOAYEBjAGNAY8BjQGKAZABkQGTAZIBlAGWAZUBlwGUAZUBmAGaAZkBkQGbAZoBkgGcAZsBlQGeAZ0BlQGdAZ8BnAGfAWEBnwGdAWgBoAGeAWoBnwFoAWEBnAFhAaEBnQGgAWgBoQFhAWIBnwGSAZcBnwGcAZIBoQFkAWUBagFrAaABaAGgAWcBYQFoAWMBoAFrAWcBYgFjAWkBawFvAWcBZwFtAWMBZQFmAaIBawFsAXABZgFpAXEBZgFxAaIBbQFxAWkBbQFuAXIBogF/AWUBbgFwAXMBcQF3AaIBcQF2AXcBcgF2AXEBcAF5AXMBogF3AX8BcwF5AXUBcAF0AXoBdgF1AXgBeAGEAXcBdwGEAX8BewGCAXgBeAGCAYQBfAGHAYIBhQGIAX8BhwGLAYUBgwGGAYoBiQGKAY0BiQGMAYcBjAGOAYgBfgGQAYoBfgGjAZABjAGPAaQBpQFqAZ4BkQGaAZgBngGVAZYBkgGbAZEBlwGVAZ8BmwGhAZoBngGgAZ0BmwGcAaEBoQFlAZoBoQFiAWQBpgGoAacBqQGrAaoBqAGtAawBpwGuAakBqQGuAasBrwGxAbABrgGoAbIBrAG0AbMBrAGzAbIBsAG1AbQBsgG3AbYBswG0AbUBtwGzAbgBtQGxAbkBtwG4AboBuwG3AboBuwG9AbwBvgG1Ab8BugG+AcABugHAAb0BvgHBAcABwgHDAbEBsQHDAbkBwQG+Ab8BwAHBAcQBxQHHAcYBwQG/AcgByQHEAcoByAG/AcsBxQHJAcoBuQHLAb8BzAHBAcgBywG5AcMBxAHMAcoBxQHNAccBzgHIAc8BzAHIAc4BygHQAc0BywHDAc8BzAHRAdAB0QHOAdIB0AHRAc0B0QHSAdMB0gHPAdQBzQHVAccB1gHYAdcB2QHbAdoB3AHZAdoB3QHfAd4B1gHgAd8B1wHhAeAB2gHjAeIB2gHiAeQB4QHkAaYB5QHjAa8B5AGtAaYB5AHiAa0B4QGmAeYB4gHlAa0B5AHXAdwB5AHhAdcB5gGmAacB5gGpAaoBrwGwAeUBrQHlAawBpgGtAagBpwGoAa4B5QGwAawBsAG0AawBrAGyAagBqgGrAecBsAGxAbUBqwGuAbYBsgG2Aa4BqwG2AecBsgGzAbcB5wHFAaoBswG1AbgBtgG8AecBtgG7AbwBtwG7AbYBtQG+AbgB5wG8AcUBuAG+AboBtQG5Ab8BuwG6Ab0BvQHJAbwBvAHJAcUBwAHEAb0BvQHEAckBwQHMAcQBygHNAcUBzAHQAcoByAHLAc8BzgHRAcwBzgHPAdIB0QHVAc0BwwHUAc8B0QHTAegBwwHpAdQB6gGvAeMB1gHfAd0B4wHaAdsB1wHgAdYB3AHaAeQB4AHmAd8B4wHlAeIB4AHhAeYB5gGqAd8B5gGnAakB6wHtAewB7gHwAe8B8QHzAfIB9AH2AfUB9wH5AfgB+gH8AfsB/QH/Af4BAAICAgECAwIFAgQCBgIIAgcCCQILAgoCDAIOAg0CDwIRAhACEgIUAhMCFQIXAhYCGAIaAhkCGwIdAhwCHAIdAh4CHwIhAiACIAIhAiICIwIlAiQCJAIlAiYCJwIpAigCKAIpAioCKwItAiwCLAItAi4CLwIxAjACMAIxAjICMwI1AjQCNAI1AjYCNwI5AjgCOAI5AjoCOwI9AjwCPAI9Aj4CPwJBAkACQAJBAkICQwJFAkQCRAJFAkYCRwJJAkgCSAJJAkoCSwJNAkwCTAJNAk4CTwJRAlACUAJRAlICUwJVAlQCVAJVAlYCVwJZAlgCWAJZAloCWwJdAlwCXAJdAl4CXwJhAmACYAJhAmICYwJlAmQCZAJlAmYCZwJpAmgCaAJpAmoCawJtAmwCbAJtAm4CbwJxAnACcAJxAnICcwJ1AnQCdAJ1AnYCdwJ5AngCeAJ5AnoCewJ9AnwCfAJ9An4CfwKBAoACgAKBAoICgwKFAoQChAKFAoYChwKJAogCiAKJAooCiwKNAowCjAKNAo4CjwKRApACkAKRApICkwKVApQClAKVApYClwKZApgCmAKZApoCmwKdApwCnAKdAp4CnwKhAqACoAKhAqICowKlAqQCpAKlAqYCpwKpAqgCqAKpAqoCqwKtAqwCrAKtAq4CrwKxArACsAKxArICswK1ArQCtAK1ArYCtwK5ArgCuAK5AroCuwK9ArwCvAK9Ar4CvwLBAsACwALBAsICwwLFAsQCxALFAsYCxwLJAsgCyALJAsoCywLNAswCzALNAs4CzwLRAtAC0ALRAtIC0wLVAtQC1ALVAtYC1wLZAtgC2ALZAtoC2wLdAtwC3ALdAt4C3wLhAuAC4ALhAuIC4wLlAuQC5ALlAuYC5wLpAugC6ALpAuoC6wLtAuwC7ALtAu4C7wLxAvAC8ALxAvIC8wL1AvQC9AL1AvYC9wL5AvgC+AL5AvoC+wL9AvwC/AL9Av4C/wIBAwADAAMBAwIDAwMFAwQDBAMFAwYDBwMJAwgDCAMJAwoDCwMNAwwDDAMNAw4DDwMRAxADEAMRAxIDEwMVAxQDFAMVAxYDFwMZAxgDGAMZAxoDGwMdAxwDHAMdAx4DHwMhAyADIAMhAyIDIwMlAyQDJAMlAyYDJwMpAygDKAMpAyoDKwMtAywDLAMtAy4DLwMxAzADMAMxAzIDMwM1AzQDNAM1AzYDNwM5AzgDOAM5AzoDOwM9AzwDPAM9Az4DPwNBA0ADQANBA0IDQwNFA0QDRANFA0YDRwNJA0gDSANJA0oDSwNNA0wDTANNA04DTwNRA1ADUANRA1IDUwNVA1QDVANVA1YDVwNZA1gDWANZA1oDWwNdA1wDXANdA14DXwNhA2ADYANhA2IDYwNlA2QDZANlA2YDZwNpA2gDaANpA2oDawNtA2wDbANtA24DbwNxA3ADcANxA3IDcwN1A3QDdAN1A3YDdwN5A3gDeAN5A3oDewN9A3wDfAN9A34DfwOBA4ADgAOBA4IDgwOFA4QDhAOFA4YDhwOJA4gDiAOJA4oDiwONA4wDjAONA44DjwORA5ADkAORA5IDkwOVA5QDlAOVA5YDlwOZA5gDmAOZA5oDmwOdA5wDnAOdA54DnwOhA6ADoAOhA6IDowOlA6QDpAOlA6YDpwOpA6gDqAOpA6oDqwOtA6wDrAOtA64DrwOxA7ADsAOxA7IDswO1A7QDtAO1A7YDtwO5A7gDuAO5A7oDuwO9A7wDvAO9A74DvwPBA8ADwAPBA8IDwwPFA8QDxAPFA8YDxwPJA8gDyAPJA8oDywPNA8wDzAPNA84DzwPRA9AD0APRA9ID0wPVA9QD1APVA9YD1wPZA9gD2APZA9oD2wPdA9wD3APdA94D3wPhA+AD4APhA+ID4wPlA+QD5APlA+YD5wPpA+gD6APpA+oD6wPtA+wD7APtA+4D7wPxA/AD8APxA/ID8wP1A/QD9AP1A/YD9wP5A/gD+AP5A/oD+wP9A/wD/AP9A/4D/wMBBAAEAAQBBAIEAwQFBAQEBAQFBAYEBwQJBAgECAQJBAoECwQNBAwEDAQNBA4EDwQRBBAEEAQRBBIEEwQVBBQEFAQVBBYEFwQZBBgEGAQZBBoEGwQdBBwEHgQgBB8EIQQjBCIEJAQmBCUEJwQpBCgEKgQsBCsELQQvBC4EMAQyBDEEMwQ1BDQENgQ4BDcEOQQ7BDoEPAQ+BD0EPwRBBEAEQgREBEMERQRHBEYESARKBEkE"},{"name":"Thigh.L","center":[0.1,-0.384612,-0.000427],"size":[0.088,0.233619,0.088743],"nv":164,"nf":254,"v":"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","f":"AAACAAEAAAADAAIAAQAFAAQAAQACAAUABAAHAAYABAAFAAcABgAJAAgABgAHAAkACAALAAoACAAJAAsACgANAAwACgALAA0ADAAPAA4ADAANAA8ADgARABAADgAPABEAEAATABIAEAARABMAEgAVABQAEgATABUAFAAXABYAFAAVABcAFgAZABgAFgAXABkAGAAbABoAGAAZABsAGgAdABwAGgAbAB0AHAAfAB4AHAAdAB8AHgAhACAAHgAfACEAIAAjACIAIAAhACMAIgAlACQAIgAjACUAJAAnACYAJAAlACcAJgApACgAJgAnACkAKAArACoAKAApACsAKgAtACwAKgArAC0ALAAvAC4ALAAtAC8ALgAxADAALgAvADEAMAAzADIAMAAxADMAMgA1ADQAMgAzADUANAA3ADYANAA1ADcANgA5ADgANgA3ADkAOAA7ADoAOAA5ADsAOgA9ADwAOgA7AD0APAA/AD4APAA9AD8APgBBAEAAPgA/AEEAAwBCAAIAAwBDAEIAAgBEAAUAAgBCAEQABQBFAAcABQBEAEUABwBGAAkABwBFAEYACQBHAAsACQBGAEcACwBIAA0ACwBHAEgADQBJAA8ADQBIAEkADwBKABEADwBJAEoAEQBLABMAEQBKAEsAEwBMABUAEwBLAEwAFQBNABcAFQBMAE0AFwBOABkAFwBNAE4AGQBPABsAGQBOAE8AGwBQAB0AGwBPAFAAHQBRAB8AHQBQAFEAHwBSACEAHwBRAFIAIQBTACMAIQBSAFMAIwBUACUAIwBTAFQAJQBVACcAJQBUAFUAJwBWACkAJwBVAFYAKQBXACsAKQBWAFcAKwBYAC0AKwBXAFgALQBZAC8ALQBYAFkALwBaADEALwBZAFoAMQBbADMAMQBaAFsAMwBcADUAMwBbAFwANQBdADcANQBcAF0ANwBeADkANwBdAF4AOQBfADsAOQBeAF8AOwBgAD0AOwBfAGAAPQBhAD8APQBgAGEAPwBiAEEAPwBhAGIAQwBjAEIAQwBkAGMAQgBlAEQAQgBjAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAYQCDAGIAYQCCAIMAZACEAGMAYwCFAGUAZQCGAGYAZgCHAGcAZwCIAGgAaACJAGkAaQCKAGoAagCLAGsAawCMAGwAbACNAG0AbQCOAG4AbgCPAG8AbwCQAHAAcACRAHEAcQCSAHIAcgCTAHMAcwCUAHQAdACVAHUAdQCWAHYAdgCXAHcAdwCYAHgAeACZAHkAeQCaAHoAegCbAHsAewCcAHwAfACdAH0AfQCeAH4AfgCfAH8AfwCgAIAAgAChAIEAgQCiAIIAggCjAIMAAAA8AD4APAA4ADoAOAA0ADYANAAwADIAMAAsAC4ALAAoACoAKAAkACYAJAAgACIAIAAcAB4AHAAYABoAGAAUABYAFAAQABIAEAAMAA4ADAAIAAoACAAEAAYABAAAAAEAAAA4ADwAOAAwADQAMAAoACwAKAAgACQAIAAYABwAGAAQABQAEAAIAAwACAAAAAQAAAAwADgAMAAgACgAIAAQABgAEAAAAAgAAAAgADAAIAAAABAA"},{"name":"Shin.L","center":[0.113831,-0.526613,-0.052916],"size":[0.108712,0.258827,0.190831],"nv":1097,"nf":1078,"v":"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","f":"AAACAAEAAwABAAQABQAEAAYABwAGAAgACQAIAAoACwAKAAwADQAMAA4ADwAOABAAEQAQABIAEwASABQAFQAUABYAFwAWABgAGQAYABoAGwAaABwAHQAcAB4AHwAeACAAIQAgACIAIwAiACQAJQAkACYAJwAmACgAKQAoACoAKwAqACwALQAsAC4ALwAuADAAMQAwADIAMwAyADQANQA0ADYANwA2ADgAOQA4ADoAOwA6ADwAPQA8AD4APwA+AEAAAgBBAAEAAgBCAEEAAQBDAAQAAQBBAEMABABEAAYABABDAEQABgBFAAgABgBEAEUACABGAAoACABFAEYACgBHAAwACgBGAEcADABIAA4ADABHAEgADgBJABAADgBIAEkAEABKABIAEABJAEoAEgBLABQAEgBKAEsAFABMABYAFABLAEwAFgBNABgAFgBMAE0AGABOABoAGABNAE4AGgBPABwAGgBOAE8AHABQAB4AHABPAFAAHgBRACAAHgBQAFEAIABSACIAIABRAFIAIgBTACQAIgBSAFMAJABUACYAJABTAFQAJgBVACgAJgBUAFUAKABWACoAKABVAFYAKgBXACwAKgBWAFcALABYAC4ALABXAFgALgBZADAALgBYAFkAMABaADIAMABZAFoAMgBbADQAMgBaAFsANABcADYANABbAFwANgBdADgANgBcAF0AOABeADoAOABdAF4AOgBfADwAOgBeAF8APABgAD4APABfAGAAPgBhAEAAPgBgAGEAQgBiAEEAQgBjAGIAQQBkAEMAQQBiAGQAQwBlAEQAQwBkAGUARABmAEUARABlAGYARQBnAEYARQBmAGcARgBoAEcARgBnAGgARwBpAEgARwBoAGkASABqAEkASABpAGoASQBrAEoASQBqAGsASgBsAEsASgBrAGwASwBtAEwASwBsAG0ATABuAE0ATABtAG4ATQBvAE4ATQBuAG8ATgBwAE8ATgBvAHAATwBxAFAATwBwAHEAUAByAFEAUABxAHIAUQBzAFIAUQByAHMAUgB0AFMAUgBzAHQAUwB1AFQAUwB0AHUAVAB2AFUAVAB1AHYAVQB3AFYAVQB2AHcAVgB4AFcAVgB3AHgAVwB5AFgAVwB4AHkAWAB6AFkAWAB5AHoAWQB7AFoAWQB6AHsAWgB8AFsAWgB7AHwAWwB9AFwAWwB8AH0AXAB+AF0AXAB9AH4AXQB/AF4AXQB+AH8AXgCAAF8AXgB/AIAAXwCBAGAAXwCAAIEAYACCAGEAYACBAIIAgQBiAGMAYgBlAGQAZQBnAGYAZwBpAGgAaQBrAGoAawBtAGwAbQBvAG4AbwBxAHAAcQBzAHIAcwB1AHQAdQB3AHYAdwB5AHgAeQB7AHoAewB9AHwAfQB/AH4AfwCBAIAAgQBlAGIAZQBpAGcAaQBtAGsAbQBxAG8AcQB1AHMAdQB5AHcAeQB9AHsAfQCBAH8AgQBpAGUAaQBxAG0AcQB5AHUAeQCBAH0AgQBxAGkAcQCBAHkAgwCFAIQAhgCIAIcAiACKAIkAiwCNAIwAgwCEAI4AjACPAIQAjQCHAJAAkQCTAJIAlACVAJMAiQCXAJYAjwCNAJgAhACZAI4AjgCaAJUAmQCPAJsAmQCcAJoAkgCVAJ0AlwCeAJYAmgCcAJ0AmACQAJ8AnACbAKAAiQChAJ8AmACfAKIAmACjAKAApACgAKUAlgCmAKEAkgCnAJEAowCiAKgAngCqAKkAkQCnAKsApACtAKwAogChAKYApAClAK0AqACiAK4ArwCsALAArwCxAKcArQCoALIArgCmALMAtACtALUAtgCeALcAngCpALcAuAC1ALkAuAC7ALoAvAC+AL0AuQC/ALgAvgCzAMAAuQC8AL0AvQC+AMEAvQDCAL8AvQDBAMIAvwDDALsAwAC3AMQAxQC7AMYAwADEAMEAxwDJAMgAtwDKAMQAyADFAMsAwQDMAMIAzQDOAKkAxADPAMEAqQDQAMoAzADBAM8AzwDEANEAxwDTANIAwwDVANQAxQDGAMsAzADXANYAywDUANgA2QDRANoA1gDbANUAyADLANwAygDdANEA2gDRAN0A2wDWANcA3QDKANAA1QDeANgAyADfANMA4ADZAOEA2wDXAOAA3ADiAN8A3gDbAOMA2wDkAOMA3gDjAOIA4gDlAN8A3QDQAOYA4gDnAOUA4QDaAOgA2gDdAOgA3QDmAOgA4wDpAOcA3wDlAOoA6wDkAOwA5wDtAOUA5wDpAO0A7gDoAO8A6wDwAOkA6wDsAPAA7ADxAPAA8QDuAO8A5QDyAOoA8wD1APQA9gD4APcA+QD7APoA/AD+AP0A+wD/APoAAAH5APoA/gD8AAEBAgEEAQMB/QD+AAUBBgH2AAcBBgEHAQEB9wAIAQcB9wACAQgBCQH6AAoB/wAMAQsBDAH1AAsBCAEOAQ0B/wALAQoBDwEJARABCwERAQoBEAEKAREBDgEPARIBEwENARQBigD1AJcAEAEVARIBEAERARUBDgGFABYBEQGGABUBkQABAZMAhgCKAIgAhQASAYwAFAEWAZQAFQGHAIsAFgGFAIMAhwCNAIsAjACEAIUAqAClAKMAqACtAKUAlwCJAIoAgwCOAJQAkQCrAP4AhwCIAJAAjACNAI8AiACJAJAAkwCVAJIAjgCVAJQAjQCQAJgAhACPAJkAjgCZAJoAjwCYAJsAmQCbAJwAiQCfAJAAmgCdAJUAlgChAIkAmACgAJsAlwCqAJ4AnACgAKQAmACiAKMAnwChAKIAkgCvAKcAkgCdAK8AoACjAKUAlgCeAKYAnQCcAKwAnQCsAK8ApACsAJwAFwGoAK4AFwGyAKgApwDHAKsArQC0AKwAogCmAK4AvAC1ALIAvAC5ALUAtACwAKwArwCwALEApgCeALYAtgCzAKYArQCyALUArgCzABcBsAC6ALEAsAC4ALoAtAC4ALAAswC+ABcBtQC4ALQApwDJAMcAsQDJAKcAvgCyABcBvgC8ALIAxQDJALoAxQDIAMkAsQC6AMkAswC3AMAAtgC3ALMAwADBAL4AuAC/ALsAvQC/ALkAuwDFALoA1QDCANYA1QDDAMIAtwCpAMoAwwDGALsAwgDDAL8AqQDOANAAwwDUAMYA2QDMAM8A2QDXAMwAygDRAMQAzADWAMIAxgDUAMsA7gDkAOEA7gDsAOQAxwDIANMAzwDRANkAywDYANwA1QDYANQA1QDbAN4A3ADfAMgA1wDZAOAA3gDiANgA2QDaAOEA2ADiANwA2wDgAOQA4ADhAOQAzgDmANAA4wDnAOIADwECAQMBDwEIAQIB4QDoAO4A4wDrAOkA3wDqANMA5ADrAOMA7QAYAeUA7ADuAPEA5gDvAOgAGAHyAOUA6QAZAe0A6QDwABkB5gAaAe8AlAATARQBlACTABMB+QAAAQQB8wAbAfUAAgH3APgABAEAAQMB9AD1AAwBBgEBAfwADAH/APsA9wAHAfYACQEDAQABCQEPAQMBAAH6AAkB+gD/AAoBCAEPAQ4BBwETAQEBCAENAQcBCQEKARABDQETAQcBDQEOARYB9QAbAZcACwGKABEB9QCKAAsBDwEQARIBDgESAYUAFgEUAQ0B/gABAZEAEQGKAIYAhgCHABUBEwGTAAEBEgGLAIwAFQGLABIBFgGDAJQAHAEeAR0BHwEhASABHQEiAR8BHgEkASMBHwEiASEBIgEeASUBJgEoAScBIwEpASUBIwEqASkBJwErASoBJQEtASwBKQEqASsBLQEpAS4BKwEoAS8BLQEuATABMQEtATABMgErATMBMAE0ATEBMAEyATQBNQExATYBMgE3ATQBOAE5ASgBNwEyATMBKAE5AS8BNAE3ATYBOgE8ATsBNwEzAT0BPQEzAT4BNwE/ATYBOgE1AUABLwE+ATMBNQE2AUABPwE3AT0BPgEvATkBNgE/AUABOgFBATwBPwE9AUIBQAFDAUEBQgE9AUQBPgE5AUQBPwFFAUMBQwFGAUEBQwFFAUYBRQFCAUcBQQFGATwBRwFEAUgBSQFLAUoBTAFOAU0BTwFQAU4BUQFKAVIBUQFTAVABSwFVAVQBSwFUAVIBUwFRAVYBVwFVASYBUgEcAVYBUgFUARwBVAFXARwBWAFWARwBWQFYAR8BHAEdAVgBWQEfASABJgEnAVcBJAFXASMBHAEkAR4BHQEeASIBVwEnASMBJwEqASMBIwElAR4BJwEoASsBIQEiASwBIAEhAVoBJQEsASIBIQEsAVoBJQEpAS0BWgE6ASABKQErAS4BLQExASwBLAFbAVoBLAExAVsBLgEyATABKwEyAS4BWgFbAToBKwEvATMBMQE1AVsBWwE1AToBNAE2ATEBQAFBAToBPQE+AUQBPwFDAUABQgFFAT8BQgFEAUcBOQFIAUQBRQFcAUYBOQFdAUgBSQFKAV4BXwEmAVUBXgFKAVEBTwFOAUwBUQFQAU8BSgFLAVIBUAFZAU4BUQFSAVYBUAFTAVgBVQFXAVQBUwFWAVgBWAFZAVABVwEkARwBWQEgAU4BWAEdAR8BYAFiAWEBYwFlAWQBYgFnAWYBYQFoAWMBYwFoAWUBaAFiAWkBagFsAWsBZgFtAWkBZgFrAW0BaQFvAW4BbQFrAXABbwFtAXEBcAFsAXIBbwFxAXMBdAFvAXMBdAF2AXUBdwFwAXgBcwF5AXYBcwF3AXkBegF7AWwBdwF8AXkBbAF7AXIBfAF3AXgBfQF/AX4BeQF8AYABfAF4AYEBfQGDAYIBcgGEAXgBgwGAAYIBgQF4AYQBgAGFAYIBhQF8AYEBhAFyAXsBfQGGAX8BhQGBAYcBggGIAYYBhwGBAYkBhAF7AYkBhQGKAYgBigGHAYsBiAGMAYYBiAGKAYwBhgGMAX8BiwGJAY0BjgGQAY8BkQGTAZIBlAGVAZMBlgGPAZcBlgGYAZUBkAGaAZkBkAGZAZcBmAGWAZsBlwGZAWABnAGaAWoBlwFgAZsBmQGcAWABnQGbAWABngGdAWMBagFrAZwBYAFhAZ0BngFjAWQBYAFnAWIBZwGcAWYBYQFiAWgBnAFrAWYBZgFpAWIBZAFlAZ8BawFsAXABZQFoAW4BZQFuAZ8BaQFuAWgBaQFtAW8BnwF9AWQBbQFwAXEBbgF1AZ8BbgF0AXUBbwF0AW4BcQF3AXMBcAF3AXEBnwF1AX0BcAFyAXgBdAFzAXYBdgGDAXUBdQGDAX0BeQGAAXYBdgGAAYMBfAGFAYABggGGAX0BhQGIAYIBgQGEAYkBhwGJAYsBhwGKAYUBewGNAYkBigGgAYwBewGhAY0BogFqAZoBjgGPAaMBlAGTAZEBowGPAZYBlgGVAZQBjwGQAZcBlQGeAZMBlgGXAZsBlQGYAZ0BmgGcAZkBmAGbAZ0BnQGeAZUBnAFnAWABngFkAZMBnQFhAWMBpAGmAaUBpwGpAagBpgGrAaoBpQGsAacBpwGsAakBrQGvAa4BrAGmAbABqgGyAbEBqgGxAbABrgGzAbIBsAG1AbQBsQGyAbMBtQGxAbYBswGvAbcBtQG2AbgBuQG1AbgBugGzAbsBuAG6AbwBuAG8AbkBvQG5Ab4BugG/AbwBwAHBAa8BrwHBAbcBvwG6AbsBwgHEAcMBvAG/Ab4BvwG7AcUBvQG+AcYBxQG7AccBvwHIAb4BwgG9AcYBtwHHAbsByAG/AcUBxwG3AcEBvgHIAcYBwgHJAcQBygHFAcsByAHFAcoBxgHMAckBxwHBAcsByAHNAcwBzQHKAc4BzAHNAckBzgHLAc8ByQHQAcQBzQHOAdEB0gHUAdMB1QHXAdYB2AHVAdYB2QHbAdoB0wHdAdwB0gHcAdsB1gHfAd4B1gHeAeAB3QHgAaQB4QHfAa0B4AHiAaQB4AHeAeIB3QGkAeMB3gHhAeIB4gGrAaQB4wGkAaUB4wGnAagBrQGuAeEBqwHhAaoBpAGrAaYB4QGuAaoBpQGmAawBrgGyAaoBqgGwAaYBqAGpAeQBrgGvAbMBqQGsAbQBqQG0AeQBsAG0AawBsAGxAbUB5AHCAagBsQGzAbYBtAHlAeQBtAG5AeUBtQG5AbQBswG6AbYB5AHlAcIBtgG6AbgBswG3AbsBuQG9AeUB5QG9AcIBvAG+AbkBxgHJAcIByAHMAcYBxQHHAcsBygHLAc4BygHNAcgBzQHQAckBwQHPAcsBzQHRAeYBwQHnAc8B6AGtAd8B0gHbAdkB3wHWAdcB0wHcAdIB2AHWAeAB3AHjAdsB3wHhAd4B4AHTAdgB4AHdAdMB3AHdAeMB4wGoAdsB4QGrAeIB4wGlAacB6QHrAeoB7AHuAe0B7wHxAfAB8gH0AfMB9QH3AfYB+AH6AfkB+wH9AfwB/gEAAv8BAQIDAgICBAIGAgUCBwIJAggCCgIMAgsCDQIPAg4CEAISAhECEwIVAhQCFgIYAhcCGQIbAhoCGgIbAhwCHQIfAh4CHgIfAiACIQIjAiICIgIjAiQCJQInAiYCJgInAigCKQIrAioCKgIrAiwCLQIvAi4CLgIvAjACMQIzAjICMgIzAjQCNQI3AjYCNgI3AjgCOQI7AjoCOgI7AjwCPQI/Aj4CPgI/AkACQQJDAkICQgJDAkQCRQJHAkYCRgJHAkgCSQJLAkoCSgJLAkwCTQJPAk4CTgJPAlACUQJTAlICUgJTAlQCVQJXAlYCVgJXAlgCWQJbAloCWgJbAlwCXQJfAl4CXgJfAmACYQJjAmICYgJjAmQCZQJnAmYCZgJnAmgCaQJrAmoCagJrAmwCbQJvAm4CbgJvAnACcQJzAnICcgJzAnQCdQJ3AnYCdgJ3AngCeQJ7AnoCegJ7AnwCfQJ/An4CfgJ/AoACgQKDAoICggKDAoQChQKHAoYChgKHAogCiQKLAooCigKLAowCjQKPAo4CjgKPApACkQKTApICkgKTApQClQKXApYClgKXApgCmQKbApoCmgKbApwCnQKfAp4CngKfAqACoQKjAqICogKjAqQCpQKnAqYCpgKnAqgCqQKrAqoCqgKrAqwCrQKvAq4CrgKvArACsQKzArICsgKzArQCtQK3ArYCtgK3ArgCuQK7AroCugK7ArwCvQK/Ar4CvgK/AsACwQLDAsICwgLDAsQCxQLHAsYCxgLHAsgCyQLLAsoCygLLAswCzQLPAs4CzgLPAtAC0QLTAtIC0gLTAtQC1QLXAtYC1gLXAtgC2QLbAtoC2gLbAtwC3QLfAt4C3gLfAuAC4QLjAuIC4gLjAuQC5QLnAuYC5gLnAugC6QLrAuoC6gLrAuwC7QLvAu4C7gLvAvAC8QLzAvIC8gLzAvQC9QL3AvYC9gL3AvgC+QL7AvoC+gL7AvwC/QL/Av4C/gL/AgADAQMDAwIDAgMDAwQDBQMHAwYDBgMHAwgDCQMLAwoDCgMLAwwDDQMPAw4DDgMPAxADEQMTAxIDEgMTAxQDFQMXAxYDFgMXAxgDGQMbAxoDGgMbAxwDHQMfAx4DHgMfAyADIQMjAyIDIgMjAyQDJQMnAyYDJgMnAygDKQMrAyoDKgMrAywDLQMvAy4DLgMvAzADMQMzAzIDMgMzAzQDNQM3AzYDNgM3AzgDOQM7AzoDOgM7AzwDPQM/Az4DPgM/A0ADQQNDA0IDQgNDA0QDRQNHA0YDRgNHA0gDSQNLA0oDSgNLA0wDTQNPA04DTgNPA1ADUQNTA1IDUgNTA1QDVQNXA1YDVgNXA1gDWQNbA1oDWgNbA1wDXQNfA14DXgNfA2ADYQNjA2IDYgNjA2QDZQNnA2YDZgNnA2gDaQNrA2oDagNrA2wDbQNvA24DbgNvA3ADcQNzA3IDcgNzA3QDdQN3A3YDdgN3A3gDeQN7A3oDegN7A3wDfQN/A34DfgN/A4ADgQODA4IDggODA4QDhQOHA4YDhgOHA4gDiQOLA4oDigOLA4wDjQOPA44DjgOPA5ADkQOTA5IDkgOTA5QDlQOXA5YDlgOXA5gDmQObA5oDmgObA5wDnQOfA54DngOfA6ADoQOjA6IDogOjA6QDpQOnA6YDpgOnA6gDqQOrA6oDqgOrA6wDrQOvA64DrgOvA7ADsQOzA7IDsgOzA7QDtQO3A7YDtgO3A7gDuQO7A7oDugO7A7wDvQO/A74DvgO/A8ADwQPDA8IDwgPDA8QDxQPHA8YDxgPHA8gDyQPLA8oDygPLA8wDzQPPA84DzgPPA9AD0QPTA9ID0gPTA9QD1QPXA9YD1gPXA9gD2QPbA9oD2gPbA9wD3QPfA94D3gPfA+AD4QPjA+ID4gPjA+QD5QPnA+YD5gPnA+gD6QPrA+oD6gPrA+wD7QPvA+4D7gPvA/AD8QPzA/ID8gPzA/QD9QP3A/YD9gP3A/gD+QP7A/oD+gP7A/wD/QP/A/4D/gP/AwAEAQQDBAIEAgQDBAQEBQQHBAYEBgQHBAgECQQLBAoECgQLBAwEDQQPBA4EDgQPBBAEEQQTBBIEEgQTBBQEFQQXBBYEFgQXBBgEGQQbBBoEHAQeBB0EHwQhBCAEIgQkBCMEJQQnBCYEKAQqBCkEKwQtBCwELgQwBC8EMQQzBDIENAQ2BDUENwQ5BDgEOgQ8BDsEPQQ/BD4EQARCBEEEQwRFBEQERgRIBEcE"}],"dance":[[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0],[-0.30135,0.10195,-0.00976,0.96226,0.27205,0.00651,-0.27185,0.96208,-0.02233,-0.01234,0.01972,0.99973],[-0.55587,-0.14784,-0.11797,0.91278,0.40195,-0.07254,-0.40841,0.89582,-0.17525,-0.00546,0.18959,0.98185],[0.30135,0.10195,-0.00976,0.96226,-0.27205,-0.00651,0.27185,0.96208,-0.02233,0.01234,0.01972,0.99973],[0.4344,-0.04333,-0.06342,0.91278,-0.40195,0.07254,0.40841,0.89582,-0.17525,0.00546,0.18959,0.98185],[-0.10399,-0.38454,-0.00048,0.99939,0.03482,0.00234,-0.03482,0.99939,-0.00051,-0.00235,0.00042,1.0],[-0.12642,-0.52525,-0.05325,0.99758,0.06949,-0.00058,-0.06949,0.99758,-0.00271,0.00039,0.00274,1.0],[0.10399,-0.38454,-0.00048,0.99939,-0.03482,-0.00234,0.03482,0.99939,-0.00051,0.00235,0.00042,1.0],[0.12609,-0.52527,-0.05325,0.99758,-0.06949,0.00058,0.06949,0.99758,-0.00271,-0.00039,0.00274,1.0]],[[0.04858,0.31919,-0.11365,0.99287,0.09485,0.07223,-0.09757,0.99461,0.03507,-0.06851,-0.04187,0.99677],[-0.2876,0.21923,-0.02428,0.50017,0.86241,-0.0779,-0.86415,0.49137,-0.10862,-0.05539,0.12165,0.99103],[-0.61823,0.28887,-0.17586,0.20335,0.91373,-0.35178,-0.97221,0.14586,-0.18313,-0.11602,0.37925,0.91799],[0.31882,0.07942,-0.08991,0.96962,-0.03881,0.24154,0.10831,0.9534,-0.28159,-0.21935,0.2992,0.92864],[0.30655,0.02186,-0.24561,0.78376,0.54126,0.30457,0.18802,0.2606,-0.94696,-0.59192,0.79945,0.10248],[-0.10167,-0.3765,0.00436,0.99989,0.01453,0.00211,-0.01461,0.99902,0.04175,-0.0015,-0.04178,0.99913],[-0.11977,-0.52157,-0.03807,0.99949,0.03149,0.00504,-0.0318,0.99609,0.08241,-0.00242,-0.08253,0.99659],[0.10155,-0.37646,-0.00526,0.99991,-0.01357,0.00019,0.01356,0.99902,-0.04214,0.00038,0.04214,0.99911],[0.11813,-0.51372,-0.06772,0.99969,-0.0244,0.00525,0.02476,0.9961,-0.08466,-0.00317,0.08477,0.9964]],[[0.02039,0.31946,-0.11443,0.9985,0.04347,0.03325,-0.04482,0.99814,0.04123,-0.0314,-0.04266,0.9986],[-0.30275,0.21531,-0.06852,0.50276,0.78239,-0.36757,-0.86405,0.44234,-0.24031,-0.02542,0.43841,0.89841],[-0.50214,0.31598,-0.35344,0.26397,0.52806,-0.80714,-0.95972,0.06035,-0.27439,-0.09618,0.84706,0.52272],[0.3265,0.13607,-0.0943,0.8461,-0.40661,0.34464,0.51495,0.79047,-0.33163,-0.13759,0.45807,0.8782],[0.36291,0.09821,-0.26454,0.69839,0.202,0.68662,0.59452,0.37041,-0.71368,-0.3985,0.90664,0.1386],[-0.09786,-0.37767,0.0045,0.99982,-0.01866,-0.00154,0.01871,0.9989,0.04292,0.00074,-0.04295,0.99908],[-0.10786,-0.52375,-0.03746,0.99939,-0.03476,0.0013,0.03452,0.99563,0.08673,-0.00431,-0.08663,0.99623],[0.09773,-0.37763,-0.00529,0.9998,0.01983,0.00103,-0.01977,0.9989,-0.04243,-0.00187,0.04241,0.9991],[0.10654,-0.51574,-0.06766,0.99911,0.04213,0.00067,-0.04192,0.99562,-0.08357,-0.00419,0.08347,0.9965]],[[-0.07086,0.31318,-0.08838,0.98892,-0.12187,-0.08478,0.12142,0.99255,-0.01041,0.08542,-0.0,0.99635],[-0.32622,0.15549,-0.13092,0.77407,0.13897,-0.61766,-0.60281,0.45997,-0.65196,0.19351,0.87699,0.43982],[-0.29213,0.29312,-0.4537,0.63077,-0.34817,-0.69347,-0.76194,-0.10877,-0.63844,0.14686,0.9311,-0.3339],[0.26469,0.25229,-0.01179,0.25784,-0.93795,0.2319,0.95787,0.21671,-0.18848,0.12653,0.27073,0.9543],[0.44366,0.33669,-0.06866,-0.11107,-0.9605,0.25515,0.94922,-0.17857,-0.25902,0.29435,0.21343,0.93156],[-0.09601,-0.38454,-0.00037,0.99939,-0.03482,-0.00235,0.03482,0.99939,0.00042,0.00234,-0.00051,1.0],[-0.10184,-0.52732,-0.05255,0.99758,-0.06948,0.00032,0.06948,0.99758,0.00292,-0.00052,-0.00289,1.0],[0.09601,-0.38454,-0.00037,0.99939,0.03482,0.00235,-0.03482,0.99939,0.00042,-0.00234,-0.00051,1.0],[0.10151,-0.5273,-0.05255,0.99758,0.06948,-0.00032,-0.06948,0.99758,0.00292,0.00052,-0.00289,1.0]],[[-0.02564,0.32678,-0.06214,0.99889,-0.03977,-0.02536,0.03863,0.9983,-0.0437,0.02706,0.04267,0.99872],[-0.33243,0.22466,-0.04913,0.39896,0.75587,-0.51912,-0.90516,0.2341,-0.35479,-0.14665,0.61143,0.77759],[-0.42123,0.40548,-0.34067,0.14993,0.22518,-0.96271,-0.96349,-0.1852,-0.19337,-0.22183,0.95656,0.18919],[0.29896,0.26163,-0.0054,0.14413,-0.94022,0.30855,0.97092,0.07414,-0.22762,0.19113,0.33239,0.92357],[0.42235,0.37438,-0.11223,-0.19975,-0.66929,0.71564,0.92724,-0.36521,-0.08274,0.31674,0.64704,0.69355],[-0.09773,-0.37763,-0.00529,0.9998,-0.01983,-0.00103,0.01977,0.9989,-0.04243,0.00187,0.04241,0.9991],[-0.10688,-0.51575,-0.06766,0.99911,-0.04213,-0.00067,0.04192,0.99562,-0.08357,0.00419,0.08347,0.9965],[0.09786,-0.37767,0.0045,0.99982,0.01866,0.00154,-0.01871,0.9989,0.04292,-0.00074,-0.04295,0.99908],[0.10752,-0.52374,-0.03746,0.99939,0.03476,-0.0013,-0.03452,0.99563,0.08673,0.00431,-0.08663,0.99623]],[[-0.00342,0.32873,-0.05968,1.0,0.0,0.0,0.0,0.99892,-0.04654,0.0,0.04654,0.99892],[-0.32407,0.22893,-0.02313,0.37504,0.85581,-0.35627,-0.91591,0.28278,-0.28487,-0.14305,0.43315,0.8899],[-0.51722,0.4021,-0.27524,0.08027,0.57426,-0.81473,-0.96328,-0.1654,-0.21149,-0.2562,0.80179,0.5399],[0.3267,0.22742,-0.01699,0.36968,-0.8787,0.30202,0.91838,0.29618,-0.26242,0.14114,0.37438,0.91647],[0.45194,0.30387,-0.14489,0.04914,-0.59721,0.80058,0.96706,-0.172,-0.18767,0.24978,0.78343,0.56908],[-0.10155,-0.37644,-0.00578,0.99991,0.01351,-0.00032,-0.01351,0.99882,-0.04672,-0.00031,0.04672,0.99891],[-0.1184,-0.51317,-0.0693,0.9997,0.02398,-0.00579,-0.02442,0.9953,-0.09375,0.00352,0.09387,0.99558],[0.10167,-0.37648,0.00489,0.99989,-0.01458,-0.00223,0.01467,0.99882,0.04633,0.00156,-0.04635,0.99892],[0.11949,-0.52189,-0.03642,0.99948,-0.03184,-0.00562,0.03222,0.99528,0.0915,0.00268,-0.09164,0.99579]],[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,-0.0,0.0,0.0,1.0],[-0.28355,0.10694,-0.06289,0.9599,0.13145,-0.24761,-0.21632,0.90912,-0.35597,0.17831,0.39526,0.9011],[-0.49985,-0.04471,-0.32283,0.87092,0.36326,-0.33097,-0.49133,0.65713,-0.57165,0.00983,0.66047,0.75078],[0.28355,0.10694,-0.06289,0.9599,-0.13145,0.24761,0.21632,0.90912,-0.35597,-0.17831,0.39526,0.9011],[0.39396,0.00721,-0.20141,0.87092,-0.36326,0.33097,0.49133,0.65713,-0.57165,-0.00983,0.66047,0.75078],[-0.10399,-0.38454,-0.00048,0.99939,0.03482,0.00234,-0.03482,0.99939,-0.00051,-0.00235,0.00042,1.0],[-0.12642,-0.52525,-0.05325,0.99758,0.06949,-0.00058,-0.06949,0.99758,-0.00271,0.00039,0.00274,1.0],[0.10399,-0.38454,-0.00048,0.99939,-0.03482,-0.00234,0.03482,0.99939,-0.00051,0.00235,0.00042,1.0],[0.12609,-0.52527,-0.05325,0.99758,-0.06949,0.00058,0.06949,0.99758,-0.00271,-0.00039,0.00274,1.0]],[[0.04834,0.31869,-0.11644,0.99287,0.09452,0.07266,-0.09757,0.99444,0.03963,-0.06851,-0.04643,0.99657],[-0.28038,0.22817,-0.05321,0.47111,0.82971,-0.29939,-0.88112,0.4269,-0.20341,-0.04096,0.35963,0.9322],[-0.60968,0.33757,-0.19046,0.12307,0.94482,-0.30359,-0.9594,0.03505,-0.27985,-0.25377,0.32571,0.91078],[0.3187,0.15884,-0.14616,0.7768,-0.18165,0.60298,0.59021,0.54393,-0.59649,-0.21963,0.81924,0.52973],[0.32896,0.17995,-0.33566,0.64779,0.24676,0.72075,0.72548,0.08889,-0.68247,-0.23248,0.96499,-0.12144],[-0.10167,-0.37648,0.00489,0.99989,0.01458,0.00223,-0.01467,0.99882,0.04633,-0.00156,-0.04635,0.99892],[-0.11983,-0.52188,-0.03642,0.99948,0.03184,0.00562,-0.03222,0.99528,0.0915,-0.00268,-0.09164,0.99579],[0.10155,-0.37644,-0.00578,0.99991,-0.01351,0.00032,0.01351,0.99882,-0.04672,0.00031,0.04672,0.99891],[0.11806,-0.51318,-0.0693,0.9997,-0.02398,0.00579,0.02442,0.9953,-0.09375,-0.00352,0.09387,0.99558]],[[0.02039,0.31946,-0.11443,0.9985,0.04347,0.03325,-0.04482,0.99814,0.04123,-0.0314,-0.04266,0.9986],[-0.3037,0.20013,-0.06714,0.5956,0.73273,-0.32919,-0.80328,0.54388,-0.24277,0.00115,0.40903,0.91252],[-0.5578,0.23423,-0.33105,0.42184,0.63533,-0.64684,-0.9055,0.25901,-0.33612,-0.046,0.7275,0.68456],[0.31923,0.19001,-0.11895,0.63489,-0.48611,0.60051,0.77001,0.4618,-0.44026,-0.0633,0.74192,0.6675],[0.37049,0.22015,-0.30179,0.48301,-0.04158,0.87463,0.87268,0.10451,-0.47697,-0.07157,0.99365,0.08677],[-0.09786,-0.37767,0.0045,0.99982,-0.01866,-0.00154,0.01871,0.9989,0.04292,0.00074,-0.04295,0.99908],[-0.10786,-0.52375,-0.03746,0.99939,-0.03476,0.0013,0.03452,0.99563,0.08673,-0.00431,-0.08663,0.99623],[0.09773,-0.37763,-0.00529,0.9998,0.01983,0.00103,-0.01977,0.9989,-0.04243,-0.00187,0.04241,0.9991],[0.10654,-0.51574,-0.06766,0.99911,0.04213,0.00067,-0.04192,0.99562,-0.08357,-0.00419,0.08347,0.9965]],[[-0.07086,0.31318,-0.08838,0.98892,-0.12187,-0.08478,0.12142,0.99255,-0.01041,0.08542,-0.0,0.99635],[-0.32825,0.07783,-0.09292,0.95045,0.02874,-0.30956,-0.1669,0.88724,-0.43006,0.2623,0.46041,0.84807],[-0.21886,0.12627,-0.38302,0.66005,-0.71865,-0.2188,-0.35506,-0.04177,-0.93391,0.66202,0.69411,-0.28273],[0.26983,0.24224,-0.00082,0.31604,-0.94126,0.11898,0.94176,0.29604,-0.15951,0.11492,0.16246,0.98],[0.4378,0.31082,-0.08716,-0.02253,-0.87117,0.49046,0.98232,-0.11048,-0.15111,0.18583,0.47838,0.85826],[-0.09601,-0.38454,-0.00037,0.99939,-0.03482,-0.00235,0.03482,0.99939,0.00042,0.00234,-0.00051,1.0],[-0.10184,-0.52732,-0.05255,0.99758,-0.06948,0.00032,0.06948,0.99758,0.00292,-0.00052,-0.00289,1.0],[0.09601,-0.38454,-0.00037,0.99939,0.03482,0.00235,-0.03482,0.99939,0.00042,-0.00234,-0.00051,1.0],[0.10151,-0.5273,-0.05255,0.99758,0.06948,-0.00032,-0.06948,0.99758,0.00292,0.00052,-0.00289,1.0]],[[-0.02564,0.32678,-0.06214,0.99889,-0.03977,-0.02536,0.03863,0.9983,-0.0437,0.02706,0.04267,0.99872],[-0.34835,0.18229,-0.02776,0.60294,0.75806,-0.2486,-0.79516,0.54576,-0.26431,-0.06469,0.35704,0.93185],[-0.52603,0.2623,-0.32178,0.36937,0.40699,-0.83542,-0.92751,0.10589,-0.3585,-0.05744,0.90728,0.4166],[0.31056,0.2399,0.00789,0.28199,-0.94993,0.13457,0.94833,0.25471,-0.18918,0.14543,0.18096,0.97268],[0.46833,0.32922,-0.07611,-0.14064,-0.83575,0.5308,0.95434,-0.25715,-0.15201,0.26354,0.48518,0.83375],[-0.09773,-0.37763,-0.00529,0.9998,-0.01983,-0.00103,0.01977,0.9989,-0.04243,0.00187,0.04241,0.9991],[-0.10688,-0.51575,-0.06766,0.99911,-0.04213,-0.00067,0.04192,0.99562,-0.08357,0.00419,0.08347,0.9965],[0.09786,-0.37767,0.0045,0.99982,0.01866,0.00154,-0.01871,0.9989,0.04292,-0.00074,-0.04295,0.99908],[0.10752,-0.52374,-0.03746,0.99939,0.03476,-0.0013,-0.03452,0.99563,0.08673,0.00431,-0.08663,0.99623]],[[-0.00342,0.32873,-0.05968,1.0,0.0,0.0,0.0,0.99892,-0.04654,0.0,0.04654,0.99892],[-0.3342,0.20869,0.00011,0.46343,0.8773,-0.12483,-0.87885,0.43701,-0.19142,-0.11338,0.19842,0.97354],[-0.64692,0.33134,-0.15309,0.09022,0.90472,-0.41635,-0.96866,-0.01743,-0.24779,-0.23144,0.42565,0.87479],[0.33463,0.20997,0.00346,0.44963,-0.88759,0.10008,0.88569,0.42851,-0.1787,0.11573,0.16899,0.9788],[0.50976,0.26188,-0.08012,0.06233,-0.88507,0.46127,0.97332,-0.04836,-0.22432,0.22084,0.46294,0.85844],[-0.10155,-0.37644,-0.00578,0.99991,0.01351,-0.00032,-0.01351,0.99882,-0.04672,-0.00031,0.04672,0.99891],[-0.1184,-0.51317,-0.0693,0.9997,0.02398,-0.00579,-0.02442,0.9953,-0.09375,0.00352,0.09387,0.99558],[0.10167,-0.37648,0.00489,0.99989,-0.01458,-0.00223,0.01467,0.99882,0.04633,0.00156,-0.04635,0.99892],[0.11949,-0.52189,-0.03642,0.99948,-0.03184,-0.00562,0.03222,0.99528,0.0915,0.00268,-0.09164,0.99579]],[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,-0.0,0.0,0.0,1.0],[-0.30135,0.10195,-0.00976,0.96226,0.27205,0.00651,-0.27185,0.96208,-0.02233,-0.01234,0.01972,0.99973],[-0.55587,-0.14784,-0.11797,0.91278,0.40195,-0.07254,-0.40841,0.89582,-0.17525,-0.00546,0.18959,0.98185],[0.30135,0.10195,-0.00976,0.96226,-0.27205,-0.00651,0.27185,0.96208,-0.02233,0.01234,0.01972,0.99973],[0.4344,-0.04333,-0.06342,0.91278,-0.40195,0.07254,0.40841,0.89582,-0.17525,0.00546,0.18959,0.98185],[-0.10399,-0.38454,-0.00048,0.99939,0.03482,0.00234,-0.03482,0.99939,-0.00051,-0.00235,0.00042,1.0],[-0.12642,-0.52525,-0.05325,0.99758,0.06949,-0.00058,-0.06949,0.99758,-0.00271,0.00039,0.00274,1.0],[0.10399,-0.38454,-0.00048,0.99939,-0.03482,-0.00234,0.03482,0.99939,-0.00051,0.00235,0.00042,1.0],[0.12609,-0.52527,-0.05325,0.99758,-0.06949,0.00058,0.06949,0.99758,-0.00271,-0.00039,0.00274,1.0]],[[0.04834,0.31869,-0.11644,0.99287,0.09452,0.07266,-0.09757,0.99444,0.03963,-0.06851,-0.04643,0.99657],[-0.28777,0.21902,-0.02646,0.50042,0.86231,-0.07743,-0.86424,0.49219,-0.10413,-0.05169,0.11903,0.99154],[-0.61849,0.28787,-0.17821,0.20361,0.91385,-0.35131,-0.97266,0.14787,-0.17907,-0.11169,0.37817,0.91897],[0.31597,0.07908,-0.09477,0.96743,-0.01653,0.2526,0.09467,0.94908,-0.30047,-0.23477,0.3146,0.91973],[0.29784,0.02293,-0.25016,0.76753,0.57515,0.28302,0.16866,0.24477,-0.9548,-0.61842,0.78057,0.09086],[-0.10167,-0.37648,0.00489,0.99989,0.01458,0.00223,-0.01467,0.99882,0.04633,-0.00156,-0.04635,0.99892],[-0.11983,-0.52188,-0.03642,0.99948,0.03184,0.00562,-0.03222,0.99528,0.0915,-0.00268,-0.09164,0.99579],[0.10155,-0.37644,-0.00578,0.99991,-0.01351,0.00032,0.01351,0.99882,-0.04672,0.00031,0.04672,0.99891],[0.11806,-0.51318,-0.0693,0.9997,-0.02398,0.00579,0.02442,0.9953,-0.09375,-0.00352,0.09387,0.99558]],[[0.02039,0.31946,-0.11443,0.9985,0.04347,0.03325,-0.04482,0.99814,0.04123,-0.0314,-0.04266,0.9986],[-0.30275,0.21531,-0.06852,0.50276,0.78239,-0.36757,-0.86405,0.44234,-0.24031,-0.02542,0.43841,0.89841],[-0.50214,0.31598,-0.35344,0.26397,0.52806,-0.80714,-0.95972,0.06035,-0.27439,-0.09618,0.84706,0.52272],[0.3265,0.13607,-0.0943,0.8461,-0.40661,0.34464,0.51495,0.79047,-0.33163,-0.13759,0.45807,0.8782],[0.36291,0.09821,-0.26454,0.69839,0.202,0.68662,0.59452,0.37041,-0.71368,-0.3985,0.90664,0.1386],[-0.09786,-0.37767,0.0045,0.99982,-0.01866,-0.00154,0.01871,0.9989,0.04292,0.00074,-0.04294,0.99908],[-0.10786,-0.52375,-0.03746,0.99939,-0.03476,0.0013,0.03452,0.99563,0.08673,-0.00431,-0.08663,0.99623],[0.09773,-0.37763,-0.00529,0.9998,0.01983,0.00103,-0.01977,0.9989,-0.04243,-0.00187,0.04241,0.9991],[0.10654,-0.51574,-0.06766,0.99911,0.04213,0.00067,-0.04192,0.99562,-0.08357,-0.00419,0.08347,0.9965]],[[-0.07086,0.31318,-0.08838,0.98892,-0.12187,-0.08478,0.12142,0.99255,-0.01041,0.08542,-0.0,0.99635],[-0.32622,0.15549,-0.13092,0.77407,0.13897,-0.61766,-0.60281,0.45997,-0.65196,0.19351,0.87699,0.43982],[-0.29213,0.29312,-0.4537,0.63077,-0.34817,-0.69347,-0.76194,-0.10877,-0.63844,0.14686,0.9311,-0.3339],[0.26469,0.25229,-0.01179,0.25784,-0.93795,0.2319,0.95787,0.21671,-0.18848,0.12653,0.27073,0.9543],[0.44366,0.33669,-0.06866,-0.11107,-0.9605,0.25515,0.94922,-0.17857,-0.25902,0.29435,0.21343,0.93156],[-0.09601,-0.38454,-0.00037,0.99939,-0.03482,-0.00235,0.03482,0.99939,0.00042,0.00234,-0.00051,1.0],[-0.10184,-0.52732,-0.05255,0.99758,-0.06948,0.00032,0.06948,0.99758,0.00292,-0.00052,-0.00289,1.0],[0.09601,-0.38454,-0.00037,0.99939,0.03482,0.00235,-0.03482,0.99939,0.00042,-0.00234,-0.00051,1.0],[0.10151,-0.5273,-0.05255,0.99758,0.06948,-0.00032,-0.06948,0.99758,0.00292,0.00052,-0.00289,1.0]],[[-0.02564,0.32678,-0.06214,0.99889,-0.03977,-0.02536,0.03863,0.9983,-0.0437,0.02706,0.04267,0.99872],[-0.33243,0.22466,-0.04913,0.39896,0.75587,-0.51912,-0.90516,0.2341,-0.35479,-0.14665,0.61143,0.77759],[-0.42123,0.40548,-0.34067,0.14993,0.22518,-0.96271,-0.96349,-0.1852,-0.19337,-0.22183,0.95656,0.18919],[0.29896,0.26163,-0.0054,0.14413,-0.94022,0.30855,0.97092,0.07414,-0.22762,0.19113,0.33239,0.92357],[0.42235,0.37438,-0.11223,-0.19975,-0.66929,0.71564,0.92724,-0.36521,-0.08274,0.31674,0.64704,0.69355],[-0.09773,-0.37763,-0.00529,0.9998,-0.01983,-0.00103,0.01977,0.9989,-0.04243,0.00187,0.04241,0.9991],[-0.10688,-0.51575,-0.06766,0.99911,-0.04213,-0.00067,0.04192,0.99562,-0.08357,0.00419,0.08347,0.9965],[0.09786,-0.37767,0.0045,0.99982,0.01866,0.00154,-0.01871,0.9989,0.04292,-0.00074,-0.04294,0.99908],[0.10752,-0.52374,-0.03746,0.99939,0.03476,-0.0013,-0.03452,0.99563,0.08673,0.00431,-0.08663,0.99623]],[[-0.00342,0.32873,-0.05968,1.0,0.0,0.0,0.0,0.99892,-0.04654,0.0,0.04654,0.99892],[-0.32407,0.22893,-0.02313,0.37504,0.85581,-0.35627,-0.91591,0.28278,-0.28487,-0.14305,0.43315,0.8899],[-0.51722,0.4021,-0.27524,0.08027,0.57426,-0.81473,-0.96328,-0.1654,-0.21149,-0.2562,0.80179,0.5399],[0.3267,0.22742,-0.01699,0.36968,-0.8787,0.30202,0.91838,0.29618,-0.26242,0.14114,0.37438,0.91647],[0.45194,0.30387,-0.14489,0.04914,-0.59721,0.80058,0.96706,-0.172,-0.18767,0.24978,0.78343,0.56908],[-0.10155,-0.37644,-0.00578,0.99991,0.01351,-0.00032,-0.01351,0.99882,-0.04672,-0.00031,0.04672,0.99891],[-0.1184,-0.51317,-0.0693,0.9997,0.02398,-0.00579,-0.02442,0.9953,-0.09375,0.00352,0.09387,0.99558],[0.10167,-0.37648,0.00489,0.99989,-0.01458,-0.00223,0.01467,0.99882,0.04633,0.00156,-0.04635,0.99892],[0.11949,-0.52189,-0.03642,0.99948,-0.03184,-0.00562,0.03222,0.99528,0.0915,0.00268,-0.09164,0.99579]],[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,-0.0,0.0,0.0,1.0],[-0.28355,0.10694,-0.06289,0.9599,0.13145,-0.24761,-0.21632,0.90912,-0.35597,0.17831,0.39526,0.9011],[-0.49985,-0.04471,-0.32283,0.87092,0.36326,-0.33097,-0.49133,0.65713,-0.57165,0.00983,0.66047,0.75078],[0.28355,0.10694,-0.06289,0.9599,-0.13145,0.24761,0.21632,0.90912,-0.35597,-0.17831,0.39526,0.9011],[0.39396,0.00721,-0.20141,0.87092,-0.36326,0.33097,0.49133,0.65713,-0.57165,-0.00983,0.66047,0.75078],[-0.10399,-0.38454,-0.00048,0.99939,0.03482,0.00234,-0.03482,0.99939,-0.00051,-0.00235,0.00042,1.0],[-0.12642,-0.52525,-0.05325,0.99758,0.06949,-0.00058,-0.06949,0.99758,-0.00271,0.00039,0.00274,1.0],[0.10399,-0.38454,-0.00048,0.99939,-0.03482,-0.00234,0.03482,0.99939,-0.00051,0.00235,0.00042,1.0],[0.12609,-0.52527,-0.05325,0.99758,-0.06949,0.00058,0.06949,0.99758,-0.00271,-0.00039,0.00274,1.0]],[[0.04834,0.31869,-0.11644,0.99287,0.09452,0.07266,-0.09757,0.99444,0.03963,-0.06851,-0.04643,0.99657],[-0.28038,0.22817,-0.05321,0.47111,0.82971,-0.29939,-0.88112,0.4269,-0.20341,-0.04096,0.35963,0.9322],[-0.60968,0.33757,-0.19046,0.12307,0.94482,-0.30359,-0.9594,0.03505,-0.27985,-0.25377,0.32571,0.91078],[0.3187,0.15884,-0.14616,0.7768,-0.18165,0.60298,0.59021,0.54393,-0.59649,-0.21963,0.81924,0.52973],[0.32896,0.17995,-0.33566,0.64779,0.24676,0.72075,0.72548,0.08889,-0.68247,-0.23248,0.96499,-0.12144],[-0.10167,-0.37648,0.00489,0.99989,0.01458,0.00223,-0.01467,0.99882,0.04633,-0.00156,-0.04635,0.99892],[-0.11983,-0.52188,-0.03642,0.99948,0.03184,0.00562,-0.03222,0.99528,0.0915,-0.00268,-0.09164,0.99579],[0.10155,-0.37644,-0.00578,0.99991,-0.01351,0.00032,0.01351,0.99882,-0.04672,0.00031,0.04672,0.99891],[0.11806,-0.51318,-0.0693,0.9997,-0.02398,0.00579,0.02442,0.9953,-0.09375,-0.00352,0.09387,0.99558]],[[0.02039,0.31946,-0.11443,0.9985,0.04347,0.03325,-0.04482,0.99814,0.04123,-0.0314,-0.04266,0.9986],[-0.3037,0.20013,-0.06714,0.5956,0.73273,-0.32919,-0.80328,0.54388,-0.24277,0.00115,0.40903,0.91252],[-0.5578,0.23423,-0.33105,0.42184,0.63533,-0.64684,-0.9055,0.25901,-0.33612,-0.046,0.7275,0.68456],[0.31923,0.19001,-0.11895,0.63489,-0.48611,0.60051,0.77001,0.4618,-0.44026,-0.0633,0.74192,0.6675],[0.37049,0.22015,-0.30179,0.48301,-0.04158,0.87463,0.87268,0.10451,-0.47697,-0.07157,0.99365,0.08677],[-0.09786,-0.37767,0.0045,0.99982,-0.01866,-0.00154,0.01871,0.9989,0.04292,0.00074,-0.04294,0.99908],[-0.10786,-0.52375,-0.03746,0.99939,-0.03476,0.0013,0.03452,0.99563,0.08673,-0.00431,-0.08663,0.99623],[0.09773,-0.37763,-0.00529,0.9998,0.01983,0.00103,-0.01977,0.9989,-0.04243,-0.00187,0.04241,0.9991],[0.10654,-0.51574,-0.06766,0.99911,0.04213,0.00067,-0.04192,0.99562,-0.08357,-0.00419,0.08347,0.9965]],[[-0.07086,0.31318,-0.08838,0.98892,-0.12187,-0.08478,0.12142,0.99255,-0.01041,0.08542,-0.0,0.99635],[-0.32825,0.07783,-0.09292,0.95045,0.02874,-0.30956,-0.1669,0.88724,-0.43006,0.2623,0.46041,0.84807],[-0.21886,0.12627,-0.38302,0.66005,-0.71865,-0.2188,-0.35506,-0.04177,-0.93391,0.66202,0.69411,-0.28273],[0.26983,0.24224,-0.00082,0.31604,-0.94126,0.11898,0.94176,0.29604,-0.15951,0.11492,0.16246,0.98],[0.4378,0.31082,-0.08716,-0.02253,-0.87117,0.49046,0.98232,-0.11048,-0.15111,0.18583,0.47838,0.85826],[-0.09601,-0.38454,-0.00037,0.99939,-0.03482,-0.00235,0.03482,0.99939,0.00042,0.00234,-0.00051,1.0],[-0.10184,-0.52732,-0.05255,0.99758,-0.06948,0.00032,0.06948,0.99758,0.00292,-0.00052,-0.00289,1.0],[0.09601,-0.38454,-0.00037,0.99939,0.03482,0.00235,-0.03482,0.99939,0.00042,-0.00234,-0.00051,1.0],[0.10151,-0.5273,-0.05255,0.99758,0.06948,-0.00032,-0.06948,0.99758,0.00292,0.00052,-0.00289,1.0]],[[-0.02564,0.32678,-0.06214,0.99889,-0.03977,-0.02536,0.03863,0.9983,-0.0437,0.02706,0.04267,0.99872],[-0.34835,0.18229,-0.02776,0.60294,0.75806,-0.2486,-0.79516,0.54576,-0.26431,-0.06469,0.35704,0.93185],[-0.52603,0.2623,-0.32178,0.36937,0.40699,-0.83542,-0.92751,0.10589,-0.3585,-0.05744,0.90728,0.41659],[0.31056,0.2399,0.00789,0.28199,-0.94993,0.13457,0.94833,0.25471,-0.18918,0.14543,0.18096,0.97268],[0.46833,0.32922,-0.07611,-0.14064,-0.83575,0.5308,0.95434,-0.25715,-0.15201,0.26354,0.48518,0.83375],[-0.09773,-0.37763,-0.00529,0.9998,-0.01983,-0.00103,0.01977,0.9989,-0.04243,0.00187,0.04241,0.9991],[-0.10688,-0.51575,-0.06766,0.99911,-0.04213,-0.00067,0.04192,0.99562,-0.08357,0.00419,0.08347,0.9965],[0.09786,-0.37767,0.0045,0.99982,0.01866,0.00154,-0.01871,0.9989,0.04292,-0.00074,-0.04294,0.99908],[0.10752,-0.52374,-0.03746,0.99939,0.03476,-0.0013,-0.03452,0.99563,0.08673,0.00431,-0.08663,0.99623]],[[-0.00342,0.32845,-0.06251,1.0,0.0,0.0,0.0,0.99912,-0.04197,0.0,0.04197,0.99912],[-0.3342,0.20869,-0.00217,0.46343,0.8773,-0.12483,-0.87936,0.43792,-0.18696,-0.10936,0.19642,0.9744],[-0.64692,0.33063,-0.15593,0.09022,0.90472,-0.41635,-0.96971,-0.01548,-0.24378,-0.227,0.42573,0.87591],[0.3342,0.20869,-0.00217,0.46343,-0.8773,0.12483,0.87936,0.43792,-0.18696,0.10936,0.19642,0.9744],[0.50848,0.2563,-0.09051,0.09908,-0.87366,0.47634,0.97138,-0.01892,-0.23676,0.21586,0.48617,0.84678],[-0.10155,-0.37646,-0.00526,0.99991,0.01357,-0.00019,-0.01356,0.99902,-0.04214,-0.00038,0.04214,0.99911],[-0.11847,-0.51371,-0.06773,0.99969,0.0244,-0.00525,-0.02476,0.9961,-0.08466,0.00317,0.08477,0.9964],[0.10167,-0.3765,0.00436,0.99989,-0.01453,-0.00211,0.01461,0.99902,0.04175,0.0015,-0.04178,0.99913],[0.11943,-0.52158,-0.03807,0.99949,-0.03149,-0.00504,0.0318,0.99609,0.08241,0.00242,-0.08253,0.99659]],[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,-0.0,0.0,0.0,1.0],[-0.30135,0.10195,-0.00976,0.96226,0.27205,0.00651,-0.27185,0.96208,-0.02233,-0.01234,0.01972,0.99973],[-0.55587,-0.14784,-0.11797,0.91278,0.40195,-0.07254,-0.40841,0.89582,-0.17525,-0.00546,0.18959,0.98185],[0.30135,0.10195,-0.00976,0.96226,-0.27205,-0.00651,0.27185,0.96208,-0.02233,0.01234,0.01972,0.99973],[0.4344,-0.04333,-0.06342,0.91278,-0.40195,0.07254,0.40841,0.89582,-0.17525,0.00546,0.18959,0.98185],[-0.10399,-0.38454,-0.00048,0.99939,0.03482,0.00234,-0.03482,0.99939,-0.00051,-0.00235,0.00042,1.0],[-0.12642,-0.52525,-0.05325,0.99758,0.06949,-0.00058,-0.06949,0.99758,-0.00271,0.00039,0.00274,1.0],[0.10399,-0.38454,-0.00048,0.99939,-0.03482,-0.00234,0.03482,0.99939,-0.00051,0.00235,0.00042,1.0],[0.12609,-0.52527,-0.05325,0.99758,-0.06949,0.00058,0.06949,0.99758,-0.00271,-0.00039,0.00274,1.0]]],"walk":[[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0],[-0.27377,0.0797,-0.0084,1.0,0.0,-0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.39866,-0.25691,-0.10365,0.99819,-0.04199,-0.04296,0.03623,0.99125,-0.1269,0.04792,0.12512,0.99098],[0.27377,0.0797,-0.0084,1.0,0.0,0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.33844,-0.10635,-0.05508,0.99819,0.04199,0.04296,-0.03623,0.99125,-0.1269,-0.04792,0.12512,0.99098],[-0.1,-0.38461,-0.00043,1.0,0.0,0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.11417,-0.52661,-0.05292,1.0,0.0,-0.0,-0.0,1.0,0.0,0.0,0.0,1.0],[0.1,-0.38461,-0.00043,1.0,-0.0,-0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.11383,-0.52661,-0.05292,1.0,-0.0,0.0,0.0,1.0,0.0,-0.0,0.0,1.0]],[[-0.01572,0.32207,-0.08841,0.9998,-0.02,0.0,0.02,0.9998,0.0,0.0,0.0,1.0],[-0.27065,0.07631,-0.02579,0.99198,-0.10633,-0.06839,0.09778,0.98816,-0.11821,0.08015,0.11058,0.99063],[-0.35224,-0.25726,-0.16738,0.98305,-0.15561,-0.0969,0.12774,0.96062,-0.24675,0.13148,0.23019,0.96422],[0.2749,0.09613,0.00922,0.9918,-0.0977,-0.08234,0.10641,0.98834,0.10895,0.07074,-0.11682,0.99063],[0.36106,-0.08595,-0.01072,0.9975,-0.06551,-0.02659,0.06519,0.99779,-0.01288,0.02738,0.01111,0.99956],[-0.10029,-0.37656,0.02627,0.99999,0.00254,0.00345,-0.00327,0.97252,0.2328,-0.00276,-0.23281,0.97252],[-0.115,-0.52683,0.00832,0.99999,0.00254,0.00345,-0.00327,0.97252,0.2328,-0.00276,-0.23281,0.97252],[0.09962,-0.37636,-0.0271,0.99999,0.00327,0.00276,-0.00254,0.97252,-0.23281,-0.00345,0.2328,0.97252],[0.11486,-0.51344,-0.09221,0.99986,-0.01107,-0.01224,0.01075,0.9996,-0.02605,0.01252,0.02592,0.99959]],[[-0.02472,0.32543,-0.08841,0.9994,-0.03463,0.0,0.03463,0.9994,0.0,0.0,0.0,1.0],[-0.26738,0.07586,-0.03812,0.97625,-0.18763,-0.10835,0.16224,0.96448,-0.20846,0.14361,0.18593,0.97201],[-0.31583,-0.2492,-0.21122,0.96249,-0.24054,-0.1255,0.1869,0.92315,-0.33595,0.19666,0.29989,0.93348],[0.27423,0.10994,0.022,0.97535,-0.16186,-0.14997,0.18801,0.96537,0.18085,0.1155,-0.20458,0.97201],[0.37442,-0.06596,0.02215,0.98664,-0.13825,-0.08617,0.14403,0.98745,0.06479,0.07613,-0.07633,0.99417],[-0.10044,-0.36676,0.04498,0.99997,0.00385,0.0063,-0.00603,0.91831,0.3958,-0.00426,-0.39584,0.91831],[-0.11549,-0.51785,0.05304,0.99997,0.00385,0.0063,-0.00603,0.91831,0.3958,-0.00426,-0.39584,0.91831],[0.09931,-0.36642,-0.04576,0.99997,0.00603,0.00426,-0.00385,0.91831,-0.39583,-0.0063,0.39581,0.91831],[0.11545,-0.49841,-0.11937,0.99959,-0.01738,-0.02257,0.01635,0.99885,-0.04516,0.02333,0.04478,0.99872]],[[-0.02802,0.32663,-0.08841,0.9992,-0.03999,0.0,0.03999,0.9992,0.0,0.0,0.0,1.0],[-0.26601,0.07614,-0.0425,0.9685,-0.2178,-0.12068,0.18409,0.95267,-0.24193,0.16766,0.21209,0.96276],[-0.30216,-0.24449,-0.22654,0.95308,-0.27165,-0.13356,0.20668,0.90634,-0.36855,0.22117,0.32365,0.91996],[0.27364,0.11534,0.02661,0.96713,-0.18351,-0.17601,0.21838,0.95404,0.20522,0.13026,-0.23691,0.96276],[0.37855,-0.05762,0.03417,0.98047,-0.16332,-0.10958,0.17358,0.98054,0.09168,0.09248,-0.10891,0.98974],[-0.10048,-0.36238,0.05152,0.99996,0.0042,0.00739,-0.00709,0.89159,0.45279,-0.00469,-0.45283,0.89158],[-0.11564,-0.51265,0.06909,0.99996,0.0042,0.00739,-0.00709,0.89159,0.45279,-0.00469,-0.45283,0.89158],[0.09918,-0.36199,-0.05228,0.99996,0.00709,0.00469,-0.0042,0.89159,-0.45283,-0.00739,0.4528,0.89159],[0.11562,-0.49183,-0.1288,0.99946,-0.01927,-0.02658,0.01787,0.99848,-0.05216,0.02754,0.05165,0.99829]],[[-0.02472,0.32543,-0.08841,0.9994,-0.03463,0.0,0.03463,0.9994,0.0,0.0,0.0,1.0],[-0.26738,0.07586,-0.03812,0.97625,-0.18763,-0.10835,0.16224,0.96448,-0.20846,0.14361,0.18593,0.97201],[-0.31583,-0.2492,-0.21122,0.96249,-0.24054,-0.1255,0.1869,0.92315,-0.33595,0.19666,0.29989,0.93348],[0.27423,0.10994,0.022,0.97535,-0.16186,-0.14997,0.18801,0.96537,0.18085,0.1155,-0.20458,0.97201],[0.37442,-0.06596,0.02215,0.98664,-0.13825,-0.08617,0.14403,0.98745,0.06479,0.07613,-0.07633,0.99417],[-0.10044,-0.36676,0.04498,0.99997,0.00385,0.0063,-0.00603,0.91831,0.3958,-0.00426,-0.39584,0.91831],[-0.11549,-0.51785,0.05304,0.99997,0.00385,0.0063,-0.00603,0.91831,0.3958,-0.00426,-0.39584,0.91831],[0.09931,-0.36642,-0.04576,0.99997,0.00603,0.00426,-0.00385,0.91831,-0.39583,-0.0063,0.39581,0.91831],[0.11545,-0.49841,-0.11937,0.99959,-0.01738,-0.02257,0.01635,0.99885,-0.04516,0.02333,0.04478,0.99872]],[[-0.01572,0.32207,-0.08841,0.9998,-0.02,0.0,0.02,0.9998,0.0,0.0,0.0,1.0],[-0.27065,0.07631,-0.02579,0.99198,-0.10633,-0.06839,0.09778,0.98816,-0.11821,0.08015,0.11058,0.99063],[-0.35224,-0.25726,-0.16738,0.98305,-0.15561,-0.0969,0.12774,0.96062,-0.24675,0.13148,0.23019,0.96422],[0.2749,0.09613,0.00922,0.9918,-0.0977,-0.08234,0.10641,0.98834,0.10895,0.07074,-0.11682,0.99063],[0.36106,-0.08595,-0.01072,0.9975,-0.06551,-0.02659,0.06519,0.99779,-0.01288,0.02738,0.01111,0.99956],[-0.10029,-0.37656,0.02627,0.99999,0.00254,0.00345,-0.00327,0.97252,0.2328,-0.00276,-0.23281,0.97252],[-0.115,-0.52683,0.00832,0.99999,0.00254,0.00345,-0.00327,0.97252,0.2328,-0.00276,-0.23281,0.97252],[0.09962,-0.37636,-0.0271,0.99999,0.00327,0.00276,-0.00254,0.97252,-0.23281,-0.00345,0.2328,0.97252],[0.11486,-0.51344,-0.09221,0.99986,-0.01107,-0.01224,0.01075,0.9996,-0.02605,0.01252,0.02592,0.99959]],[[-0.00342,0.31726,-0.08841,1.0,-0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0],[-0.27377,0.0797,-0.0084,1.0,0.0,-0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.39866,-0.25691,-0.10365,0.99819,-0.04199,-0.04296,0.03623,0.99125,-0.1269,0.04792,0.12512,0.99098],[0.27377,0.0797,-0.0084,1.0,0.0,0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.33844,-0.10635,-0.05508,0.99819,0.04199,0.04296,-0.03623,0.99125,-0.1269,-0.04792,0.12512,0.99098],[-0.1,-0.38461,-0.00043,1.0,0.0,0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.11417,-0.52661,-0.05292,1.0,0.0,-0.0,-0.0,1.0,0.0,0.0,0.0,1.0],[0.1,-0.38461,-0.00043,1.0,-0.0,-0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.11383,-0.52661,-0.05292,1.0,-0.0,0.0,0.0,1.0,0.0,-0.0,0.0,1.0]],[[0.00889,0.32221,-0.08841,0.9998,0.02,0.0,-0.02,0.9998,0.0,0.0,0.0,1.0],[-0.2749,0.09613,0.00922,0.9918,0.0977,0.08234,-0.10641,0.98834,0.10895,-0.07074,-0.11682,0.99063],[-0.4395,-0.23364,-0.03698,0.9975,0.06551,0.02659,-0.06519,0.99779,-0.01288,-0.02738,0.01111,0.99956],[0.27065,0.07631,-0.02579,0.99198,0.10633,0.06839,-0.09778,0.98816,-0.11821,-0.08015,0.11058,0.99063],[0.31183,-0.10834,-0.09779,0.98305,0.15561,0.0969,-0.12774,0.96062,-0.24675,-0.13148,0.23019,0.96422],[-0.09962,-0.37636,-0.0271,0.99999,-0.00327,-0.00276,0.00254,0.97252,-0.23281,0.00345,0.2328,0.97252],[-0.1152,-0.51344,-0.09221,0.99986,0.01107,0.01224,-0.01075,0.9996,-0.02605,-0.01252,0.02592,0.99959],[0.10029,-0.37656,0.02627,0.99999,-0.00254,-0.00345,0.00327,0.97252,0.2328,0.00276,-0.23281,0.97252],[0.11466,-0.52683,0.00832,0.99999,-0.00254,-0.00345,0.00327,0.97252,0.2328,0.00276,-0.23281,0.97252]],[[0.01789,0.32567,-0.08841,0.9994,0.03463,0.0,-0.03463,0.9994,0.0,0.0,0.0,1.0],[-0.27423,0.10994,0.022,0.97535,0.16186,0.14997,-0.18801,0.96537,0.18085,-0.1155,-0.20458,0.97201],[-0.46482,-0.20876,0.01271,0.98664,0.13825,0.08617,-0.14403,0.98745,0.06479,-0.07613,-0.07633,0.99417],[0.26738,0.07586,-0.03812,0.97625,0.18763,0.10835,-0.16224,0.96448,-0.20846,-0.14361,0.18593,0.97201],[0.29054,-0.10434,-0.12737,0.96249,0.24054,0.1255,-0.1869,0.92315,-0.33595,-0.19666,0.29989,0.93348],[-0.09931,-0.36642,-0.04576,0.99997,-0.00603,-0.00426,0.00385,0.91831,-0.39583,0.0063,0.39581,0.91831],[-0.11578,-0.4984,-0.11936,0.99959,0.01738,0.02257,-0.01635,0.99885,-0.04516,-0.02333,0.04478,0.99872],[0.10044,-0.36676,0.04498,0.99997,-0.00385,-0.0063,0.00603,0.91831,0.3958,0.00426,-0.39584,0.91831],[0.11515,-0.51785,0.05304,0.99997,-0.00385,-0.0063,0.00603,0.91831,0.3958,0.00426,-0.39584,0.91831]],[[0.02119,0.3269,-0.08841,0.9992,0.03999,0.0,-0.03999,0.9992,0.0,0.0,0.0,1.0],[-0.27364,0.11534,0.02661,0.96713,0.18351,0.17601,-0.21838,0.95404,0.20522,-0.13026,-0.23691,0.96276],[-0.47297,-0.19808,0.03092,0.98047,0.16332,0.10958,-0.17358,0.98054,0.09168,-0.09248,-0.10891,0.98974],[0.26601,0.07614,-0.0425,0.9685,0.2178,0.12068,-0.18409,0.95267,-0.24193,-0.16766,0.21209,0.96276],[0.28249,-0.10172,-0.13775,0.95308,0.27165,0.13356,-0.20668,0.90634,-0.36855,-0.22117,0.32365,0.91996],[-0.09918,-0.36199,-0.05228,0.99996,-0.00709,-0.00469,0.0042,0.89159,-0.45283,0.00739,0.4528,0.89159],[-0.11596,-0.49182,-0.12879,0.99946,0.01927,0.02658,-0.01787,0.99848,-0.05216,-0.02754,0.05165,0.99829],[0.10048,-0.36238,0.05152,0.99996,-0.0042,-0.00739,0.00709,0.89159,0.45279,0.00469,-0.45283,0.89158],[0.1153,-0.51266,0.06909,0.99996,-0.0042,-0.00739,0.00709,0.89159,0.45279,0.00469,-0.45283,0.89158]],[[0.01789,0.32567,-0.08841,0.9994,0.03463,0.0,-0.03463,0.9994,0.0,0.0,0.0,1.0],[-0.27423,0.10994,0.022,0.97535,0.16186,0.14997,-0.18801,0.96537,0.18085,-0.1155,-0.20458,0.97201],[-0.46482,-0.20876,0.01271,0.98664,0.13825,0.08617,-0.14403,0.98745,0.06479,-0.07613,-0.07633,0.99417],[0.26738,0.07586,-0.03812,0.97625,0.18763,0.10835,-0.16224,0.96448,-0.20846,-0.14361,0.18593,0.97201],[0.29054,-0.10434,-0.12737,0.96249,0.24054,0.1255,-0.1869,0.92315,-0.33595,-0.19666,0.29989,0.93348],[-0.09931,-0.36642,-0.04576,0.99997,-0.00603,-0.00426,0.00385,0.91831,-0.39583,0.0063,0.39581,0.91831],[-0.11578,-0.4984,-0.11936,0.99959,0.01738,0.02257,-0.01635,0.99885,-0.04516,-0.02333,0.04478,0.99872],[0.10044,-0.36676,0.04498,0.99997,-0.00385,-0.0063,0.00603,0.91831,0.3958,0.00426,-0.39584,0.91831],[0.11515,-0.51785,0.05304,0.99997,-0.00385,-0.0063,0.00603,0.91831,0.3958,0.00426,-0.39584,0.91831]],[[0.00889,0.32221,-0.08841,0.9998,0.02,0.0,-0.02,0.9998,0.0,0.0,0.0,1.0],[-0.2749,0.09613,0.00922,0.9918,0.0977,0.08234,-0.10641,0.98834,0.10895,-0.07074,-0.11682,0.99063],[-0.4395,-0.23364,-0.03698,0.9975,0.06551,0.02659,-0.06519,0.99779,-0.01288,-0.02738,0.01111,0.99956],[0.27065,0.07631,-0.02579,0.99198,0.10633,0.06839,-0.09778,0.98816,-0.11821,-0.08015,0.11058,0.99063],[0.31183,-0.10834,-0.09779,0.98305,0.15561,0.0969,-0.12774,0.96062,-0.24675,-0.13148,0.23019,0.96422],[-0.09962,-0.37636,-0.0271,0.99999,-0.00327,-0.00276,0.00254,0.97252,-0.23281,0.00345,0.2328,0.97252],[-0.1152,-0.51344,-0.09221,0.99986,0.01107,0.01224,-0.01075,0.9996,-0.02605,-0.01252,0.02592,0.99959],[0.10029,-0.37656,0.02627,0.99999,-0.00254,-0.00345,0.00327,0.97252,0.2328,0.00276,-0.23281,0.97252],[0.11466,-0.52683,0.00832,0.99999,-0.00254,-0.00345,0.00327,0.97252,0.2328,0.00276,-0.23281,0.97252]],[[-0.00342,0.31726,-0.08841,1.0,0.0,0.0,-0.0,1.0,0.0,0.0,0.0,1.0],[-0.27377,0.0797,-0.0084,1.0,0.0,-0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.39866,-0.25691,-0.10365,0.99819,-0.04199,-0.04296,0.03623,0.99125,-0.1269,0.04792,0.12512,0.99098],[0.27377,0.0797,-0.0084,1.0,0.0,0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.33844,-0.10635,-0.05508,0.99819,0.04199,0.04296,-0.03623,0.99125,-0.1269,-0.04792,0.12512,0.99098],[-0.1,-0.38461,-0.00043,1.0,0.0,0.0,0.0,1.0,-0.0,-0.0,0.0,1.0],[-0.11417,-0.52661,-0.05292,1.0,0.0,-0.0,-0.0,1.0,0.0,0.0,0.0,1.0],[0.1,-0.38461,-0.00043,1.0,-0.0,-0.0,-0.0,1.0,-0.0,0.0,0.0,1.0],[0.11383,-0.52661,-0.05292,1.0,-0.0,0.0,0.0,1.0,0.0,-0.0,0.0,1.0]]],"atlas":"pZKlkuWiJqvlouaiJqvmogajBqPmosWapZqlkmSKZIqlkqWS5qLmouWixZrFmuWixZqlmmSKxZqFkoWShZLFmkSCJIIDeiR643EkemSKRIJkimSKhZKEimSKpZqFkoWSpZqlksWa5aLmooWSZIpkikSKhIpkigajpZKlkqWapZLFmuai5qImqyarpZJns0azBqOFksWahZLFmoSKpZKlkkSChZJEgoWSZIpkimSKRIJEgsWapZLFmoWSpZokgqWShZKEisWahZJEioWSJIJEgoSKpZKlkgaj5qLmogajZIrmogajJqsmq8WaxZqlkmSKhZKFkgR6ZIrlooWSpZqlmmSKpZKFkqWSZIrlouWipZrFmoWSRIJkikSCA3oDemSKhZJEgmSKRIKFkoSKpZLlogarpZIGq+ai5aLFmqWSxZoGo+Wi5qKlkqWSpZKlmoWK5qLmouaiBqvmosWaJqvFmkSChZKlkqWapZKFkoWShZLDaSR6RIJEgiSCZIqFkoWShZIDeoWSpZKFkoWKZIrFmoWSpZqlkqWSZIpEimSKRIqlmqWSxZqlkmSKxZrmouWa5aLmouaiBqsGq+aixZqlkqWSpZKlkoWSxZpkimSKJIKEioWSZIpkikSC43GFksWapZLmooWShZJEimSKZIpkioWSZIpEgiSCRIJEgmSKZIqFkoWSxZrmouai5qLmogar5qIGqwajxZrFmqWSpZKlmoSKpZKlkuai5aKlkuWixZrFmsWaZIrFmoWSpZJkioWSZIqEikSCA3IDekSCZIpEgmSKhZKFkmSKZIqFkqWSpZqlmuai5qLmosWaZIqEioWSpZKlmmSKpZqlmmSKhZLFmuWi5qLFmiarJqulmkazBqsmq6WahZLFmsWahZKFkoWSRIJkikSCRIKFkiSCRIJEgmSKhIqFksWaJIKlkoWShZKlkmSKhZKFkmSKRIJkikSCZIqFkqWapZrmoqWS5qKFkkazRrMGo0azxZrlouWihZKFkmSKhZLFmsWa5qIGq4WSJIKFkqWSxZqFksWapZLFmoWSZIpEgiSCJHpkiiR6ZIpkigR6hZJEgiSCRILFmgarBqvFmuaixZrlmsWaxZrFmsWa5qKlkqWapZKFkqWSpZLlouaixZomswaj5aLlouaiZIqEimSKhZKFkmSKhIokguNxJIJEgmSKRIJkimSKhIpkikSCxZqlkqWShZJkisWahZKlmsWahIpkimSKZIpkisWapZKFkgajpZrFmsWaBqPlogarJqtGswarBqsmq+WipZqFkqWShZKlmqWShZKFkoWShZJkimSKZIpEgsWaxZrFmuWixZpkikSChZJEgmSKZIpkikSCZIpEgmSKhIqEimSKZIqlkqWSJqvmoqWS5qKlmiarBqvmogajxZqlkqWShIokesWa5aLFmoSKBqPlosWaxZqFksWapZpkiqWShZJkikSCA3okgkSCJIJEgkSKhZIkgkSChZKlkqWSpZqlmqWSxZrmosWaxZpEgmSKZIqlmoWSpZKlmmSKhZLFmgaj5aLmosWa5qIGqwarJrMGo+Wi5qKlmoWShZKFkqWahZKFkiSCJHpEggN6JHqFkkSChZKFkqWa5qKFkoWSZIqFkmSKRIJkikSChZJkiiSCZIpEgkSCxZqlksWa5ZrlosWaJqvFmkazJqvlouWipZKFkoWSZIpkioWSpZLlmqWSxZqlkoWSpZLFmsWaxZpEiqWahZKlkmSKZIrDcUSChZIkgoWKBHpEgmSKRIKlmqWSxZrmouWiBqvFmsWaxZqlkuaihYrmosWaxZqFkqWSZIrFmuWixZqFkgajBqPlosWaxZrFmoWSpZLFmqWahZJkimSKRIIkgmSKZIpkimSKA3KFkoWShZKEiqWShIqlkoWSpZqFksWaxZqFkmSKRIJEgkSChZKlksWaxZrmogarxZrmouaiBqsGq+aiBqsms8WaxZqFkoWSRIKFkoWShZJEgqWaRIKFkmSKZIpkiqWSpZLFmqWSZIqFkoWKZIpEimSK43FkiiSChIpkioSKRIpkimSKpZKlkoSKxZrmogar5qIGo8WaBqsGo8Wa5qLFmoWS5aKFkoWShZKlksWa5qLloqWahZKlmmSKpZLFmqWSxZqEikSKJIIkekSCJHpkigN6ZIqEikSCZIqFkoWKpZLFmsWa5aLmosWaBqOlmkSCpZJkiqWahZLFmqWaRIKFksWa5qLFmsWa5aIGqwajBqsmqwarpZrFmmSKZIqlkqWSpZJEimSKhZJEguNxRIIkgiR6RIKlksWapZrFmqWapZKFkkSChZKEioWSpZqlkmSKJIJEgiSCZIpkisWapZrmouWixZpkigajJqsms+WiBqulmkSKpZJkimSKhZKlksWapZqFkoWShIqlkoWS5qLFmqWSpZpkimSKRIJEgiR6A3oDekSCZIpkikSKJIJEioWSpZLFmuaixZoms+ai5qLloqWSpZJEisWa5aKlkoSKRIKFkqWaBqMGo4WSBqsGqyarBqvFmqWahZLFmqWShZKlkmSKRIIkgkSCJHpEgkSCZIoDeqWShZKFkqWSpZKFkqWSZIrFmuWiBqOlmoWShIpEgmSKhIqFksWaxZqlkuaiBqPFmsWa5aIGqyarRrMmqwajhYrFmqWapZJkiqWaZIpEgoWSpZKFkmSKZIpkigN6hZLFmuai5ZqlmoWSRIKFkmSKRIrDcUSCZIpkimSKZIokgmSKZIokeiR6pZKFkuaixZoGo6WSxZrmosWaxZrmouWixZrFmmSKpZIkgsWaxZqlkqWSpZqFksWaxZrFmqWapZKlkoWKJIIkekSCJIJEgkSCJIJkimSKRIJEgqWSpZLFmoSKxZrFmsWaBqPFmsWaRIJEgmSKpZLFmuaixZpkisWaxZrFmuWi5aIGq+WiJqsGowarBqPFmqWapZKlmsWapZKlmoWSZIpkiuNxRIJEikSKRIJkiqWaZIqlmsWaZIqFkoWKpZqlmqWShIqlkoWShIrjcUSCZIpkikSKhZKlkgaj5qLlouWixZomqyar5qLmogarpZLFmoWSZIpkiqWSpZrloqWSpZKEioWSZIrlmsWapZqlmqWShIpEgkSCJHokeiSCZIqEioSKRIJEgmSKZIqlkuai5qIGo+Wi5aLFmsWahZKlkmSKxZoGo8WahZJkiqWaxZqlmgarpZImqwaj5aLmosWaxZqlkoWSxZqlkoSKZIokeiSCJIJkiiR6ZIpkikSCpZLFmoWShZLFmmSKhZJkiqWSxZrmouWiJIJkigN6JIKEimSKpZqlkqWaZIrmouai5qLFmuWiBqsGqwarxZqFksWapZKlmmSKpZpkikSKpZpkikSCZIpkioSKpZKlksWapZKlkqWaJIKFkiR6hZJkiqWSRIIDemSKZIpEgkSCRIJEgmSKZIqFkkSC5aLmosWaxZrFmuaiBqvFmuWi5aKlksWapZKFkoWS5aIGq8WaxZrFmqWSxZqFkqWaxZqlmqWaxZqFkiR6JHpEgkSCJIIDeoWSZIpkimSKhZKEiqWSpZLFmsWa5qIGq8Wa5aJEgqWShZKlkqWapZKFkmSKxZqlksWaxZoGoyarBqsGqwajBqvFmoWSxZpkioWSpZqEikSCZIpkikSCRIJEgkSKZIpEiqWSxZqlksWahZKlkoSKRIKFkqWSZIqlkqWShZJkiuNxZIqlkkSCZIqlkqWa5qIGq8WaxZpkiiarJqtGs+Wi5qKlkoWShZKlkiSChZLFmsWa5qJEioWSpZLFmqWaBqulmsWaZIqlkiSCA3oDegN6ZIqFkkSKRIIkekSCpZKFkuWipZLmoqWS5Zomq8WaxZrFmsWahZLlouaixZqFkkSChIqlkuWiBqulkiar5aIGq8WapZKFksWahZJkiqWapZJEigN6RIokegN6RIJkioWShZKFkuWipZKFksWapZqFkoWSpZrloqWa5qJkioWSZIpkimSKhZJkikSCxZrFmuaixZrlosWaBqsmqyarBqvmoqWShZKlmqWShZKEioWSRIKFkkSChZJkimSKJHrFmsWa5aKlksWaRIKEimSKhIqEioSKhIqFkgN6JIJEgmSKRIJEgkSCZIpkioWSxZoGo6WSBqMGqwarxZomq+aipZoGq+WiBqOlmoSKZIqFkoWSBqPmoqWShZLmouaipZKlkqWSpZKlmoWSZIokggNyA3pEgiSChZKFkmSKRIJkioWShZKFiqWa5aLlouai5aLlokSKZIqlkoWSxZqlksWahYrFmsWapZLmosWaBqMmqwarJqvloqWShZKlkoWSpZrFmiSCZIpkikSC43EkgkSKZIpkimSKhIqFkuaipZKFkoWShZJkioWSpZKlmsWaBHpkimSKZIpkikSCZIpEgmSK5qKlmsWapZoGqwarJqsGqwarBqvlosWaxZqFkqWSpZJkioWSpZrFmmSKpZrFmoWS5qLFmoWSpZqlkkSChIpEgiSCRIJEgmSKZIpEgmSKZIqFksWaxZqlkuaipZLFmsWapZrmomSKpZKFksWa5aKlmoWSZIqlkqWaBqsGo8WaBqMGq6WSxZrFmqWSpZKlkoWKxZqlkgN6RIIDemSKRIJkiqWSJIKEioWSRIKlkqWSJIKEioWSpZoGq0SCxZqlmiSCpZIkgoSKhIoDemSKxZrFmsWaxZrmosWa5aLlokezR7Ploiar5aLFmoWSpZIkgoWSRIpEgqWSRIJEgoSKRIIDeqWSBqvFmqWSxZpEgoWKRIJkimSKRIJkikSChZKlkiSCRIJEgmSKZIqFkoWShZLFmiarhZLmooWSBqMGo+aixZrFmsWaxZrFmoWSRIpkiiR65aKlkmSKxZqlksWaxZrloqWShIqlmsWaZIokeiSCA3pEgkSC43FkioWSZIpkikSCxZrlosWaxZrFmqWSxZrFmqWaRIKFkoSKhIqlkmSKxZrFmqWS5aLFmuWi5qLmogarxZpGsyar5qKlmoWSZIqlkoWSRIKFkmSKZIpkimSKJHpkioWSZIqFkqWapZJkimSKZIqFkqWapZLFmsWaZIqlkqWSRIqFkoWSRIJEgkSCpZLFmuWixZqlmsWa5aLFmgarJqtGswajpZrloqWahZJkikSChZKlkqWSpZqFkmSKhZKFiqWSpZqlkqWSZIpEgkSCJIJEgiR6RIKlmoSKRIJEgoSKpZKFksWa5qKlmqWa5qLFmsWapZLFmoWS5qLFmqWSxZpkioWSxZrFmsWaxZoGq+aipZrFmsWahZKFkuaipZLFmmSKA3oDeiR6RIIkgmSKZIqEioWSZIqFkqWSRIKFkqWSpZLFmsWaxZrFmsWapZKFkiR6hZJkigN6pZKlmqWS5aJEiuai5aLFmgarxZpGsyarJqvmokSChZKlkmSKhZJkiqWShIqEimSKZIpkiiSCpZKlmuWixZpEgoWShIokgmSKZIpEgmSKA3pkimSKRIJEgsNxhYqFimSKZIqFisWaJqsGq+WipZLmouai5aLlosWaxZrmosWaxZokgmSKJILmoqWahYrFmuaixZrFmsWapZrFmqWapZKFkiSCJHokeiR6RIIDemSKZIqFkiR6ZIqlmsWahZKFkqWS5qIGo8Wa5aIkemSKxZpkiuWihZLFmsWapZrlmqWSpZomq8Wa5qImq0azBqMGq+aiZIpkisWaxZqlkmSKhZJEgiSChIoDekSCpZKFkqWapZKFkmSKZIpkimSKhZKFkqWShZKFkmSKRIJEgkSKA3pEgmSKxZrFmsWaJqvlooWS5aLFmsWaJqsGowarBquFkuaipZKFkmSKhIqFkoWSpZKlkmSKhZKFkqWSxZrFmoSKhZKlkmSKZIoDekSCZIpkimSKRIKFkmSKZIqlkuWipZrlosWa5qIGo8WapZKFksWapZrlouaixZqlmqWSpZLFmgaj5qKFkgarJqulmgajhZKlmqWSxZqlmoWSZIoDegN6RIJkioSKZIpEgoWSpZpEgqWSZIqlkoWShZLloqWaxZrloqWaZIpkimSKZIpkiqWapZqlmkSKpZLFmoWSxZrlouWi5qIGowarJrPFmgar5qKlmqWahZJkioWSpZIkgmSKhIpkimSKZIpkisWahZKlmsWaJIJkiiSCRIJEgmSKZIpEgkSCZIpkimSKRILFmsWahZKFkkSCBqMGq+ai5aKlmuaiBqMGqwar5qLFmuWa5aLlomSKZIqFkqWSxZrFmuWapZrlosWaxZrFmoWSxZqlkqWSA3oDeiSCA3pkiiR6ZIpkioWShZKEioWSxZrFmsWa5qLmosWa5aLFmqWSZIqEiqWS5aKFkuWixZqlkqWSpZLlosWaxZrloiarxZoms+WipZKlkqWSpZLFmqWSRIKFkkSCJIJEiiSCZIpkiqWSxZrFmmSKZIqFkoSKpZqlmqWapZpkimSKhIpkimSKJHpEioWKZIrFmuWi5qIGo4WKxZrFmmSK5aImqyarBqsGo6WaxZqlksWahZKFkmSKpZLFmsWapZpEgoWShZJEgsWahZLlmoWKZIpEgiSCRIJEgmSKpZJEikSCA3pEimSKxZrFmsWaBqvmouWi5aLFmqWS5aKFksWaxZrloqWShZKFkqWShZLmogarBqvlosWa5qKlmsWaxZqlmoWShZJkiuNxJHpkimSKJIJkiiSChZJkimSKpZJEgmSKpZKlksWa5aLloqWSJHpEimSKRIqFkoWShZKlmoWSpZKlksWaBqvmosWaBqPFmuai5qJGs+aiJqvmosWahZKlkmSKpZJkioSKZIqFkoSKRIJkikSChZKlkqWSpZJEgoWSRIJkimSKRIJEgiSChZJEgkSCRIIkemSKZIpkimSKRILlouaiBqsGq8WaJqvlouai5aIGq8Wa5qLmoqWaRIpkioWSxZoGoyarxZrloqWS5aLloqWaxZrFmmSKZIpEgiSCA3rjcUSCBHpEgmSKZIpEgoWShIrFmsWaBqMGo+aixZrlmoWSpZJkioWShZKlkuWapZqlksWa5aKlkqWaxZqlmiarRrPloiar5aIGq8WahZKFkqWSxZokgmSKZIpkikSCRIIkgoWSpZKFkqWShZJkiqWaZIqEiqWahYqlkmSKpZqFkkSCRIIkgkSChZKFkqWapZImq+aiBqsGq+Wi5ZoGowajBqsmqyarxZqlksWapZKFkqWSZIqlmuaixZqlmmSKhZLFmsWaxZrFmoWShIqEioSKRIJEgiSCRIJEgmSKZIokemSKZIrFmgarxZrmosWaxZrmouaipZKlmqWS5aLmosWahIqFkoWSxZrFmuWi5qLFmgajBqvFmsWahZKlmuWihZLFmoWSRIIkegN6JHoDemSKJIKFkmSKpZqFkoWSpZpkiqWS5aLFmoWSxZpkikSCRIKFkoWSpZKlkqWSxZrFmuai5ZrFmuWiBqvlouWiBqsmqyar5aIGqwajhZLmoqWShZKFkmSKhZKEimSKxZoEemSKZIqFksWaxZrlmoWSpZJkioWSZIokekSChIqEikSCJIIkggN6hZKFkoSKhIrFmuWi5qLmouWipZLFmsWaBqvmosWaxZrlouWipZpkimSKZIqFksWa5aKFkqWSxZqlkuWahZKlkqWShZLFmoWSJHoDegNyRIJEgmSKhZJkimSKpZqlksWaxZoGowar5aLloqWSRIKlmmSKhZKlkmSKxZqEiqWaxZrmoqWa5aIGo8WaBqMGq8WaBqsGq+aipZqFkmSKpZLFmsWahIqEikSCRIIkgkSCpZJkioWSpZqlkmSKZIpEgqWahZLFmqWaZIqFkkSChIokekSCZIpEgoWSxZrmogajpZLFmuWiZIrlogajJqsmqwarxZrFmoWShZKlkmSKZIqlkoWSxZqlmqWSRIqlmoWSxZrlosWapZLFmoWShZJkiiSCRIJEgmSKJIJkimSKRIJkisWaBqsGo+WiBqPloqWaxZqFiqWSxZrFmqWSxZrFmqWahZKFksWapZIGo8WaBqsGq4WSpZqlmoWSxZqlkmSKpZJkigN6A3okgkSChIokgqWSpZKlkmSKpZKlmsWapZLFmsWaxZqFimSKhIpkiqWSZIpkiqWahZLFmsWa5qLFmqWSxZrlouWi5qIGqwarJqtHs8Wa5aLFmsWapZJkisWaZIqFkqWShZKFkiSCRIKlkmSKxZrFmuaihZIkgqWSJHpkioSKZIpEgmSKhZJEimSKA3qlkqWShZKFkqWSxZrlouaixZqFkuWi5aLmogajpZLlouai5aLFmoWSpZJkioWS5aLmooWSxZrFmoWS5aKlmsWapZqFkoWShZJkigN6JIIkemSKpZJEikSCZIqEiqWSxZrloqWS5qImq6WaxZpkikSChZKFiqWSpZKlmkSKhIrFmsWaxZrFmsWa5qImqwajZ7sGq+aipZKlkoWSZIrFmqWSpZJEimSKRIIDeoSKJIIkgmSKhZLFmsWaJIKFkoWShIpkiqWSxZpEgoWSRIKFkkSCZIpkiiR6pZLmogaj5qLFmuWiBqvlogajJqsGqwajBqPmouaixZqEioWSpZJEgoWKhIrFmuWixZpEisWapZLFmsWaxZrlooWShZKFkkSCA3pEgmSKRIIkgoSKRIJkioWSxZrFmiar5aLFmuaiZIoGq8WaxZrFmqWa5qKlmsWahZKFkqWSpZLFmuWa5qIGq+Wi5qLlosWaZIqlmqWS5qKEimSKRILDaeNxJIJkioWShZKlkkSChZJkioWKZIqlmsWaBqvFmqWSZIqEiqWSZIqlksWapZqlkqWapZrlosWaBqvlogajpZoGqyarRrMmqwar5qKlmoWSpZKFkoWShIpkioWShZKFkqWSJIJkimSKZIqlmuWi5aKFkkSCZIpEgmSKZIpkimSKRIpkiuNxZIpEgkSCRIJkimSKpZLFmiarpZLmosWa5qLmouaiBqPFmsWaxZrmosWa5qKFkoSKZIrmosWapZrmogaj5aLFmuWipZKlmsWaRIqlkoSKRIIkeiR6RIJEgmSKRIJEgmSKxZrFmsWa5qLlmuWixZrFmkSKZIqFioWShIrmooWSxZrFmqWSxZrFmuaiBqsGoyazRrMGqwar5qKlkoWShZKFkoWShIqlkqWSZIpkigN6ZIpEimSKZIrFmkSCpZKlkqWSZIqFkoSKRIKFkqWSpZKFkoWSZIoDekSChZKEisWaxZoGo8Wa5aLlogajBqvFmkezBqMGo+WixZqFksWahZKlkiSChZKlmsWapZqFkmSKZIrFmqWSBqPloqWSpZpkimSKRILjcSSCA3pkikSCRIokekSCZIpkiuai5qLFmgarJquFkqWapZKlmqWa5ZqlmsWaxZqFkoWShZKlkqWS5aIGq+ai5qIGowar5qLlomSKZIrlooWSZIpEgiR6RIJEggN6ZIokgqWShZKEiqWShZKlkqWaxZrFmoWSZIpkimSKRIKlmqWSxZqFksWaxZrmogajBqPlmsWa5aLloiarRrPmokaz5aKlksWapZqlmiR6pZKlmoWSJIKlksWahZJkiqWShIqFksWaxZqlmqWSZIpkimSKZIpEgkSCZIokeoWSJIJkimSKZIpkikSKRIqlksWa5aJkiiarxZrmouWixZqlmqWS5qLFmuaiBqOlkoWSZIpkisWa5aLmouWixZrlmoWK5aLFmsWaxZrFmoWShZJkigN643FEgmSKhIqlkmSKRIJkisWaxZrFmsWa5qLFmqWaZIqFkoWSxZqlkqWSpZKlmqWS5aLmouaixZoGq+aixZrlogarxZrloqWSpZqlkqWS5ZqlkkSCZIpEgmSKZIpkimSKZIpkiqWSZIrFmqWSxZpkikSCZIqlkoWShZKlkoSKRIJkiiSCRIJkiqWSxZoGq+aipZLlosWaBqsmqwajRrNHsyarxZrFmqWShZKlkoSKRIKlmqWapZLFmsWahYqFkoWSpZLlouWiZIrFmqWSJIKlkiR6RIKjaWSKZIpkikSCRIKEiuWi5ZrmouaiBqvlosWaxZrFmqWSpZLFmqWaxZrFmqWShZKlkoWS5qImq8Wa5aLloqWaxZrFmqWSJHqFkuWihZKlkmSKJIIkeiSChYpkimSKpZKlkoWS5aJkiqWShZKlkuaixZqFkmSKZIpEgoWShZKlkoWS5qLFmqWa5aLFmuai5qIGo2ezJqvFogar5aKFkqWapZKFkkSChZKlkoSKZIqFkoWShZJkimSKZIpEgqWSpZqlmqWShIpkiqWSZIpkikSCZIpEggR6hZIkemSKJIKFkoWSZIpkimSK5aLFmqWS5qKFkuWiBqMGo8WahZIGq8Wa5aLmooWSpZKFkkSKpZLlosWa5qLmoqWapZLFmqWaxZqlkuWiZIpkimSKZIokgsNphIokgkSKJHqFkoWSpZqlksWapZLFmuaiZIqFkoSKpZKFksWapZqlkqWahZLFmuaixZoGqwajBqtGswajxZrFmqWShYpEgsWapZKlmkSKhZJEgoSKZIpEgoSKA3pkioWSpZLFmsWaZIqFkqWSZIqFkqWSxZqEimSKJHoDekSKJHpkiqWSpZKlmsWa5qKFkqWS5aLFmgar5qIGqyarBqPFmqWShZJkioWKZIpkiqWaxZrFmsWahZJkioWShZKlksWaxZqlkuWihZJkioSK43FEgkSCRIJkimSKZIpkimSKpZKlkqWSxZqFkuaiBqvFmuWixZrFmmSK5qLFmsWapZJEgqWSxZqlmuai5qIGqwarpZLlouWapZJkiqWaxZqlmoWSA3okegN6JHpEgkSCpZIkgoWShZJkimSKhZJkioSKxZrFmsWahIpkimSKpZIkgqWSpZIGo+ai5qLFmsWaxZrmogajR7Mms+WiJrPFmsWapZqFkoWSpZKFkmSKZIpkioWShZJkimSKZIqFiqWSxZrFmsWaxZqFkiSChIrjcWSKRIpkiiSCJHqlkgR6JIJEioWShZJEikSKpZrlogaj5qLFmoWS5qIGo8WaBqOlksWaxZrFmsWaRIKEimSKpZKlksWaxZqlkgarxZpkisWaBqulmsWaxZokeqWahZIDegNyRIIkgqWSpZJEgmSKhZKlmoWShZLmogarxZrmosWapZKFksWaxZqlksWaxZrFmuWi5aLmosWaJqvFmgarBqsGo8WapZqFkqWSpZrFmmSKhZJkikSKRIJkimSKRIJEgoWSpZJkiuWipZJkioWShZJkioWKhIqFkoWSZIqFkiR6ZIpEgmSKZIqFkoWSxZomq6WSBqvlouaiBqMGoyarJrMGowaj5aKFksWahZKFkgR6hZKlkoWSpZKlmmSKxZqlkqWShZLFmuaihZLFmoWShIpEgiR6RIpEgoSKJHpkigN6RIKlkqWaBqMGqwaj5qLlooWSpZKFkqWSxZrloqWahZKFkmSKhZLFmuWa5qIGq+aiBqvlouWapZKFkqWSZIqFkoWKhIpkisNpJIIDcmSKRIKEiiSCpZKFkoWSpZJkiqWSxZrlosWa5aKlmoWSZIpkimSKhIqlkqWa5aKlmuaipZLFmsWapZomqyar5aIGo+WixZrFmmSKJIKEioWSZIqFkoWShZKlkqWSRIKFkmSKhZLFmuWihZLFmmSKZIqFkiR6ZIpkikSCZIokemSKJHpEgkSCZIpkimSKZIqFkqWaxZrFmgarpZLFmgar5aIGq+ai5aLFmuWipZJEgkSCRIKlkuaipZqFkqWS5qLFmqWSxZrFmsWahIrFmiSChZJkiiR6RIIkekSCJHokemSKBHpkioWSZIqlkoWSxZrlogarxZrFmmSKZIqFksWapZJkiqWSxZrFmuWi5qImq+WiJqsmqwarxZrFmkSKxZqlmmSKZIqFkoSKZIpEgmSKZIpEgiSCZIqFkoSKxZqFkoSKZIoDeoWKZIqFkqWSZIqlkmSKhIqFkkSCZIqlkoWKpZrlogajpZLlosWaBqsGq+aiJqsGq+ai5qLFmkSKxZqFkmSKZIpkiqWapZLFmoWShIqlksWaxZpkisWaxZqFkqWSRIJkimSK43EkggN6RIJEioSKRIIkgmSKZIrFmqWa5qLFmsWaBqvFmuaixZqlksWapZLlouWihZJkisWaxZrFmgaj5qIGo8WahZKlkqWSpZJEiqWahZJkigN6A3okeiSCJHqFimSKRIJkikSCpZKlkoWSZIpkiqWShZLFmoWSpZpEgmSKhZKFkqWSpZKlksWa5aLFmuWipZLmoiarBqPFogar5aKlmoWS5aIDeqWShIqlkmSKZIpkikSCZIpEgmSKJIJkisWaxZrlosWahZJkimSKZIpkiiR6ZIpEgiR6ZIrDaWSKZIpEgkSCZIpkioWSpZIGo4WS5aJkiuai5aLmogajxZomq8WaxZqlkmSKZIpkiqWaxZrlmuWixZqFksWaxZqlmqWSxZrFmqWShYqlkqWS43EkekSCA3okggR6RIJkimSKZIpkiqWapZLFmgar5aLFmoWSZIqFkkSC5aLFmuaixZqlksWahZLmouaiBqMGqyarpZrFmoWSZIqlmqWSpZKFkkSCZIpkikSKRIIkemSKZIqFkoWS5aLmomSKpZJEgoWShIqFksWahZKFkoWSZIpkikSCJIKEioWKhZLFmiar5qLFmqWaxZrFmgarBqNGs+aixZrlosWahZJkioSKhIqlkqWSxZqlksWapZJEisWapZLFmsWaxZqlkqWapZJkikSCRILjceNxRIJkiqWSJIJkimSKZIpkioWKxZrFmqWaJqvmoqWapZrFmoSKpZrFmsWaxZqFksWapZKlksWa5qLmogajxZrFmsWapZKlmmSKxZqFkkSCJIIDekSCJHpEgmSKRIpkimSKRIKlksWahZKFisWaxZqFkqWaxZpkikSCRIJkiiR6pZKEiqWa5qLmouWi5aIGo+aiBqNGs+aiRrPFmqWahIrFmiSCpZKFkoWSZIpkioWSRIqlkmSKZIpEioWS5ZqlmuaixZpkioWSZIokgmSKRIJEgoSKJHpkiiR6ZIpEgkSCRIJkimSKZIqFkuai5aLlmgar5qLFmgar5qLmouWi5qLFmoSKZIqFkiSCpZKlmgarxZqlmqWSxZqlkqWaxZqlkqWapZqlkoWSRIIkgiR643FEgkSCZIqFkiR6hIqFkqWSxZrFmoWShZLmosWapZKEioWSpZLFmsWaxZrFmqWaxZrFmgajxZrmoiarJqsmq8WapZKFkqWSpZqlkmSKZIpkikSCRIJkikSCpZIkgmSKxZqlkqWahZKFkiR6hIpkikSCpZqlkoWKZIpEgkSCRIpkioWSJHoGo8Wa5qIms+aiBqOlmuai5qImqwarBqvFmuWipZJkiqWahZJkimSKpZLFmuWipZqlkoWShZKFkqWS5ZrFmoWSxZqFkoWShZJEgiSCJHokegN6RIqlkmSKhZJEgkSCZIqlmuaiRILFmoWK5qKlkuaiZIrFmqWSBqvloqWSpZKlksWaBqMmqwaj5qIGo6WaxZrFmmSKhZKFkkSCA3okggN6JHpEgmSKhIpEgmSKhZKlmoWSZIpkiuaixZrFmsWaxZrFmoSKhZJkikSKJHrFmoWSpZrFmgarBqulkgaj5qImqyarJqsGo6WShZJkiqWa43HFmmSKhIpkiqWaRIKEioWSRIpkiqWSxZrFmsWaBqulkoWShZJkimSKZIpkimSKhZIkemSKRIIkemSKZIpkikSCRIKlkkSKpZLFmgaj5qLmouWixZrlosWaxZoGq6Wa5aJkioSKpZKlmsWa5aLFmsWa5aLFmsWapZLFmoWSxZpkiqWSpZJkiuNxJHokeiSCBHqFkmSKRIJkioWSpZKFksWapZJkigaj5qLloqWahZKFksWapZLFmqWSpZKlmsWapZIGq8WaRrMmswarxZqlmsWaBHrFmqWaZIqFkoWSZIpkikSCA3pkimSKhYrFmqWShZKlkoWSRIpkiqWSpZLFmsWahZJEgkSCRIKEimSKZIokgqWaxZrFmiar5qLloqWS5aImqyarJqsmqwar5aJkiqWShZKlkmSKpZKlkuWixZrFmkSCpZJkisWahZLlosWahZKlmqWaJHqFkkSCA3okeoWSJIKFkmSKJIJkikSCRIqFkoWSpZLFmqWa5aLFmsWaxZrFmoWSxZqFkuaipZKFkoWSxZqFksWaxZoGo4WS5ZqFkqWS5aKFkqWSRIIDekSCRIIkgmSKZIpEgmSKpZpEgsWahZKlmqWaZIrFmqWSpZqFkiSChZJkioWShZLFmqWSpZLFmsWaBqPFmsWa5qLlosWaJqsGq+ai5aLFmoWKxZpkioWSpZJkiqWShZJkioSKRIJkikSCxZqlmuWipZrFmmSKJIKFkmSKRIKEioWSRIJkiiR6ZIpkioWSJHrjceNx43HjcWSKhZLmogaj5qLlooWSxZrmoiar5qLFmuaixZrFmsWahZKFkoWSxZrmosWaxZqlkqWSxZqFkuaihZKlmqWahZJkikSCA3LjcUSCpZIDeqWSpZJkioWSRIKFksWaxZrlooWSxZpkisWahIqFioWSZIrFmgajxZqFkqWaxZoGo+Wi5aIGq4WSRrPmosWapZKlkqWSpZqlmmSKZIpEikSCRILjcWSKhIqFkqWaxZpkisWapZJkioWKhZKlmoSKZIqlkmSKZIpkimSKRIJkioWKxZrFmiar5qIms8WaRIrlmgajBqsGq+ai5aKlkkSKpZKFkoWShIqlmmSKpZLlooWKpZJEgqWSxZqlksWahYqlkoWShIqFkkSCA3pEggN6RIJkimSKpZIDekSChIoDemSKZIqFiqWapZoGo6WSBqvFmsWapZrFmuWixZrFmsWapZKFkoWSpZrmouaiBqPmosWahZKEiqWapZKlkiSCJHokegN6RIKFkkSCZIrFmoWSxZrFmsWapZKFksWa5ZrFmsWaZIqEiiSChZJkiqWSpZqFkqWS5qIGq8Wa5aLFmuWiJqsmq+ai5aIGo8WahZKlkoWSpZJkikSCxZqFkkSCZIpkioWSRILFmsWaxZrFmqWShZKFkoWSJIJkimSKA3okgmSKBHpkikSCZIpkiuNx43EDegN6RIrFmsWaBquFksWa5aLmogar5aLmosWaxZrFmsWapZJEgoWSRIqlkgajhZIGq8WaxZqlkqWaxZqlmsWapZqlkkSCRIIkguNxRIpEgoWShIoDemSKpZJkioWSZIqlksWa5aLFmqWapZKFkqWShIqFkqWSpZKlkmSKxZrmosWa5aLFmgarJqsmswaj5qKlkqWShIqlmqWaZIqFkmSKRIIkeiSCZIpEgmSK5aKlmkSCxZqFkoWShZKlmqWShZKFkmSKZIpkikSChZKEimSKZIrloqWaBqPFmgaj5aKFkuai5qLmogar5qIGo8WaRIKFkqWSZIpkioWSZIqlkqWaRIKEioWS5aLFmsWaxZqFkoWShZIkekSCRIIkeiSCZIoDekSCZIqFkmSKRIKEiiSCRIJkiqWS5qLmouaihZIGq6WS5aLFmqWShZKlksWaxZqlkqWSZIqlksWaJqsGo+aixZrFmmSKpZKFkqWSRILjcSR6A3pkiiSCpZpkimSKRIKlkoSKhZKlkoWSpZLlosWaZIqlkoSKpZJEgoWSpZJkiqWS5aKFkuWi5qKlkuaiBqMGqyar5qIGo8Wa5aKlmqWSxZqFikSCZIqlkqWSJIJEgqWShZKlkqWSxZrloqWahZJEgmSKZIqFkmSKZIpkimSKZIqlkoSK43FEgiR6A3oDekSCRIKFkmSKxZomq6WSJqsGo+Wi5qKFkuai5aLmouWahZKlmqWShZKFkqWSxZrmoqWahZLloqWa5qKFkqWahZJEiqWSZIpEggN6JHpEgkSCZIpEigR6ZIqFkqWapZKFksWaxZrFmuWixZqFkmSKZIqEiqWSpZLloqWShZLloqWa5qLlouaiBqMmqyarJrPFmuWahZKFkoWSxZpkioSKRIJEikSCJHpkiqWShYqFksWaRIKlkmSKhZKFkmSKpZqFkoWSZIpEgoWKZIpkikSCJIKFkqWSpZrmouaiBqvmosWaBqMGq+WiRrPmosWaxZqlkqWaZIpkioWSpZpkiuaipZJkioWShZLFmqWaxZpkioWSpZKlkmSKRILjcSR6JHoDekSCRIKFkgN6ZIpkikSChZKFkiR6xZpkiuai5aLlogaj5qLFmkSKhZLFmsWa5qLFmqWSxZqEisWahZLmogar5qLFmsWaxZrFmqWSxZpkimSKRIIkeiSCJHqEiiR6hZKFiqWSpZKFkoSKpZqlkgajxZqlmmSKZIpkioWSZIqlkoWK5aLmomSKxZrFmsWa5qLFmiarh7vloiarxZrFmsWahZKFkmSKZIrFmoSKZIpkikSCRIpEisWaxZqlmsWapZKFkqWSZIqFkmSKhZLjcUSCZIoDekSChIpkimSKhZJkimSKpZKlkqWSxZoGoyar5aIGq4WSxZrloqWS5qLlmuWixZqlmuaipZokgmSKhZKFkgar5qLmouWipZrFmuaiBqulkqWaZIqlmiSCJIIDegN6RIJEgmSKBHpkimSKpZKFkuWi5ZqFkuaixZrmomSKpZJkimSKpZLFmuWipZKlkuWixZrFmqWapZpGsyazJqsGqwaj5aKlkkSCpZLFmkSChZJkiiR6RIKFkmSKhIqFkqWaxZqFkqWSZIpEgqWapZKEiqWSZIpkikSKZIpkikSCZIpkioWS5aKFkgajBqvFmsWa5qIGowar5qImqwarxZrFmqWSpZqlkmSKJIJkisWaxZqlkqWShIqlkoWSpZLmomSKxZqFkoWShZJEguNxJIIkeiR6ZIpkioWShZKFkoWSJIIkeiSC5aIGo8Wa5qLFmuWiJqulmkSChIrFmkSCxZrlosWaxZqlmoSKhIqlkqWaJqvlogar5qLFmmSKhIrmooWKhZLDaeNxJIJEgmSKJHqlmoWKxZqlkoWShYqFkuWaxZrFmoWKhIokemSKpZKlkoWSxZqlkuWihZLFmqWaxZoGo+aiRrMGq+aiBqPFmoWShZKFkqWSxZpkiqWaxZpkioWKZIqFkkSKpZLmouaixZqlkmSKhIpEgiSChIpEikSCJIIkgmSKZIpEgkSCRIJEgqWSpZKFkoWSxZrmoiar5qLmouaixZrFmsWa5aLFmqWSBqvFmsWapZKFkmSKhIrFmoWSxZrloqWSpZrFmmSKxZqFkoWSpZKlkqWSZIokgkSKw2kDcgN6ZIpkimSKZIqFkoWSpZLFmoWKxZoGq+WixZqFioWSRIqlksWaBqPFmsWaxZqlksWa5qLFmgarBqsmqwarBqulkoWSRIqlkqWSRIJEimSKRIKFiiSCZIqlkoSKpZLlooSKhZKFkmSKhZKlkqWahZKlkoSKZIpEgoSKZIqFkmSKxZrFmgajpZomq+ai5qKFiuaiBqsmqwarJqvlosWaxZpkimSKpZKEiqWSxZrFmuaihYpEgqWaxZpEgsWapZqlkoWShZJkiiR643EkeiR6ZIpkioWSZIpkioSKRIJEgmSKhZLFmsWa5aLmogaj5aKlksWahZLFmsWa5aLFmqWSxZrFmqWShZKlkqWShZLloqWa5qLFmsWapZKlmsWaZIqFkkSCRIIDekSCRIJEgmSKZIqFksWaZIpkimSKxZrFmsWahZKlkoSKZIqFkoWSpZKlkqWSxZqlmuai5qIGo+aiBqsGqyazBqMGq8WaxZrFmoWKhZKlkoSKpZKFkoWSRIJEgmSKRIKlkuaixZqlmqWahZJkikSChZJEgiSCRIJEioWSJIJEgkSCZIrjcYWKhZKFksWaxZrFmuaiBqPmogarpZoGowajBqPmosWapZIGo+WixZoGq+WiJHqlkoSKhZLFmsWapZLmoqWSpZrFmsWaxZrFmsWapZKlkoSKA3oDeiSCRIpkikSCJIJEgkSKZIqFkoWS5qIGoyarBqPFmmSKhZIkgqWS5aLFmsWaxZqlmqWaxZrFmoWS5qImq0azBqvmogajpZJEgqWSxZpkiqWSRIIkgkSCRIJEgmSKpZLloqWSZIqFkiSCZIpkiqWSpZKFkoSKZIqEimSKJIJkioWSpZLFmsWa5qImq6Wa5aLFmqWSBqvlokazJqsGo6WSBqOlmiR6hZKlkqWShIqFkqWSpZqFkkSChZKEiqWS5qLFmoSKZIqFkmSKZIrjcWSKRILjcUSChZJkikSCZIokgoSKJIKFksWa5aLmogarpZrFmqWSxZpkiuai5aLFmqWSxZrFmoWSZIpkioWS5qKFkuWi5aIGq+aiBqOlmqWapZqlkmSKRIJEgiSCRIIkgkSKJILFmmSKhZKlmoWSpZKFksWa5qLFmsWaZIokgmSKpZKFksWapZLlosWaBqPmouWixZoGo+WiJqtGs0azJqulksWahZJEgoWShYqFksWahZIkgoWSpZIkeoWS5aLFmsWapZokgkSCBHpEgmSKRIJEgkSCZIpkikSCJHqFkoWShZKlkqWSxZrFmgarpZLFmuaixZrmouWiBqPmouWixZrloiarBqOlkqWSJIKEimSKpZLFmsWa5aKFksWahZLFmuaixZrlosWaxZpkioSKhYpEgiSCw2lEggR6ZIqlkoSKZIqlkoWSxZqlkuWi5qLFmsWaJHqFkmSKpZLFmsWapZKlmqWSpZqFksWaxZoGqwajJrMmq+WixZqlkoWSxZrFmoWSZIpkikSCJIJkimSKpZKEiqWSxZpEimSKhIqlmoWSxZpkioWShZJkikSChZJkioWShZKlkuWiBqsGq8WaxZrFmqWa5aImq+aiJqsGq+aixZoGq8WapZrFmmSKRIqlkoWSpZKlksWapZpkioWSpZJkiuWixZqFkoWShZJkikSCw3FEgkSC43FEgoWSA3pEgkSCZIokgsWaxZomq+WixZrFmoWSpZLFmgaj5aKlkoWShZKlkoWSZIpkioWSpZLlouaiBqPFmuai5qLloqWSpZKlmqWShZJEggN6I3okeiR6RIIkemSKhZJkioWSxZqlkoWSpZrFmqWShZKEikSCZIqFkqWSpZqlksWaxaLmouWixZrlouWiJqsmq0azRrPmooWSpZrFmoWShZKEioWShZJkikSKZIpkioSKhIqlksWapZKlmkSCRIJEgoSKZIqEimSKRIKlkkSCZIokgmSKhIrFmuai5qLmouaiBqsmq+aixZoGq8WapZIGowarpZrFmuaipZrFmsWahZKlkqWSZIqFksWa5aLFmgaj5aLFmqWSxZoGo4WSxZoGo2SKpZJkiuNxA3oDekSKZIpkimSKRIJkimSKpZKlkqWSpZrloqWSpZrFmmSKZIqlkqWa5qLFmmSKpZKlmqWS5aIGoyazJqvFmiarJquFksWahZKlkqWSpZJkiiSCZIrjcWSKA3pkimSKhZLFmmSKpZKFkoSKhZKFkqWShZKFkmSKZIpkikSKZIpkiqWa5qLmogaj5qLlouWi5qIGo0azJqsmqwaj5aIGq8WaZIqFkoSKZIpkiqWShZKFksWahZJkimSKhIqlkoWSxZqlkqWShIqFkoWSRIJEgkSCRIJEgkSCJHqFkoSKRIJkigN6pZJGs+Wi5qLmoqWShZKEigajxZrFmsWapZKlkqWSZIqFisWa5qKlkgajJqulmsWaBqPFmsWahZKFkqWaxZqFkkSKw2njcSSCJIJkikSChZKlmqWShZKFkkSCxZrFmqWSxZqFkmSKRIJkimSKpZqlksWapZqlksWaBqPFmsWa5qImqyarBqsmq+aihZKFkoWShIrFmqWSZIqFkqWSpZJkioWSZIokgsWaBqPFmqWahIqEiiR6ZIpkimSKZIpEgoWSZIpkiiSCZIpkiqWS5aLlouWi5aLmouWi5qLmoqWaBqPlouWaBqMGo+aixZrFmsWahZKFkqWShZJkigaj5qKlmqWSxZrFmsWahZLFmsWaxZqFkoWSJIKFkoWSA3okeiR6JIKlkmSKZIpEgoWSRIKFkkSChZLmosWa5ZrFmqWaZIqFkmSKhZKlmuWiRIqFkqWaBqPFmgaj5qImq8WiJqsGo6WSpZKlkoWSxZqFkkSCRIJEgkSCRIKFkmSKRIKlksWapZqFkoWSRIKEiqWSpZKlkkSCRIJEgkSCpZpkiqWS5aKlmgar5qIGo8WaxZoGqwarBqMmq+ai5aLFmsWaJHoGo4WShZKFkqWSxZrlooWSpZrFmqWShZKlkoWSZIrFmuWipZKlkmSKRIKEimSKA3pEgmSKA3pkikSCRIJEgmSKRILlouWi5qLlmsWahIqlmsWaBqPFmqWSZIqlkmSKhYpkimSKRILFmqWShZLFmgarBqMGo+aixZrlooWSpZqlkoSKhIrDcSSCRIIDemSKRIKFkoWShZKFkqWSZIqFkqWS5aKlmkSCZIpkioWSpZKlmqWSxZqlmsWaBqvFmsWa5qIGqyarBqvFmuai5qKFkqWahZKlkmSKpZJkiqWSpZqEikSCRIqEikSChZKlkqWS5ZqFkmSKhIoDekSKRIKFkmSKZIqFkmSKRIIDekSKxZrlouWixZrFmuaiBqMGo+aixZrloqWa5aKlkqWSpZrFmqWapZIkeoSKhYpkioWSxZrlooWS5qLFmsWapZKlkqWSpZJkiqWSpZqFksWahZIDcuNxA3okgkSCZIpEgiSChZJkiqWaxZrFmqWSBqMGq8Wa5aKFkmSKZIqlkqWSxZqlmqWSpZKlmuWi5qLlmiarxaJGs0az5qKlmqWShZKFkuWapZKEikSCRIIjemSKJHqFkoWShZLFmoWShZIkgoSKxZrFmmSKZIpEgiSCZIpEgmSKhZKFksWaxZrlouai5qLFmiazJqsmq+aixZrmouaiZIqFkqWSpZKFkqWapZKFkoWSpZrlooWSZIqlksWapZqlkoWSxZqFkoWShIokgmSKZIoDeiSCA3okemSKZIokgkSCRIIkguWixZrFmoWSxZqlmsWa5qLFmqWSxZqFkmSKxZrFmsWahIrFmqWSxZpkiuWiBqMms+Wi5qKlkoWSZIrFmqWapZJkiuNxRIIkemSKZIpkioWShZJkisWaBHqFkoWSxZrFmuWiRIJkimSKZIqFkqWa5qKlkgaj5qLlosWa5qIGqyarBqMGqwajJqulmsWapZqlmkSCpZqFkoWSZIrFmqWSRIpkimSKZIqFksWaxZqEisWaRIJkioSKZIqFkoSKZIokgoSKRIpEgkSChIqFkuWi5aKFkoWS5qLmogarxZrloiarBqvFmgar5aLlosWapZKlkiR6hYpkioSKxZrFmuaiJqvlosWaxZqFksWahZKlkqWaxZrlomSKhZKlkkSCA3oDemSKZIokgoSKBHpkimSKhZKFkqWSxZrmosWa5qLFmoWSpZpkioWSRILFmqWSxZqlkuWi5qIGqwajBqPFmiarBqMGq8WapZKlksWapZLFmqWSZIpEiiSCZIokeqWSZIqEisWapZqlkqWShZKlkqWaxZpkikSKJIIkgoSKZIpkioWS5qLmouaipZoGoyarBqsGq0ez5qKlksWapZLFmsWapZqEisWahIqFkqWSxZrFmoSKZIqFkoWSxZqFksWaxZqlmqWShZKFkmSKZIpEguNxRIIkgkSCRIJkiiSCZIpEgqWaBqvlouWixZrFmqWShZLlouaipZrFmqWSpZqFkqWapZKlmuai5qKlkqWS5qLmouWiBqPFmuai5qJkioWKhIpkimSKZIpEgiR6ZIokgkSCJIJkimSKhZKlkmSKZIqFksWahZJkikSChIqFkoWSpZKFkuaixZoGq+WipZLlouaiJqtGs0azJqvFmqWSxZqEiqWSZIqFkoWShZKlkqWSZIqFkqWSZIpEgqWSxZqlmuWipZIkgqWSZIqEiiR643FkimSKhZJEgkSCRIJkioWSpZqlmmSKZIrFmuai5qIGq4WSxZqFksWa5qLmogajxZqlkmSKZIqlmmSKxZrFmsWa5qLFmuaipZLFmsWapZrFmqWSpZKlkmSKpZKFkmSKRIIDegN6RIKEioSKhZLjcWSKRILFmoWSpZKlkuWiJqulmsWaJIKFkkSCxZpkiqWapZrFmqWSxZrlouaiBqMGq6WSBqvFmgarpZKlkmSKpZLFmqWShIpkiiSCA3qEimSKZIqEioWKxZrFmqWShZIkgmSKpZKlksWahIpkikSCZIpkimSKZIqlkiarBqvmosWaxZoGowajBqMms6WS5aKlksWaxZokgmSKhYqlkoWSpZLFmsWaRIKlkqWSxZqEisWaxZqlkqWSZIqEiiR6ZIpEgkSC43FEgkSCJHpkimSKBHpkimSKxZqFkuaixZrlosWaxZrFmqWa5aKlkmSKhIpkiqWapZqlmqWa5qKlmmSKhZLlouWiJqsGqwaj5aLFmoWSZIqlkqWSpZJEggN6JIJEigN6JIJkioWShZKFkoWShZKlkoSKxZoGo8WahIqFkoWSpZqlkqWSpZqlmsWa5qKlksWaxZomqyaz5aImq+WipZKlkqWSpZKFkoWSpZpEgoWSRIqlmmSKZIqlkqWShIrFmuWiBqOFkiR6ZIpEgkSChZJEgkSCZIpkimSKRIJEgiSCZIqlkqWSpZqlmuWiBqMmqwajpZLmoiar5aLmosWa5qLFmuaipZJEgmSKhZLFmqWS5aKlmgajBqOlkoWSxZqFkoWSxZqlkqWaRIKFkkSCJIIkgiSCw2lEgoWSRIJEguNxhIpkioWKhZLFmsWa5aIGq+aihZIkgkSCRIqlmkSC5aKlkoWSxZrlosWaxZrFmgar5qIGqwarZIqlmoWShZJkioWShZJkikSCRIpEgqWSRIJkimSKhZLFmsWaZIrFmoWShZKFkoSKhIpkioSKBHpEgiR6ZIpkioWShZLFmqWaBqPlouai5qIGqwaj5aIGq6WahZKlmkSChZKFkuaixZrFmqWSxZpkimSKJILFmsWa5aKFisWapZKFkkSCRIJEgmSK43EDegN6A3rjcUSCZIqEikSCZIpkisWaxZrlosWahZLFmsWaxZrFmsWapZqFkoWSxZqlmqWahZKFkmSKhZIGo+aiBqMGo+WiBqPFmoWShZLFmsWaxZrFmkSC43FEgiSCZIpkimSKRIKFkkSChZJkioWSZIrlmmSKxZqFkqWSJHqFkmSKhZKlksWapZLlosWaxZrFmgarBqMGowarpZLFmmSKpZLFmmSKRIKlkqWSxZpkioWShZKlkiSCpZKlkqWSxZrlooWSZIqFkmSKZIpkikSCZIpkimSKZIpkimSKRIJEioWKhYqlkqWSxZoGo8WaBqOFkuai5aLmosWaxZrlosWaxZpkiiSChZKEioWSxZrFmsWaBqPlooWSpZKlkuWihZLFmsWa5aJkisWahZKFkkSCI3rDaUSKJIJkimSKw3GFkoSKpZKlkqWapZJkiuWipZLFmkSCpZJEgqWSZIqlmuWapZqlksWaxZrmogajBqMGq0azJqulksWapZKEiqWSpZJEgqWaZIpEgmSKJIJEikSChZKFkqWSxZqFkoWSZIpEgmSKRIJkimSKZIqEikSCRIJkimSKhZIGowaj5qIGo8Wa5aIGq+ai5qLmosWa5aJEgoWShZJkikSChZLFmsWaxZqlkqWaZIqFkqWaxZrlosWapZqlkkSKRIKFkgN643EkgkSKRIJEgiSCZIpkimSK43FkisWaBqPlosWa5qKlmsWaxZrFmsWa5aLFmoWShZKlmsWahYrFmuaixZrFmgar5aIGq8WaBqPFmgarpZLFmsWahZKlkoWSJILDaeNxRIJEgkSCZIokgmSKpZKlkoWSZIqFkqWaxZrFmqWShZJkikSCpZKFkoSK5qLFmgaj5qImqwajBqMms0ezJqvlmqWahZKFksWahZJEgqWSZIqFkmSKhZJkikSKhZKlkoWSBqPlmqWSJHqFkmSKJIJkiiSChYqFimSKZIpEikSKJIIDeoWSxZrFmmSKZIrlosWa5aIGo6WSBqMGq+Wi5qKlmqWSxZrmoqWShZKFkqWShIrFmuai5aLloqWSxZqlkqWaxZqFkuWipZLFmsWaZIpkikSCJIJEggN6RIJEiiSCRILjcUSCZIpkiqWSZIqFksWaxZrFmsWaxZqEioWShZLFmsWapZrFmqWSpZLlogarBqMGoyarRrNGs6WS5aJkiqWahYpkioWSZIpEgiR6hIpEioSKZIqlkoWKxZrFmoWSpZpkioSKZIqlkuWahZKFkmSKZIoDekSChZJEgsWahZIGo6WSxZrmogarJqsGqyarxZrFmuaipZKFkoSKhIqFimSKpZKFkoSKpZKEiqWSpZIGo8WaxZqlkoSKZIqEimSK43EkgiR6JHpEgqNpRIJkigN6RIJEgoWSxZrFmgajxZqlmqWShZKlkqWaxZqlmqWaxZqlkoWSxZrFmgaj5aLFmsWaBqMGq+WiJqsGo+aixZqlkmSKpZKlmmSKhZJEgiR643EDekSCZIpkiiR6hYqFkoWSpZKFkqWahZKlmmSKBqOFkoWSRIJkimSKxZqlkoWSxZrFmsWa5ZrlokazRrPmogajpZqFkqWahIpkiiR6hYqFkqWShIpEgmSKRIKlmuWixZrmoqWaRIKEimSKJHqlkmSKRIJkimSKZIpkikSCJHpkimSKZIqFkoWSxZrFmsWaBqPmouWipZLFmsWa5qIGo8Wa5qIGq6WahZJEikSChZKFksWaBqulkgajpZrFmqWapZrFmqWaxZrFmsWaxZpkioSKJHokgiSC43FEgkSCRIKFkgN6hZKEiqWSxZpEgoWSxZrlogaj5ZqlkmSKZIpEgqWSRIKlkmSKhZKlksWa5qLFmgajpZImqwajhZKlkqWShZKlkqWShIokgmSKA3pkimSKZIqlkoWSpZLFmoWSpZKFkmSKZIqlksWaxZpkioWSZIqEimSKRIJEgkSKhZKlksWaxZoGq8Wa5qLmoiarBqMmq+WapZKlkoWShIqEioWSpZKFkqWSxZqEioWSZIrFmqWapZrmoqWShIpEgoSKZIrjcUSCA3okgmSKZIokgkSCRIJEgmSKRIKlmuWi5qLmoqWSpZKlkqWShZKlkoWSxZqEioSKhZJkiuai5qLlosWaBqsGq+WiJqvFmiarBqOlmuaiJHqFkqWSZIpEgiR6JHoDeiSCA3pkimSKJIKFkqWapZKFkqWapZKFksWaxZrmouWahZJkikSCpZpkioWSZIrFmoWSxZqlkuWiJqtGs0ezRrPFmqWShZKFkqWaZIpkioWShZJEgoWSZIqFkoWSxZoGo8WahZIkgqWSRIKlkmSKJHpkimSKJIKlkkSCZIpEgkSChZKFkqWapZrFmsWaBqvlouaiBqPmoqWSpZoGq+ai5qLFmsWa5qLlomSKhZJkioSK5ZrFmoWSxZrFmsWaxZqFkuWipZrFmsWaZIqFkoWSRIIDegN6A3IkgkSC43FkimSKA3pkimSKhZKlkkSCxZrFmqWSpZqFksWaxZpkiqWShZLFmuaixZrFmsWapZKlmgajxZomqyazBqvFmqWSZIqlkqWShZKEioWSRIJEgiSCBHpEgoSKpZrFmsWaZIqlkoWSZIqlmkSKhZKEimSKRIIkgkSCZIqFkkSChIqlkmSK5qLFmgarBqvmoiarBqsmqwar5qLlomSKhZJkimSKhZKlksWaxZqlkoWKpZqFksWapZLFmoWSxZqFkkSCRIpEggN6JIJEgmSK43FkimSKZIpkimSKRIJkioWS5aLFmsWahYpkiqWahZKlmsWaZIrmosWahZKFkoWS5qIGowajBqPmogarJqsGq+aiJqulmsWahZKFkuWipZJkikSCA3pEgiR6RIJkimSKRIKFkoWKRIKlmoWShZKFkoWKhZLFmuWihZKFkmSKRIpkimSKpZqFkqWa5ZoGo+ai5qIGo+aiJqtnsyarxZqFkoSKJHqlkoWKhZKFkiR6hZKFkmSKpZLFmsWaxZqlkmSKRIpkimSKZIpEioSKZIpEgiR6ZIpkioWSpZJkiqWaBqsGq+Wi5aLmogar5qLFmsWaxZoGo+ai5qLlouWi5qLFmqWaZIqlkoWShZLlogarpZrloqWa5aKlkoWSpZKlmuaipZJkiqWShZJEigN6ZIoDeiR6RIJkiiSCRIJkikSChZKEiqWSRIKlksWaBqsGq6WSxZqlkqWSpZKlkqWahIrFmmSK5aKlkuWi5aLFmuaiRrMGqwarpZKlmqWapZKlmmSKhZJEgiSCRIIkgmSKhZKFksWapZpkikSCBHqFkqWSpZqFkoWSZIqFkkSCRIIkgkSCZIqlksWa5aIGq6WaxZrFmuWi5Zrmouai5qLlouaihZKFkqWShIqFkoWShYrlosWaZIqlkqWapZLlosWaZIqFkmSKZIpkiiR6A3okgkSCJHokekSCRILFmoWSRIJEgmSKpZrFmuaixZqlmsWapZKFksWaxZrmouWihZJEioWS5qKlmuWa5aLlouaiBqvFmgar5qImqwajBqOlkqWS5aKlkmSKRIJkikSCJIIkgmSKhZIkgoSKhYqlmsWahYpkioWSxZrFmoWS5qKFkoWShZKFkkSKRIKlkqWSxZqlmuWi5aKlmgaj5aImqyazBqPFmsWaZIqEisWahZKFkoWShZJEioSKRIqlmqWapZLFmsWahZJkimSKRIJkimSKJIKFkmSKZIpkikSCRIKFkqWaBqvlouWixZrFmsWa5aLmosWaxZrFmuai5qLFmgar5aLFmsWa5aKFkmSKZIrFmuWiBqPlouai5aLFmgaj5aKFkqWapZqlkoWSZIpkiiR6A3okemSKRIIEeoSKZIrjcWSKRIpEgqWapZLFmsWaZIrmoiar5qLFmsWaZIqlkmSKpZIkgqWSpZqlmoWSpZrFmuaiBqvmogarJqsGq4WKZIrFmoSKhZJEgmSKZIpkikSChZKEiqWahZLFmmSKpZIkgoWSZIqlkqWSZIpkikSCZIpkikSCRIJEgqWaxZoGo+WixZrFmqWSBqMGqwar5qImq4WS5qKFisWaZIqFkmSKpZJkiuWixZokgqWShZLlosWaxZrFmqWSZIqFkkSCZIoDeiR6JHokgiSCRIKFkiR6hYpEgmSKhZLFmuai5qIGo4WSxZqlmqWSpZLFmsWahZKlkmSKxZqlkoWSZIqFkqWaxZrlogajBqsGq+Wi5aLloqWShIqlmoWSRIIkgiR6JHokekSChZJkimSKxZokgmSKhZKlkkSKZIqlmuWipZLFmiSCRIJkimSKhZIEeoWKhZKlkqWSBqMGq4WSxZomqwarJrPmouWiBqulksWaZIqlmoWSZIpkioWKZIpEgmSKxZqlkuWipZKlmoWKhZJkimSKZIqFkoSKpZLFmmSKZIpEgiSCpZLFmgajBqMmqyar5qLFmsWaxZrFmuWi5qIGo6Wa5qLFmsWaJqtkioWShIpEgsWaxZomq+aiJqvFmsWaxZrmooWSpZrFmoWSxZqFkgN6JIIkesNpJHpEgoWSZIqFkmSKZIpkioWSpZKlmqWSxZrFmsWahZLmosWaRIqFkmSKxZqlmkSKxZqFksWaZIqFkqWS5qKlmuaiJrMmqyar5aLFmoWSxZpkiqWSZIpkiiSCRIJEikSCpZJkisWahZKFkoSKpZKlkqWSxZqFkmSKRIpEikSCZIqFkoWSpZKFkiazBqsGqwarpZoGqyarJqvlogaj5aLFmkSChZJkiiSChZJkioWK5qLFmkSCRIqFksWapZLmosWahZKEikSCRIIDekSCA3oDegN6hZKFkoWSJHqFkiR6ZIrFmqWS5qLlouWixZqlmuWixZrlosWaxZrFmoWSZIqlksWaxZrFmsWaxZqlkqWS5qIGqyarBqMmq+aipZJEgsWapZqlkiSCZIoDekSC43GFkkSCpZKFkmSKpZKEikSCpZLFmsWahZKlkuaiZIpkiiSChZJkioWSpZqFksWaxZrFmuaiZIrFmsWaBqsms+ai5aLFmoWSpZqlkqWSxZqEimSKhZJkikSCZIpkisWaxZrmoqWSJHqFkiR6ZIpkiiSCpZJkikSCZIokgmSKRIKFkqWSBqMGowajBqMmswaj5aIGq+ai5qLmosWaxZrlouaiBqvFmqWShZKFkiSCpZKlkuWi5aLFmsWa5aKlmqWSxZrloqWShZKlmoWSRIIkegNyJIJkigN6RIqlkoWShIqFkoWSpZKFkqWS5qLFmsWa5qIGo6WaRIKlkmSKJILFmsWaxZqlksWaxZqlkqWa5qLmouai5qImqyarJqsGq2SKpZKFkmSKxZpEioSKRIIkgmSKJIJkioWSpZqlkoWShIpEgoWSZIqFkqWSRIpkimSKZIpkimSKZIqlmoWS5qImq+WipZrlouaiBqNGswarBqPFmsWaRIJkimSKZIqFkoWSZIrlouWiZIqFkoWSRILFmgaj5qKlkqWShZJEguNxRIIkgiSCRIKEikSCRIJkikSCRIJkisWaBqvlouWi5qLmooWShZLFmuWiBqPloqWShZJkiqWShIqlmqWSxZoGo6WSxZqlkiarBqOlkgarpZLFmoWShZKFkoWShIrjcSSCJIJEgkSKZIqlkmSKZIqlkqWSZIqlkqWSxZrFmqWapZKFkoSKhIpkikSChZKlkqWSxZpkisWaxZrFmgarBqsmqyarpZomq8WapZqlkmSKhIqlkoWShZJkikSCZIpkiiSCpZKlmsWapZpkiqWSRIKFkmSKRIpEgoWShIpkikSCZIqlkqWSpZoGowaj5qLmouaiBqMGqyarxZrmogarxZrFmsWa5aLFmsWaZIrFmoSKhZKlksWa5aLFmsWapZKlkqWaxZpkioWSxZpkiqWapZIkeiSCA3okekSCJIJkioSKZIqFikSKxZqlkqWSZIqFkuWi5aLFmqWShZKFkoSKZIqFkqWapZrlosWapZLFmqWaxZrFmsWapZIGoyarBqsGq+WiZIrFmoWSpZJkioWSpZokgiR6RIJEikSCZIqFkqWSpZqFkoWSRIKlmoWSxZpkimSKRIJEgkSCZIpEgqWaxZoGo8WaBqvlosWa5aIGo0az5qLmoqWapZqlkoWSZIpkisWaxZrFmqWSxZpkioWSpZLFmuaipZqlmoSKhZIkgkSC43EkgiSCw2lkimSKZIpEgmSKRIIkemSKxZrloiar5aKEiuWapZKlmsWaxZrFmoWShZKEioWSxZrFmoWSxZrFmoWSxZrFmsWaxZrmogajJqvloqWapZKlksWaZIpkiiSCJIIkeuNxhIpkiiSCpZKlkoWShIqEioWSxZrFmsWaxZpkimSKRIKFkoWSZIqlkmSK5aIGq8Wa5qLFmuaiBqvlogarBqsGqyarxZqlkuWipZJkiqWShZJkimSKhZJkimSKZIqlmsWaxZrFmoWSZIpkimSKZIpkimSKZIpEikSCJIJkioSKpZKFkgajBqPmouaixZoGo+Wi5qIGq8WaJqvlosWaxZoGq8WaxZqlmsWahIpkisWa5aLFmqWSxZrFmsWaxZrmosWaxZrFmqWahZKFkiSCRIIkesNpRIJEgoWShIqlkmSKZIqEioWSxZrFmgarBqPlosWapZKEioWSpZLFmqWShYqFksWaZIrFmoSKpZKlmsWaBqPmoiarxZqHw0azhZKFiqWahZKFkqWSpZJEgmSKRIJEguNxBHqFkqWapZrFmqWShZIkeoWSZIrFmmSKZIoDeiSCRIpkikSChZLlogajBqsGo8WapZoGqyarBqMGqyar5qLmomSKpZqFkoWSZIqlkoWS5qKlkkSKZIqlkoWSxZrFmsWapZKEimSKA3rjcSR6RIIkgmSKhIqFkkSCJHpEgmSKZIqlkuaiBqPlmsWapZKlksWa5qLFmoWSxZqlkmSKhZKlkqWahZKFkoWSpZqlksWaxZrmoiar5qLFmgajxZqlkmSKpZKlmoSKRIJEgkSCRIIkgmSKJIJkioWShZJkigR6pZJEgoSKpZLmooWShZJkimSKpZKEioWSRILlmuWixZoGq6WS5aLmoiarJrMmqwar5aKFksWapZqlkoWShZKFimSKhZJEgoWSZIqFkoWSxZrlmsWahZKlmmSKRIpkioWShYpEgmSKRIIkgkSCZIqEisWa5qLmosWaxZrlogaj5aLmouai5aLFmuaiBqPlouai5aKlmoWSxZpkikSCpZrFmsWahZIGo6WShZKlksWa5qKlkqWahZJEgoWSZIokgiR6A3pEgoWShYqlkmSKhZJEgoWSxZrlouWi5aIGq6WSxZqFkqWSZIpkisWaBqPFmqWaxZqlkuWipZrmouai5qKFkuWaBqsmqyarBqvmosWahZKFkqWSpZqlmoWShZJEgmSKZIpEgmSKZIqFkqWSRIKFkmSKZIqlkqWSxZqlmmSKJHpkimSKZIqFiqWa5qLmogarpZKlmuWa5qImqwaj5qLFmsWaJIKlkmSKhZKlkoWSRILlmqWSZIqlkqWSxZrFmsWaZIqlkoWSRIpkiiR6RIJEgiR6RIKEikSCpZpEgkSKRIKlkqWa5aIGq8WaxZqlksWa5aIGo6WaZIqFkqWSZIqFkqWapZKlksWahZKlksWapZLlouWiBqulkuai5qLFmqWShZKFkqWSJIJkikSCA3pEgmSKJHpkikSKhZKlkqWSpZqlkoWSpZLFmuWipZKFkoSKRIKlkiR6pZJkiqWS5aLlouaihIrFmgaj5qJHs2ezxZrFmoWSxZqlkoWShZKFkoWShIqFimSKZIpkimSKhIrmouWiBqulmkSCJIJkikSCRIJEgmSKZIpEgkSCZIpEiqWaxZoGqwar5qLmouaiBqvlouaixZrFmuWaxZoGo8WaxZqlmoWSZIpkimSKhIrFmqWaxZqlkqWSxZrFmqWaxZrmoqWShZKFkmSKhZKFimSK43EDeiSCJIJEgmSKRIJkioWShZKlksWapZJkisWaxZrFmqWapZKFkkSKpZqlksWa5aKlmoWS5aLFmsWa5qKlksWaBqsGoyarBqsms2SKxZqlksWahIqFkoWSZIpEgmSKRIJkiiR6ZIpEiqWShIqlkqWSZIpEgoWSxZrFmqWShIoDemSKJIJkigN6xZqFiuaiZIrmogajBqsGoyarJqsGqwar5aJEgoWSpZJEimSKhZJEiuWa5aJkikSKhIqFkqWa5aKFksWapZJkikSKRIIkgkSC43GEioSKZIpEioSKRIJEgmSKhZLmogarBqPFmsWapZLFmgajxZqlkqWahIpkiqWShZLFmqWSpZKlkqWapZKlkuaixZrFmgar5ZrFmsWapZKlkqWahZJkikSCZIoDciR6RIIkgkSCRIKFkmSKZIqlmoSKZIqFkoSKhZKlmkSCpZIkgoSKhZKFkuWapZrFmsWaxZrlouWi5qLmogarRrPmouaihZKFkqWapZKEioWShZJEgmSKRIKFkkSKhZLFmqWS5aKlkqWSZIqlkgN6ZIokgoWSZIqFkkSCZIpEgmSKpZLlogajBqMGowajJqvlosWaxZoGq8WaBqPFmsWaxZrlosWaZIpkioWSRIKFksWaxZrlouaixZqFksWaxZqlmqWSxZrFmqWShZKFkmSKJIIkeiR6A3qEikSCZIpkioSKRIJkiqWShZLFmqWS5aKlkuaipZLFmoWSRIKFkqWapZrFmmSKxZqlmqWa5qLmosWaBqsmqwarBqvlmgajpZqlkoWSpZLmoqWSZIqEiiSCJIJkiiSCRIKFkoWSZIqlmqWahIqlkoSKhIpEgqWaZIpkiiSCZIokgmSKRIKFksWa5qKFkgajxZrFmiazJqsmq0az5aLlooWShZKlkoWShIrFmoWSxZrFmqWaZIqlksWaxZrFmqWapZKlkkSCJIJkigR6A3okgmSKRIKFkoWSZIpEgkSKhZKlksWaBqPloqWSpZKlmqWShZLFmsWapZKFkmSKhZKlmqWSxZrFmsWahZKlkiazBqPFmgarxZrFmqWSxZpEgqWa5aKlkoWShZIkgiR6A3pEgiR6ZIpkioWShZIkgsWaBHqFkmSKxZqlmsWaxZqEimSKZIqFksWapZKFksWapZrloqWaBqPFmgajJqtHsyarBqOlksWapZKFkqWShZLFmkSCxZqFkoWKZIpkiqWSxZrmosWapZpEgoWKZIpkimSKZIpEgoWSpZqFkmSKhIqFkuWi5qLmouai5qLmouaiBqMGo+Wi5aIGq+ai5qLFmsWaxZpkimSKZIqFksWaxZoGq6WaBqPFmqWSpZLFmsWaxZrFmuWapZLFmqWSZIpEguNxA3oDeoWS43GFkoSKhZKEimSKhZLFmsWaxZrlmsWapZrFmiR6pZKEiqWSxZrlmqWSpZLFmqWa5qLFmgajxZpGswajBqNGs+aipZLFmoWShZJkiqWaxZoDeqWSZIoDekSCRIIDeoWShIqFksWaxZrFmoWShZKlkkSCpZpkimSKZIpkikSCZIqFkqWapZJGswarxZrmouaiJqtGswajJqvFmqWaZIqlmmSKhZJEiqWSZIrFmsWaxZqFkqWahYrFmuWaxZqlmsWahZKFkkSCA3pkigN6JIJkimSKJIKEioWSRIJkimSKxZrmosWaxZqlmsWaxZrlosWaxZrmooWSZIpkiqWShZLFmqWSZIomq+WiBqsmqwarJquFksWaxZpEiqWSxZqEioWSZIokguNxJIIkggN6A3JkimSKpZKFkoWKpZpEgqWSpZKlkoWS5qLFmoWSZIpEgqWSRIJkikSCxZrlosWaBqMGowaj5qImqyarBqPmosWapZqEiqWShZKEiqWSZIqFkqWaZIpkikSCBHrFmsWapZqlksWaZIpkikSCpZKFkmSKhIqFkmSKJIJEgqWSxZrmouai5qLmogajJqvFmqWapZrmosWaBqvmosWaxZqlkoWShZIEeqWa5aImq8WaxZrFmsWa5aKlmqWSxZrloqWapZLFmqWaZIpkiiSCA3rjcSR6ZIokgsWapZJEgqWShIpkioWSZIqlkoWSxZqlmuaipZKFkmSKhIrFmoWSxZokeqWSpZKlmuWi5qLFmgajJqsmqyarBqulkqWSpZJkioWSZIqlkoWKZIpEguNxJIKEimSKZIqlkmSKpZrFmoWSZIqFkmSKRIKFkkSCpZKFkmSKRIJkikSChZKlkiarBqvlogar5aLloqWaJqvlosWa5aJEiqWSpZKFkoWSpZKFisWahZKEiqWSpZKFkqWSxZrloqWapZKFkkSCA3okeiR6JILjcUSCZIpkimSKRIIkgkSCRILlouWi5qLFmiarxZrFmmSKxZrFmsWaxZqlmoWSpZqlkqWapZpkisWa5qImqyarJquFkuWixZpkioWSxZqFkmSKhIpEgqNpJIIkgkSCA3okgqWSRIJEiqWapZKlkiR6pZJkiqWSpZKlmqWSZIqFksNxZIqFkqWahZKlkgajBqPFmqWSxZrmouaiRrOlmgaj5qKlkqWaxZpkimSKhZJEgoSKhZJkioWShZIkgoWSxZrFmsWapZqFkmSKRIKEigN6RIJEggN6ZIpEgmSKpZLFmiarJqvFmsWa5Zomq+Wi5aLlouWa5aKlkqWaBqvlosWahZJkiiSC5aLmosWaxZqlkkSC5aLFmsWapZqlmoWShZKlmsWaZIokekSCA3rDaSR6ZIpkioWSZIpkimSKZIpEgmSKhZKlksWaxZoGo8Wa5aLFmkSCpZIkgqWaRILFmqWSpZqlmsWa5aLlooWSBqMmqyarJqvlooWS5aKlmoWShZLFmsWahIqEioWSw2mEikSCZIpEimSKZIrFmuWihZKlkkSCpZJEgoWSxZqFioSKRIJEikSCZIqlmqWaBqsGo+WiBqOlmgar5qImq+Wi5aLFmkSCpZJkimSKhZJkisWaxZqlmqWShZLFmsWahZKlmsWaxZqFkoWShIokgiR6JIJEguNxZIpkioSKhZJkimSKRIJkiqWSxZrlosWaxZrlouaipZqlksWaBqPFmqWShZKlmoWSpZLlmuWixZoGq+WixZomq+aixZrFmsWaxZqFkqWShZKFkiR6RIIkemSKA3okemSKZIqFkoSKJIKlkoWSZIqFkmSK5aLlouaixZpEgoWSA3pkioWSxZqlmqWS5qLmogarpZLlogarBqsmq8WaBqvlosWapZLFmmSKZIqFkoWShIqFkmSKhIpkioSKpZLFmqWaxZrFmkSCZIoDeoWSZIpkioSKRIJEgoSKZIpkisWapZKlksWaxZrFmgar5qIGowar5qIGq8WaBqulmsWaxZokgoWShZLFmsWaxZrFmuaipZKlmuWipZKlmqWSZIqEioWShIokekSCJIIDemSKRIJEgoWSRIpkimSKpZqEikSChZKlmsWapZKlmuaiJqvFmsWaRIJkiiR6pZJEgsWaxZqFkoWS5aLFmgarxZoGoyarJrNGswarpZqlkqWSpZKFkqWSpZqEimSKZIoEemSKRIpEgkSCxZpkiuWixZqlkoWSA3pkimSKpZqFkoWSZIpEgmSKJIJEgsWapZqlmiar5aIGo6WSBqsGowarJqvFmoWSRIKFkoWShZJkisWapZLFmsWahZKlmoWS5aLFmqWahZLFmoWSpZJkiiSC43FEgiSCRIJkioWSA3pEgkSKJIJkimSKJIKlksWa5aKFkuaihZKlmkSCpZqlksWaBqOlkqWShYpkiqWa5aLFmgarxZrmogajxZrlmoWSpZKlkoWShZJEgkSCRIJkigN6RIJEggN6hZIkeoSKhIqFioWSpZKlmqWShZKlmqWSxZqlmoWSpZIEemSKhZKlksWaxZqlkqWaBqulkqWS5aImqwarBqvlouWihIrFmqWSRIqlmoWShZKlmqWShZJkioSKhZJkigarxZrmoqWSZIqFimSKhZJEgmSKRIIkemSKA3pEgiSChZKlkqWSpZKlkqWS5qLlouWipZrFmqWS5qKFkuai5aLFmqWSpZJEgmSK5aLmogajxZoEeuWixZqlmqWapZKlmqWShZIDemSKJHokguNxRIJkiiSCZIqFkgN6hIpkioWKhZJkiqWSxZoGq2SK5aKlmsWapZJkimSKhYqFioWKpZrFmqWaxZqlkuWa5qLlouai5qImqyarJqvFmsWapZqlkmSKpZKlkmSKZIokeqJppZJEgkSChIqlkoSKxZrFmqWShZIkgmSKpZKFkoWSZIqFkuNxRILjcUSCw3GlmqWS5qLFouWiBqvFmsWaJqvmoqWSpZKlmqWaRIpEiqWSpZLFmqWSpZKFkqWSZIrFmuaipZqFksWahZJkiqWSA3okeiSCA3pkiqWShZKFkoWSRIJEgkSCRIJkioWShZLFmsWa5aLlosWaxZrFmoWShZLFmsWa5qLFmoWSZIrFmqWa5qIGq8Wa5aLlmsWahZLFmqWahZKlkqWSJHokeiSCRIIkemSKhZJkiqWSpZJkiqWapZJEiqWShZKlmoWSZIrFmqWSpZJEgiSCZIpkioWSZIrFmsWa5aLlosWa5qIGowarJqulmuWixZqlkqWSpZJkimSKhZJEikSChZKEikSCJIJkioWSxZrFmuaixZpEgkSCRIJEioWSZIqFkkSCZIpkikSCJHqEiqWapZpEikSKZIoGowaj5qIGo+aixZoGq+aiBqPFmuaipZpkioSKhIrFmgajxZrmoqWapZrFmuWixZqlkqWSpZqlmgN6RIIkekSCJIIkgiR6ZIpkimSKRIpkikSCpZJkiqWSxZqlmuWipZrmosWaBqOFksWahIpkisWaRIKlmoWS5qKlkqWa5aLmoqWS5qImsyarJqsGo8WahZKlmqWSZIrFmqWShZJkikSC43GFkmSKZIqEioWShIrFmsWapZKFkiSCpZKlkoWSxZokgkSCZIokeoSKRIJkioSK5qImqyar5qLFmgajBqvmogarJrMGq6WSxZpkioSKhZKlmsWa5aJkimSKZIrFmuWi5aKFksWahZKEioSKRILDcWSKJHpkikSChZJEgmSKRIJEgkSCRIJkisWa5aKFksWa5aLlosWahZLFmkSKpZKFksWa5qLloqWShZKFkuWiZIoGo+aiBqMmq+aihZKlkqWSpZqFkoWSRIJEgiSCA3pEgiR6RIJEgiSCpZKEikSCpZKlkmSKZIpkiqWSpZqFkqWSZIqFkmSKhIpEgiSCpZKlksWaxZqFkuWixZrmoiar5ZoGq+aiBqsGo6WSpZKlkmSKhZKlkkSKhIqFkkSChIpEggN6ZIqlksWapZKlmkSChZIkgmSKRIJEgmSKRIJEgmSKRIJEgmSKpZKlkoWShZJkiuaiJqvmoiar5qLFmuWiJquFkqWaxZrFmqWShZKFkiSCxZrFmqWa5aJEisWaxZpkioWSpZLFmqWSZIpkikSCZIokgkSKJIKFkkSChIpkikSCZIqlkoWSpZqlksWa5aLloqWShZLFmoSKhZKFkkSC5ZqlksWahZKlksWapZrFmsWaxZoGowajRrPlogarhZKlksWahZKlksWahZJkikSCZIpEgmSKZIpkioSKpZKFimSKxZqlkmSKA3qlkqWSpZKFkkSCJIJkioSKRIJkikSCZIrFmqWa5qLFmuWi5aLmogarJqsGq8WaxZrFmsWahIqFkqWShZKlksWaZIqFkoWSpZLmooWSpZKFkkSCZIpEggN6A3oDemSKhZJEgmSKRIIkemSKZIpkiqWS5aKlmsWaxZqFksWaBqvFmsWaJHrFmsWaxZrFmoWShZKFkmSKhIpkiuWi5aIGq+WixZoGo6WapZKFksWahZKFkoWSRIIkgiSCRIJkikSCJIKEiqWSZIqlmqWSxZqFioSKxZrFmgarpZpkioWSZIpkimSKhZKFkoWSxZrFmoWSxZrmouWiJqsGq2e7BqsGq8WapZKFkqWSZIqlkmSKRIKFkmSKRIqFkoWSZIrFmgajhZKlkoWShZKFikSKhZJkikSCRIpEioWSRIJEgmSKRIJkimSKZIpkisWaBqPmosWa5qKlmuWihZLFmuWixZrmouWi5aJkisWaZIqFkqWSBqvmosWapZLFmqWSxZqlmoWSpZKFimSKJIIDeiR6ZIpEgqWSZIpkioWSZIqFkoWSpZKlksWa5qKlmqWa5qKlkqWahZKlkmSKJHrFmuaixZpkisWaxZrFmuai5qIGowarJqtHs0azBqulksWapZqFkqWSpZJkikSCZIpkikSKRIIkekSCZIrlouWixZqFkqWSZIpEgmSKZIpkimSKJIJkimSKZIqFkiSCZIrjcaWShZIGq8WaJqvFmsWaJqulmiarBqvFmsWapZKlmoSKhZKlmqWSxZqFkqWSZIrFmuWi5aKlkqWSZIpkiiSCJHokggR6ZIqFkmSKRIJEgmSKZIqFkqWahIoGo+WiBqOEisWa5aKlmuaixZrFmqWSpZLFmuWi5aKFkoSKhZKFksWaxZrFmuaiBqvmoqWShZKlkqWShZLFmmSKJIJEgmSKJIJEgmSKZIokgqWSpZJkioWSxZqlkoWSZIrloqWapZrFmoWSZIqlkmSKZIpkioWSxZqlksWaZIrFmsWaBqvFmuWiBqtHsyarxZqFkuWipZJkioWSpZJkioWSpZJkimSKZIqFioWSxZrFmqWShZJkimSKZIpkiiSCZIpEgmSKZIokgkSKZIpkimSKZIqlkqWS5qIGq4WS5qLmouWixZrFmuWi5qLlouWixZrFmqWapZKlkqWSxZrlouWapZKFksWaxZpkiqWSxZqEiqWSJIJEgkSCJIJEgkSCJIJkikSCRIJEgmSKA3pkiqWaxZqlksWa5qLFmsWapZKlmoWShZJkiqWa5qLFmmSKpZqlmsWaxZrmogajJqulmgarBqsGq2SKpZKlkqWaxZqlmkSCpZJEgmSKJIJEggR6RIJkioWSxZrFmoWShIqFkoSKhZJEgsWahZKFkoWSRIJkimSKRIJkigN6hZLFmuaiJqvlouWixZrlokazRrNGswarxZrFmqWapZKFkoWSpZKFkqWaRIKFksWapZrFmoWSpZKFkmSKRIrjcSSCo2mlkmSKZIpkikSCRIJkioWS5qLlogajxZrmogaj5qLFmuWi5qKFksWa5qLFmuaixZoGq6WSZIqlkoWS5qLlogajBqOlmsWapZqFkqWahZJkioWSZIpkiiSCRIIkgiSCZIqFkkSChYqlkqWSpZLFmqWShZJkiqWSpZLFmsWaRIqlkmSKZIpkioWSZIrFmoWSpZLFmuWiBqOFkuaixZoGq0azJqsGq+WipZqlmqWSZIqlkoWShZKEimSKRIKFkqWS5aLFmuWipZJEgmSKhIpkikSCJIKEikSCZIpkimSKJHpEgmSKpZqlmoSKhIrFmgar5aLmooWS5qLlogajxZqFksWaxZrFmuaihZJkioWKRILFmsWapZoGo+WixZrFmqWS5ZqlkuWiZIqFkmSKJIIkeuNxRIIkgkSChZKEioSKRIJkimSKhIqFkqWa5qLmogarhZLFmqWSpZJkikSChZKFkuWiZIqlmsWaxZrFmgajBqtGs8WaBqsGo+aixZqlkqWShZKlkqWaA3rFmmSKJIKlmmSKhZKEioWShZKlksWahZKFkgR6hIqlkoSKpZJkimSKZIpEimSKRIKEiqWShZKlkqWS5aImqwajxZrFmsWaBqMmqwar5qLlouWiZIrFmoWSJIKlmqWSxZqFkkSCxZqlmuWihZKlkoSKhZJkimSKRIJkiiR6ZIpEgkSKZIpkimSKZIrFmsWa5qLmosWaJqvlosWaxZpkiqWSxZqlkuWixZrFmqWShZKFksWa5qIGq+Wi5aLlosWa5qLFmoWShZKlkoSKhZKlkiSCJHpEgiSCZIpkimSKZIpkioWSpZJkiiSCZIqFkqWaxZpkioWShZJkioWSZIqFkmSKJIJkiqWahZLFmsWa5aIGo6WSpZqlksWaJqtGs+ai5aLmoqWSpZpkiqWSpZIkgoWShZKFikSCRIKlksWapZKlkoWSZIpEgoWSRIKFkmSKRIJkimSKZIpEgiSChZKlkqWSxZrFmuaixZrmoiarxZrloqWaBqvmogarxZrFmsWaxZokeoWShZKlksWa5qKlkuWixZrFmuWixZqlmuaipZqFkmSKRIIkgiSCJIIkgkSCZIqEimSK43FkimSKpZKlkoWSpZLFmuWixZrFmsWa5aKEimSKRILFmkSC5qKFksWaxZrFmqWaBqsGowarxZomqwar5qKFiqWShZKFksWapZJkioSKhIokgmSKJIJEgmSKpZKFksWahIpkioSKZIqFkmSKhIqFkoWSZIqEimSKRIokekSCRIKlkuWihZLmouaiBqsGo4WSBqPmogarJqsmq8Wa5qJkiqWSZIpkioWShIqlmsWapZKlkoWKxZrmoqWahIqEikSCRIIkggN643GEimSKRIIkgkSKhZKlmoWSxZrFmuWiBqPmoqWaxZqFkoSKpZKFkiar5aJkiqWShZKFkqWa5aLlouai5aImq+aixZqlmqWSpZKlkoWSZIqFkqWSJHokgkSKJHoDeoSKZIpkioWSZIqlksWahIqFkmSKpZrFmsWaxZqFkoWSRIJEgkSCpZJEgoWKhZLFmgajhZLFmqWahZImq+Wi5qImqwar5qIGq6WaZIqFkoWShZJkisWaRIpkiqWSxZpkiqWSxZrFmqWahZJkimSKZIqEikSCRIokeoWSJIJEgmSKZIpkiuWi5aKlmqWaBqOlmgaj5aLmouWi5aLlouWiBqPlosWa5qKFkoSKZIqFksWaBqOlmuai5qKlkuWixZqlmsWapZKFkqWapZJkimSKJIIDcuNxJHpkimSKZIpkikSChYpkimSKZIqlmsWa5qIGo8WaxZqlmoWSRIIkgsWaRILmoqWShZLloqWS5aLFmiarRrPloiazBqPmomSKhZLFmqWShZKFkoWShZJEgkSChIqFkiSCRIKFkmSK5aKlkoWSpZqFkoWSZIrFmmSKhZJkimSKhIokgmSKRIKFksWaxZoGo+aiBqPFmgar5qIGowaj5qImqyarpZrFmoWKhZKFkoWSpZKlksWaxZqFkkSCZIqlmoWSxZpEgoWShZKFkiR6JIIkgmSKZIpkikSCRIKFkqWSxZrlouWiBqPlouWixZqlkqWaxZrloqWSxZrFmoWSxZqFkqWSxZqlksWaBqPmosWaJqvFmsWahZKFksWapZqlkqWSRIJEgkSCRIJkigN6ZIpEgoWSxZqFkqWaxZqlkqWShZLmomSKxZqlkoWSZIpkikSChZJEgoWSpZJEgsWaxZqlkgar5aLmogar5aImqyarBqsGqwajxZqFkmSKxZpkimSKpZIEeqWSpZIkgmSKhZLFmuaipZLmomSKhIoEemSKRIJkimSKhZKEimSKZIpkiqWShZKFkoWShZIGq+aiBqMGo+Wi5qIGowajpZrlogaj5qKlkoSKZIqlkmSKpZLlosWaxZoGo4WKxZrlooWS5aLFmoWSxZpkimSKRIJEggN6A3okgkSCA3pEgoWSZIpEgkSCZIqlkoWShZIGoyazxZrlomSKhZKEikSK5qJEgqWaxZrFmsWa5aLFmgajBqsGq8WaJqsGqyarhZKlkoWSpZKFkuaihZKFkmSKRIJEgkSCRIJEioWSZIqFkqWShZJkimSKZIqEiqWahZKEimSKZIpEgiR6hIqEiqWa5aIGowajhZLFmuWipZIGqyarJqsmqwarxZoGo6WShZJkimSKZIqFksWapZKlkqWSJIKlkoWSZIrFmsWahZKlkmSKhZIDekSCJIJEgmSKZIpkimSKhZKlmuai5qLmogar5qKFksWapZqFksWaxZoGq6WaxZqEikSKhZLFmsWa5ZqlmgarJqvmogar5aLFmsWapZKEiqWSpZpkiiR6A3okgkSCRIJkigR6ZIqFkoSKpZJEgqWSZIqlkoWSpZKlkoWShIpEgkSCRIKEisWaZIqlkoWSxZqFksWaxZqFkuWi5ZoGqwajRrMGo0az5aLloqWSZIqFkiSChZKEiiSChZKlmoSKpZJkiqWaxZrlosWahZKEioWShYpEgmSKRIIEekSCRIJEgiR6hZKFkoWSpZqlmuWiBqsGqyar5qIGo6WS5qLlouai5aIGq8WapZJkimSKRILFmqWS5qLloqWapZLFmsWapZrlosWa5aLFmmSKhZIDeiSCA3okeiR6RIIEekSChZKlkoSKhZKFkoWSpZoGq8Wa5qKlkuWihZKlkqWShIqlmqWaxZpkiqWSxZrmoiarxZoGqyarBqsGo+aixZqlkoWShZJkioSKxZqlkmSKZIpEgsNxRIIkgkSCRIKFksWapZpkiqWSRIKlmoWSpZKlkoWShYpEgkSKA3pkimSKpZLFmgarBqvmouaixZrFmgarBqMmq+ai5aIGq8WapZqEioWSZIpEgsWapZLFmsWapZpEgoWSxZqFksWa5aKlksWahZKFkmSKZIpEgkSCpZKlkmSKZIpkioWSpZIGowajR7PmoqWS5aLFmqWSxZrmouaipZrFmoWShZKlkqWS5qLmooWS5qLFmuai5aLFmqWapZKlkqWSxZrFmmSKJIIkekSCRIJEgoSKJIJkiqWahZKFikSChZKFkqWaxZqEisWaZIqlmmSKZIqFkgN6ZIqFkuWipZrFmuai5aLFmuWi5aIGoyarRrMmqyarBqMGo+aihZKlmoWShZKlkmSKJIKlkmSKZIpEgkSCA3qlkqWapZKlkmSKhIokeoSKhZJEgkSCA3qlkmSKZIpEgqWSpZKlkqWShZLlooWK5qLFmqWa5qImqwarxZrFmsWaBquFkoWShZIDesWaxZrmosWaxZoGq6WS5qKFkqWSxZrFmmSKpZJkigN6RIokegN6A3JEgkSCRIJkimSKZIrloqWSpZrmogaj5qLFmoWSpZKlkoWShZKlmqWaxZrlooWSpZLFmuaixZrloiarxZoGqyazJqulmuWi5aKlkoWSxZqFkqWSRIJkikSC43FkimSKRIJkimSKRILFmgajhZKlkmSKpZpkioWSJIKFkoWSRIIkgoSKhZKFkqWa5aIGo8Wa5aLmosWaJqsGo0azBqvFmuaipZpkiqWSZIqlkoWSpZKEisWaxZqlkoSKZIqlkmSKpZLFmsWapZKlkmSKZIoDemSKRIKFkkSCZIoDeoWSRIrFmuai5aLFmsWa5aLFmsWapZKlmsWaBqOlkqWSpZKFkqWSxZrFmuaipZrlosWa5qLFmsWahZJkisWapZKFkqWaZIpkikSCJIJEgiR6RIpkimSKhZJEgsWahZJkioSKxZqFigajpZJkioSKJIJkioWShZKlmmSKxZqlmuai5aLFmuWipZrFmuaiRrNGs+aiJqvFmoSKpZKlkoWSZIpkimSKpZJkiqWShZJkikSCRIJEgmSK5qLFmgajpZJEgmSKhIqFkmSKZIpEgkSKA3okegN6hIqEimSKZIpkisWaJqvmouWiBqvmosWaBqulkuaipZLFmoWSZIqFkmSKpZKFkuWixZqlmqWahZLlomSKpZKlkqWSZIqlmoSKhZJkiiSCJILDcSSCRIqlkuNxZIpkisWaxZrlogar5ZrFmsWaZIpkioWSpZKlmqWaZIrFmsWaxZrFmsWaxZrlogajBqsmqyarBqPFmsWaxZqFkoSKZIqlkmSKhZKlkkSCZIrjcUSCRIIDeoWShIqFksWaxZqlmoSKA3qFkoSKhZKlmqWaZIqFimSKRIJkioSKxZqFkuWiZIomq+Wi5qIGoyarBqMGq+aipZKlmsWahZKFkmSKpZKlkoWS5aKlkoWSZIqFkoWKhZLFmsWahZKlkoWSZIqEikSCJHoEeoWSJIJEgkSCZIqFksWapZLmoqWS5ZoGo8WapZrFmsWaxZoGo2SKpZLFmoWSpZLFmuWi5qKlkgajBqPlouaixZqlkoWSpZKEisWahZJkikSC43EkegN6ZIpEimSKZIrFmkSChZKlkoWKhZKlkuaipZLmoqWSZIpkimSKpZJkiqWShZKlmuWixZrmooWShZIGowajJrNns+aiJqvFmsWahZKEiqWaRIKlkoSKRIJEgqWShZKEiiR6JIKEikSCxZrFmsWapZKFkkSChZJEgmSK43GFkmSKZIqFkkSCRIJkimSK43HjcYWShYrmooWSJqulksWaxZrFmuai5aLFmuWixZpkioWKZIqlkqWS5aKFksWaZIqlksWahZLloqWShZKFkoWSpZqEikSCRIIDekSCRIpkimSKJHqFkoSKpZrFmsWaxZrmosWapZJkiqWSZIqlkqWapZqlmsWapZKlmqWaxZrFmoWSJqvlome7BqsGo8WapZqlmoWSpZKFioWSZIqFkmSKZIpEgmSKRIJEimSKRILFmmSKxZqlkoWSpZKFkmSKpZJkiqWSRIJEggN6hIokekSCBHqlksWaBqsGowar5aKlmuWiJqsmq+aipZLFmuWipZqlkmSKZIqlksWapZLFmqWaJHqlkqWSpZrlosWahZKlmoWShZKFkkSC43EkeuNxRIJkimSKZIpEgkSChZLFmuai5aLmosWaxZrFmoWSpZrFmuaipZKlkoWShZKlmqWS5qLmogaj5qLmouaiBqvFmsWahIqFiqWaxZqFkmSKRILjcSR6RIIkgmSKhZIEeoWSpZKlmkSKhZJkikSCxZqFksWaxZqFkkSCRIJkikSChIpkiqWa5qLlouWixZrFmuaiJqsGq0azRrMGq0SCpZKlkoWSJIJkioWShZJkiqWShZKFioSKRIKEiiSCpZrFmsWaxZrFmkSCZIpkimSKhZIkgkSChZJkimSKRIokgiSCJILDccNxpZJkiuWiBqMGq8Wa5aLmosWaxZoGo8WapZqlmqWShZKFkoWSpZLmosWaxZqFiuaixZrmoqWS5aKlmoSKZIqlkoWShZJEgiR6JHokekSChIqlkkSKhZKlksWa5aLlooWSpZqEimSKpZKlksWaBquFkqWapZrlosWapZLFmsWapZIGq4WSRrPmouaixZqFkqWSpZKFkqWSJIJkioWSZIpkimSKRIJEggN6ZIqlksWapZLlmqWahZJkigN6ZIqFkoWKpZIkgoWSZIqEimSKhZKFkmSKxZqlmuaipZLmoqWS5qIGo0azBqsGowajxZqEioWSpZJEgoWSpZqlmuWipZIkemSKpZqlksWaxZqFkqWapZKEimSKRIIDeiSC43FEgmSKZIpEgoSKpZLFmsWaJqsGo+aiBqsmq8WahZLFmuaixZqFkoWSpZKlkqWaRILmogar5qIGo+aihZLlosWahZKlkqWapZKlkqWShZIkgiR6A3pkikSCZIpEggN6hZKFksWahZIkgqWSpZLFmgaj5aKlmmSKpZIDeoWShZKFkqWaxZrlosWaxZqlmuWiBqvmokazBqPlouaipZKFkoWSpZKlkqWShZKlkoWSZIqEimSKZIokgkSChZLFmsWaxZqlmqWSZIqFkoWShZJEgsNxhYpEgkSChZJEimSKJHokeuNx43GEiiSCBqMGo+Wi5qLlogaj5qIGo6WS5qLFmsWaxZqlkkSKRILlogajpZLloqWapZLFmsWaZIqlksWa5qKFkoWSpZJkikSCRIIkekSCJHokgmSKpZKFksWaxZrlosWaxZqFkmSKpZJEiqWSpZKlksWapZLFmqWSpZqEisWa5aLFmgajxZpGs6WapZKFkkSCpZKlmsWahYqFkoSKRIJkiiR6RIJkigR6hIpkikSCRIrlosWaZIpkioWSRIKlkoWShIqFkiSChZJkimSKRIJEgoWSZIqFimSK5qIGq8WaBqPmokazBqsmq+aixZqlkkSCpZKEimSKhZKlkqWSpZrFmiSCpZKFkqWSxZrmoqWSpZJkiqWSRIokguNxRIJEgkSCZIpkimSKZIpkioWS5qLmouai5aIGo8WaxZqlkoWS5aLFmqWaxZqlkqWShZJkiqWa5qLlouaiJqvFmuaixZpkiqWapZIkeqWSpZJkiuNxRIIDckSCA3pkikSCRILFmoWShZKFkkSCZIqFkqWSxZrmosWaZIpkimSKhZKFkmSKxZqlmuWiZIrmosWa5aLlogarZ7NHswarxZqlmoWShZKlkoWSpZJkimSKpZKEimSKZIqlkmSKJHqlmqWS5ZrFmsWahZKlkqWSBHpkimSKRIJkiiSChIpEgmSKRIIDegN6A3oDeqWSRIIGoyarBqvmouWiBqsmq+aipZrlosWapZKlkoWShIpkiqWS5aJkisWaxZrFmuWihIqFksWapZLFmoWShZKFkqWSRIIDekSCJHrjcWSKZIqlkoWSxZomq+ai5qKlkmSKpZJkiqWShZKlksWaRIrmoqWSxZpkisWapZLlmgarJqsGqyazxZrFmsWaRIKFksWapZJkikSCRIIkgiSCZIpkigR6hIpEgsWaRIKlkuWiZIrFmmSKA3pkioWSRILFmqWSZIqFkuNxZIqFioSKpZKFksWapZLFmuai5qLmoqWaxZrlogarJqulmsWapZqlkoWSZIqFksWapZKFkqWShZLFmsWapZrFmuWixZrloqWahZKFkiSCJHokgiSCRIKFiqWSZIrjcWSKRILFmsWaBqPmogajpZrFmoWSxZqFksWaxZrFmqWahYqlkoWS5aLmouai5aIGq+WihZJkiqWShZKlkqWShZJkiiSCA3pEgiR6RIJEikSCRIKFimSKZIqlkoWSpZJkioWSpZLFmuWapZJkioSKhIpEgoWKA3qlmmSKpZLFmsWaxZrFmqWa5qIGq0azR7MGo2SKpZqlkoWSpZKFksWaZIqFkoWSZIqlkmSKZIoDeoWSxZrmouWipZJEiqWSZIpkimSKZIpkimSKJHpkimSKhIqFkiR6JHoDegN6RIJkisWa5qIGq+aiBqsGqwajxZrFmuaiBqPFmqWSRIJkikSChZLmoqWSBqPFmuaiBqPloqWaBqOlmoSKpZrFmqWSZIpEggN6w2mFkmSKhZJkimSKhZLFmuWaxZqlkoWSpZpkioSKpZLFmsWaxZpkiqWSxZrFmqWapZKlmuWixZoGqwarJqsmq6WapZpkiqWapZrFmqWSRIJkimSKRIpEiiR6RIJkimSKhZLFmoWSRIJkioWSZIpEgoWSZIrFmoWSRIJkimSKRIJEgkSCZIqFkqWSpZKlkgajBqPlouaipZoGqwaj5qLmogar5qLFmqWShZJkimSKhZKlkoWSpZLFmqWSpZLFmoWSpZrmosWahZKFkiSCRIIDeiSCRIJkikSCA3qEigN6pZpkisWaxZrmogarBqvmosWaxZqlmuWa5aLmosWaZIqFkoWSpZLlogajxZomq8Wa5aLFmoWSxZrloqWSpZJkioWSA3okekSCZIpkioSKRIKEimSKRIKlkoWSZIqFkoWShZKlkuaipZqlkoWSpZJkioSKpZpEgqWSpZrFmuWixZrlooWSxZoGqyarBqsGqyar5qKlmoWSpZpEgqWShZKFkqWShZKlkmSKRIqEiiSCpZKlksWaxZqFkkSCZIpEimSKZIoEekSCRIJkioWSRIJEgiSCZIpkimSKZIqEikSCxZomq8Wa5qKlmgajhYoGq+WixZqlmuaipZIkgmSKZIrFmuaiZIrFmuWixZrmosWaxZrFmuWixZqlmqWSpZJkiiR6JIIDemSKRIJEgoWSxZqlksWaxZrFmqWSpZKEioWShZKlmqWapZLFmoSKpZLlooWSxZpEisWa5aLloiarxZqlkiarJqvFmqWSxZqlkqWSRIpEgmSKRIJEikSCA3pkimSKhZKlmsWa5ZrFmoWSZIqEisWaZIqlmqWSRIJkimSKA3pkikSCRIKFkgN6xZrmouaipZKlmiarxZoGq+WiRrMmqwarxZqlmqWSxZqlkmSKJIJkioWSpZrFmoWShZKlmoWShZLFmqWSpZKFkoWSJHpkiiR6RIIkgkSCZIpEgoSKRIokgmSKpZLFmsWaBqOlmgajhZIGo0SChZKFkgar5aKFkqWSpZLFmkSCpZrFmuWiBqPFmqWSpZLFmmSKxZrFmoSKZIpEggN6A3JEgmSKZIpEgqWSxZqFkqWSpZJEioWKpZrFmuWipZrFmoWShZJkigN6ZIqEiqWaxZpkiqWSxZrmosWahYrFmuaiJqtGsyarBqPmoqWSpZLFmqWSZIqFkoWSZIqFkkSChZJkimSKZIqFkqWapZLFmsWaRIJkiiSCZIqlmiR6ZIpkimSKhZIEemSKRIJkimSKJIIkgoWSRIrlogajBqPmosWaBqPFmuWi5aIGo8WapZLlooWSpZKlkuWaxZrFmuWixZrmosWahZKlkqWSpZrFmmSKpZKlkmSKRIIDemSKA3pkioSKpZLFmsWaxZrlmuaipZKEimSKhZJkiqWSpZLFmsWaxZqlksWa5ZqlmqWa5aLmosWa5aImq0azJqtGs6WaxZpkiqWSpZqlkqWSZIpEgkSChIoDekSChYqlkqWSxZqFkkSChZIkgmSKhZKlksWaZIpkioWSRIpEgkSCRIJkioWSZIrFmqWSBqPmoqWS5qLFmgar5aIGqyarJqvFmsWaxZqlkoSKpZJkiqWSxZrFmsWapZKFkqWSpZqFksWapZLFmoWSpZJkikSC43FEggN6RIJkimSKRIJEgkSCZIqFkqWShZLmooWSBqvlosWaxZqFksWaxZrlooWShZKlkqWaxZrlouai5qIGqyar5aLlmsWahZKlkqWShZJkiuNxRIIDemSKJIJkioWSZIokeqWShZKlkqWapZLFmsWa5aKFkoWSRIJEgkSCZIpkikSKpZLFmqWa5qLFmgarBqMGo+aiJqsGo0azJqsGqwarxZqlkmSKpZJkioWSZIqFkiSChZJkimSKRIJkimSKpZLloqWShZJEgkSCZIpEgkSCZIpkimSKZIokegN6ZIokgoSKhIpEgkSCpZKFkqWaBqsGo+aipZLFmgarJqvlosWaBqPFmsWaxZqFkqWSpZqlkuaixZrmosWaxZqlksWaxZqlkqWShZKlkqWahIoDckSCRIJkiiR6hIqFksWaxZrFmuai5qJEgoWSZIrFmqWSxZqlkuWixZrlosWapZqlmsWahZLFmqWS5qKlmsWa5aIGqyar5aLFmoWShZKFkoWSRIKFkkSCRIpEgkSCZIpkisWapZLlomSKhZKFkmSKhZKlkoWSpZrFmoWKZIpEgkSChZIEekSCpZJkiqWahZLlosWa5aLmooWS5qIGowajJrMGq6Wa5qLFmqWShZJkimSKxZrFmsWahZLFmoSKpZKlkqWSBqulmsWapZJEimSKRIIEeiR6JIJEgoWSJHpkikSCRIJkiqWSxZqFkuaiBqPmosWaxZrlooWSpZIkgsWaxZqlkqWSZIqlkoWSBqPFmuWiBquFksWahZKlksWahZKlkoWSA3oDeiR6A3qFkqWSZIqFkmSKpZKlksWahIrFmqWapZKlksWaZIqFkmSKZIpkioWShZLFmmSKxZrmosWa5qIGq+Wi5qLlogajJqtnuwarJqulmsWaxZqlkoWSZIpkiqWShZKEiqWShZJkioWKZIqFkqWaxZrlooWSZIpkikSCRIpEikSCZIqFkoWSA3qEikSChIqEimSKZIpEgkSCpZLmouWiBqOFkgar5qLmogarxZrmouWi5aKlmmSKRIqFkuWipZqFkuaipZJkisWahZLlosWaxZqlmqWSpZKFkiR643FEgoWSZIqFkoWSpZLmogajxZqlmqWSpZKFkqWSxZqlmsWapZLlouWixZrFmsWapZJEgoWS5aKlkuaipZIGo+aiJqsGq8WaxZpEgoWSpZpkimSKRIJEgkSCZIpEgoWShZKFksWapZqlmoWSJIJkioSKpZKFkoWSZIqEikSCZIpkimSKpZJEgoWS5aIGq+aiZIrlmgajZIrlouaiJqsmqwajpZrFmsWa5ZqFkmSKRIKlmqWSpZKlmoWSpZqFkqWSxZrFmsWaxZqlkmSKhIpkiuNxJHokgoWKhZJEgkSCRIIkgmSKpZKlkqWaxZqlmgar5ZrmoqWaRIKlksWa5aLmouWipZKlkoWSxZqlkuai5qImqyar5qLFmqWapZqFkoWSxZpEigN643FkimSKRIJEgmSKRIKFksWaRIKFkoSKxZrlosWapZKFkoSKZIpEgoWShYqlmoWS5aLloqWaBqPlosWapZoGowarRrNGsyaz5qIGo8WahZKFkoWSxZqEimSKpZKlkoWKhZJkiiR6RIKFkoWSxZrFmoWSpZJkimSKZIpEimSKZIpEgmSKRIJkikSCZIqEioSKhZKFkqWSRIImqwajBqsGq2SK5aLFmsWa5qKlkuaixZrFmsWapZKEioWSpZLmouaixZqFkoWSpZrloqWSpZKlksWahZKFkoWSJHpEgkSCpZKFkiR6pZrFmsWa5qIGq8Wa5aKlkqWShIokeqWaZIqlkqWSpZqlksWapZJEgoWSxZqlkuWixZrFmiarJqtnu+WipZKlkoWKhIqEiuaihIqEiiR6JIJkikSChZJkimSKxZrFmoWSpZLjcYWShZKlkqWShIqFkmSKRIJEimSKZIqFkkSCxZrloiar5qLFmoWSBqvmoiar5qJGs0azBqvFmoWSpZKlkqWSZIpkimSKpZLFmqWSxZpkiqWSpZLlosWaxZqlmoSKhZJkiiSC43EkeuNxhZJkiiR6ZIpEgmSKZIqlkuaiBqMGq4WK5aIGo8WapZqlkqWSxZrlosWapZKlkmSKhZKlmsWaxZoGowaj5aLmouai5aKlmoWS5ZrFmoWSJIJEggN6RIJkikSCZIpkioWSpZKlkoWShZKlmsWaxZrFmmSKZIpkiqWSpZqlmoWShZLFmsWaBqMGo8WaBqPlogarJqsGq0azBqMmqwarxZqlkoWSxZqFkkSCpZLFmqWSZIrFmmSKRIJkimSKhZKlkqWaxZqFkoWShZJkioSKRIJkiiR6ZIpkimSKZIpEgmSKZIpkimSKZIrFmuaiBqMGqwajZIoGq6WaBqvFmoWS5aIGq+Wa5qKlkkSCZIpkisWa5qKFkuWixZrFmsWa5qIGo6WSpZqlkgR6hZIkegN6JIJkigN6pZKlkoWSBqPFmgaj5qIGo+aipZJkikSKxZrFmsWapZqFkqWSZIqlkqWapZKlkqWa5aLFmgajJrMmsyarxZqlkmSKZIpkisWapZKFkmSKZIoDemSKRIqEioSKhIrlosWaRIqlmmSKZIqlkqWShZKFkmSKRIpkikSCRIJEgoWSZIqlmsWa5aLmouWiBqMGq8Wa5qIGqyar5qIGo+ai5qLFmsWahIqFiiSChZLFmqWaxZqlkmSKpZKEimSK5aLmooWShZJkimSKRIJEgkSC43FkikSCRIpEgiR6ZIpEgqWapZrloiarpZrmooWSxZrFmqWSxZpkiuWixZqEioWShZIkgsWaxZrlogaj5aLmokaz5qLloqWahZKlkqWSpZKlksNpA3oDemSKhYpEgmSKRIJkioSKZIqFkoSKxZrFmqWSZIpEgkSCRIKlkoWSpZrFmsWapZoGq8Wa5qIGqwarBqMGowarRrMGqwarRrPmoqWSZIrFmoWSZIqEimSKZIqlkoWSZIpEgqWaRIKlkuWixZrmoqWaZIqEimSKRIJEgkSCRIJkikSCRIJEggR6hZKFkoWShZJkigajRrOlkiarxZrmouaixZomqwarxZrFmuWi5aLloqWSRIJkimSKpZrFmiazBqvFmsWaRIrmosWahZKlkqWaxZqlkoWSJILjcYWShZKlmqWapZoGq8WaBqMGq+ai5qLFmoWSZIrloqWSxZrFmqWa5aKFkoWSpZqFksWapZrFmsWaRrNGs0az5qLFmsWa5aKlksWahZIkgoWSZIpkikSCRIJkimSKZIqFksWapZpkioWSZIpkioSKpZKlmqWShIqEisWahZJEgkSKZIqFksWahZLFmuai5aLlouWi5aIGowarJqsmqwajpZLFmsWahZJkioSKRIKFkoSKxZrFmqWSRIKFkoWShZLlmgajxZqFkoSKRIIkgsNpRILjcWSKZIpEgmSKJIKFkqWSpZKEiuaixZoGo+ai5aIGoySCxZrFmuWixZrFmqWapZJkisWapZrFmuaixZoGqwajBqOlksWaxZpkisWaxZrFmkSCZIokgiSCJIJkimSKZIqlksWapZKlkmSKZIrFmuWixZqFkkSCxZpkioWSpZKlksWaxZqlmuaixZomq+WixZoGqyarJqtnu8WaBqsGq8Wa5aKFksWapZpkisWahZJkimSKhZJkiiR6ZIpEgqWapZLlosWapZpkimSKhZKFkkSCRIpkioWSZIpEgmSKhIqFkoWSpZKlkqWa5aIGqwar5aKlksWa5aImq+Wi5qLFmsWaxZqlkqWahZKFkmSKpZLFmqWaBqPFmsWaxZrFmuWixZqlkuaiZIqlkqWSpZJkigN6RIJkiiSCZIrFmsWapZrlosWaBqvFmsWaZIqlksWahZLFmsWapZKFkmSKpZLFmqWSxZqFksWapZrloqWSJqvlosWapZIkeqWSpZKEimSKRIokgkSCRIJkikSCJIKEimSKxZrFmkSChZIkgoWKZIqlkqWSZIpkikSCZIpkikSChZKFkqWS5aLFmuaipZrlouWiZIrmogarBqsmq0az5aLlosWaxZqlkqWapZokgoWSpZKlkqWS5aJkisWapZKlksWaxZpkiqWSZIokgmSK43EkekSCZIqlkmSKZIpEgmSKhZLFmqWS5qKFkuWapZrFmuWihZKlkqWS5qLlmsWahZKFkoWShZLFmqWSBqsGq+aiBqvlosWaxZrlokSCxZrFmoWSZIpEgiR6JHpEgmSKRIokgoWSRIJkiqWShZKFkoWSpZrFmqWSZIpkimSKhIqlkmSKhZLFmsWaxZrlogajxZrFmuaiZ7NGsyarxZoGqwajpZKlkqWaZIqlkqWSpZKEikSChZKEioWKhZJkioWShZKFkuaixZqFkiSCRIJEgqWSZIpkikSCZIpkikSC43GFksWaxZqlmqWaxZrFmoWSBqvlosWaxZqFkuWi5qLmosWa5aIGq8WaxZqEioWKhZKFkuWixZrFmuaiBqPlosWaxZrlosWaxZqlkuWapZqlkmSKRIJkigN6ZIpkioWShZLFmuaixZrlouWipZJkioSKpZKlkqWSpZqFkqWSZIqlmsWapZLlosWa5qKFkuaiJqsmq+WixZrFmoSKhZKlkqWSpZJkiiSCZIpEgiSCJIJkimSKhZKlkqWaZIqFkkSChIqFkoWSxZpkimSKZIqFkoSKhZJkiiSCpZLlmgaj5qIGqwajBqPmouWi5qIGqwar5qLFmuWi5aJkisWahIqlkmSKpZKlksWapZLFmsWahZKlmqWaZIrFmoWSxZqlkoSKhIpkigN6RIIkgoWSA3JkiiR6hZKEioWSxZoGoyarJqsGo8WapZKFkqWSZIqlksWaxZqlksWapZrmosWaBqvFmuWixZrmosWiBqulmqWSRIKlksWapZpkimSKJHoDeiR6JIJEgiSChZJkioWSpZLFmsWahZKFksWaxZqFkoWSRIKFkoWSxZqFkuaixZrlosWa5qLlogajBqMms0ezJqsmsyar5qIGo8WahZKlkiSCZIpEgqWShIpkimSKZIpEgkSKhIqlkqWS5qKFkqWSZIqEiqWSJHpkioWSRIKlkmSKRIKEimSKZIpkiqWSpZLFmuWaBqPlooWSBqPmouWi5aLmosWaxZrlosWahZKFkmSKRIJEgqWaxZrFmuaiBqvFmqWShZLlouaipZKlkoWS5ZrFmqWapZIkguNxRIJEgoWShZKlmsWa5aLFmuaixZrFmoWShZKlksWapZrlosWapZKlkqWapZqlkuWixZrmouWiBqMGqwar5aKlkuWihZKlmsWaZIqFkmSKRIJkikSCJIIkgmSKZIqFkqWaxZqlkmSKJHqlkoSKpZrFmkSCpZIkgkSCRIpEgkSChZLlmqWaBqPmouai5aJkigar5qImqwar5aIGq8WaxZrFmqWaxZqFkqWSRIKFioSKxZqlkqWShZJEgmSKpZqFksWa5qKlkoWShZIDemSKBHpEgkSCZIpEgkSCRIJEgkSCxZrFmsWaxZrlouaiBqPlooWSpZKFiuaipZLFmqWSpZLFmqWahZLFmgajJqvFmuai5qLFmuWa5aJkiqWS5aKEiqWSZIpEgiR6A3pEgkSCRIJkisWapZLFmoWShZKlkuaixZqFkoSKRIJkimSKRIKlmoWS5qIGo+Wi5aIGq8WaxZomqwarRrNGsyarBqvmosWahZKlmqWShZJkioSKZIqlmoSKhIpkimSKZIoEeqWSpZLFmqWShZKFkmSKA3pkigN6JIJEgmSKRIpEgmSKhZJkimSKhZKFksWapZrmogajpZLFmuaiBqvmoqWa5aLFmuWaBqOlkmSKhZJkisWa5aLFmqWSBqPFmsWahZKlmqWaxZrFmqWaZIrFmsWahZKEigN6JHokgiR6RIJkisWahZLmouWi5aLmoqWahZJkimSK5aLFmsWapZKlmqWS5aKlkqWaxZrlouWixZoGq6WaRrMGq6WSxZqFkqWSpZKlkmSKZIokgmSKRIJkiiSCZIqFkoWSxZqFkoWShZIEeoWShZLFmqWShZKFkmSKZIpkiiR6hZKFkqWS5qIGq8WapZLFmuaiBqsGowajJqvmosWapZKlkmSKpZqlkoWSZIqFkoWKpZLFmuWixZqlkmSKpZKEikSK5qLmooWShZKEiqWSRIokeiR6JIIDemSKA3qFkgN6RILjcYWSpZrFmqWaxZoGq+aipZqlmsWa5aLmosWaxZqFkmSKpZJkigajBqMGqyarJqsmq8WahZJkioWSpZKFkoWShZJEgiR6JHokekSChZJEgkSKhZKFkoWShZJkisWapZrFmsWaZIqFkmSKZIqFkoWSxZqlmsWaxZrlouai5qIGo+aiBqtHsyarJrMGqwarpZKlkmSKBHqFkoWShYqlkoWShZJkikSKRIIkeqWahZLFmuWipZLFmoWShZJkioWSRIpEgkSCRIIkgkSCJIKEioSKhIpkimSKpZoGq8WaBqsGo+aixZrFmuaipZIGo8WaxZrFmqWSZIqEiiSCpZLFmsWaBqPmoqWSxZrFmqWaxZqlkqWShZLFmqWSpZKEioWSJIIDekSKRIJEgoWShZKFkuWixZoGq+WipZKlkkSKZIqlkqWSxZqFkmSKpZqlmoWSZIrFmqWa5aLmouai5aJGs+aipZKlmiR6pZrFmoWShIqEimSKRIIDeiSCJHpEgoWSpZLFmsWahZJkimSKZIqEimSKhZKFimSKRIJkimSKRIKlksWapZIGo+aipZrFmsWaxZrmoiazBqNGs8Wa5aLFmmSKpZKlkkSChZKlkqWShZLmosWahIpEioWSZIrFmsWaxZrFmuaihIqlkoSKZIpkiiR6JIIkeuNxRIJEgkSKZIokgmSKpZLlouWiBqMGq+Wi5qKlkoWSpZKFisWaxZqlmkSChYqlkqWSpZrmoiarJqvmogajxZqlmmSKpZLFmqWShZJEggN6A3pEggN6JIJkikSCZIqlkoWSpZqFkmSKhZKlkuWipZJkimSKRIKFkmSKpZKlkqWS5qLmosWapZoGq8Wa5aIGqwajBqsmqwarxZrlooWSxZrFmoWSZIqlkoSKZIpkikSKZIpkiqWSpZLFmqWSpZqFksWapZJkioSKpZKEioWSZIpkikSCRIIkgmSKhZKFkmSKZIqFkgajBqvmouWiBqvFmsWaBqMGo+WaxZrlouaihZKlkoWSZIqlkuaipZrFmuWa5aLFmqWS5aKFksWaxZqlmgajhZJEgoWShIpEgkSCRIJEimSKRIJkiqWS5aLlouai5qLFmqWSZIqFkqWSZIqEioWSxZrFmuWipZLlouWiBqPlosWaJqsGqyarBqvFmoWSZIqFkqWahZKEiqWaJIJEgiSCRIIDekSChZLFmsWapZpkiqWaZIqlkqWSZIrFmqWSRIJkimSKRIJkimSKhZKlmsWaJqulmsWa5aLmouaiJqsGowaj5aIGq6WSpZJkikSChIqFkoWSZIrlooWSpZqFiqWShZKlksWa5qLFmqWShZLFmmSKhZJEgmSKRIIkgkSC43GFkoSKZIokgiSCpZJkisWahZImq4WSxZrFmsWapZqlmsWahZLFmsWapZKEiqWSxZrFmuaixZoGowajpZLFmqWShZLFmsWahZKFkkSKJHokekSCJIKlmmSKA3rFmqWapZqlkoWShIpkiqWSpZrloqWSRIJkimSKpZqFkoWS5aLlosWa5qKFksWaJqvmoiarJrNGs8WaJrMGq4WSpZJkisWahIqlkmSKhZJkiqWSZIpkiuaipZrFmqWa5qKlksWaxZqFkoSKhIrjcWSKJIJEgiSCZIpEikSCZIpkimSKRIJEgoWS5aIGq6Wa5aKlmsWaBqMGowaj5qLFmsWaBqulkmSKZIpEgqWS5qLFmoWSpZKlmuWaxZrFmoWSpZrloqWShZKlkoWShZJkiiSCJHpEguNxZIqEimSKhZKFkqWaxZoGq+aipZJkimSKZIqEikSKZIqFksWaZIrFmoWSxZqlksWaxZoGoyarBqvmoqWahZLFmmSKpZKEikSChIqFkoWSRIJkiuNxhZJkiqWSxZrFmmSKhZKFkoSKxZqFksWahIokgmSKRIJkimSKhYpEgsWaBqMmqwaj5qLFmsWa5qIms0az5qIGo+WipZqlkoWSZIqEiqWSZIrFmqWSxZqlksWahZKFiqWS5aKlkuWixZqFkqWShZIDemSKJHokgiSCRIJkimSKRIJkiiR6JIKlkiSCxZqFkuWi5ZrFmuWi5aLFmqWSxZqFiuWipZKlkoWShZKlkoWS5aLmoiarBqvFmuWi5qLFmuWiZIrFmkSCRIIkegN6RIIkgmSKZIokemSKhZKFkoWSZIqFkmSKpZKlmqWShZJkikSCZIqlkqWSxZrFmgajpZLlosWa5aIGo8WaJqsGq0azxZrloqWSpZKlkoWKhZJkigN6ZIokgmSKpZLFmkSKpZrlosWaxZrFmqWSpZqFkmSKhIpkiiR6hZIDemSKA3qFkiSCZIrjcWSKZIqEioSKpZKlksWahZIGq+ai5qLFmuaipZoGo+WiBqPlmuWiBHqEioWSpZLlouWaxZrFmsWaxZrFmuaipZKlkqWapZLlomSKpZKEikSKJHoDemSKA3pkioSKJIKlmqWa5aLlogar5aLlosWaRIpkioWShIqFkmSKhZKFkuWapZqlkuWi5aLlmgarBqMmqwarhZKlmqWSpZLFmqWSRIpkiiSCRIJEgkSKA3pEgqWSRIqlmuWiZIqlmoWSRIKFkqWSZIqlmoWSZIpEimSKhZJkimSKpZKlkuWi5qLlosWahZLFmgarBqMmq8WaxZrFmsWapZpEgoSKhZKlkqWS5qKFkmSKZIpkisWaxZrFmsWahZKFkoSKpZJEgoWSRILjcSSCJHoDekSCZIpkioSKZIpEgoWShZLmooWSxZoGo+ai5aLFmsWaRIKlksWaxZrFmsWapZKlkoWSpZLFmuWiJqsGo6Wa5qLmoqWSZIqFkqWahZKEimSKZIokemSKRIKFkiSCZIrFmoWSpZIkgsWaZIrlouWixZrFmmSKZIpEgoWSpZKlksWapZLmouaiBqPmouaiJqsGoyarJqvlogajpZKFksWahYqlkoWSpZpkikSCpZLFmuaipZLFmsWahYqFkqWSZIoEegN6ZIpkioWKhZJkiiSCZIokgoWKZIpkigR6hIqEiiSCJIKEioWSBqOFkgaj5qLmouaiZIomq+WiBqvFmuaixZqlkoWSZIpkioWSBqPFmuWixZqFkqWSxZpkisWaxZpkioWSpZqlkoWSZIoDeiR6JHpEgkSKA3pkiqWahZKlmqWaxZoGo8Wa5qKlkmSKhZJEioWSRILFmsWa5aLFmoWShZLFmuWaxZpGs2e7BqOFkoWShZLFmsWahYokgmSKRIJEgkSCZIpEgmSKpZKFkqWaxZqFioSKhZKEioWSRIKlkoWShIpkiiR6ZIpkimSKRIKFkqWShYrmoqWa5qLmoqWS5qImqwar5qLFmuaiZIqlkqWShZKFkoWS5aLFmoWShIqFksWapZLFmuaixZrFmsWapZJkikSCJILjcUSCRILDcUSKZIoDekSCZIokemSKRIKFkuWihZJGs8WaBqvmogajpZIkgsWaxZrlouaixZqlksWapZLFmuWi5qIGo8WaJrPFmsWaxZpkiqWapZKlkqWSZIokggN6RIIDemSKhYqFkqWShZKFkmSKZIqlkqWSpZrloqWSxZqFikSKRIKFkqWSpZLloqWS5aLlooWS5aLlogajBqMmq+aiBquFkmSKhZJkioWKhZJkimSKhZKFkuaipZKFkqWShZJkioSKhZJkioSKhZJkikSCRIKFkkSCZIpkioWSZIpEgoSKJHqFkoWSpZqlmmSKBqPlouWiJqvlouWi5aKlmuWa5qLloqWa5ZoGo4WShZIkgqWSxZrlouWiBqPmooWSpZoGo8WapZKlkqWapZqFkqWSZIpEgkSCA3okgmSKRIJkioWSRIKFkkSCxZrmogaj5aKEiuai5qKlkoWSRIqFkqWSxZqFkqWahZLFmuaixZrFmkazJrMGq+WipZKFkoWSxZqlkkSCRIJEikSCJHqEikSChZKlmoWSxZqFkqWShZJEgoSKRIqlkqWahYpEgkSCZIqFkkSChIpEioWSxZrFmiar5aLmogarxZoGowarJqvmosWaxZrFmqWahZKFkmSKZIpkiuaipZKlkoWSpZpkiqWaxZrmoqWahZKFkgN6JHpEgiSCJIIkgkSCRIJkioWSRILjcWSKpZqlmuWihZLFmsWapZIGq+Wi5aKlmoWSpZLmosWaxZrloqWSpZpkisWahYoGq8WaxZomq8WaxZqlmoWShIqlkqWS5aJEgsNpA3oDeiSChZJkikSChZJkiqWaZIqEioWSxZrlosWaxZpkiiSCA3qEioWSxZqlkqWaxZrlosWaxZqFkuWixZrmoiarBqvFmqWahZKlmqWShZKFkmSKZIqlkoWKxZrloqWahZKFkmSKRIJEgkSCJIIDeiSCZIqFkmSKZIpkiiR6ZIpEgoWSRIqFkoSKhIqlkqWS5aLFmqWS5qLloqWSxZoGo+WiBqOlkuai5qKlkqWahZJEgoWSZIqFksWaBqPmoqWSxZrFmsWaxZqlmsWahZKlmmSKpZJkikSCRIIDesNxZIoDemSKJIJEgkSKpZrFmqWSxZrlosWaZIrmoqWShZKEioWSRILlokSKxZpkisWa5aLFmuWiJqtHswar5aKlkqWShZKFkqWaJIKFimSKJIJkikSCZIqEioWSxZrloiSChZKlmkSChZKFkoWShIpkimSKJIJEgmSKRIJkiqWShYrFmsWa5qIGq6WS5aKlmgarBqMmqwajBqsGo6WSpZKFkoWShZKFksWapZLlooSKpZqFkqWSpZrlmoWSpZKFkqWSRIJkikSCA3pEggN6ZIqFkiR6ZIpEgoSKRIKEiqWaxZqFkuai5qIGo+WihYqFkoWSxZqlmoWSxZoGo8WaxZpkiqWSpZKFkiarBqPmogarBqPlouWiZIqlkuWipZKFkmSK43EkgkSCRIpkioWShZLFmoWShZJkiqWSZIqlmsWa5ZrFmmSKhYpEgmSKhZJkisWaxZrFmsWaxZrmouaiBqPFmuaiBqsmqyarhIqlkuWihZKFkqWSpZJkisWapZLFmsWapZJkimSKZIpEimSKZIpkimSKRIJEgkSCJHpEgmSKZIpkikSCJIJkioWSxZrFmgajBqMGowajxZomq8WaBqPFmkSK5qIGq8WaxZrFmuaipZqlkkSChIqlksWaxZrmouWixZrFmqWSxZrFmuaipZKlmqWSZIqFkqWSRIokeiR6JHokgmSKhZJkimSKhZKlkqWSpZKlmoWS5qIGo8Wa5aLloiR6ZIokgoWSpZLlooWShZLFmuWi5qIGo6WaJqvlosWaxZqFkoSKpZKFkoSKZIpkimSKA3qEioSKZIqFksWapZJkimSKRILFmoWSZIqFkmSKZIpkikSCZIqFioWSJHqlmuWi5aIGo4WSBqPmosWaJqvlome7JqsGq8WapZJEgqWapZKlkqWSpZKFksWahIpEgoSKhZKlmsWapZLFmqWSpZJEgiSCRIIkekSC43FEgoWSJIIkgiSCRIpkiiSCxZqlmgaj5aJkiuWi5qLlmsWaZIqlkoWSRILlogaj5aKlkqWaZIqlkoWKxZoGo+WixZrmosWapZKlkoSKxZqFkoWSZIqjaSSCJIJEgmSKZIqFkmSKhIqlksWapZKEiqWaxZoGq+aihZKFkkSCpZJkioWS5ZqFkuWi5aKFksWa5aLmoqWapZrFmkezBqNkioWShZJkimSKZIpkikSKpZKlmmSKxZpEgqWSZIpEgoWSRIKFkoWSZIpkikSChZJkimSKA3pkimSKZIpEgmSK5qLmouaiBqsGqwar5qLFmuai5qLFmoWSBqPFmoWS5qLmogajpZrFmqWShIqlkkSCxZrFmsWa5qLFmoWShZLlooWSxZrFmsWahZLlooWKpZJkiiSCA3okekSCZIpkioWSZIpEgiSCpZKFkuWaxZqFkuWi5qIGo8WaZIqFkmSKpZrFmsWahZKlkqWaBqvmogarBqsmqwarJqulksWaZIqlmoWSJIJkikSCRIJEgkSChZJkiqWSpZJkimSKRIKFkoSKxZqlkqWSZIqEikSCRIJkikSCZIpkiqWS5aLmouaiBqPlosWaJqvmogarBqMGq+WiBqOlmoWKpZKFkkSChZLFmmSKpZKlmmSKhZKlmqWSxZrFmmSKhZKFkoSKZIpEggN6JILjcUSKRIJkimSKZIpEgoSKhZLFmoWS5aLmoiarBqPFmuWixZpEgqWSxZoGq+ai5aLFmsWahZKFkqWSpZImqwarpZIGowaj5qLmoqWSpZqlkmSKxZpEguNxRILjcQN6ZIpkimSKhIqlkuaiRIJkioWSxZrFmsWaxZpEgkSCBHpEgoWSZIqlkmSKpZqFkmSK5aLmouWiBqMGqwarRrMmq8WapZKEikSChZJkikSCRIKlkmSKhZJEggajRIJEgmSKZIpkimSKhZKFkkSKhYpEgoWSZIpkimSKRIIkemSKhZKlmgajBqMGowajxZrmosWaxZoGo+WiJqvFmgaj5qLlouaixZrmooWSZIqlkqWShZLFmsWaxZrFmqWa5aKlmuaixZrFmsWapZpEgqWShZJkikSCZIpEggN6JIJkikSCZIrjcYSKRIKFksWapZKFkqWSxZrmosWaxZqlkqWSRIqlkoSKpZKFkoWSpZLloqWaBqsGq+WiRrPlomSKpZKlkmSKhZKFkqWSRIIkgkSKA3pEgmSKhZLFmmSKZIpkiqWahIqlkoWSZIpkimSKJIJkikSCZIqFkqWahZLmogaj5qLmouai5qIGoyarJqsmqwarxZrFmsWapZKlkmSKRIJkiuaihZIGo6WSZIpkimSKxZrlosWahZLFmqWaZIpkikSC43EkgkSCRIKFkkSCZIpkimSKhZKlksWapZrFmuWi5qLFmqWSxZrFmmSKxZrFmuWi5aKlmgajhZJkiqWahZKlmgajBqulmiarJqvFmsWapZpkiqWSxZpEgiSCJHoDegN6ZIpkimSKhZKFisWaxZokgoWSZIrFmsWapZKlkqWSZIpEgmSKZIqFkuaihZLFmsWapZLFmgar5qLFmsWa5aImqwajxZqFiqWSZIpkimSKRIJkimSKRIKEiqWS5aLFmoSKZIrDaWSKZIpkimSKJHqEimSKZIpEgiSCpZJEgiR6JIKlmuWiJqsmqwajBqPmogajBqPmouaipZIGo8WahZIGq+Wi5aLFmqWaZIpkioWSRIKFkqWaxZrFmsWa5ZqlmsWa5qKFkqWSxZrlomSKxZqlkkSCJIJEgkSC43FEgmSKhIqFkuNxZIpkiqWSpZKFksWahZLFmqWaxZrmoiSCpZJEgqWSZIqFkmSKxZrFmuaixZrFmiarJqtHsyaz5aLFmmSKpZJkisWapZJkikSChIpEgiR6ZIqFkuWipZKlmoWSZIpkimSKpZJkiqWShIpkikSCZIpEgoWSxZrFmgar5qLmouWi5qIGq+aiRrPmouaixZrlosWaRIKlkqWShZKEiqWShZKFkqWSxZpkioWShZLFmoWSxZrFmsWahYqEioWSZIrjcUSCRIJEgmSKA3pEgkSCRIKFkoSKxZqFisWaxZoGq+WiZIrFmqWa5aKlmqWapZrFmqWShZKlkuWiZIqlmqWS5aImq8Wa5aLFmsWaxZrFmoWSpZLFmoWSZIpEgkSCJHpEgqWSZIqEioWSpZqlmiSChZJEisWahZLFmoWSZIqFkmSKpZqlkqWShZLFmuaipZrmouai5aLFmuWi5aIGqwarJqvlooWShZKFkqWahZKFkmSKZIpkimSKZIqlmsWaZIpkikSCBHpkimSKRIqFkmSKZIpEgmSKZIpEimSKhZKFkqWSxZrmouaipZKlksWa5aKlmgaj5ZqlmsWaxZoGo8WaxZqlmuWiZIpEgmSKhIqlkoWSxZoGo+aipZrFmsWaxZrlooWSxZoGo6WSxZrFmmSKJIJkigN6A3okeiR6ZIpEgmSKJIIkgmSKhIqFkqWSxZpkiuaiBqvlosWahZJkioWSpZKlmmSKpZqlkqWaxZrmosWaBqsms0azBqsGq4WShZKlkmSKpZqlkoSKZIpEgkSKRIJEgmSKpZLFmsWahZJkikSCZIqlksWaZIpkigN6ZIpkimSKxZrFmuWixZrlouai5aIGq+ai5aImswar5aLlosWapZrFmoWSZIqlmqWSpZJEisWaxZqlkmSKpZqFkuWaxZrFmoWSpZKlmoSKRIJEggN6ZIokgmSKhZJEikSCZIpEgmSKhZLloqWa5qLlogarpZqlmsWaxZqlksWapZLFmuaihZLFmmSKhZKlkoWSpZLFmgajBqvFmgarpZKlmqWSpZKFkoWSpZJkimSKA3oDeiSCZIpEgiSCxZokgqWShIqlkmSKxZqlmsWapZJkimSKhIqFkmSKpZKFksWaxZrFmsWa5aLlooWSBqMGowarRrMmq2SKpZKFkmSKhZJkioWShZKFkoSKhZJEgqWa5qKFkmSKhIqFkuNxJHpEgmSKhZJEgoWSJIJkimSKJHpkimSKhZLFmuWi5aLlouWi5aIGowarBqPloqWSBqMGqwajxZrlogajpZKFkoWSZIpkiqWaxZrlogajpZrloqWSZIoGo8WahZKlmoWSxZqlkqWShIqEiiSCJILDaUSCZIokgmSKZIpkimSKA3qFkqWSxZrlouWiBqulksWaRIKlmkSChZJEgsWaxZqFksWaxZrFmuWixZoGqwajRrNGsyarhZKlkoWSpZKlmsWahIpkikSC43FEgiSChZKlmkSKxZpEimSKJIJkikSCZIqFkoSKJIJEgkSCpZKFkqWapZLFmsWa5aIGowajBqsGoyar5aLFmsWaxZpkiqWSpZJkioWSxZrFmqWSxZqlkoWShIrFmoWSpZqlmqWShZKlkqWahIqFkiSC43EkgkSChZJEgkSCZIpEgkSCZIrFmuWipZLFmqWa5qIGo4WS5qLFmqWa5qJligar5qLFmqWSpZKFkqWSpZqlkuWaJqsGo+aiJqvFmuWipZKlkmSKpZJkiiSCpZIkgiSCRIJEgoWShZJkisWapZJkiqWShZKlmqWS5aKlmmSKRIJEgoWShZKlksWapZrlouaixZoGo4WSxZrFmuaiJqsmqwajpZKFkoWSJIKFkmSKZIqFkqWSRIJkikSCpZrFmoWShZJkimSKhIpkikSCRIJkimSKpZJEgkSChZKFkkSCRIKlkoWSxZrFmsWaxZrmouaixZrFmuaihZLlouaiBqvFmgajxZrFmoWSpZJkimSKhZKlmuWipZrFmqWSpZqFksWahZKFksWapZKlmsWapZpEggN6RIIkguNxJIJEgkSCZIpEgoWSZIpEgmSKBHrloqWa5qLmouaixZqlkmSKpZKFkqWa5aLFmsWapZrFmuaipZIGoyar5qJGswarBqNkiqWSpZLlmqWaxZpkimSKZIokgkSCZIpEgmSKpZKFkqWapZpEikSChZKlkoWSZIqFkkSCJHpEgkSKpZKlmuai5aIGo+Wi5qIGoyar5qLmosWaxZrFmqWahYqlkoSKpZLFmmSKxZqlmqWahYqlkqWapZLlouWipZrlosWahZIkgmSKZIokekSCw3FkikSCZIpkikSCZIpkiqWS5qLloiarpZrlouWipZrFmmSKhZLFmuaixZrFmuaipZKFkoWShZLFmoWSJqsGowarBqvFmsWa5aLFmqWSZIqFkqWShZKlkmSK43EDekSCRIJEggR6ZIoDeqWSZIqFkmSK5qLFmqWSZIpkimSKhZKFkqWapZLlouWiBqPlosWaxZrlouai5qIGqyar5qLmosWaZIrFmoSKZIpEgqWSZIokgmSKhIrlosWapZKFkkSCRIKlkmSKhIpkimSKZIpkiiSChZJEgoWSRIJEgmSKxZoGqwarBqMGoyaz5qIGo8WaBqOlkgarBqvlosWaxZrFmqWahZKFkoWSJILFmsWa5qKlkuai5ZrFmoWSpZrlomSKpZKlmuWihZKFkmSKA3IkeiSCo2lEgoSKZIokgoWSRIKFkkSCpZpEiqWSBqPmoqWSpZqlkqWShZKlmmSKxZrFmsWahZKlmuWiBqPlogarJrNGs0azBqvlosWahZLFmqWSpZKlmmSKhZIkgkSCRIpEgkSCZIqlmsWapZJkioWS43GlksWaxZqlkoWSZIqFkmSKZIqEimSKxZoGo8Wa5aIGo+aiBqsmq+ai5aLFmuWihZJkioWSxZqlksWahYqlmsWa5aKEioSKhZKlmuWixZqEioWSpZKFkoWSRIIkgiR6RIIDemSKRIKFkmSKRIpEgmSKxZoGo+ai5aIGo+aixZrFmsWaxZqFkqWSxZrloqWS5qKFkoWSZIrFmsWaBqPmogajxZrFmgaj5qIGq6WSpZpEgqWS5qLFmqWSZIokekSCRIJkioWSpZKFkoWSpZKFkqWShIrloqWaxZpkioWSZIpkimSKZIpkisWa5qLFmuaiBquFkgaj5qLlokazRrPlomSKhZKlkkSCpZJkimSKZIqFkmSKpZrlosWaxZpkiqWSxZpkimSKRIKFkmSKJIJkioWSBHpkimSKhYpEgmSKZIrFmsWaxZoGowaj5qLFmuWipZrFmsWi5aIGo+Wi5aLmosWahZJEimSKpZJEgqWS5qIGo8WaxZoGo8Wa5ZrFmsWapZrFmsWapZqFkqWShIokgiSCJHrjcUSCRIJkimSKZIpkioWSRIKFkiR65aLFmsWaxZoGo6WSZIpEgqWSRILFmkSChZLFmmSKBqPmouWi5qKlmiarJrPlooWSpZKFkmSKpZqEioWShZJEgmSKBHpkikSCRIKlmqWShZLFmmSKhIpkioWShZKFkoWShIqFkmSKRIKEimSKpZKlksWaBqPmoqWaBqsmqyarJqvmouai5aJEiqWShZJkiqWSpZJkisWaxZqlkqWahIpkioWSxZrFmmSKxZrFmqWSZIokguNxJHpEgiSCZIpkimSKZIokgmSKhZLFmsWa5qLlouai5qKFkqWa5aLloqWapZLFmqWaxZqlksWahYqFkuWiZIrmouWiJqvlosWa5aKlksWahZKlkqWaxZqlkqWShZKFkiR6JIIkgkSCZIqEiiSCxZpEgoWSJIKEimSKpZJEgqWaRIpkimSKhIqlkqWSpZrlouaixZrmouWi5qLFmuaiRrMGo8WaxZqlkoWShZKFkoWSZIpEgoSKhYqFkqWaxZqFksWaZIqFimSKhZJkioSKpZIkgoWSZIpEgkSCZIpEgmSKZIqFksWaxZrFmgarBqsmswarJqvlosWaZIrmogajxZrmouWixZqFkoWShZJkiqWSxZrFmsWaxZqlmuWipZKlmsWapZqlmoWSpZJkisWaZIpkimSKJIIkegR6JIKFkmSKZIqFkkSCZIokgoWSJILFmsWaxZrFmuaixZpkioSKhZJkisWaZIqlkqWaxZoGq+Wi5aImqwarZ7vmouWihZLFmqWSxZqlksWaJIJkimSKZIqEiiR6RIKFkoWSxZrFmoWSZIrlooSKRIKEisWapZqFkmSKA3pEgkSChZIkgoWSpZImq+ai5qKFkgarJqsGqwarxZrFmsWapZpkikSCZIqlmiSCxZqlkoWSpZKlkoWSxZrFmgajZIqlmkSCZIpkikSCA3pkiiR6A3pEikSCZIpkikSChZKFkqWa5aLFmsWa5qIGo2SKhZJEiqWSpZLFmsWaxZrFmmSKhIqEisWahZLmogajxZoGo8WaBqPFmsWaxZqlkiSCpZKlkoWKRIKFkkSCA3rjcWSKRIJkikSCA3qFkqWShIqlmqWapZLFmsWapZrFmoWSRIJEgoWShZLFmuai5aJkigajBqOFkuWi5aLmokaz5qJkiqWShZJEgoWSJIKFkgN6RIqFkqWS5qKlmoWKpZKFkmSKhIpkimSKhIpEgkSCZIpkikSCZIqFimSKRIJkioWSxZrlouWixZrFmgar5aImq+Wi5qLlogaj5aIGo+WixZqlkoWShZJkigN6pZLFmuai5qLFmsWaxZrlosWaxZqFksWa5qKlksWahZKlkmSKA3oDegN6JHpkimSKhYpEgmSKhZKEikSCZIpkioWSxZrmouaixZqlkmSKZIqlmsWaxZqlksWaxZrFmuWi5aIGqyarpZJnswajBqOlkqWSRIKlksWapZJEgmSKZIrjcUSCZIpkioWSpZrFmqWapZJEgoWSA3qlkqWahZJkimSKhZLjcWSKJIJEgoSKpZKlmgajxZrmouWixZrmoiarBqPFmgaj5aKlkmSKhZKFkqWahZLFmqWSpZJEiqWSZIrFmqWapZpEgsWapZJkiiR6RILjcSR6A3oDemSKhYpEiiSCRIKEimSKpZLmouWiBqPFmgajhYrFmoWSxZqlkqWaxZrFmsWahZJkioWSpZqlkgajBqPlogajBquFkgajpZrFmmSKpZqlkoWShIqlmkSCJIIDeiSCJHoDekSChIpEgoSKxZpkioWSpZqFkoWSpZLFmsWaZIqFkmSKpZIkgsWaA3rloqWS5qLFmgar5qLmogajJqsGo+WapZqEioWSpZKlkoWKZIpEgqWS5aKlkqWSpZKEimSKhZKEimSKJIJkikSCJIJkimSKhIpEgoSKRIJEgiR6hZLmouai5qLFmsWaRrMGq+ai5qLlosWaBqMGo+WixZoGq+aiZIqEimSKZIqlkuaiJqvmogarRILFmsWahZKlkuWipZqlkiSChYpEgiR6JHokggN643EkgkSCJHqEimSKJIKFkqWSpZKlkiSCpZIGowarBqPFmuaiZIpkikSCxZoGo6WaZIqlkqWaxZrmoqWSBqsmq0azJqvloqWa5aKlkqWShZKFkmSKRIJkikSCRIJEgkSCpZLFmqWSxZqFkoWSZIqFkoSKxZqFkoWShIpkiuNxZIpEgoSKZIqlkqWSBqPFmsWaBqMGqwarZ7MGq8WaBqOFkqWShYpEgqWSpZJkiqWSxZqlmsWapZJkisWapZqlmmSKpZKlkoWSZIpEgsNxRIJEgmSKZIpEikSCRIJEioWShZLFmuai5aLlosWaJqvFmuWi5aLloqWSxZrFmgajxZqEioWSpZKFkqWS5qLFmuaiBqulkuaipZrFmoWSxZqlksWapZqEikSCZIpEggN6RIJkimSKZIpEgoWKpZJEgsWahZKFkoWSpZLFmmSKpZJEioWS43FEgqWShZKlmqWSxZrFmqWa5aKlkuaixZrmoiazBqPFmqWSpZpkiqWahZKlkgN6hIrFmmSKxZrFmqWSpZKlkiSCpZJkimSKhIoDeoWSRIJkimSKhIpEgkSCRIKFkuWi5qLmoiarJqvmouai5aLFmsWaxZrFmgar5aLmosWahZKFkkSKhIqlksWaxZrFmsWaxZqlmqWS5aLFmqWS5aKlmoSKpZqlkkSCJHoDeuNx43FEgmSKJIJEgoWSBHpEgmSKZIqFkqWSpZLlmuWaxZrlouaipZokeoWShYqlkmSK5qLFmoWSxZrFmuaixZrlouaixZoGqwajhZKlksWahZJkisWaZIqFimSKRIJkikSCJIKlmoWSxZrmokSChZJkimSKhZKlkqWShZJkimSKRIKEikSKhZJEgoSKhZIGowar5qKFkgarBqvFmiarBqPFmsWahZKlkmSKZIqlkoWS5aLFmqWSpZKFkqWSpZrlosWapZLFmmSKhZJkikSCw3EkgiSCZIpkimSKRIJEgmSKZIpkiqWSBqvFmuaihZLlouWixZrlosWapZKFksWa5qKlmqWaZIqFkoWSpZLlmuaixZoGqwaj5aLFmqWahYqlksWaZIqFkmSKJILDaSR6ZIpkimSKhZJkioWSZIqFkqWSxZpEgoWShZLFmsWa5qKlkmSKZIrjcWSKpZKlkoWSpZKlkuaiBqMmq6WSxZrFmuaiJqvFmuWihYqFksWapZKFkmSKhIpkiqWS5aJkiuWixZqlmoWSZIpkikSKZIqEikSCZIoDekSCZIqEimSKZIpEgoWSpZLmouai5qLmouWiBqMGo8Wa5qLlouaiBqPFmgarxZrFmqWShZJkikSCxZrFmoWSxZrmoqWSxZrFmoWSpZIGo6WahZJkioWSZIokggNy43EkgmSKJIJkioWSJIKFkmSKZIpEgoWSZIrloqWSZIrFmuaihZKlkmSKhIokesWa5aKlkqWSZIqlksWa5qLmoqWaJqtGswajJqvFmqWShZKEioWShZJkikSCRILjcUSChZJEgmSKZIqlkqWaRIKFkmSKZIqFimSKxZqFkqWSZIpkioSKJIJkimSKhZLmogarBqsGqwaj5qIGqwajBqsGq8Wa5aJEgoWShIqFiqWShZIGo6WSpZKlkqWSpZLFmsWahIrFmoSKhYpEgiSCZIpEgiSCRIJEgoWSRIJkikSCJHpEgmSKxZrmouWi5qIGo+ai5qKlksWaRIqFksWapZKlmsWapZKFkoWSxZqEigaj5qIGoyarBqvlosWapZqEimSKpZrFmsWahIpkiiSCJHpEgkSChYqFkkSCpZKFkqWSpZKEimSKxZpEgqWSxZrmoqWSZIqFkuNxhZJkioWSpZKlksWa5aLFmuaixZqlkuWi5aIGqyarBqOlkoWSRIKlkoWSpZJkikSKZIqlkqWSpZKlksWaxZqlkqWShZIkgoWShIqFkmSKZIpkikSCZIpkioWSpZLFmuai5qLFmsWaBqOlkgajxZrFmuai5qIGo8WapZrFmsWapZJEioWSJIKlksWaBqPmosWaZIqlmqWSRIKlksWaxZqlmqWSA3pEggN6RIJEgkSCJIJkioWS43FkimSKZIqlmqWSZIrFmqWaZIomq+WixZqlkqWShZKlkkSCZIqFkuWipZIkgqWShZLlmuai5qKlmiar5qImqyarpZLFmoWShZKlmqWSxZpkikSCRIIkeiR6hZKFkkSCxZqlksWaZIpkioWSZIqFkmSKpZJkikSKZIpEgmSKZIqFkuWiBqMGq+WiBqOlmgar5qImqyar5qLlokSKhZJkimSKpZKFksWapZKlkoSKxZrFmsWa5aKlkqWaxZqFkoSKhZIDekSCJIJkiqWShIpkikSCRIKEimSKhZLFmuWi5qLmooWS5aLmouai5aJkisWaxZrmouaixZqlkqWaZIqlksWa5aLFmuWi5qLlooWSBqPFmqWS5aKFkoWShZJkiuNxJIIDeiR6RIJkioWShIpkikSCxZqlkkSCZIqFkqWS5qKlmsWapZKFkqWSZIpkiiSCxZqlkqWSxZrFmgajBqsGq8WaBqvFmuWiRrMGo8WaxZqFkoWSpZKlmsWaZIpEioWSpZKlmsWahZLFmsWaxZrFmkSCZIqFkkSChIpkiiR6ZIpkimSKRIKFksWa5qLmoqWSpZLFmqWaxZrlogar5qLlouWi5qLFmqWa5qLFmmSKZIpkiqWSxZrmosWa5qKFkqWS5qLloqWSpZLmooWS5aIEekSCZIoDeiR6RIKFioSKZIpkikSChYqEioWSpZLFmsWaZIrlouaixZrlooWSZIqFkoWShZLFmkSCxZqFkkSCxZqlksWaBqPFmqWa5qJHswar5aLmoqWaxZqFksWapZJkimSKZIoDemSKJIKlkqWaxZrFmsWapZKFkiSCZIqlkoWShZJkikSCZIpkiiR6hIqEimSKpZLmouai5qLlomSK5qIGqyarBqvFmuWipZqFkqWSZIqFkqWaxZqlmsWahZKlmqWSpZrlomSKhZKlkoSKZIokgiSCRIJkimSKRIJEgmSKZIpEgoWSZIrFmgajpZLmouWi5qIGo8WaxZrmomSKxZrFmsWaxZrmosWahZKFkoWSpZJkiuai5qLmogajBqPmoqWSxZpkioWSxZqlkoSKJHokeiSCRIIkgmSKZIqFkqWaRILFmoWShIqFkkSCpZoGo8WaxZpEgqWShZJEgqWaRIKlkmSKxZqlkkSKBqPFmsWaxZrFmuaiJqsms8WaBqPFmmSKRIKFkqWSZIqEioWShYqFiiSCpZLmosWaxZqlmqWShZJkimSKJIJkimSKRIJkikSKZIpkikSCxZrFmsWapZqlmgarxZrFmuWiBqvmomSK5qLFmsWaBqvmouWihIqFkoWSRIKlksWaxZrmosWaxZrmosWahZKFkoWSRIqFkiSCRIIDeiR6JIJkimSKhZJEgmSKRIKFkoWSxZrFmuWipZoGo8Wa5qLlouaiZIqFkqWSRIKlkqWS5ZqlksWaxZrlmsWaxZrloqWShZIGq2e7R7MGq+aipZLFmmSKhZKFkmSKhZJkiiSCZIpkioSKZIqFkqWSpZpkiqWSJHpkimSKpZKFkmSKZIoDeiR6ZIpkioSKpZKlksWaBquFkuaiBqsGoyarJqsGqyarBqPFmqWSxZpEgoWSxZpkiqWSpZpkikSKZIrFmqWSZIqFkqWSZIqEiiSCRIIkggN6hZJkikSCRIIkemSKZIrFmmSKxZoGqwarBqPFmuaiBqPFmsWapZrFmsWaxZrFmoWSpZJkioWShZLFmoWS5Zoms+ai5aIGq6WSpZrFmoWKpZKFkoWSZIpkisNpRIIkgmSKhZJkioWShZJkimSKpZqFkoWSZIrFmuaixZqEikSChZLjcYWSRIKFkoWSRILmosWaxZrFmuWixZqlmsWa5aIGqwarRrMGowajhIqFkoWShZKlkoWSZIpkioSKZIoDesWapZLFmsWapZJkioSKZIqEioSKRIqEioWSRIJEgkSCZIrFmuWi5aLlouWi5qKlmgaj5qLFmsWaBqPmoqWa5qLlouWipZKlkkSCZIqEioWSxZoGq8Wa5aKFkqWa5qKFkuWahZKFkoWKZIokgiSCA3pEgiSCJIKlkkSCRIJkioWSpZKFkqWSpZoGo+WipZrlouWiZIqlkmSKZIqlkqWSxZrFmsWahZLFmuWipZrFmgajxZoGoyarxZpnu+aixZrFmqWapZIkgqWSpZpkimSKJIJEgkSChIqlksWa5aLFmkSCxZpEgqWSpZKlkoWSZIqEimSKhZJEgkSChZKlksWaxZrmouWi5aLmouaiBqvmogarBqOlkqWSZIqlkmSKZIqlkqWS5aLFmmSKpZLFmsWa5aKlmqWahIrFmmSKRIIDeiSCJIJkioSKRIJEgmSKZIqEiqWapZLmouWixZrFmgarZIrFmoWSxZqlksWaxZrFmuWi5aKlkoWSRILFmsWahZLFmsWa5qImq+aixZrFmuWipZqFkqWSZIpkiqWSJIIkekSCRIIkgoWSJIKFkoWKxZqFkoWShZJkiuaipZLlmqWaZIpkigN6hIpkiuWahIqlkqWapZLFmgaj5aKlmqWa5aLlouWiR7Mmq+ai5aKlkqWShZKFkoWSJIKlkmSKZIpkiiSCpZKlmsWapZLFmoWSpZIkgoWS43FkikSKhZJEgiR6ZIqFksWaxZrFmsWaxZoGowaj5qLFmuWixZrFmuai5qLlosWaBqPloqWaZIpkimSKhZLFmuWihZLmoqWSxZrmouWapZqFkoWSZIqlkmSKJHoDeuNxA3pEgmSKhZJEikSChZKFkoWShZLlosWa5qLFmsWapZKFkoWSpZpkiqWahZLFmqWSpZKFkqWSpZrFmsWa5aLFmgarJqsmswajRrOlksWapZKlkmSKhZJkimSKpZKEimSKRIJEgoWShZJkiqWaZIqFkmSKhZJkiqWSZIpkimSKZIqFkmSKZIqEioWSxZqFkuWiBqPFmqWSpZrmouaiJqsmq8Wa5aLmoqWSZIqFkqWShZKEiqWapZKFkoWSpZKlmsWahZKlkqWSRIIkggR6A3rjcYWShZJkikSCRIJkioWSxZrmosWaBqPlosWaxZrlosWaxZrFmqWahZLFmsWaxZqlmoWKpZKFkqWS5qLFmuWiBqMGq+ai5qLFmgajhZKlmqWaxZqlmoWSZIpkiiR6A3pEgiSCZIoDeoWKpZJkimSKRIKEikSC5aLmoqWSxZpkiqWSA3pEgoWSpZLFmmSK5aKFkuai5aIGo+WixZoGowar5aIGq0azJqsms8WapZKlkmSKhZKFkoWShIpkikSChZKFkoSKxZrFmqWahIqEiiSCZIpkikSCZIpkioWSZIpkioWSpZLmouaiBqsGqwajJqsGq+Wi5qLFmuWixZrloqWa5qKlkuWipZKEimSKZIqFkqWaBquFkuWixZqlksWapZpkisWaxZqFksWapZKEimSKw2kDeoSKZIpkiiSCZIpkimSKpZqlkqWSpZqlmsWaxZrFmoWShZKlkqWSxZpEgsWahZLFmoWSpZKlksWaxZrFmuaiJqvFoiarBqMmq6WSxZqlmqWSxZqFkoWSZIpEgkSKZIpkikSCRIqlkoWSxZpkiqWShZKlkqWSpZKlkoWKZIpkimSKRIJkimSKhZKlmsWaBqvmouWixZrFmgarBqsGqwarJrPFmqWahZKlkoWSRIKlksWa5aKlkoWShZKlkqWa5aLFmqWSpZKFkoSKJHpEgiR6ZIpkimSKZIpkiqWSxZrFmuaipZoGq8WaBqPmoqWSpZKlmqWShZLlosWapZLFmqWSxZqFksWaBqPloiarBqPmouaiJqvmouai5qLFmoWSxZrFmmSKZIpkigN6JHokgiR6JIJkikSCxZqlmoWSxZokeqWaZIrFmuaixZqlmiR6RIIkekSKhZKlmqWaZIrFmsWaxZoGqwaj5aKlmgar5qIGq0azRrPmouWixZqFkoWSxZpkisWaZIqEioSKZIpkimSKhZLFmsWahIqFkmSKZIpkikSCRIJkimSKhIpEgmSKpZrFmuai5qLmouai5aIGo+Wi5qIGowaj5qIGq8WaBqPlouaixZpEioWShZKlkqWa5aLlosWa5qLlmsWaxZrFmoWSxZrFmoWSpZKEiiSCZIrjceNxJHokemSKRIpEgoWKZIqlkqWaxZrFmgajxZrloqWSZIpkimSKhZLFmmSKxZqlksWapZLFmsWa5aLmosWaBqMGo6WaJqsmq+WihZLFmsWaxZqlmoWSZIpkikSCJHpkikSCZIpEgoWShZLlokSCpZJkioSKpZKFksWaZIpEiiR6hZKFkmSKZIqlmqWSpZrlmkSKBqvFmuWi5ZoGoyarBqPFmuaiBqNkioWSxZqEikSCZIqFksWaxZpEgsWapZrFmuWihZKlmmSKRIJEgiR6JHrjcWSKZIpEgoWSRIKEimSKxZrlosWa5qLFmuai5aLFmqWSxZrFmgarxZrFmoWSpZpkiqWS5Zqlkgaj5qKlmsWaJqsGo+WipZKlmsWaRIKFkoWShZKlkoWSJHokeiSCZIpEgoSKRIKFkoWSZIqFkkSCpZJkisWa5aKlksWaJIKFkgN6ZIqFkoSKpZKlkqWaxZrFmuaixZrloqWa5aIGqwajRrNGs+ai5aLloqWSpZKlkoSKhZKEiiR6hYqlkgN6ZIpkiuWixZqFkqWShZLjcWSKRIpkioSKZIpkimSKRIKlkgaj5qLmoiarJqvmogar5aIGo+Wa5aImq8WixZrFmgajxZqlkoWSZIrjcaWapZLlosWa5aLFmsWaxZrFmsWapZKlksWahZKlkqWaRIJkigN6A3pkioSKZIqFkoWShZJEgsWapZLFmqWaxZrmoqWapZpkiqWapZKlksWaZIrFmsWaZIqlmqWSxZrlmuai5qIGowarJqsGqyarxZrFmsWapZKlmqWSpZJEgmSKhZJEgmSKZIokeoSKpZJkiuWipZLFmoWShIpkiqWSpZJEimSK43FkioSKZIqFkoWS5qLmogarpZLFmqWaBqsGqwarBqvmosWa5qLFmqWSpZqFkmSKZIqlkuWipZLFmkSKhZLFmqWSxZrloqWSpZqEikSKJIIkeiSCJIJkimSKhYpEgkSCZIqlmuai5aIGowajxZqlmqWShIqFksWapZKlkqWapZKFkqWSxZqlkuaixZrmosWaxZoGo8WaxZqlmsWahIqFkqWapZJkisWaZIrDcUSCA3pkikSKZIpkimSKpZKlkoWSJIKlkoWSpZLFmuaixZpEioSKw3FEioWSpZKlkqWaxZrFmuWi5aKlkuai5aLlouaiBqsGqyarBqMGq8WaxZrloqWSxZpEgoWShZLFmsWaZIpkikSCpZrFmmSKpZKFkoWShZLjcUSCA3qEikSCZIpkimSKpZLFmsWa5qLmogar5qIGowaj5qIGq+WixZrmouaixZqlmkSChZKFkqWSxZrlosWaxZrloiSCxZqlmsWapZKlkqWapZJEgqWShZKFkkSCA3rDcWSKJIKlkkSCZIqEimSKhYqFkqWa5aLmogarBqPFmqWahIrFmmSKhIqFisWa5aKlksWapZrlosWaxZrmoiarRrMmqyarJqsGo8WapZLFmsWapZKFkmSKhZKFkmSKRIJkigN6ZIqlkqWS5aKFkoWSZIpkimSKZIqFkmSKpZpkimSKhZKFkmSKpZKlkuWiBqvFmgajZIoGq0azJqsmq+Wi5aLFmsWaxZpkimSKRIJkiqWSpZrFmqWSRIKFkqWSxZqlksWapZLFmoSKhZIkguNxRIJkimSKhIpEgmSKJHqlkoWSxZrmosWaxZrlosWapZKlkoWSpZqlmuai5aKlkoWShZLFmoWSBqsGo+aiBqPlouWiBqPlosWapZKlksWapZKlmoWShZJEggN6RIIkeiSCZIqEiiR6pZKlkqWShZJEgoWKRIKlmsWaxZrFmoWSZIrjcWSKxZqFkqWSxZrFmmSKBqvmouaixZrmogajBqMmqyarxZoGq8WaxZqlkqWSpZKFkiR6hZJkiqWSpZJkioWSZIqFioWS5aKlkoWSZIokgoWShIpkikSKRIJEgmSKZIqlksWaxZqlkqWS5aKlmuaixZrlooWS5qLlosWa5aLFmuaiRIKlkoWSpZKlksWaxZrFmsWapZKlmuWihZLFmqWa5qKlkoWShZIkgmSKA3okegN6ZIoDemSKRIJEgoSKZIqlksWapZqlkuWapZrFmgajpZqlkoWSZIqFkmSKxZqlmqWS5aLFmuai5qLmouai5qImq0azJqsGo6WahZKEioWSpZKlmoWSZIpkioSKhIokemSKRIJkioWShZLFmsWahIqEigN6ZIqEiqWSZIqEioSKZIpkimSKZIqlkgaj5aLmogajJqulkgajJqsGqyar5qLFmsWaZIrFmmSKhZKlmqWSZIrlouaipZKFkqWShIqlksWaxZqlkqWShIokgmSKJHpkimSKZIpkioSKZIpEgkSChZLFmsWa5qLFmgarpZqlkqWSpZpkigarBqPFmqWShYqFkqWSZIrmogajJqsGowar5qLFmoWShZKFksWapZKlkqWahZJkigR6A3okgkSCBHqFioWShZLFmkSCpZLFmqWShZJkiuWipZLFmqWapZJEgiR6xZpkiqWahZLlogaj5aLFmgar5qLFmuaiRrMmqyarpZoGowarxZqlmoWShZKFkkSKpZJkioWShZKFkoWSRIJkioWSxZrlosWapZJkikSCpZIDeoWSJHpkimSKRIIkgqWapZqlmqWapZqlmgajBqPmouWi5aIGo+Wi5aLmouWixZpEgqWShIqlmsWaxZrmosWaxZrFmsWapZKFksWahZKFkoWSpZKFkgR6JIIkgsNpJHpEgiSCZIqlkoWSZIokgoWSpZLFmuaixZrmosWapZrFmoSKhIpkiuaiRIKlmqWShZLlosWa5aLFmsWaBqMmq+WiJqsmqwajhZKlmqWShZKlmqWapZIkgoWSRIJEgkSCA3qFkiR6ZIqlkqWaxZpkiqWSJHqFimSKpZKFkoWSZIpkiiSCRIKFkoWKxZoGo8WaxZrmomSKBqNGswarBqPFmsWaxZqEisWahYpkioWSpZKlkqWaxZqFkqWSpZrFmmSKpZKFksWapZKFkiSCRIIkgiSCA3pkimSKJIJEgiR6RIJkiuWixZrmooWSBqvFmuaiBqOlksWaxZqlksWapZqFkoWSxZpkiuai5qLmoiar5qLlogaj5aKFkoSKhIqlmmSKhZKFkmSK43EkeiR6JHpEgoWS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ZXplemV6ZXplemV6ZXplembJZslmyWbJZslmyWbJZslmyWbJZslmyWbJZslmyWbJvfe99733vfe99733vfe99733vfe99733vfe99733vfeBEIEQgRCBEIEQgRCBEIEQgRCBEIEQgRCBEIEQgRCBEAq0CrQKtAq0CrQKtAq0CrQKtAq0CrQKtAq0CrQKtAq0Ofc59zn3Ofc59zn3Ofc59zn3Ofc59zn3Ofc59zn3OfcAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=="}]==]
        local larpData,larpFrames,larpTemplate
        local larpBuilding,larpFailed,larpClosed=false,false,false
        local larpResources={}
        local larpInstances=setmetatable({},{__mode="k"})
        local function larpDecode(s)
            local lut={}
            local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            for i=1,64 do lut[string.byte(alphabet,i)]=i-1 end
            local length=math.floor(#s/4)*3
            if s:sub(-1)=="=" then length=length-1 end
            if s:sub(-2,-2)=="=" then length=length-1 end
            local out=buffer.create(length)
            local j=0
            for i=1,#s,4 do
                local a,b,c,d=string.byte(s,i,i+3)
                local v=(lut[a] or 0)*262144+(lut[b] or 0)*4096+(lut[c] or 0)*64+(lut[d] or 0)
                if j<length then buffer.writeu8(out,j,math.floor(v/65536)%256);j=j+1 end
                if j<length then buffer.writeu8(out,j,math.floor(v/256)%256);j=j+1 end
                if j<length then buffer.writeu8(out,j,v%256);j=j+1 end
            end
            return out
        end
        local function larpRelease()
            larpClosed=true
            if larpTemplate then larpTemplate:Destroy();larpTemplate=nil end
            for _,resource in ipairs(larpResources) do pcall(function() resource:Destroy() end) end
            table.clear(larpResources)
        end
        local function larpReport(err)
            warn("[LUCID LARP 333] Mesh API unavailable: "..tostring(err))
            pcall(function()
                game:GetService("StarterGui"):SetCore("SendNotification",{
                    Title="LUCID • LARP 333",
                    Text="3D-питомец недоступен: проверь разрешение Mesh / Image APIs в игре.",
                    Duration=7
                })
            end)
        end
        local function larpLoad()
            local asset=game:GetService("AssetService")
            -- Fail early if the experience disallows mesh creation.
            local first=asset:CreateEditableMesh()
            assert(first,"EditableMesh memory budget exhausted")
            table.insert(larpResources,first)
            larpData=game:GetService("HttpService"):JSONDecode(larpPacked)
            larpPacked=nil
            larpFrames={}
            for _,name in ipairs({"dance","walk"}) do
                local frames={}
                for i,frame in ipairs(larpData[name]) do
                    frames[i]={}
                    for j,cf in ipairs(frame) do frames[i][j]=CFrame.new(table.unpack(cf)) end
                end
                larpFrames[name]=frames
            end
            local atlas=larpDecode(larpData.atlas)
            local pixels=buffer.create(256*128*4)
            for i=0,256*128-1 do
                local p=buffer.readu16(atlas,i*2)
                local r=math.floor(p/2048)%32
                local g=math.floor(p/32)%64
                local b=p%32
                buffer.writeu32(pixels,i*4,math.floor(r*255/31+.5)+256*math.floor(g*255/63+.5)+65536*math.floor(b*255/31+.5)+4278190080)
            end
            local texture
            local ok,image=pcall(function()
                local im=asset:CreateEditableImage({Size=Vector2.new(256,128)})
                assert(im,"EditableImage memory budget exhausted")
                table.insert(larpResources,im)
                im:WritePixelsBuffer(Vector2.zero,Vector2.new(256,128),pixels)
                return im
            end)
            if ok then texture=image end
            if not texture then
                warn("[LUCID LARP 333] Texture unavailable; using original mesh with baked vertex colors.")
            end
            local cache=Instance.new("Model")
            cache.Name="LucidLarp3DTemplate"
            larpTemplate=cache
            for idx,desc in ipairs(larpData.meshes) do
                assert(not larpClosed,"unloaded")
                local mesh=idx==1 and first or asset:CreateEditableMesh()
                assert(mesh,"EditableMesh memory budget exhausted")
                if idx~=1 then table.insert(larpResources,mesh) end
                local vb,fb=larpDecode(desc.v),larpDecode(desc.f)
                assert(buffer.len(vb)==desc.nv*11 and buffer.len(fb)==desc.nf*6,"invalid mesh payload")
                local vid,nid,uid,cid={},{},{},{}
                local colorIds={}
                for i=1,desc.nv do
                    local p=(i-1)*11
                    local pos=Vector3.new(buffer.readi16(vb,p),buffer.readi16(vb,p+2),buffer.readi16(vb,p+4))/16384
                    local normal=Vector3.new(buffer.readi8(vb,p+6),buffer.readi8(vb,p+7),buffer.readi8(vb,p+8))
                    local u,v=buffer.readu8(vb,p+9),buffer.readu8(vb,p+10)
                    vid[i]=mesh:AddVertex(pos)
                    nid[i]=mesh:AddNormal(normal.Magnitude>.01 and normal.Unit or Vector3.yAxis)
                    if texture then
                        uid[i]=mesh:AddUV(Vector2.new((u+.5)/256,(math.floor(v/2)+.5)/128))
                    else
                        local px=buffer.readu32(pixels,(math.floor(v/2)*256+u)*4)
                        local id=colorIds[px]
                        if not id then
                            id=mesh:AddColor(Color3.fromRGB(px%256,math.floor(px/256)%256,math.floor(px/65536)%256),1)
                            colorIds[px]=id
                        end
                        cid[i]=id
                    end
                    if i%500==0 then task.wait();assert(not larpClosed,"unloaded") end
                end
                for i=1,desc.nf do
                    local p=(i-1)*6
                    local a,b,c=buffer.readu16(fb,p)+1,buffer.readu16(fb,p+2)+1,buffer.readu16(fb,p+4)+1
                    local face=mesh:AddTriangle(vid[a],vid[b],vid[c])
                    mesh:SetFaceNormals(face,{nid[a],nid[b],nid[c]})
                    if texture then mesh:SetFaceUVs(face,{uid[a],uid[b],uid[c]})
                    else mesh:SetFaceColors(face,{cid[a],cid[b],cid[c]}) end
                    if i%500==0 then task.wait();assert(not larpClosed,"unloaded") end
                end
                local part=asset:CreateMeshPartAsync(Content.fromObject(mesh),{
                    CollisionFidelity=Enum.CollisionFidelity.Box,
                    RenderFidelity=Enum.RenderFidelity.Precise
                })
                assert(not larpClosed,"unloaded")
                part.Name="LarpMesh"..idx
                part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.CastShadow=false
                part.Color=Color3.new(1,1,1);part.Material=Enum.Material.SmoothPlastic
                part.Size=Vector3.new(table.unpack(desc.size))
                part.CFrame=CFrame.new(table.unpack(desc.center))
                pcall(function() part.DoubleSided=true end)
                if texture then part.TextureContent=Content.fromObject(texture) end
                part.Parent=cache
            end
            cache.WorldPivot=CFrame.identity
            -- Do not retain the encoded triangles in memory after mesh creation.
            larpData=nil
        end
        local function larpStart(model,scale)
            local state={alive=true,scale=scale,start=time(),parts={},last={}}
            larpInstances[model]=state
            model.Destroying:Connect(function() state.alive=false;larpInstances[model]=nil end)
            task.spawn(function()
                if not larpTemplate and not larpBuilding and not larpFailed and not larpClosed then
                    larpBuilding=true
                    local ok,err=pcall(larpLoad)
                    if not ok then
                        larpFailed=true
                        if larpTemplate then larpTemplate:Destroy();larpTemplate=nil end
                        for _,resource in ipairs(larpResources) do pcall(function() resource:Destroy() end) end
                        table.clear(larpResources)
                        if not larpClosed then larpReport(err) end
                    end
                    larpBuilding=false
                end
                while larpBuilding and state.alive and not larpClosed do task.wait() end
                if not state.alive or not larpTemplate or larpFailed or larpClosed then return end
                local pivot=model:GetPivot()
                for i=1,9 do
                    local template=larpTemplate:FindFirstChild("LarpMesh"..i)
                    if not template then return end
                    local part=template:Clone()
                    part.Size=template.Size*scale
                    part.CFrame=pivot*CFrame.new(template.Position*scale)
                    part.Parent=model
                    state.parts[i]=part
                end
                model.WorldPivot=pivot
                state.ready=true
            end)
        end
        local function larpAnimate(model,stride,phase)
            local state=larpInstances[model]
            if not state or not state.ready or not larpFrames then return end
            local dance=stride<=.12
            local frames=larpFrames[dance and "dance" or "walk"]
            local cycle=dance and ((time()-state.start)%4)/4 or ((phase or 0)%(math.pi*2))/(math.pi*2)
            local index=cycle*(#frames-1)
            local i=math.floor(index)+1
            local a,b=frames[i],frames[math.min(i+1,#frames)]
            local fraction=index%1
            local pivot=model:GetPivot()
            for j,part in ipairs(state.parts) do
                local pose=a[j]:Lerp(b[j],fraction)
                if state.last[j] then pose=state.last[j]:Lerp(pose,.36) end
                state.last[j]=pose
                part.CFrame=pivot*CFrame.new(pose.Position*state.scale)*pose.Rotation
            end
        end
        local function build(style,scale,color,accessory)
            local model=make("Model",nil,{Name="Lucid"..style})
            if style=="LARP 333" and not accessory then
                model.WorldPivot=CFrame.identity
                larpStart(model,scale)
                return model
            end
            local black=Color3.fromRGB(28,26,48)
            local cream=Color3.fromRGB(255,244,218)
            local pink=Color3.fromRGB(255,151,177)
            local gold=Color3.fromRGB(255,194,71)
            local function piece(x,y,z,w,h,d,c,rot,shape,glow)
                local cf=CFrame.new(x*scale,y*scale,z*scale)*CFrame.Angles(0,0,math.rad(rot or 0))
                return make("Part",model,{Name="Detail",Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,
                    CastShadow=false,Size=Vector3.new(w,h,d)*scale,Color=c,CFrame=cf,Shape=shape or Enum.PartType.Block,
                    Material=glow and Enum.Material.Neon or Enum.Material.SmoothPlastic})
            end
            local function disc(y,w,h,c)
                piece(0,y,0,h,w,w,c,90,Enum.PartType.Cylinder)
            end
            if accessory then
                if style=="Crown" then
                    disc(.09,1.14,.18,gold)
                    for i=0,7 do
                        local a=i*math.pi/4
                        local x,z=.49*math.sin(a),.49*math.cos(a)
                        piece(x,.24,z,.135,i%2==0 and .34 or .22,.135,gold)
                        piece(x,i%2==0 and .43 or .36,z,.14,.14,.14,color,0,Enum.PartType.Ball,true)
                    end
                elseif style=="Top Hat" then
                    disc(.045,1.68,.09,black);disc(.46,1.09,.79,black)
                    disc(.23,1.12,.17,color);disc(.86,1.14,.05,black)
                    piece(0,.23,-.565,.17,.17,.04,gold,45)
                else
                    disc(.045,1.68,.09,color);disc(.13,1.24,.14,black)
                    for i=1,7 do disc(.13+i*.11,1.20-i*.14,.12,color) end
                    piece(0,.98,0,.17,.17,.17,cream,0,Enum.PartType.Ball)
                end
            elseif style=="Drum" then
                local wood=Color3.fromRGB(162,85,47)
                local light=Color3.fromRGB(229,161,91)
                disc(.01,.78,.85,wood)
                for _,h in ipairs({-.39,.4}) do disc(h,.84,.075,gold) end
                disc(.446,.77,.036,cream)
                for _,s in ipairs({-1,1}) do
                    piece(.14*s,.09,-.366,.122,.133,.06,cream)
                    piece(.14*s,.09,-.402,.052,.076,.022,black)
                    piece(.444*s,-.035,0,.116,.27,.12,light,-s*16)
                    piece(.52*s,.095,-.08,.054,.394,.055,cream,-s*18)
                    piece(.578*s,.288,-.08,.127,.127,.127,color,0,Enum.PartType.Ball)
                end
                piece(0,-.139,-.394,.206,.047,.03,black)
            elseif style=="Robot" then
                piece(0,.1,0,.86,.61,.64,cream)
                piece(0,.08,-.33,.75,.395,.065,black)
                piece(0,-.371,0,.56,.303,.44,black)
                piece(0,.5,0,.045,.23,.045,black)
                piece(0,.658,0,.167,.167,.167,color,0,Enum.PartType.Ball,true)
                for _,s in ipairs({-1,1}) do
                    piece(.172*s,.076,-.37,.103,.155,.026,color,0,nil,true)
                    piece(.446*s,.075,0,.104,.28,.32,color)
                    piece(.35*s,-.36,0,.125,.23,.21,cream,s*14)
                end
            elseif style=="Sprout" then
                local lime=Color3.fromRGB(154,218,78)
                piece(0,-.056,0,1.04,.93,.97,color,0,Enum.PartType.Ball)
                piece(0,.441,0,.054,.21,.054,lime)
                for _,s in ipairs({-1,1}) do
                    piece(.17*s,-.01,-.464,.066,.145,.05,black)
                    piece(.247*s,-.108,-.419,.097,.048,.052,pink)
                    piece(.128*s,.61,0,.159,.36,.175,lime,-s*53,Enum.PartType.Ball)
                end
                piece(0,-.139,-.478,.118,.038,.045,black)
            else
                local bunny=style=="Bunny"
                local fox=style=="Fox"
                local coat=fox and Color3.fromRGB(246,131,55) or bunny and cream or color
                piece(0,0,0,.84,.69,.69,coat)
                piece(0,-.39,.12,.58,.34,.54,coat)
                piece(0,-.14,-.357,.46,.21,.08,cream)
                piece(0,-.072,-.414,.095,.07,.045,fox and black or pink)
                for _,side in ipairs({-1,1}) do
                    local x=side*.205
                    piece(x,.044,-.358,.116,.16,.046,black)
                    piece(x-.018,.08,-.386,.04,.05,.016,cream)
                    piece(side*.30,-.089,-.355,.106,.043,.027,pink)
                    piece(side*.265,bunny and .61 or .43,0,.194,bunny and .67 or .29,.19,coat,-side*10)
                    piece(side*.265,bunny and .61 or .43,-.10,.094,bunny and .46 or .15,.025,pink,-side*10)
                    piece(side*.185,-.56,-.056,.196,.15,.25,cream).Name=side<0 and "FootL" or "FootR"
                end
                piece(0,-.344,.062,.64,.086,.54,color)
                piece(0,-.39,-.22,.11,.11,.06,gold,45)
                piece(.25,-.26,.46,.22,bunny and .23 or .55,.25,bunny and cream or coat,-24)
                if not bunny then piece(.38,.01,.46,.21,.17,.24,cream,-24) end
            end
            if not accessory and (style=="Robot" or style=="Drum" or style=="Sprout") then
                for _,s in ipairs({-1,1}) do piece(s*.19,-.543,-.04,.213,.178,.254,black).Name=s<0 and "FootL" or "FootR" end
            end
            model.WorldPivot=CFrame.identity
            return model
        end
        utility.makeAccessory=build
        function utility.animateLarp(model,s,stride,phase)
            if model.Name=="LucidLARP 333" then larpAnimate(model,stride,phase) end
        end
        function utility.walkPet(state,model,origin,dir,u,s,dt,ignore)
            local target=(origin*CFrame.new(dir*u*.86,0,u*.43)).Position
            local prev=state.place
            local pos=target
            if prev and (prev-target).Magnitude<u*4 then
                pos=prev+(target-prev)*(1-math.exp(-9*dt))
            end
            local shift=prev and pos-prev or Vector3.zero
            local delta=Vector3.new(shift.X,0,shift.Z)
            local stride=math.clamp(delta.Magnitude/(u*math.max(dt,.001)*3),0,1)
            state.place=pos
            local now=time()
            if now>=(state.probe or 0) then
                state.probe=now+.045
                local m=profiles.M
                local start=pos+Vector3.new(0,u*.28,0)
                local down=Vector3.new(0,-1,0)
                local dist
                if m and m.Physics and m.Physics.getBlockHitDistance then
                    local ok,v=pcall(m.Physics.getBlockHitDistance,start/u,down,6)
                    if ok and type(v)=="number" and v>=0 and v<=6 then dist=v*u end
                end
                if not dist and workspace.Raycast then
                    local rp=RaycastParams.new()
                    rp.FilterType=Enum.RaycastFilterType.Exclude
                    rp.FilterDescendantsInstances={workspace.CurrentCamera,typeof(ignore)=="Instance" and ignore or player.Character}
                    local hit=workspace:Raycast(start,down*(6*u),rp)
                    if hit then dist=hit.Distance end
                end
                state.floor=dist and start.Y-dist or nil
            end
            if not state.floor then model.Parent=nil;return end
            local yaw=delta.Magnitude>.012*u and delta.Unit or origin.LookVector
            local flat=Vector3.new(yaw.X,0,yaw.Z)
            if flat.Magnitude<.01 then flat=Vector3.new(0,0,-1) end
            local phase=(state.phase or 0)+math.min(1,delta.Magnitude/u)*8
            state.phase=phase
            local y=state.floor+.641*s
            local p=Vector3.new(pos.X,y,pos.Z)
            local frame=CFrame.lookAt(p,p+flat.Unit)
            if state.face and (state.face.Position-p).Magnitude<3*u then
                frame=CFrame.new(p)*state.face:Lerp(frame,1-math.exp(-15*dt)).Rotation
            end
            state.face=frame
            local step=math.sin(phase)*stride
            model:PivotTo(frame*CFrame.new(0,.086*s*math.abs(step),0)*CFrame.Angles(.115*step,0,.105*step))
            if state.model~=model then
                state.model=model
                state.left=model:FindFirstChild("FootL")
                state.right=model:FindFirstChild("FootR")
            end
            if state.left and state.right then
                local lift=math.cos(phase)*stride
                for dir=-1,1,2 do
                    local foot=dir<0 and state.left or state.right
                    local dy=-.641*s+foot.Size.Y*.5
                    local raise=math.max(0,dir*lift)
                    foot.CFrame=frame*CFrame.new(dir*.187*s,dy+.15*s*raise,s*(-.05+dir*.16*step))
                        *CFrame.Angles(dir*.27*step*raise,0,0)
                end
            end
            if model.Name=="LucidLARP 333" then utility.animateLarp(model,s,stride,phase) end
            if not model.Parent then model.Parent=workspace end
        end
        local walking={}
        function utility.wearColor(tint)
            if tint=="Mint" then return Color3.fromRGB(96,231,201) end
            if tint=="Rose" then return Color3.fromRGB(255,132,169) end
            if tint=="Ice" then return Color3.fromRGB(143,216,255) end
            return Color3.fromRGB(166,144,255)
        end
        local nextRoof,roofClear=0,true
        local function move(dt)
            local cam=workspace.CurrentCamera
            local ok,ready=pcall(localPose)
            local cf,eye,unit,top
            if ok and ready then
                top=proxy.top
                cf=proxy.CFrame;eye=proxy.eye;unit=profiles.M.Config.studsPerBlock
            else
                local head=player.Character and player.Character:FindFirstChild("Head")
                if head and head:IsA("BasePart") then
                    cf=head.CFrame;eye=cf.Position;unit=head.Size.Y*2.8
                    top=cf*CFrame.new(0,head.Size.Y*.54,0)
                end
            end
            if not eye or not cam or (cam.CFrame.Position-eye).Magnitude<unit*.62 then
                if hat then hat.Parent=nil end
                if pet then pet.Parent=nil end
                follow=nil;return
            end
            if hat then
                local rise=allowed("outfitOn") and settings.outfitStyle=="Кот-пиццайоло" and .079 or 0
                local hatPose=top*CFrame.new(0,((settings.hatHeight=="High" and .087 or .008)+rise)*unit,0)
                if time()>=nextRoof then
                    nextRoof=time()+.05
                    local height=settings.hatKind=="Crown" and .19 or .38
                    local tip=(hatPose*CFrame.new(0,height*unit,0)).Position
                    roofClear=space(eye,tip-eye)>=1
                end
                hat:PivotTo(hatPose)
                if roofClear then
                    if not hat.Parent then hat.Parent=workspace end
                elseif hat.Parent then hat.Parent=nil end
            end
            if pet then
                local dir=settings.petSide=="Left" and -1 or 1
                if settings.petMode=="Ground" then
                    utility.walkPet(walking,pet,cf,dir,unit,unit/3*tonumber(settings.petSize),dt,avatar)
                    follow=nil;return
                end
                local goal=CFrame.new(eye)*cf.Rotation*CFrame.new(dir*unit*.88,unit*(-.30+.055*math.sin(time()*2.9)),-unit*.13)
                if space(eye,goal.Position-eye)<1 then
                    pet.Parent=nil;follow=nil;return
                end
                if not follow or (follow.Position-goal.Position).Magnitude>unit*4 then follow=goal
                else follow=follow:Lerp(goal,1-math.exp(-11*dt)) end
                pet:PivotTo(follow*CFrame.Angles(0,-dir*.18,.04*math.sin(time()*2.2)))
                utility.animateLarp(pet,unit/3*tonumber(settings.petSize),0,0)
                if not pet.Parent then pet.Parent=workspace end
            end
        end
        local function stop()
            if draw then draw:Disconnect();draw=nil end
            clear()
        end
        function utility.updateWear()
            local pets,hats=allowed("petOn"),allowed("hatOn")
            if not pets and not hats then stop();return end
            local unit=profiles.M and profiles.M.Config and profiles.M.Config.studsPerBlock or 3
            local signature=table.concat({pets and settings.petKind or "-",hats and settings.hatKind or "-",settings.petSize,settings.wearTint,tostring(unit)},"/")
            if key~=signature then
                clear()
                local c=Color3.fromRGB(166,144,255)
                if settings.wearTint=="Mint" then c=Color3.fromRGB(96,231,201)
                elseif settings.wearTint=="Rose" then c=Color3.fromRGB(255,132,169)
                elseif settings.wearTint=="Ice" then c=Color3.fromRGB(143,216,255) end
                if pets then pet=build(settings.petKind,unit/3*tonumber(settings.petSize),c,false) end
                if hats then hat=build(settings.hatKind,unit/3,c,true) end
                key=signature
            end
            if not draw then draw=profiles.lifecycle.connect(RunService.RenderStepped,move) end
        end
        profiles.lifecycle.onUnload(function() stop();larpRelease() end)
    end)()
    local function rescan()
        local char=player.Character
        rig=gameRig() or char
        local active=allowed("leftHandOn") or allowed("rightHandOn")
        watch("char",active and char or nil)
        watch("rig",active and rig~=char and rig or nil)
        watch("camera",active and findView() or nil)
        if allowed("wingsOn") then
            local ok,ready=pcall(localPose)
            local base=ok and ready and proxy or torso(rig) or torso(char)
            if not base then clearWings();return end
            local size=math.clamp(base.Size.X/2,.35,4)*settings.wingScale
            if base~=anchor or builtScale~=size or shade~=settings.wingTint or design~=settings.wingDesign then build(base,size) end
            trackGlider(rig,char)
        else clearWings() end
    end
    local function stop()
        if timer then timer:Disconnect();timer=nil end
        if render then render:Disconnect();render=nil end
        for _,key in ipairs({"camera","rig","char"}) do watch(key,nil) end
        clearWings()
    end
    function utility.updateHands()
        if not (allowed("leftHandOn") or allowed("rightHandOn") or allowed("wingsOn")) then stop();return end
        for _,key in ipairs({"leftHand","rightHand"}) do colors[key]=Color3.fromHex(settings[key.."Color"]:sub(2)) end
        rescan();paint()
        if not timer then
            local elapsed,scan=0,0
            timer=profiles.lifecycle.connect(RunService.Heartbeat,function(dt)
                elapsed=elapsed+dt;scan=scan+dt
                if scan>=.45 then scan=0;rescan() end
                if elapsed>=(settings.fpsBoost and 1/15 or 1/24) then elapsed=0;paint() end
            end)
        end
        if allowed("wingsOn") and not render then render=profiles.lifecycle.connect(RunService.RenderStepped,drawWings)
        elseif not allowed("wingsOn") and render then render:Disconnect();render=nil end
    end
    profiles.lifecycle.onUnload(stop)
end)()

-- === MODULE LOAD ===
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

if profiles.lifecycle.state ~= "active" then return end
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
    utility.auraStatus.Text = "Module error"
    warn("[DummyTrigger]", modules)
    return
end

local M = modules
profiles.M = M
utility.syncTouch()

;(function()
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
        profiles.lifecycle.spawn(function()
            local ok,result=pcall(function()
                local module=spec[1]:FindFirstChild(spec[2])
                if not module then error("Missing "..spec[2]) end
                return require(module)
            end)
            if profiles.lifecycle.state ~= "active" then return end
            if ok and type(result)=="table" then M[key]=result
            else utility.moduleErrors[key]=tostring(result);warn("[LUCID Optional "..key.."]",result) end
        end)
    end
end)()
function utility.dependency(names)
    for _,key in ipairs(names) do
        if not M[key] then
            return utility.moduleErrors[key] and ("Unavailable: "..key) or ("Loading: "..key)
        end
    end
    return nil
end

function utility.isValidTarget(entity)
    if type(entity) ~= "table" then return false end
    if entity.player and entity.player == Players.LocalPlayer then return false end
    if entity.isInvisible or entity.isHidden or entity.isVanished then return false end
    if type(M.Combat.canFight_5) == "function" then
        local ok2, can = pcall(M.Combat.canFight_5, entity)
        if not ok2 or not can then return false end
    end
    return true
end

-- Combat-only friend guard. Friend arrows and visual target information still
-- use the existing visual validity checks; hiding arrows never disables protection.
function utility.friendAttackState(entity)
    if type(entity) ~= "table" or not entity.player then return false end
    local friends = profiles.friendMarks
    if not friends or not next(friends.ids) then return false end
    local resolve = friends.playerFor
    if type(resolve) ~= "function" then return nil end
    local ok,player = pcall(resolve,entity,true)
    if not ok or not player or not friends.validId(player.UserId) then
        -- With a friend list present, an unresolvable player is not a safe
        -- automatic target. NPC behavior remains unchanged.
        return nil
    end
    return friends.ids[player.UserId] == true
end

function utility.isAttackTarget(entity)
    return utility.isValidTarget(entity) and utility.friendAttackState(entity) == false
end

function utility.targetKind(entity)
    if type(entity) ~= "table" then return "unknown" end
    if entity.player then return "player" end
    if type(M.Entities.isDummy) == "function" then
        local ok2, isDummy = pcall(M.Entities.isDummy, entity)
        if ok2 and isDummy then return "dummy" end
    end
    return "bot"
end

function utility.mouseInputFree()
    if utility.touchMode then return false end
    return M.MouseLock.isFree()
end


-- Client-only preview and bounded history of replicated pearl positions.
;(function()
    local dots,tracks={},{}
    local last,clock,previewAt,observeAt=nil,0,0,0
    local gold=Color3.fromRGB(255,199,95)
    local colors={Color3.fromRGB(111,236,231),Color3.fromRGB(255,157,191),Color3.fromRGB(149,184,255),
        Color3.fromRGB(196,156,255),Color3.fromRGB(161,231,124),Color3.fromRGB(255,155,105)}
    local function part(name,ball)
        return make("Part",nil,{Name=name,Shape=ball and Enum.PartType.Ball or Enum.PartType.Block,
            Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Material=Enum.Material.Neon})
    end
    local function hide(first)
        for i=first or 1,#dots do if dots[i].Parent then dots[i].Parent=nil end end
        if not first then last=nil end
    end
    local function dot(i,p,impact,u)
        local b=dots[i]
        if not b then b=part("LucidPearlPoint",true);dots[i]=b end
        local width=u*(impact and .155 or .052)
        b.Color=impact and gold or profiles.hudPalette.accent
        b.Size=Vector3.new(width,width,width);b.Position=p*u
        b.Transparency=impact and .03 or .12+.35*i/40
        if not b.Parent then b.Parent=workspace end
    end
    local kindCache,kindCount={},0
    local function pearl(s)
        if type(s)~="string" or #s>80 then return false end
        if s=="ender_pearl" or s=="pearl" or s=="EnderPearl" then return true end
        local known=kindCache[s]
        if known~=nil then return known end
        local n=s:lower():gsub("[^%w]","")
        local result=n=="enderpearl" or n=="minecraftenderpearl" or n=="thrownenderpearl" or n=="pearl"
            or n=="enderpearlprojectile" or n=="projectileenderpearl" or n=="pearlprojectile"
        if kindCount>=256 then table.clear(kindCache);kindCount=0 end
        kindCache[s]=result;kindCount=kindCount+1
        return result
    end
    local function preview(eye,u,boost)
        if settings.arcMode=="Броски" or M.Inventory.isOpen() then if last then hide() end;return end
        local stack=M.Inventory.getSelectedStack()
        local id=stack and stack.itemId
        if not id then if last then hide() end;return end
        local info=M.Inventory.getSelectedItemInfo() or {}
        if not (pearl(id) or pearl(info.kind) or utility.cosmeticKind(info,id)=="pearl") then
            if last then hide() end
            return
        end
        local aim=M.Movement.getLookVector()
        if aim.Magnitude<.001 then hide();return end
        aim=aim.Unit
        local speed=tonumber(settings.arcSpeed) or 30
        local gravity=tonumber(settings.arcGravity) or 12
        if last and last.id==id and last.boost==boost and last.u==u and last.g==gravity and last.v==speed
            and last.color==profiles.hudPalette.accent and clock-last.at<(boost and .45 or .30)
            and (last.p-eye).Magnitude<.025 and (last.a-aim).Magnitude<.0015 then return end
        local samples=boost and 10 or 16
        local prev=eye
        local vel=aim*speed
        local function point(t) return eye+vel*t-Vector3.new(0,.5*gravity*t*t,0) end
        local count=0
        for i=1,samples do
            local t=3*i/samples
            local p=point(t)
            local d=p-prev
            local len=d.Magnitude
            if len<.0001 then break end
            local hit=M.Physics.getBlockHitDistance(prev,d.Unit,len)
            if type(hit)=="number" and hit>=0 and hit<=len then
                count=count+1;dot(count,prev+d.Unit*math.max(0,hit-.045),true,u)
                break
            end
            if not boost then count=count+1;dot(count,point(t-1.5/samples),false,u) end
            count=count+1;dot(count,p,false,u)
            prev=p
        end
        hide(count+1)
        last={id=id,boost=boost,u=u,g=gravity,v=speed,color=profiles.hudPalette.accent,at=clock,p=eye,a=aim}
    end
    local function clear(t)
        t.id=nil;t.pos=nil;t.owner=nil;t.done=nil;t.base=nil;t.index=0
        if t.tip then t.tip.Parent=nil end
        for _,b in ipairs(t.lines) do if b.Parent then b.Parent=nil end end
    end
    local function acquire(id,limit)
        local slot
        for i=1,limit do
            local t=tracks[i]
            if t and t.id==id then return t end
            if not t or not t.id then slot=slot or i
            elseif t.done and (not slot or (tracks[slot] and tracks[slot].done and t.done<tracks[slot].done)) then slot=i end
        end
        if not slot then return end
        local t=tracks[slot]
        if not t then
            t={lines={},color=colors[slot]}
            tracks[slot]=t
            t.tip=part("LucidPearlTip",true)
            local board=make("BillboardGui",t.tip,{Name="PearlOwner",Adornee=t.tip,AlwaysOnTop=false,
                Size=UDim2.fromOffset(192,28),StudsOffset=Vector3.new(0,1.05,0),LightInfluence=0})
            t.label=make("TextLabel",board,{Size=UDim2.fromScale(1,1),Font=Enum.Font.GothamBold,TextSize=13,
                BackgroundTransparency=1,TextStrokeTransparency=.22,TextStrokeColor3=Color3.fromRGB(12,14,24)})
        end
        clear(t);t.id=id
        return t
    end
    local function owner(raw)
        if typeof(raw)=="Instance" then
            if raw:IsA("Player") then return raw end
            if raw:IsA("Model") then return Players:GetPlayerFromCharacter(raw) end
        elseif type(raw)=="string" and not tonumber(raw) then
            if #raw>32 then return end
            local p=Players:FindFirstChild(raw)
            if p and p:IsA("Player") then return p end
        elseif type(raw)=="number" or type(raw)=="string" then
            local id=tonumber(raw)
            if id and id>0 and id%1==0 and id<=9007199254740991 then return Players:GetPlayerByUserId(id) end
        end
    end
    local function identify(e,byEntity)
        local id=e.ownerUserId or e.throwerUserId or e.shooterUserId
        if id then return owner(id) end
        local who=e.thrower or e.owner or e.shooter or e.sourcePlayer
        if type(who)=="table" then return owner(who.player or who.UserId or who.userId) end
        local source=e.ownerEntityId or e.throwerEntityId or e.shooterEntityId
        if source then return owner(byEntity[source]) end
        local eid=e.ownerId or e.throwerId
        if type(who)=="number" then eid=eid or who end
        if eid and byEntity[eid] then return owner(byEntity[eid]) end
        if who then return owner(who) end
        if eid then return owner(eid) end
        return owner(e.player)
    end
    local function record(id,p,who,u,limit)
        local t=acquire(id,limit)
        if not t then return end
        if t.pos and ((p-t.pos).Magnitude>14 or t.done and clock-t.done>.3 or (who and t.owner and who~=t.owner)) then
            clear(t);t.id=id
        end
        t.owner=who or t.owner
        local name=t.owner and (t.owner==Players.LocalPlayer and "Ты" or "@"..t.owner.Name) or "Перл"
        if t.done or t.label.Text~=name then t.label.Text=name;t.label.TextColor3=t.color;t.tip.Color=t.color end
        t.done=nil;t.seen=clock
        if t.pos and (p-t.pos).Magnitude<.012 then return end
        t.tip.Size=Vector3.new(.155,.155,.155)*u;t.tip.Transparency=.05;t.tip.Position=p*u
        if not t.tip.Parent then t.tip.Parent=workspace end
        if t.pos then
            if not t.base or (t.pos-t.base).Magnitude>=5 or clock-t.born>.20 then
                t.base=t.pos;t.born=clock;t.index=t.index%16+1
            end
            local a=t.base*u
            local b=p*u
            local len=(b-a).Magnitude
            if len>.001 then
                local line=t.lines[t.index]
                if not line then
                    line=part("LucidPearlTrail",false);line.Color=t.color;line.Transparency=.22
                    t.lines[t.index]=line
                end
                line.Size=Vector3.new(.032*u,.032*u,len)
                local up=math.abs(b.Y-a.Y)>.999*len and Vector3.new(0,0,1) or Vector3.new(0,1,0)
                line.CFrame=CFrame.lookAt((a+b)*.5,b,up)
                if not line.Parent then line.Parent=workspace end
            end
        end
        t.pos=p
    end
    local byEntity,candidates={},{}
    local function observe(eye,u,boost)
        local limit=boost and 3 or 6
        if settings.arcMode=="Прицел" then limit=0 end
        for i=limit+1,#tracks do if tracks[i].id then clear(tracks[i]) end end
        if limit==0 then return end
        table.clear(byEntity);table.clear(candidates)
        local list=M.Entities.getEntityViewList_5()
        for _,e in pairs(list) do
            if type(e)=="table" and not (e.isHidden or e.isInvisible or e.isVanished) then
                if e.player and e.id~=nil then byEntity[e.id]=e.player end
                if #candidates<24 and (pearl(e.projectileType) or pearl(e.entityType) or pearl(e.kind) or pearl(e.type)
                    or pearl(e.typeId) or pearl(e.name) or (e.isProjectile and pearl(e.itemId))
                    or (not e.player and typeof(e.model)=="Instance" and pearl(e.model.Name))) then
                    candidates[#candidates+1]=e
                end
            end
        end
        local found=0
        for _,e in ipairs(candidates) do
            local p=e.position
            if typeof(p)~="Vector3" and e.id and M.Entities.getEntityDrawPosition then p=M.Entities.getEntityDrawPosition(e.id) end
            if typeof(p)~="Vector3" and typeof(e.model)=="Instance" and (e.model:IsA("BasePart") or e.model:IsA("Model")) then p=e.model:GetPivot().Position/u end
            if typeof(p)=="Vector3" and (p-eye).Magnitude<=96 then
                record(e.id or e.model or e,p,identify(e,byEntity),u,limit)
                found=found+1
            end
        end
        -- Some places expose only replicated projectile models with owner attributes.
        if found==0 then
            local group=workspace:FindFirstChild("Projectiles") or workspace:FindFirstChild("ThrownPearls")
            if group then
                for _,obj in ipairs(group:GetChildren()) do
                    if (obj:IsA("BasePart") or obj:IsA("Model")) and (group.Name=="ThrownPearls" or pearl(obj.Name)
                        or pearl(obj:GetAttribute("ProjectileType"))) then
                        local p=obj:GetPivot().Position/u
                        if (p-eye).Magnitude<=96 then
                            record(obj,p,owner(obj:GetAttribute("OwnerUserId") or obj:GetAttribute("ThrowerUserId")),u,limit)
                            found=found+1
                            if found>=limit then break end
                        end
                    end
                end
            end
        end
        for _,t in ipairs(tracks) do
            if t.id and clock-t.seen>.16 then
                if not t.done then
                    t.done=clock;t.tip.Color=gold;t.label.TextColor3=gold
                    t.label.Text=t.label.Text.."  ·  след"
                elseif clock-t.done>1.8 then clear(t) end
            end
        end
    end
    local running=false
    local function reset()
        hide()
        for _,t in ipairs(tracks) do clear(t) end
        table.clear(byEntity);table.clear(candidates)
        running=false;previewAt=0;observeAt=0
    end
    local function update(dt)
        clock=clock+dt
        if not settings.arcOn or profiles.performance.paused("arcOn") or menuOpen or utility.layoutEditing then
            if running then reset() end
            return
        end
        if clock<previewAt and clock<observeAt then return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then
            if running then reset() end
            return
        end
        running=true
        local eye=M.Movement.getEyePosition_5()
        local u=M.Config.studsPerBlock
        local boost=settings.fpsBoost
        if clock>=previewAt then
            previewAt=clock+(boost and .095 or .049)
            local ok=pcall(preview,eye,u,boost)
            if not ok then hide() end
        end
        if clock>=observeAt then
            observeAt=clock+(boost and .12 or .065)
            local ok=pcall(observe,eye,u,boost)
            if not ok then for _,t in ipairs(tracks) do if t.id then clear(t) end end end
        end
    end
    profiles.lifecycle.connect(RunService.Heartbeat,function(dt)
        if not settings.arcOn and not running then return end
        if not pcall(update,dt) and running then reset() end
    end)
    profiles.lifecycle.onUnload(function()
        reset()
        for _,b in ipairs(dots) do b:Destroy() end
        for _,t in ipairs(tracks) do
            t.tip:Destroy()
            for _,b in ipairs(t.lines) do b:Destroy() end
        end
    end)
end)()

-- Only inspect the hierarchy when enabling or attaching a new camera.
;(function()
    local names={fireoverlay=true,burningoverlay=true,firevignette=true,screenfire=true,
        onfire=true,firegui=true,fireeffect=true,flameoverlay=true,burninggui=true,fire=true,flames=true}
    local watched,guiWires,camWires={},{},{}
    local active,camera=false,nil
    local function release(o)
        local r=watched[o]
        if not r then return end
        watched[o]=nil
        r.wire:Disconnect()
        if r.size then r.size:Disconnect() end
        if r.hidden and o.Parent and not o[r.key] then o[r.key]=true end
    end
    local function inspect(o,scope)
        if not active or watched[o] or not o.Parent then return end
        local n=o.Name:lower():gsub("[^a-z]","")
        if not names[n] then return end
        local key,small
        if scope==playerGui then
            if o:IsDescendantOf(gui) or o:FindFirstAncestorWhichIsA("BillboardGui") or o:FindFirstAncestorWhichIsA("SurfaceGui") then return end
            if o:IsA("ScreenGui") and n~="fire" then key="Enabled"
            elseif o:IsA("GuiObject") and not o:IsA("GuiButton") then
                key="Visible"
                small=n=="fire" or n=="flames" or n=="onfire"
            end
        elseif o:IsA("Fire") or o:IsA("ParticleEmitter") or o:IsA("PostEffect") then key="Enabled" end
        if not key then return end
        local r={scope=scope,key=key,hidden=false}
        watched[o]=r
        local function apply()
            if watched[o]~=r or not o.Parent then return end
            if small and (root.AbsoluteSize.X<=0 or o.AbsoluteSize.X<root.AbsoluteSize.X*.28) then
                if r.hidden then r.hidden=false;o[key]=true end
                return
            end
            if o[key] then r.hidden=true;o[key]=false end
        end
        r.wire=o:GetPropertyChangedSignal(key):Connect(apply)
        if small then r.size=o:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply) end
        apply()
    end
    local function detach(scope,wires)
        for i,c in ipairs(wires) do c:Disconnect() end
        table.clear(wires)
        for obj,r in pairs(watched) do if r.scope==scope then release(obj) end end
    end
    local function attach(scope,wires)
        if not scope then return end
        wires[1]=scope.DescendantAdded:Connect(function(o)
            if active and (scope==camera or scope==playerGui) and o:IsDescendantOf(scope) then inspect(o,scope) end
        end)
        wires[2]=scope.DescendantRemoving:Connect(function(o)
            local rec=watched[o]
            if rec and rec.scope==scope then release(o) end
        end)
        if scope==playerGui then
            for _,p in ipairs(scope:GetChildren()) do
                if p~=gui and (p:IsA("ScreenGui") or p:IsA("Folder")) then
                    inspect(p,scope)
                    for _,o in ipairs(p:GetDescendants()) do inspect(o,scope) end
                end
            end
        else
            for _,o in ipairs(scope:GetDescendants()) do inspect(o,scope) end
        end
    end
    local function stop()
        active=false
        detach(camera,camWires);camera=nil
        detach(playerGui,guiWires)
    end
    local function update()
        if not settings.noRenderFire or profiles.performance.paused("noRenderFire") then
            if active then stop() end
            return
        end
        if not active then active=true;attach(playerGui,guiWires) end
        if camera~=workspace.CurrentCamera then
            detach(camera,camWires)
            camera=workspace.CurrentCamera
            attach(camera,camWires)
        end
    end
    utility.refreshFireOverlay=update
    profiles.lifecycle.connect(workspace:GetPropertyChangedSignal("CurrentCamera"),update)
    -- Restoring a saved profile or a Boost preset may skip the button callback.
    profiles.lifecycle.connect(RunService.Heartbeat,function()
        if active~=(settings.noRenderFire and not profiles.performance.paused("noRenderFire")) then update() end
    end)
    profiles.lifecycle.onUnload(stop)
end)()

-- === FRIEND MARKERS ===
;(function()
    local friends = profiles.friendMarks
    local color = Color3.fromRGB(102,235,174)
    local layer = make("Frame",root,{Name="LucidFriendMarkers",BackgroundTransparency=1,BorderSizePixel=0,
        Size=UDim2.fromScale(1,1),ZIndex=3,Active=false,Visible=false})
    local markers = {}
    local elapsed = 0

    -- Resolve only actual players, not dummies or mobs. Do not rely on a display name as identity.
    local function playerFor(entity, identityOnly)
        if type(entity) ~= "table" then return nil end
        if not identityOnly and (entity.isInvisible or entity.isHidden or entity.isVanished) then return nil end
        local candidate = entity.player
        local player
        if typeof(candidate) == "Instance" and candidate:IsA("Player") then
            player = candidate
        elseif type(candidate) == "number" then
            if friends.validId(candidate) then player = Players:GetPlayerByUserId(candidate) end
        elseif type(candidate) == "string" then
            local numeric = tonumber(candidate)
            if friends.validId(numeric) then player = Players:GetPlayerByUserId(numeric) end
            if not player then
                local named = Players:FindFirstChild(candidate)
                if named and named:IsA("Player") then player = named end
            end
        elseif type(candidate) == "table" then
            local id = candidate.UserId or candidate.userId
            if friends.validId(id) then player = Players:GetPlayerByUserId(id) end
        end
        if not player or player == Players.LocalPlayer or not friends.validId(player.UserId) then return nil end
        return player
    end

    friends.playerFor = playerFor

    local function pointFor(entity, head)
        local pos = entity.position
        if type(M.Entities.getEntityDrawPosition) == "function" then
            local ok, drawn = pcall(M.Entities.getEntityDrawPosition,entity.id)
            if ok and typeof(drawn) == "Vector3" then pos = drawn end
        end
        if typeof(pos) ~= "Vector3" then return nil end
        local ok,h = pcall(M.Physics.getPoseHeight,entity.pose)
        if not ok or type(h) ~= "number" or h <= 0 then h = 1.8 end
        local scale = type(entity.scale) == "number" and math.clamp(entity.scale,.1,10) or 1
        h = h*scale
        return pos + Vector3.new(0,head and h+.25 or h*.55,0),h
    end

    -- Session-only opt-in. No web service, chat sends or stored player list.
    ;(function()
        local peers,badges={},{}
        local styles,wardrobes={},{}
        local function clearWear(id)
            local r=wardrobes[id]
            if not r then return end
            for part,value in pairs(r.mask) do
                if part.Parent and part.LocalTransparencyModifier==1 then part.LocalTransparencyModifier=value end
            end
            for _,obj in pairs(r.objects) do obj:Destroy() end
            wardrobes[id]=nil
        end
        local function drawWear(id,e,head)
            local d=styles[id]
            if not friends.ids[id] or not d or settings.shareWear~="On" then clearWear(id);return end
            local u=M.Config.studsPerBlock
            local h=math.clamp(tonumber(e.scale) or 1,.3,3)*u
            local r=wardrobes[id]
            if not r or r.model~=e.model then
                clearWear(id)
                r={mask={},objects={},model=e.model,walking={}};wardrobes[id]=r
                local function own(obj) table.insert(r.objects,obj);return obj end
                local color=utility.wearColor(d.tint)
                if d.pet then r.pet=own(utility.makeAccessory(d.pet,h/3*(tonumber(d.size) or 1),color,false)) end
                if d.hat then r.hat=own(utility.makeAccessory(d.hat,h/3,color,true)) end
                if d.wing then
                    local group,panels=utility.makePlumes(h*.32*(d.scale or 1),d.color or "#AA89FF",d.wing)
                    r.wings=own(group);r.parts=panels
                end
                if d.outfit and typeof(e.model)=="Instance" and e.model:IsA("Model") then
                    local folder,groups=utility.makeOutfit(d.outfit,h)
                    r.outfit=own(folder);r.groups=groups
                    for _,p in ipairs(e.model:GetDescendants()) do
                        if p:IsA("BasePart") and not p:FindFirstAncestorWhichIsA("Tool") then r.mask[p]=p.LocalTransparencyModifier end
                    end
                end
            end
            local pos=head*u-Vector3.new(0,.25*u,0)
            local forward
            if typeof(e.model)=="Instance" and e.model:IsA("Model") then forward=e.model:GetPivot().LookVector end
            if typeof(e.lookVector)=="Vector3" then forward=e.lookVector end
            local delta=r.last and pos-r.last or Vector3.zero
            r.last=pos
            forward=forward or (delta.Magnitude>.02 and delta or r.forward) or Vector3.new(0,0,-1)
            local flat=Vector3.new(forward.X,0,forward.Z)
            r.forward=flat.Magnitude>.01 and flat.Unit or r.forward or Vector3.new(0,0,-1)
            local top=CFrame.lookAt(pos,pos+r.forward)
            local body=top*CFrame.new(0,-.63*h,0)
            if r.outfit then
                for p in pairs(r.mask) do if p.Parent then p.LocalTransparencyModifier=1 end end
                local g=r.groups
                g.Body:PivotTo(body);g.Head:PivotTo(top*CFrame.new(0,-.273*h,0))
                local swing=math.sin(time()*11)*math.clamp(delta.Magnitude/h*4,0,.6)
                for _,s in ipairs({-1,1}) do
                    local a=s<0 and g.ArmL or g.ArmR
                    local l=s<0 and g.LegL or g.LegR
                    a:PivotTo(body*CFrame.new(s*.399*h,.182*h,0)*CFrame.Angles(-s*swing,0,0))
                    l:PivotTo(body*CFrame.new(s*.14*h,-.397*h,0)*CFrame.Angles(s*swing,0,0))
                end
                r.outfit.Parent=workspace
            end
            if r.hat then
                r.hat:PivotTo(top*CFrame.new(0,(d.height=="High" and .11 or .04)*h,0))
                r.hat.Parent=workspace
            end
            if r.pet then
                local dir=d.side=="Right" and 1 or -1
                if d.travel=="Fly" then
                    local goal=top*CFrame.new(dir*.88*h,(-.49+.055*math.sin(time()*2.9))*h,-.13*h)
                    r.fly=r.fly and (r.fly.Position-goal.Position).Magnitude<4*h and r.fly:Lerp(goal,.37) or goal
                    r.pet:PivotTo(r.fly*CFrame.Angles(0,-dir*.18,.04*math.sin(time()*2.2)))
                    utility.animateLarp(r.pet,h/3*(tonumber(d.size) or 1),0,0)
                    r.pet.Parent=workspace
                else
                    utility.walkPet(r.walking,r.pet,body,dir,h,h/3*(tonumber(d.size) or 1),1/24,e.model)
                end
            end
            if r.parts then
                for side,wing in pairs(r.parts) do
                    local fold=d.motion=="Still" and 0 or .23*math.sin(time()*2.5)
                    wing:PivotTo(body*CFrame.new(side*.09*h,.07*h,.32*h)*CFrame.Angles(0,-side*(.4+fold),0))
                end
                r.wings.Parent=workspace
            end
        end

        local relay,receive,chat,loop,removal
        local lastPing,ack,elapsed=-20,nil,0
        local function status(s)
            if utility.presenceInfo.Text~=s then utility.presenceInfo.Text=s end
        end
        local function drop(id)
            if badges[id] then badges[id]:Destroy();badges[id]=nil end
            clearWear(id);styles[id]=nil;peers[id]=nil
        end
        local function clear()
            for id in pairs(peers) do drop(id) end
        end
        local function stop()
            if receive then receive:Disconnect();receive=nil end
            if relay and relay.Parent then pcall(function() relay:FireServer(false) end) end
            relay=nil;ack=nil;lastPing=-20
            if chat then chat:Disconnect();chat=nil end
            if loop then loop:Disconnect();loop=nil end
            if removal then removal:Disconnect();removal=nil end
            clear()
        end
        local function connect()
            if settings.presenceMode=="Chat" then
                chat=profiles.lifecycle.connect(game:GetService("TextChatService").MessageReceived,function(msg)
                    local source=msg.TextSource
                    if not source or source.UserId==Players.LocalPlayer.UserId then return end
                    local text=msg.Text:lower():match("^%s*(.-)%s*$")
                    if text=="lucid off" then drop(source.UserId)
                    elseif text=="lucid on" then peers[source.UserId]=time()+300 end
                end)
                status("Чат · lucid on / lucid off")
                return
            end
            local event=RS:FindFirstChild("LucidPresenceV2")
            if not event or not event:IsA("RemoteEvent") then status("Нет сервера · выбери Chat");return end
            relay=event
            receive=profiles.lifecycle.connect(event.OnClientEvent,function(id,enabled,payload)
                if type(id)~="number" or type(enabled)~="boolean" then return end
                if id==Players.LocalPlayer.UserId then ack=time();status("Сервер подключён");return end
                if enabled then
                    peers[id]=math.huge
                    local v=lucidStyle(payload)
                    local old=styles[id]
                    local changed=not old or not v
                    if old and v then
                        for k,value in pairs(old) do if v[k]~=value then changed=true end end
                        for k,value in pairs(v) do if old[k]~=value then changed=true end end
                    end
                    if changed then clearWear(id) end
                    styles[id]=v
                else drop(id) end
            end)
        end
        local function badge(id)
            if badges[id] then return badges[id] end
            local anchor=make("Part",workspace,{Name="LucidLogoAnchor",Size=Vector3.new(.1,.1,.1),Transparency=1,
                CanCollide=false,CanQuery=false,CanTouch=false,Anchored=true,CastShadow=false})
            local board=make("BillboardGui",anchor,{Name="Logo",Adornee=anchor,AlwaysOnTop=false,
                LightInfluence=0,MaxDistance=105,Size=UDim2.fromOffset(60,22)})
            local mark=profiles.badge.first:Clone()
            mark.Position=UDim2.fromOffset(0,0);mark.Size=UDim2.fromScale(1,1);mark.Visible=true
            local word=mark:FindFirstChildWhichIsA("TextLabel")
            if word then word.TextSize=14 end
            if settings.presenceMode=="Chat" then
                mark.BackgroundColor3=Color3.fromRGB(255,209,127)
                if word then word.TextColor3=Color3.fromRGB(45,34,25) end
            end
            mark.Parent=board
            badges[id]=anchor
            return anchor
        end
        local function tick(dt)
            elapsed=elapsed+dt
            if elapsed<1/24 then return end
            elapsed=0
            local now=time()
            if settings.presenceMode=="Server" then
                if relay and relay.Parent~=RS then
                    if receive then receive:Disconnect();receive=nil end
                    relay=nil;ack=nil;lastPing=-20;clear()
                end
                if now-lastPing>=4 then
                    lastPing=now
                    if not relay then connect() end
                    if relay then
                        if not ack or now-ack>32 then clear();status("Ожидание сервера") end
                        if settings.shareWear=="On" then
                            relay:FireServer(true,{pet=settings.petOn and settings.petKind,hat=settings.hatOn and settings.hatKind,
                                outfit=settings.outfitOn and settings.outfitStyle,wing=settings.wingsOn and settings.wingDesign,
                                tint=settings.wearTint,color=settings.wingTint,scale=settings.wingScale,size=settings.petSize,
                                side=settings.petSide,travel=settings.petMode,height=settings.hatHeight,motion=settings.wingMotion},friends.capture())
                        else relay:FireServer(true) end
                    end
                end
            end
            if not next(peers) then return end
            for id,expires in pairs(peers) do if expires<=now then drop(id) end end
            local seen={}
            local cam=workspace.CurrentCamera
            if cam and M.Physics.isWorldLoaded() then
                for _,e in pairs(M.Entities.getEntityViewList_5()) do
                    local p=playerFor(e)
                    if p and peers[p.UserId] then
                        local head=pointFor(e,true)
                        if head then
                            local point=(head+Vector3.new(0,.52,0))*M.Config.studsPerBlock
                            local _,visible=cam:WorldToViewportPoint(point)
                            if visible and (point-cam.CFrame.Position).Magnitude<=105 then
                                drawWear(p.UserId,e,head)
                                local part=badge(p.UserId)
                                part.Position=point
                                if not part.Parent then part.Parent=workspace end
                                seen[p.UserId]=true
                            end
                        end
                    end
                end
            end
            for id,part in pairs(badges) do if not seen[id] then part.Parent=nil;clearWear(id) end end
        end
        function utility.requestWear()
            lastPing=math.min(lastPing,time()-2.8)
            if settings.shareWear~="On" then for id in pairs(wardrobes) do clearWear(id) end end
        end
        function utility.presence()
            stop()
            if not utility.presenceOn then status("Выключено");return end
            if settings.presenceMode=="Chat" then connect() end
            removal=profiles.lifecycle.connect(Players.PlayerRemoving,function(p) drop(p.UserId) end)
            loop=profiles.lifecycle.connect(RunService.RenderStepped,tick)
        end
        profiles.lifecycle.onUnload(stop)
    end)()
    -- Only reposition existing screen nameplates. Never create or reveal a label.
    ;(function()
        local tracked,cache={},{}
        local due=0
        local function release(row,state)
            if row.Parent and row.Position==state.written then row.Position=state.original end
            tracked[row]=nil
        end
        function utility.restoreNames()
            for row,state in pairs(tracked) do release(row,state) end
            table.clear(cache)
            due=0
        end
        local function plate(label)
            local p=label
            local row
            while p and p~=playerGui do
                if p==gui or p:IsA("BillboardGui") or p:IsA("SurfaceGui") then return end
                if p:IsA("ScreenGui") then return row end
                local n=p.Name:lower():gsub("[^a-z]","")
                if p:IsA("GuiObject") and (n:find("nametag",1,true) or n:find("nameplate",1,true)
                    or n=="playername" or n=="overhead") and p.AbsoluteSize.X<420 and p.AbsoluteSize.Y<125 then
                    row=p
                end
                p=p.Parent
            end
        end
        local function rebuild()
            table.clear(cache)
            local byName={}
            local function index(name,e)
                if type(name)~="string" or name=="" then return end
                if byName[name]==nil then byName[name]=e elseif byName[name]~=e then byName[name]=false end
            end
            for _,e in pairs(M.Entities.getEntityViewList_5()) do
                local p=playerFor(e)
                if p then index(p.Name,e);index(p.DisplayName,e) end
            end
            for _,screen in ipairs(playerGui:GetChildren()) do
                if screen~=gui and screen:IsA("ScreenGui") and screen.Enabled then
                    for _,label in ipairs(screen:GetDescendants()) do
                        if label:IsA("TextLabel") then
                            local e=byName[label.ContentText]
                            if e then
                                local row=plate(label)
                                if row and not row.Parent:FindFirstChildWhichIsA("UIGridStyleLayout") then
                                    cache[row]={entity=e,label=label,text=label.ContentText,screen=screen}
                                end
                            end
                        end
                    end
                end
            end
        end
        local function correct(row,item,cam)
            if not row.Parent or not row.Visible or not item.screen.Enabled or not item.label.Parent
                or item.label.ContentText~=item.text or not playerFor(item.entity) then return end
            local head=pointFor(item.entity,true)
            if not head then return end
            local point,visible
            if item.screen.IgnoreGuiInset then point,visible=cam:WorldToViewportPoint(head*M.Config.studsPerBlock)
            else point,visible=cam:WorldToScreenPoint(head*M.Config.studsPerBlock) end
            if not visible or point.Z<=0 then return end
            local width=row.Parent.AbsoluteSize.X
            if width<1 then return end
            local state=tracked[row]
            local pos=row.Position
            if not state or pos~=state.written then state={original=pos};tracked[row]=state end
            local delta=point.X-(row.AbsolutePosition.X+row.AbsoluteSize.X*.5)
            if math.abs(delta)>.75 then
                row.Position=UDim2.new(pos.X.Scale+delta/width,pos.X.Offset,pos.Y.Scale,pos.Y.Offset)
            end
            state.written=row.Position
            return true
        end
        local function align()
            local cam=workspace.CurrentCamera
            if not cam or not M.Physics.isWorldLoaded() then utility.restoreNames();return end
            if time()>=due then due=time()+.65;rebuild() end
            for row,state in pairs(tracked) do if not cache[row] then release(row,state) end end
            for row,item in pairs(cache) do
                if not correct(row,item,cam) and tracked[row] then release(row,tracked[row]) end
            end
        end
        function utility.alignNames()
            local ok=pcall(align)
            if not ok then utility.restoreNames();due=time()+1 end
        end
        profiles.lifecycle.onUnload(utility.restoreNames)
    end)()

    local function aimedPlayer()
        -- Prefer the game's ordinary targeted-entity result. Fall back to an
        -- aligned, unobstructed player in the renderer's existing view list.
        local success, entity = pcall(M.Combat.getTargetedEntity_5,12)
        if success then
            local player = playerFor(entity)
            if player then return player end
        end
        local eye,look = M.Movement.getEyePosition_5(),M.Movement.getLookVector()
        if typeof(eye) ~= "Vector3" or typeof(look) ~= "Vector3" or look.Magnitude <= 1e-6 then return nil end
        look = look.Unit
        local best,bestDepth = nil,32
        for _,e in pairs(M.Entities.getEntityViewList_5()) do
            local player = playerFor(e)
            if player then
                local point,h = pointFor(e,false)
                if point then
                    local delta = point-eye
                    local depth = delta:Dot(look)
                    local distance = delta.Magnitude
                    if depth > 0 and depth < bestDepth and distance > 1e-6 and distance <= 32
                        and (delta-look*depth).Magnitude <= math.max(.45,h*.4)
                        and M.Physics.getBlockHitDistance(eye,delta.Unit,distance) == nil then
                        best,bestDepth = player,depth
                    end
                end
            end
        end
        return best
    end

    utility.toggleFriendMark = function()
        -- The marker switch only controls visibility, not list editing.
        if menuOpen or utility.layoutEditing or not M.Physics.isWorldLoaded()
            or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Inventory.isOpen() then friends.status("Close the menu and aim"); return end
        local ok,player = pcall(aimedPlayer)
        if not ok then friends.status("Target unavailable"); warn("[LUCID Friend Mark]",player); return end
        if not player then friends.status("Aim at a player"); return end
        local added,reason = friends.toggle(player.UserId)
        if added == nil then friends.status(reason); return end
        friends.status((added and "Marked: " or "Removed: ")..player.Name)
        if not added and markers[player.UserId] then
            markers[player.UserId].frame:Destroy(); markers[player.UserId] = nil
        end
        elapsed = 1
    end

    local function getMarker(player)
        local id = player.UserId
        local record = markers[id]
        if record then return record end
        local shell = make("Frame",layer,{Name="Friend_"..tostring(id),AnchorPoint=Vector2.new(.5,.5),
            Size=UDim2.fromOffset(110,44),BackgroundTransparency=1,BorderSizePixel=0,Active=false,ZIndex=3})
        local arrow=label(shell,"▼",18,UDim2.fromOffset(39,0),UDim2.fromOffset(32,25),color,Enum.Font.GothamMedium)
        arrow.TextXAlignment = Enum.TextXAlignment.Center; arrow.TextStrokeTransparency=.3
        arrow.ZIndex=4
        local title=label(shell,player.DisplayName or player.Name,11,UDim2.fromOffset(0,25),UDim2.fromOffset(110,18),palette.text,Enum.Font.GothamMedium)
        title.TextXAlignment=Enum.TextXAlignment.Center; title.TextStrokeTransparency=.8; title.ZIndex=4
        title.TextTruncate=Enum.TextTruncate.AtEnd
        title.BackgroundColor3=Color3.fromRGB(18,21,31)
        title.BackgroundTransparency=.22
        round(title,7)
        record={frame=shell,arrow=arrow}
        markers[id]=record
        return record
    end

    -- Screen-space arrow layout. Front-facing markers stay above the head;
    -- off-screen/behind-camera points are clamped to the viewport perimeter.
    function friends.project(x,y,z,visible,w,h)
        local cx,cy=w*.5,h*.5
        local mx,my=math.min(58,cx),math.min(33,cy)
        local left,right=mx,w-mx
        local top,bottom=my,h-my
        if visible and z > 0 and x >= left and x <= right and y >= top and y <= bottom then
            return x,y,0,true
        end
        local dx,dy=x-cx,y-cy
        if dx ~= dx or math.abs(dx) == math.huge then dx = 0 end
        if dy ~= dy or math.abs(dy) == math.huge then dy = 0 end
        if z <= 0 then dx,dy=-dx,-dy end
        if math.abs(dx)+math.abs(dy)<.001 then dy=1 end
        local tx=math.abs(dx)>1e-6 and math.max(0,cx-mx)/math.abs(dx) or math.huge
        local ty=math.abs(dy)>1e-6 and math.max(0,cy-my)/math.abs(dy) or math.huge
        local t=math.min(tx,ty)
        return math.clamp(cx+dx*t,left,right),math.clamp(cy+dy*t,top,bottom),math.deg(math.atan2(dy,dx))+90,false
    end

    function friends.hide()
        if layer.Visible then layer.Visible=false end
        for id,r in pairs(markers) do
            if not friends.ids[id] then r.frame:Destroy(); markers[id]=nil
            else r.frame.Visible=false end
        end
    end

    local function tick()
        if not settings.friendMarksEnabled or not next(friends.ids) or menuOpen or utility.layoutEditing
            or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then friends.hide(); return end
        local camera=workspace.CurrentCamera
        local bounds=root.AbsoluteSize
        local block=M.Config.studsPerBlock
        if not camera or bounds.X<2 or bounds.Y<2 or type(block)~="number" or block<=0 then friends.hide(); return end
        if elapsed>=1/24 or not friends.visibleEntities then
            elapsed=0
            local cache={}
            for _,entity in pairs(M.Entities.getEntityViewList_5()) do
                local player=playerFor(entity)
                if player and friends.ids[player.UserId] then cache[player.UserId]={entity,player} end
            end
            friends.visibleEntities=cache
        end
        local seen={}
        for id,pair in pairs(friends.visibleEntities) do
            local entity,player=pair[1],pair[2]
            if friends.ids[id] then
                local head=pointFor(entity,true)
                if head then
                    local screen,visible=camera:WorldToScreenPoint(head*block)
                    local x,y,rotation,onScreen=friends.project(screen.X,screen.Y,screen.Z,visible,bounds.X,bounds.Y)
                    local mark=getMarker(player)
                    mark.frame.Position=UDim2.fromOffset(math.floor(x+.5),math.floor(y+.5))
                    mark.arrow.Text=onScreen and "▼" or "▲"
                    mark.arrow.Rotation=rotation
                    mark.frame.Visible=true
                    seen[player.UserId]=true
                end
            end
        end
        for id,record in pairs(markers) do
            if not friends.ids[id] then record.frame:Destroy(); markers[id]=nil
            elseif not seen[id] then record.frame.Visible=false end
        end
        layer.Visible=next(seen)~=nil
    end
    local warned=false
    local markerStep="LucidFriendLabels"..utility.renderSuffix
    profiles.lifecycle.bindRender(markerStep,Enum.RenderPriority.Last.Value+11,function(dt)
        -- No renderer scan when the list is empty. Keep marker motion consistent.
        if not settings.friendMarksEnabled or not next(friends.ids) then
            if layer.Visible or (not next(friends.ids) and next(markers)) then friends.hide() end
            friends.visibleEntities=nil;elapsed=0; return
        end
        elapsed=elapsed+dt
        local ok,err=pcall(tick)
        if not ok then
            friends.hide()
            if not warned then warned=true; warn("[LUCID Friend Markers]",err) end
        else warned=false end
    end)
    profiles.lifecycle.onUnload(function()
        profiles.lifecycle.unbindRender(markerStep)
        utility.toggleFriendMark=nil; friends.hide=nil; friends.playerFor=nil
        table.clear(markers)
        layer:Destroy()
    end)
end)()

-- === COMBAT CHECK PROBE ===
utility.combatCheckProbe = function()
    local function read(fn)
        local ok2, value = pcall(fn)
        if not ok2 then return "ERR:" .. string.sub(tostring(value), 1, 38) end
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

-- === AIRSTUCK ===
;(function()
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
        utility.mobileAir.Text = anchor and "RELEASE" or utility.keyCaption("AIR",settings.airUseKey)
        utility.mobileAir.BackgroundColor3 = anchor and profiles.hudPalette.accentDark or profiles.hudPalette.glass
        utility.mobileAir.TextColor3 = anchor and profiles.hudPalette.accent or profiles.hudPalette.text
        utility.mobileAir.Visible = utility.layoutEditing or (armed and not menuOpen)
    end

    local function release(message)
        if anchor then
            local ok2, err = pcall(M.Movement.setGuidePosition, nil)
            if not ok2 then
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
    utility.webAirBusy = function() return anchor~=nil end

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
        local ok2, entities = pcall(M.Entities.getEntityViewList_5)
        if not ok2 or type(entities) ~= "table" then return false, "Aim at target / list error" end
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
        local ok2, reason = available()
        if not ok2 then paint(reason); return end
        local position = M.Movement.getPosition()
        local velocity = M.Movement.getVelocity()
        if M.Movement.isOnGround() or not finiteVector(position) or not finiteVector(velocity)
            or math.abs(velocity.Y) <= 0.003 then paint("Jump before enabling"); return end
        if not M.Physics.isHullFree(position, M.Movement.getPose()) then
            paint("Blocked position"); return
        end
        if utility.stopWebWalk then utility.stopWebWalk() end
        M.Movement.setGuidePosition(position)
        anchor = position
        deadline = time() + 3
        paint("Holding / normal damage")
    end

    local function guarded(action)
        local ok2, err = pcall(action)
        if not ok2 then
            armed = false
            release("Runtime error / see console")
            warn("[LUCID AirStuck]", err)
        end
    end

    profiles.binds.connect(utility.airButton, function()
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

    profiles.lifecycle.connect(utility.mobileAir.Activated, function() guarded(activate) end)

    profiles.binds.shortcuts.airUseKey.keyCallback = function() guarded(activate) end

    profiles.lifecycle.bindRender(STEP_AIR, Enum.RenderPriority.Camera.Value, function()
        guarded(function()
            utility.mobileAir.Visible = utility.layoutEditing or (armed and not menuOpen)
            if not anchor then utility.mobileAir.Text = utility.keyCaption("AIR",settings.airUseKey); return end
            if not armed or time() >= deadline then release(); return end
            local ok2, reason = available()
            if not ok2 then release(reason); return end
            local position = M.Movement.getPosition()
            if M.Movement.isOnGround() or not finiteVector(position)
                or (position - anchor).Magnitude > POSITION_TOLERANCE
                or not M.Physics.isHullFree(position, M.Movement.getPose()) then
                release("Position changed / released"); return
            end
        end)
    end)

    profiles.lifecycle.onUnload(function()
        armed = false
        release("Disabled")
        profiles.lifecycle.unbindRender(STEP_AIR)
        utility.releaseAir = nil
        utility.isAirHolding = nil
    end)

    paint("Disabled")
end)()

-- === AIM / TRIGGER ===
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

-- Last Hit is a target filter. It never schedules a second attack loop.
;(function()
    local focus
    local function caption(text)
        if utility.lastHitInfo.Text~=text then utility.lastHitInfo.Text=text end
    end
    local function duration()
        return math.clamp(math.floor(tonumber(settings.lastHitSeconds) or 2),1,10)
    end
    local function reset()
        focus=nil
        caption(settings.lastHitOn and (settings.lastHitMode.." · "..duration().." с") or "Выключено")
    end
    utility.resetLastHit=reset
    local function playerKey(entity)
        local p=entity.player
        if typeof(p)=="Instance" and p:IsA("Player") then return p.UserId end
        if type(p)=="table" then return p.UserId or p.userId or p.Name end
        return tonumber(p) or p
    end
    local function current()
        local t=focus
        if not t then return end
        local now=time()
        if not settings.lastHitOn or menuOpen or utility.layoutEditing or now>=t.untilTime
            or not M.Physics.isWorldLoaded() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
            reset();return
        end
        local e=M.Entities.getEntityView(t.id)
        if not e or e.id~=t.id or playerKey(e)~=t.player or (type(e.health)=="number" and e.health<=0)
            or not utility.isAttackTarget(e) then reset();return end
        return t
    end
    function utility.lastHitTarget()
        local t=current()
        return t and t.id
    end
    function utility.lastHitWait(e)
        local t=current()
        if not t then return end
        if e.id~=t.id or playerKey(e)~=t.player then return "Last Hit · другая цель" end
        if t.ready and time()<t.ready then return "Last Hit · пауза" end
    end
    function utility.recordLastHit(e)
        if not settings.lastHitOn or e.id==nil then return end
        local delay=settings.lastHitMode=="Задержка"
        -- Repeated strikes within a hold must not extend it forever.
        if not delay and focus and time()<focus.untilTime then return end
        local deadline=time()+duration()
        focus={id=e.id,player=playerKey(e),ready=delay and deadline or nil,
            untilTime=deadline+(delay and 2 or 0)}
    end
    local nextPaint=0
    profiles.lifecycle.connect(RunService.Heartbeat,function()
        if not focus or time()<nextPaint then return end
        local now=time()
        nextPaint=now+.10
        local t=current()
        if not t then return end
        local left=math.max(0,(t.ready or t.untilTime)-now)
        if t.ready and left<=0 then caption("Повтор готов")
        else caption(string.format("%s · %.1f с",t.ready and "Пауза" or "Цель",left)) end
    end)
    profiles.lifecycle.connect(Players.LocalPlayer.CharacterAdded,reset)
    profiles.lifecycle.onUnload(function() focus=nil end)
    reset()
end)()

-- Walking in web blocks and while eating. No direct writes to velocity or collision settings.
;(function()
    local actor,normal,owned,slowed
    local defaultWalk=game:GetService("StarterPlayer").CharacterWalkSpeed
    local inside,elapsed=false,0
    local function report(s)
        if utility.noSlowInfo.Text~=s then utility.noSlowInfo.Text=s end
    end
    local function release()
        if owned and actor and actor.Parent and actor.WalkSpeed==owned and slowed then
            actor.WalkSpeed=slowed
        end
        owned,slowed=nil,nil
    end
    local function reset()
        release()
        actor,normal=nil,nil
        inside=false
        elapsed=0
    end
    local function web(s)
        if type(s)~="string" or #s>80 then return false end
        local n=s:lower():gsub("[^%w]","")
        return n=="web" or n=="cobweb" or n=="minecraftcobweb" or n=="spiderweb"
            or n=="cobwebblock" or n=="blockcobweb" or n=="webblock"
    end
    local function webInfo(t)
        if type(t)~="table" then return web(t) end
        return t.isCobweb==true or t.isWeb==true or t.cobweb==true or web(t.blockId) or web(t.id)
            or web(t.kind) or web(t.name) or web(t.type) or web(t.blockType) or web(t.itemId)
            or web(t.displayName) or web(t.model)
    end
    local function webPart(p)
        if not p then return false end
        if web(p.Name) then return true end
        if typeof(p)~="Instance" then return false end
        if p:GetAttribute("IsCobweb")==true or web(p:GetAttribute("BlockId"))
            or web(p:GetAttribute("BlockType")) or web(p:GetAttribute("BlockName")) then return true end
        if p.Parent and p.Parent:IsA("Model") and web(p.Parent.Name) then return true end
        return false
    end
    local function overlaps()
        local blocks=M.Blocks
        local pos=M.Movement.getPosition()
        local u=M.Config.studsPerBlock
        if typeof(pos)~="Vector3" or type(u)~="number" or u<=0 then return nil end
        local height=M.Physics.getPoseHeight(M.Movement.getPose())
        if type(height)~="number" or height<=.1 then return nil end
        local r=math.clamp((tonumber(M.Physics.PLAYER_WIDTH) or .6)*.5-.01,.1,.49)
        local foot=pos*u
        local a=foot+Vector3.new(-r,.025,-r)*u
        local b=foot+Vector3.new(r,height-.025,r)*u
        if blocks and type(blocks.getOverlappingParts)=="function" then
            local entries=blocks.getOverlappingParts(a,b)
            for _,entry in ipairs(entries) do
                local part=entry.part
                if webInfo(entry) or webInfo(entry.info) or webInfo(entry.block) or webPart(part) then return true end
                if part and type(blocks.getBlockInfo)=="function" and not entry.info then
                    local ok,info=pcall(blocks.getBlockInfo,part)
                    if ok and webInfo(info) then return true end
                end
            end
        end
        -- Some non-solid blocks are absent from the controller's collision list.
        if workspace.GetPartBoundsInBox and workspace.CurrentCamera then
            for _,p in ipairs(workspace:GetPartBoundsInBox(CFrame.new((a+b)*.5),b-a)) do
                if webPart(p) and not p:FindFirstAncestorWhichIsA("Tool") and not p:IsDescendantOf(workspace.CurrentCamera)
                    and (not Players.LocalPlayer.Character or not p:IsDescendantOf(Players.LocalPlayer.Character)) then
                    return true
                end
            end
            return false
        end
        if blocks then return false end
    end
    -- The selected item alone is not a use signal. Only check food during use.
    local edible={
        apple=true,goldenapple=true,enchantedgoldenapple=true,gapple=true,
        bread=true,carrot=true,goldencarrot=true,potato=true,bakedpotato=true,poisonouspotato=true,
        beetroot=true,beetrootsoup=true,mushroomstew=true,rabbitstew=true,suspiciousstew=true,
        melon=true,melonslice=true,sweetberries=true,glowberries=true,chorusfruit=true,
        pumpkinpie=true,cookie=true,driedkelp=true,rottenflesh=true,spidereye=true,
        porkchop=true,cookedporkchop=true,beef=true,steak=true,cookedbeef=true,
        mutton=true,cookedmutton=true,chicken=true,cookedchicken=true,rabbit=true,cookedrabbit=true,
        cod=true,cookedcod=true,salmon=true,cookedsalmon=true,tropicalfish=true,pufferfish=true
    }
    local function foodKey(v)
        if type(v)~="string" or #v>90 then return "" end
        return (v:lower():gsub("^minecraft:",""):gsub("[^%w]",""))
    end
    local function eating()
        if settings.noSlowFood~="Вкл" then return false end
        local stack=M.Inventory.getSelectedStack()
        if type(stack)~="table" or (stack.count and stack.count<=0) then return false end
        local id=stack.itemId
        local info=M.Inventory.getSelectedItemInfo()
        if type(info)~="table" then info=M.Items and M.Items[id] end
        if type(info)~="table" then info={} end
        local action=foodKey(info.useAction or info.useAnimation)
        local kind=foodKey(info.kind)
        if action=="drink" or action=="block" or action=="bow" or kind=="shield" or kind=="bow"
            or kind=="crossbow" or kind=="potion" or kind=="sword" or kind=="trident" then return false end
        if action=="eat" or kind=="food" or kind=="edible" or info.edible==true or info.isFood==true
            or info.food==true or type(info.food)=="table" or (type(info.nutrition)=="number" and info.nutrition>0) then return true end
        if edible[foodKey(id)] or edible[kind] or edible[foodKey(info.heldModel)]
            or edible[foodKey(info.name)] or edible[foodKey(info.displayName)] then return true end
        return id~=nil and settings.appleBinding~="" and utility.cosmeticKind and utility.cosmeticKind(info,id)=="apple" or false
    end
    -- Choose one cause. Eating in a web must never apply two steps.
    local function reason()
        if M.Movement.isUsingItem() then
            if eating() then return "Еда" end
            return "Пауза"
        end
        -- Some touch controllers report the held use action before the
        -- movement controller publishes isUsingItem. Still require real food.
        if UserInputService.TouchEnabled and settings.noSlowFood=="Вкл"
            and M.Keybind and type(M.Keybind.isActionDown)=="function" then
            local ok,held=pcall(M.Keybind.isActionDown,"useItem")
            if ok and held==true and eating() then return "Еда" end
        end
        if settings.noSlowWeb=="Вкл" then
            local inWeb=overlaps()
            if inWeb==nil then return "Нет данных блоков" end
            if inWeb then return "Паутина" end
        end
    end
    local function idleText()
        if settings.noSlowWeb=="Вкл" then
            return settings.noSlowFood=="Вкл" and "Еда + паутина" or "Ожидание паутины"
        end
        return settings.noSlowFood=="Вкл" and "Ожидание еды" or "Выбери еду или паутину"
    end
    -- Block controller path for characters that do not use Roblox Humanoids.
    local guide=false
    local baseSpeed=4.3
    local probePos,previous,travelFrom,travelDir,destination,travelAmount
    local probeTime,travelTime=0,0
    local failed,focusLost=false,false
    local lastResult,activeCause
    local function stopWalk()
        if guide then
            local ok=pcall(M.Movement.setGuidePosition,nil)
            if ok then guide=false end
        end
        travelFrom,travelDir,travelTime,destination,travelAmount=nil,nil,0,nil,nil
    end
    utility.stopWebWalk=stopWalk
    local function clearWalk()
        stopWalk()
        previous,probePos,probeTime=nil,nil,0
        failed=false
        baseSpeed=4.3
        lastResult,activeCause=nil,nil
    end
    local function flat(v) return Vector3.new(v.X,0,v.Z) end
    -- PC keyboard, Roblox touch controls and the game's own movement buttons.
    local controls,controlsLoading,controlsRetry=nil,false,0
    local joystickTouch,joystickOrigin,joystickDelta,joystickRadius=nil,nil,nil,70
    local function clearJoystick()
        joystickTouch,joystickOrigin,joystickDelta=nil,nil,nil
    end
    local function keyboardMove()
        local K=Enum.KeyCode
        local input=UserInputService
        return (input:IsKeyDown(K.D) and 1 or 0)-(input:IsKeyDown(K.A) and 1 or 0),
            (input:IsKeyDown(K.W) and 1 or 0)-(input:IsKeyDown(K.S) and 1 or 0)
    end
    local function actionDown(keys)
        if not M.Keybind or type(M.Keybind.isActionDown)~="function" then return false end
        for _,name in ipairs(keys) do
            local ok,down=pcall(M.Keybind.isActionDown,name)
            if ok and down==true then return true end
        end
        return false
    end
    local moveActions={
        forward={"moveForward","forward","walkForward","move_forward"},
        back={"moveBackward","backward","moveBack","back","move_backward"},
        left={"moveLeft","left","strafeLeft","move_left"},
        right={"moveRight","right","strafeRight","move_right"}
    }
    local function loadControls()
        if controls or controlsLoading or time()<controlsRetry then return end
        controlsLoading=true;controlsRetry=time()+2
        profiles.lifecycle.spawn(function()
            local ok,result=pcall(function()
                local scripts=Players.LocalPlayer:FindFirstChild("PlayerScripts")
                local module=scripts and scripts:FindFirstChild("PlayerModule")
                if not module then return nil end
                local playerModule=require(module)
                return playerModule:GetControls()
            end)
            if ok and result and type(result.GetMoveVector)=="function" then controls=result end
            controlsLoading=false
        end)
    end
    local function readMove()
        local x,z=keyboardMove()
        if x~=0 or z~=0 then return x,z end
        if not UserInputService.TouchEnabled and not UserInputService.GamepadEnabled then return 0,0 end
        loadControls()
        if controls then
            local ok,v=pcall(function() return controls:GetMoveVector() end)
            if ok and typeof(v)=="Vector3" and v.X*v.X+v.Z*v.Z>.12*.12 then
                return v.X,-v.Z
            end
        end
        -- Custom touch buttons may be routed to the controller's action states
        -- instead of Roblox PlayerModule.
        x=(actionDown(moveActions.right) and 1 or 0)-(actionDown(moveActions.left) and 1 or 0)
        z=(actionDown(moveActions.forward) and 1 or 0)-(actionDown(moveActions.back) and 1 or 0)
        if x~=0 or z~=0 then return x,z end
        if joystickTouch and joystickDelta then
            return joystickDelta.X/joystickRadius,-joystickDelta.Y/joystickRadius
        end
        return 0,0
    end
    local function movementHeld()
        local x,z=readMove()
        return x*x+z*z>.12*.12
    end
    local function direction()
        local x,z=readMove()
        local amount=math.sqrt(x*x+z*z)
        if amount<=.12 then return end
        local forward=flat(M.Movement.getLookVector())
        if forward.Magnitude<.001 then
            local yaw=M.Camera.getYaw()
            forward=Vector3.new(-math.sin(yaw),0,-math.cos(yaw))
        else forward=forward.Unit end
        local right=Vector3.new(-forward.Z,0,forward.X)
        return (forward*z+right*x).Unit,math.min(1,amount)
    end
    local function stickAt(touch)
        local pg=Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end
        local ok,objects=pcall(function()
            return pg:GetGuiObjectsAtPosition(touch.Position.X,touch.Position.Y)
        end)
        if not ok then return nil end
        for _,object in ipairs(objects) do
            local current=object
            while current and current~=pg do
                local n=current.Name:lower():gsub("[^%w]","")
                if current:IsA("GuiObject") and (n:find("thumbstick",1,true) or n:find("joystick",1,true))
                    and not n:find("camera",1,true) then
                    return current
                end
                current=current.Parent
            end
        end
    end
    profiles.lifecycle.connect(UserInputService.TouchStarted,function(touch)
        if joystickTouch or not settings.noSlowOn or menuOpen or utility.layoutEditing or focusLost then return end
        local stick=stickAt(touch)
        if not stick then return end
        joystickTouch=touch
        joystickOrigin=Vector2.new(touch.Position.X,touch.Position.Y)
        joystickDelta=Vector2.zero
        joystickRadius=math.clamp(math.min(stick.AbsoluteSize.X,stick.AbsoluteSize.Y)*.4,36,82)
    end)
    profiles.lifecycle.connect(UserInputService.TouchMoved,function(touch)
        if touch~=joystickTouch then return end
        joystickDelta=Vector2.new(touch.Position.X,touch.Position.Y)-joystickOrigin
    end)
    profiles.lifecycle.connect(UserInputService.TouchEnded,function(touch)
        if touch~=joystickTouch then return end
        clearJoystick()
        local x,z=keyboardMove()
        if x==0 and z==0 then stopWalk() end
    end)
    local function pauseWalk(message)
        stopWalk()
        previous,probePos,probeTime=nil,nil,0
        if message then report(message) end
    end
    local function stopOnCorrection(msg)
        pauseWalk(msg)
        settings.noSlowOn=false
        if profiles.switches and profiles.switches.noSlowOn then profiles.switches.noSlowOn(false,false) end
    end
    local function walk(dt)
        local m=M.Movement
        if type(m.setGuidePosition)~="function" or type(M.Physics.isHullFree)~="function" then
            pauseWalk("Нет управления шагом");return
        end
        if menuOpen or utility.layoutEditing or focusLost or utility.busy or UserInputService:GetFocusedTextBox()
            or M.Inventory.isOpen() or M.Keybind.isInputBlocked() or (utility.webAirBusy and utility.webAirBusy()) then
            pauseWalk(lastResult or "Блоки · пауза");return
        end
        if not m.isOnGround() or m.isGliding() or M.Keybind.isActionDown("jump")
            or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            pauseWalk("Блоки · пауза");return
        end
        local dir,amount=direction()
        if not dir then
            failed=false
            pauseWalk(lastResult or (UserInputService.TouchEnabled and "Блоки · ожидание стика" or "Блоки · ожидание WASD"));return
        end
        local pos=m.getPosition()
        if typeof(pos)~="Vector3" then pauseWalk("Нет позиции");return end
        if previous and (pos-previous).Magnitude>1.25 then
            if guide then stopOnCorrection("Откат · выключено") else pauseWalk("Смена позиции") end
            return
        end
        if guide and previous and travelDir and flat(pos-previous):Dot(travelDir)<-.08 then
            stopOnCorrection("Откат · выключено");return
        end
        previous=pos
        local cause=reason()
        if cause~=activeCause then
            activeCause=cause
            failed=false;lastResult=nil
            travelFrom,travelDir,travelTime,travelAmount=nil,nil,0,nil
        end
        if cause=="Пауза" or cause=="Нет данных блоков" then pauseWalk(cause);return end
        if not cause then
            stopWalk()
            failed=false
            -- Sample steady ground walking only. Never copy a jump or knockback.
            if not probePos or amount<.8 or (m.isSprinting and m.isSprinting()) then
                probeTime=0;probePos=pos
            else
                probeTime=probeTime+dt
                if probeTime>=.24 then
                    local speed=flat(pos-probePos).Magnitude/(probeTime*math.max(.8,amount))
                    if speed>=3 and speed<=6 then baseSpeed=speed end
                    probeTime=0;probePos=pos
                end
            end
            report(idleText())
            return
        end
        probePos=nil;probeTime=0
        if failed then return end
        if not travelFrom or travelDir:Dot(dir)<.85 or math.abs((travelAmount or amount)-amount)>.20 then
            if not travelFrom then lastResult=nil end
            travelFrom=pos;travelDir=dir;travelTime=0;travelAmount=amount
        else
            travelTime=travelTime+dt
            if travelTime>=.32 then
                local actual=flat(pos-travelFrom):Dot(travelDir)/travelTime
                local expected=baseSpeed*(travelAmount or amount)
                if actual<expected*.52 then stopOnCorrection("Шаг не принят");return end
                if actual>expected*1.35 then
                    failed=true
                    lastResult="Обычная скорость уже есть"
                    pauseWalk(lastResult);return
                end
                lastResult=string.format("%s · %.1f бл/с",cause,actual)
                travelFrom=pos;travelDir=dir;travelTime=0;travelAmount=amount
            end
        end
        -- If the controller has also moved the player, count that progress
        -- toward this step. Do not accumulate a backlog of deferred motion.
        local extra=destination and math.max(0,flat(pos-destination):Dot(dir)) or 0
        local distance=math.min(baseSpeed*amount*dt,.25)-extra
        if distance<=.0001 then
            stopWalk()
            report("Обычная ходьба")
            return
        end
        local nextPos=pos+dir*distance
        local pose=m.getPose()
        if not M.Physics.isHullFree(nextPos,pose) then
            pauseWalk("Блоки · препятствие");return
        end
        guide=true;destination=nextPos
        local accepted=m.setGuidePosition(nextPos)
        if accepted==false then
            stopOnCorrection("Шаг не принят");return
        end
        report(lastResult or (cause.." · проверка"))
    end
    local function step(dt)
        local char=Players.LocalPlayer.Character
        local h=char and char:FindFirstChildOfClass("Humanoid")
        if actor~=h then reset();clearWalk();actor=h end
        if not M.Physics.isWorldLoaded() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Camera.isViewDetached() then
            reset();clearWalk();report("Пауза");return
        end
        if not h then walk(dt);return end
        if h.Health<=0 or h.Sit or h.PlatformStand then reset();report("Пауза");return end
        local cause=reason()
        if cause=="Пауза" or cause=="Нет данных блоков" then release();report(cause);return end
        local speed=h.WalkSpeed
        if not cause then
            -- Do not reapply the previous slowdown after leaving the web or finishing food.
            owned,slowed=nil,nil
            if speed>0 and not M.Movement.isGliding() then
                if not inside or not normal or speed>=normal then
                    normal=defaultWalk>0 and math.min(defaultWalk,speed) or speed
                end
            end
            inside=false
            report(idleText())
            return
        end
        inside=true
        if speed<=0 or M.Movement.isGliding() then
            release();report("Пауза");return
        end
        if not normal and defaultWalk>0 then normal=defaultWalk end
        if not normal then report("Нет скорости ходьбы");return end
        if speed<normal then
            slowed=speed;owned=normal
            h.WalkSpeed=normal
        elseif speed~=owned then
            owned,slowed=nil,nil
        end
        report(cause..(owned and " · обычный шаг" or " · без изменения"))
    end
    local function refresh(dt)
        if not settings.noSlowOn then reset();clearWalk();report("Выключено");return end
        local ok=pcall(step,math.min(dt or 0,.065))
        if not ok then
            reset();clearWalk();report("Движение недоступно")
        end
    end
    utility.refreshWeb=function()
        reset();clearWalk();clearJoystick()
        if not settings.noSlowOn then report("Выключено");return end
        local char=Players.LocalPlayer.Character
        if char and char:FindFirstChildOfClass("Humanoid") then refresh(0)
        else report(idleText()) end
    end
    profiles.lifecycle.connect(RunService.Heartbeat,function(dt)
        if not settings.noSlowOn or (settings.noSlowFood~="Вкл" and settings.noSlowWeb~="Вкл") then return end
        if guide and (focusLost or menuOpen or utility.layoutEditing or UserInputService:GetFocusedTextBox()
            or not movementHeld()) then
            stopWalk()
        end
        elapsed=elapsed+dt
        local interval=actor and .05 or (guide and 1/30 or .05)
        if elapsed>=interval then
            local delta=elapsed;elapsed=0
            refresh(delta)
        end
    end)
    profiles.lifecycle.connect(UserInputService.WindowFocusReleased,function() focusLost=true;clearJoystick();pauseWalk() end)
    profiles.lifecycle.connect(UserInputService.WindowFocused,function() focusLost=false end)
    profiles.lifecycle.connect(Players.LocalPlayer.CharacterAdded,function() clearJoystick();reset();clearWalk() end)
    profiles.lifecycle.onUnload(function() clearJoystick();reset();clearWalk() end)
    utility.refreshWeb()
end)()

;(function()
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
    utility.resolveLookSetter = resolveLookSetter
end)()

function profiles.action(key, control, read, toggle)
    profiles.actions[key] = {read = read, toggle = toggle}
    profiles.binds.connect(control, toggle)
    if key=="aim" or key=="trigger" then utility.syncTouch() end
end

;(function()
    local function setAim(value)
        aimEnabled = false
        lastAimTarget = nil
        if value then
            local setter, reason = utility.resolveLookSetter()
            if not setter then
                paintAim(false, true)
                utility.syncTouch()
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
        utility.syncTouch()
        aimStatus.Text = aimEnabled and "Finding target" or "Aim disabled"
    end
    utility.setAim = setAim
end)()

profiles.action("aim", aimButton, function() return aimEnabled == true end, function()
    utility.setAim(not aimEnabled)
end)

;(function()
    function utility.pickAimTarget(eye,range,item,checkReach,lockedId)
        local function candidate(entity,maxDistance)
            if not utility.isAttackTarget(entity) or typeof(entity.position)~="Vector3" then return nil end
            if checkReach then
                local player=Players.LocalPlayer
                local p=entity.player
                if entity.id==nil or type(entity.health)~="number" or entity.health<=0
                    or p==player or p==player.UserId or p==player.Name or p==tostring(player.UserId)
                    or (type(p)=="table" and (p.UserId==player.UserId or p.userId==player.UserId)) then return nil end
            end
            local height=M.Physics.getPoseHeight(entity.pose)*(entity.scale or 1)
            local point=entity.position+Vector3.new(0,height*.55,0)
            local delta=point-eye
            local distance=delta.Magnitude
            if distance>=1e-6 and distance<=maxDistance
                and M.Physics.getBlockHitDistance(eye,delta.Unit,distance)==nil
                and (not checkReach or M.Combat.isInItemRange(item,point)) then
                return point,distance
            end
        end
        local focusId=utility.lastHitTarget()
        lockedId=focusId or lockedId
        if lockedId~=nil then
            local entity=M.Entities.getEntityView(lockedId)
            local point,distance=candidate(entity,range)
            if point then return entity,point,distance end
            if focusId~=nil then return nil end
        end
        local nearest,bestPoint,bestDistance=nil,nil,range
        for _,entity in pairs(M.Entities.getEntityViewList_5()) do
            local point,distance=candidate(entity,bestDistance)
            if point then nearest,bestPoint,bestDistance=entity,point,distance end
        end
        return nearest,bestPoint,bestDistance
    end
    function utility.aimAngles(eye,point)
        local offset=point-eye
        local horizontal=Vector3.new(offset.X,0,offset.Z).Magnitude
        return math.atan2(-offset.X,-offset.Z),math.atan2(offset.Y,horizontal)
    end
    local function aimTick(dt)
        lastAimTarget = nil
        if utility.auraEnabled then return "Kill Aura active" end
        if utility.busy or menuOpen or utility.layoutEditing then return "Paused / menu" end
        if M.Inventory.isOpen() or M.Keybind.isInputBlocked() then return "Input blocked" end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
            return "Aim unavailable"
        end
        if utility.mouseInputFree() then return "Mouse unlocked" end
        if not lookSetter then return "Setter unavailable" end
        local eye = M.Movement.getEyePosition_5()
        local nearest,bestPoint,bestDistance=utility.pickAimTarget(eye,utility.combatRange("aimRange"),nil,false,nil)
        if not nearest then return "No visible target" end
        lastAimTarget=nearest
        local yaw,pitch=utility.aimAngles(eye,bestPoint)
        local currentYaw, currentPitch = M.Camera.getYaw(), M.Camera.getPitch()
        local deltaYaw = (yaw - currentYaw + math.pi) % (2 * math.pi) - math.pi
        local pace=settings.aimFeel=="Soft" and 7 or settings.aimFeel=="Fast" and 17 or AIM_SMOOTH
        local alpha=1-math.exp(-pace*math.clamp(dt,0,.05))
        lookSetter(currentYaw + deltaYaw * alpha, currentPitch + (pitch - currentPitch) * alpha)
        return utility.targetKind(nearest) .. ": " .. string.format("%.1f blocks", bestDistance)
    end
    utility.aimTick = aimTick

    profiles.lifecycle.bindRender(utility.aimStep, Enum.RenderPriority.Camera.Value - 1, function(dt)
        if not aimEnabled then return end
        local success, result = pcall(aimTick, dt)
        if success then
            profiles.performance.text(aimStatus,result)
        else
            utility.setAim(false)
            paintAim(false, true)
            aimStatus.Text = "See console"
            warn("[DummyAim]", result)
        end
    end)
    profiles.lifecycle.onUnload(function()
        profiles.lifecycle.unbindRender(utility.aimStep)
    end)
end)()

;(function()
    local function setEnabled(value)
        if not value and not utility.auraEnabled then utility.resetLastHit() end
        if not value and utility.restoreBlade then pcall(utility.restoreBlade) end
        enabled = value
        lastAirTime = -math.huge
        paintTrigger(enabled, false)
        utility.syncTouch()
        status.Text = enabled and "Aim at target" or "Disabled"
    end
    utility.setEnabled = setEnabled
end)()

profiles.action("trigger", button, function() return enabled == true end, function()
    utility.setEnabled(not enabled)
end)
utility.setEnabled(false)

;(function()
    local swap,waitUntil=nil,0
    local function isShield(stack)
        local id=stack
        if type(stack)=="table" then
            if stack.kind=="shield" then return true end
            id=stack.itemId or stack.id
        end
        if type(id)~="string" and type(id)~="number" then return false end
        local item=M.Items and M.Items[id]
        if item and item.kind=="shield" then return true end
        local name=tostring(id):lower()
        return name=="shield" or name:match("[_:]shield$")~=nil
    end
    local function blocking(e)
        if e.shieldDisabled==true or e.shieldBroken==true then return false end
        if type(e.isBlockingWithShield)=="boolean" then return e.isBlockingWithShield end
        if type(e.shieldRaised)=="boolean" then return e.shieldRaised end
        if type(e.isShieldBlocking)=="boolean" then return e.isShieldBlocking end
        if e.isBlocking==false or e.blocking==false then return false end
        local use=e.usingItem or e.activeItem or e.useItem
        if isShield(use) and (e.isUsingItem==true or e.isBlocking==true or e.blocking==true) then return true end
        if e.isBlocking==true or e.blocking==true or e.useAction=="block" then
            return isShield(e.offhand) or isShield(e.offhandStack) or isShield(e.offHand)
                or isShield(e.mainhand) or isShield(e.heldItem) or isShield(e.mainHand)
        end
        if e.isUsingItem==true then
            if e.activeHand=="offhand" then return isShield(e.offhand or e.offhandStack or e.offHand) end
            if e.activeHand=="mainhand" then return isShield(e.mainhand or e.heldItem or e.mainHand) end
        end
        return false
    end
    local function restoreSword()
        local t=swap
        swap=nil
        if not t then return end
        waitUntil=time()+.25
        if M.Inventory.getSelectedSlot_5()==t.axe then
            local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
            if slots and slots[t.sword] and slots[t.sword].itemId==t.id then M.Inventory.selectSlot_5(t.sword) end
        end
    end
    utility.restoreBlade=restoreSword
    profiles.lifecycle.onUnload(function()pcall(restoreSword)end)
    local function tryAxe(target)
        if settings.shieldMode~="On" or not enabled or time()<waitUntil or not M.Items then return end
        if blocking(target)~=true or not target.id then return end
        local current=M.Inventory.getSelectedItemInfo()
        if not current or current.kind~="sword" then return end
        local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
        local selected=M.Inventory.getSelectedSlot_5()
        if not slots or not slots[selected] then waitUntil=time()+.20;return end
        for i=1,9 do
            local a=slots[i]
            local item=a and M.Items[a.itemId]
            if a and (a.count or 0)>0 and ((item and (item.kind=="axe" or item.toolType=="axe")) or tostring(a.itemId):lower():match("_axe$")) then
                swap={target=target.id,sword=selected,id=slots[selected].itemId,axe=i,axeId=a.itemId,at=time()}
                M.Inventory.selectSlot_5(i)
                return "Топор · щит"
            end
        end
        waitUntil=time()+.20
    end
    local function checkSwap()
        if not swap then return end
        if not enabled or settings.shieldMode~="On" or menuOpen or utility.layoutEditing or utility.busy
            or utility.auraEnabled or M.Inventory.isOpen() or M.Keybind.isInputBlocked() or not M.Physics.isWorldLoaded()
            or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or utility.mouseInputFree() then restoreSword();return end
        local target,_,hit=M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
        if not target or target.id~=swap.target or not utility.isAttackTarget(target) or blocking(target)~=true then restoreSword();return end
        local i=M.Inventory.getSelectedSlot_5()
        if i==swap.sword and not swap.ready and time()-swap.at<.25 then return "Выбор топора" end
        local stack=M.Inventory.getSelectedStack()
        if i~=swap.axe or not stack or stack.itemId~=swap.axeId then swap=nil;waitUntil=time()+.4;return "Слот изменён" end
        swap.ready=true;swap.hit=hit
        return nil,target
    end
    local function tick(maceMode,auto,checked)
        if utility.auraEnabled and (not auto or auto.owner~="aura") then return "Kill Aura active" end
        if time()-(utility.lastAuraAttackAt or -math.huge)<.10 then return "Aura cooldown" end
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
        if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool() then return "Busy" end
        local pending=M.Combat.hasPendingSwing()
        if pending and (auto or maceMode or settings.shieldMode~="On" or swap) then return "Busy" end

        local range = auto and auto.range or utility.combatRange("triggerRange")
        local target, hit
        if checked then target,hit=checked,swap and swap.hit
        else
            local entity,_,position=M.Combat.getTargetedEntity_5(range)
            target,hit=entity,position
        end
        if not target or typeof(hit) ~= "Vector3" or not utility.isValidTarget(target) then
            return "Aim at target"
        end
        local friendState=utility.friendAttackState(target)
        if friendState==true then return "Friend / skipped" end
        if friendState==nil then return "Player identity unavailable" end
        if auto and target.id~=auto.id then return "Aligning target" end
        if settings.lastHitOn and not maceMode then
            local hold=utility.lastHitWait(target)
            if hold then return hold end
        end
        local eye = M.Movement.getEyePosition_5()
        if typeof(eye) ~= "Vector3" or not ((hit - eye).Magnitude <= range + 0.0001) then
            return "Out of search range"
        end

        -- A raised shield changes the selected tool immediately. Strikes still
        -- use the same range, charge, pending-swing and friend checks as Trigger.
        if not auto and not maceMode and not swap and settings.shieldMode=="On"
            and not M.Movement.isGliding() and blocking(target) then
            local held=M.Inventory.getSelectedItemInfo()
            if held and held.kind=="sword" and M.Combat.isInItemRange(held,hit) then
                local changed=tryAxe(target)
                if changed then return changed end
            end
        end
        if pending then return "Busy" end
        -- Sprint/forward movement no longer pauses Trigger.
        -- Native attack and falling/charge conditions still apply.
        local gliding = M.Movement.isGliding()
        if gliding then return "Stop glide" end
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

        if auto and auto.criticalOnly and mode~="Falling attack" then return "Waiting for critical descent" end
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
        if time()-(utility.lastCombatAttackAt or -math.huge)<.035 then return "Attack cooldown" end
        -- Recheck immediately before the actual attack, not only at target acquisition.
        if not utility.isAttackTarget(target) then return "Friend / skipped" end
        M.Viewmodel.swing_5()
        if not utility.isAttackTarget(target) then return "Friend / skipped" end
        utility.lastCombatAttackAt=time()
        M.Network.Fire("client_request_attack_5",
            target.id,
            hit - target.position,
            M.Entities.getLastUpdateTick(),
            target.position,
            M.Camera.getLookTurn(),
            target.fromUpdateTick)
        M.History.addAttack_5()
        M.Strength.resetAttackAndSwitchTickers()
        if not maceMode then utility.recordLastHit(target) end
        if maceMode then utility.lastMace = time() end
        return swap and "Топор · удар по щиту" or maceMode and ("Mace / " .. mode) or mode
    end
    utility.tick = tick

    profiles.action("mace", utility.maceButton, function() return utility.maceEnabled == true end, function()
        utility.maceEnabled = not utility.maceEnabled
        utility.lastMace = -math.huge
        utility.paintMace(utility.maceEnabled, false)
        utility.maceStatus.Text = utility.maceEnabled and "Hold mace" or "Disabled"
    end)

    profiles.lifecycle.bindRender(utility.triggerStep, Enum.RenderPriority.Camera.Value + 3, function()
        local checked
        if swap then
            local ok,msg,entity=pcall(checkSwap)
            checked=entity
            if not ok then pcall(restoreSword);return end
            if msg then profiles.performance.text(status,msg);return end
        end
        if not enabled and not utility.maceEnabled then return end
        local success, result = pcall(function()
            local item = M.Inventory.getSelectedItemInfo()
            local maceMode = utility.maceEnabled and item and item.kind == "mace"
            if utility.maceEnabled and not maceMode then utility.maceStatus.Text = "Hold mace" end
            if not enabled and not maceMode then return end
            local message = tick(maceMode,nil,checked)
            if maceMode then profiles.performance.text(utility.maceStatus,message) end
            if enabled then profiles.performance.text(status,message) end
        end)
        if not success then
            utility.setEnabled(false)
            utility.maceEnabled = false
            utility.paintMace(false, true)
            utility.maceStatus.Text = "Runtime error: see console"
            paintTrigger(false, true)
            status.Text = "Runtime error: see console"
            warn("[DummyTrigger]", result)
        end
    end)
    profiles.lifecycle.onUnload(function()
        profiles.lifecycle.unbindRender(utility.triggerStep)
    end)
end)()

-- === KILL AURA: no forced rotation by default, verified native criticals ===
;(function()
    local active=false
    local STEP="LucidKillAura"..utility.renderSuffix
    local JUMP_STEP=STEP.."Jump"
    local setter,lockId,aimAt,aimTick,savedYaw,savedPitch,returnYaw,returnPitch,returnAt
    local nextScan,nextJump,nextAttack=0,0,0
    local jumpQueued=false
    local jumpIssued=nil
    local pending=nil
    local resultUntil,resultMessage=0,nil
    utility.auraEnabled=false
    utility.auraOwnsAim=false

    local function message(text)
        if utility.auraStatus.Text~=text then utility.auraStatus.Text=text end
    end
    local function clearAim(restore)
        if restore and settings.auraCameraMode=="Smooth" and settings.auraReturnView=="On"
            and savedYaw~=nil and savedPitch~=nil then
            returnYaw,returnPitch,returnAt=savedYaw,savedPitch,time()
        end
        savedYaw,savedPitch=nil,nil
        lockId,aimAt,aimTick=nil,nil,nil
        utility.auraOwnsAim=false
    end
    local function clearReturn()
        returnYaw,returnPitch,returnAt=nil,nil,nil
    end
    local function pause(text)
        jumpQueued=false
        clearAim(false);clearReturn()
        return text
    end
    local function setAura(value,fault)
        utility.resetLastHit()
        active=value==true;utility.auraEnabled=active
        clearAim(false);clearReturn()
        jumpQueued=false;jumpIssued=nil;pending=nil;setter=nil
        nextScan,nextJump,nextAttack=0,0,0
        resultUntil,resultMessage=0,nil
        utility.paintAura(active,fault==true)
        message(active and "Finding target / fixed view" or "Disabled")
    end
    local function valid(entity)
        if type(entity)~="table" or entity.id==nil or typeof(entity.position)~="Vector3"
            or type(entity.health)~="number" or entity.health<=0 or not utility.isAttackTarget(entity) then return false end
        local p=entity.player
        local player=Players.LocalPlayer
        return p~=player and p~=player.UserId and p~=player.Name and p~=tostring(player.UserId)
            and not (type(p)=="table" and (p.UserId==player.UserId or p.userId==player.UserId))
    end
    local function context()
        if menuOpen or utility.layoutEditing or utility.busy then return "Paused / menu" end
        if M.Inventory.isOpen() or M.Keybind.isInputBlocked() or utility.mouseInputFree() or UserInputService:GetFocusedTextBox()~=nil then return "Input blocked" end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then return "Unavailable" end
        if M.Movement.isGliding() or (utility.isAirHolding and utility.isAirHolding()) then return "Wait for normal descent" end
        if M.PvpArea and not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then return "Combat disabled here" end
    end
    local function nativeTarget(eye,item,range)
        local entity,_,hit=M.Combat.getTargetedEntity_5(range)
        if not valid(entity) or typeof(hit)~="Vector3" or (hit-eye).Magnitude>range
            or not M.Combat.isInItemRange(item,hit) then return nil end
        local focusId=utility.lastHitTarget()
        if focusId~=nil and entity.id~=focusId then return nil end
        return entity,hit
    end
    local function stepLook(yaw,pitch,dt)
        local currentYaw,currentPitch=M.Camera.getYaw(),M.Camera.getPitch()
        local delta=(yaw-currentYaw+math.pi)%(2*math.pi)-math.pi
        local pitchDelta=pitch-currentPitch
        if math.abs(delta)<.012 and math.abs(pitchDelta)<.012 then return true end
        local alpha=1-math.exp(-11*math.clamp(dt,0,.06))
        setter(currentYaw+delta*alpha,currentPitch+pitchDelta*alpha)
        return false
    end
    local function observeDamage(now)
        if not pending then return nil end
        local current=M.Entities.getEntityView(pending.id)
        if current and type(current.health)=="number" and current.health<pending.hp then
            local delta=pending.hp-current.health
            pending=nil;resultMessage="Damage observed: "..string.format("%.1f",delta);resultUntil=now+.25
            return resultMessage
        end
        if now>=pending.deadline then
            pending=nil;resultMessage="Damage not confirmed";resultUntil=now+.45
            return resultMessage
        end
        return "Waiting for damage update"
    end
    local function queueJump(now)
        if settings.auraAutoJump~="On" then return "Jump for critical" end
        if M.Keybind.isActionDown("jump") then return "Jump key held" end
        if M.Keybind.isActionBlocked("jump") then return "Native jump blocked" end
        if jumpQueued then return "Jump queued" end
        if jumpIssued and now-jumpIssued<.42 then return "Waiting for lift-off" end
        if now<nextJump then return "Jump cooldown" end
        jumpQueued=true
        return jumpIssued and "Retrying native jump" or "Jump queued"
    end
    local function jumpStep()
        if not active or not jumpQueued then return end
        jumpQueued=false
        if settings.auraAutoJump~="On" or context() or not M.Movement.isOnGround()
            or M.Keybind.isActionDown("jump") or M.Keybind.isActionBlocked("jump")
            or M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool() then return end
        local eye=M.Movement.getEyePosition_5()
        if typeof(eye)~="Vector3" then return end
        local item=M.Inventory.getSelectedItemInfo()
        local range=utility.combatRange("auraRange")
        local target
        if settings.auraCameraMode=="Smooth" then target=utility.pickAimTarget(eye,range,item,true,nil)
        else target=nativeTarget(eye,item,range) end
        if not valid(target) or utility.lastHitWait(target) then return end
        M.Keybind.pressAction_5("jump")
        jumpIssued=time();nextJump=jumpIssued+.55
        message("Jump requested")
    end
    local function update(dt)
        local now=time()
        local reason=context()
        if reason then return pause(reason) end
        local smooth=settings.auraCameraMode=="Smooth"
        if not smooth then
            -- Fixed mode never writes camera yaw, pitch, CFrame or look packets.
            clearAim(false);clearReturn()
        elseif returnYaw~=nil then
            if setter and now-returnAt<.38 and not stepLook(returnYaw,returnPitch,dt) then
                return "Returning view"
            end
            clearReturn()
        end
        local ground=M.Movement.isOnGround()
        if not ground then jumpIssued=nil;jumpQueued=false;lastAirTime=now end
        local confirmation=observeDamage(now)
        if confirmation then return confirmation end
        if now<resultUntil and resultMessage then return resultMessage end
        if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool() or M.Combat.hasPendingSwing() then return pause("Busy") end
        local eye=M.Movement.getEyePosition_5()
        if typeof(eye)~="Vector3" then return pause("Unavailable") end
        local item=M.Inventory.getSelectedItemInfo()
        local range=utility.combatRange("auraRange")
        local aimed,hit=nativeTarget(eye,item,range)
        local target,point
        if smooth then target,point=utility.pickAimTarget(eye,range,item,true,lockId)
        else target=aimed end
        if not valid(target) then
            return pause(smooth and "No reachable target" or "Fixed view / no aimed target")
        end
        local hold=utility.lastHitWait(target)
        if hold then return pause(hold) end
        if ground then
            clearAim(false)
            return queueJump(now)
        end
        if now<nextAttack or now-(utility.lastCombatAttackAt or -math.huge)<.10 then return pause("Attack cooldown") end
        if not M.Strength.canAttackWithItem(item,0) or M.Strength.getAttackStrengthScale(.5)<=.9 then return pause("Waiting for air charge") end
        if smooth and (not aimed or aimed.id~=target.id) then
            if not setter then setter=utility.resolveLookSetter() end
            if not setter then return pause("Smooth aim unavailable") end
            if lockId~=target.id then
                clearAim(false);lockId=target.id
                if settings.auraReturnView=="On" then savedYaw,savedPitch=M.Camera.getYaw(),M.Camera.getPitch() end
            end
            utility.auraOwnsAim=true
            local yaw,pitch=utility.aimAngles(eye,point)
            stepLook(yaw,pitch,dt)
            aimAt,aimTick=now,M.Entities.getLastUpdateTick()
            return "Smooth tracking"
        end
        if not aimed or aimed.id~=target.id then return pause("Native aim unavailable") end
        if smooth and aimAt then
            local rate=M.Properties.getTickRate()
            local tickId=M.Entities.getLastUpdateTick()
            if type(rate)~="number" or rate<=0 or type(tickId)~="number" then return pause("Update unavailable") end
            if tickId==aimTick or now-aimAt<math.max(.045,1/rate) then return "Waiting for aim update" end
        end
        if M.Movement.getVelocity().Y>=-1e-6 or M.Movement.getFallDistance()<=0 then return "Waiting for critical descent" end
        local beforeHP=aimed.health
        local result=utility.tick(false,{id=aimed.id,range=range,criticalOnly=true,owner="aura"})
        if result=="Falling attack" then
            utility.lastAuraAttackAt=now;nextAttack=now+.12
            pending={id=aimed.id,hp=beforeHP,deadline=now+.85}
            clearAim(true)
            return "Critical sent"
        end
        clearAim(true)
        return result
    end
    profiles.action("aura",utility.auraButton,function() return active end,function() setAura(not active,false) end)
    -- Native jump is queued by the target scan, then issued before the camera
    -- / normal movement render path, instead of after the attack callback.
    profiles.lifecycle.bindRender(JUMP_STEP,Enum.RenderPriority.Camera.Value-2,function()
        if not active or not jumpQueued then return end
        local ok,err=pcall(jumpStep)
        if not ok then jumpQueued=false;message("Native jump unavailable");warn("[LUCID Aura jump]",err) end
    end)
    profiles.lifecycle.bindRender(STEP,Enum.RenderPriority.Camera.Value+4,function(dt)
        if not active then return end
        local now=time()
        if now<nextScan then return end
        local step=math.max(dt or 0,1/30)
        nextScan=now+1/30
        local ok,result=pcall(update,step)
        if ok then message(result)
        else setAura(false,true);message("Runtime error: see console");warn("[LUCID Kill Aura]",result) end
    end)
    profiles.lifecycle.onUnload(function()
        active=false;utility.auraEnabled=false;pending=nil;jumpQueued=false;clearAim(false);clearReturn();setter=nil
        profiles.lifecycle.unbindRender(JUMP_STEP);profiles.lifecycle.unbindRender(STEP)
    end)
end)()

-- === UTILITIES (Totem / Potion / Elytra / Wind) ===
;(function()
    local UTILITY_STEP = "LucidPracticeUtilities" .. utility.renderSuffix
    local nextTotem, nextPotion = 0, 0
    local retryEffect = {speed = 0, strength = 0}
    local transaction = nil
    local potionSetter = nil
    local nativeSwap = nil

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

    -- Use the same inventory action as the existing equipment switcher.
    function utility.exchangeTool(source,dest)
        if not M.Inventory.isOpen() or source<10 or source>36 or dest<1 or dest>9 then return false end
        nativeSwap=nativeSwap or resolveSwap()
        if not nativeSwap then return false end
        return nativeSwap({inventorySlot=source},dest)~=false
    end

    local function copyStack(s)
        return s and {itemId = s.itemId, count = s.count, durability = s.durability, isCharged = s.isCharged} or nil
    end
    local function sameStack(a, b)
        if a == nil or b == nil then return a == b end
        return a.itemId == b.itemId and a.count == b.count and a.durability == b.durability
            and a.isCharged == b.isCharged
    end

    -- Personal inventory and status effects do not require a nearby target.
    local function availableReason()
        if menuOpen then return "Menu open" end
        if utility.layoutEditing then return "Layout editing" end
        if not M.Physics.isWorldLoaded() then return "World not loaded" end
        if M.Camera.isViewDetached() then return "View detached" end
        if M.Entities.isLocalSpectating() then return "Spectating" end
        if M.Entities.isLocalVanished() then return "Vanished" end
        if UserInputService:GetFocusedTextBox() ~= nil then return "Text input focused" end
        return nil
    end

    local function available()
        return availableReason() == nil
    end

    local function readyReason()
        local r = availableReason()
        if r then return r end
        if M.Inventory.isOpen() then return "Inventory open" end
        if utility.mouseInputFree() then return "Mouse unlocked" end
        if M.Keybind.isInputBlocked() then return "Input blocked" end
        return nil
    end

    local function ready()
        return readyReason() == nil
    end

    -- Shared equipment logic for Elytra Swap and Pearl + Wind.
    do
        local restoreSlot
        local function isMace(stack)
            if type(stack) ~= "table" or not M.Items or type(M.Items) ~= "table" then return false end
            local ok, info = pcall(function() return M.Items[stack.itemId] end)
            if not ok or not info then return false end
            return info.kind == "mace" and type(stack.count) == "number"
                and stack.count > 0 and stack.count < math.huge
                and (stack.durability == nil or (type(stack.durability) == "number" and stack.durability > 0))
        end
        local function selectSlot(i, expected)
            M.Inventory.selectSlot_5(i)
            return M.Inventory.getSelectedSlot_5() == i and sameStack(M.Inventory.getSelectedStack(), expected)
        end
        local function selectEquipment(mode)
            if menuOpen or utility.layoutEditing or utility.busy then return "Paused / menu" end
            local reason=utility.dependency({"Items"})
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
            if mode == "return" then
                local previous = restoreSlot
                restoreSlot = nil
                if not previous then return "No previous slot" end
                if not sameStack(slots[previous.slot], previous.stack) then return "Previous slot changed" end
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
        utility.prepareComboEquipment = function(mode)
            local ok, result = pcall(selectEquipment, mode)
            if not ok then
                restoreSlot = nil
                warn("[LUCID Equipment]", result)
                return "Selection error / console"
            end
            return result
        end
        utility.resetComboEquipment = function() restoreSlot = nil end
        profiles.lifecycle.connect(RunService.RenderStepped, function()
            if restoreSlot and (settings.elytraMacePrep ~= "On"
                or M.Inventory.getSelectedSlot_5() ~= restoreSlot.maceSlot) then restoreSlot = nil end
        end)
    end

    -- Pearl + Wind: one user-initiated native-use sequence.
    ;(function()
        local combo = nil
        local nextCombo = 0

        local function active(mode)
            if mode == "pearl" then return settings.pearlThrowEnabled end
            return settings.comboEnabled
        end
        local function message(text,mode)
            mode = mode or (combo and combo.mode) or "combo"
            local status = mode == "pearl" and utility.pearlThrowStatus or utility.comboStatus
            status.Text = text
        end
        local function tickSeconds()
            local rate=M.Properties.getTickRate()
            if type(rate)~="number" or rate~=rate or rate<=0 then return .05 end
            return math.clamp(1/rate,.025,.20)
        end
        local function aimUp(t)
            if t.rotated then t.setter(t.throwYaw or t.yaw,t.throwPitch or t.upPitch) end
        end
        local function aimedUp(t)
            if not t.rotated then return true end
            local look=M.Movement.getLookVector()
            if typeof(look)~="Vector3" or look.Magnitude<1e-6 then return false end
            local yaw,pitch=t.throwYaw or t.yaw,t.throwPitch or t.upPitch
            local h=math.cos(pitch)
            local target=Vector3.new(-math.sin(yaw)*h,math.sin(pitch),-math.cos(yaw)*h)
            return look.Unit:Dot(target)>=math.cos(math.rad(1.5))
        end
        local function offhandFree()
            local off = M.Inventory.getOffhandStack_5()
            local info = off and M.Items[off.itemId]
            return not info or not M.ItemUse.hasUse(info)
        end
        local function usable(stack, kind)
            if type(stack) ~= "table" or type(stack.count) ~= "number" or stack.count <= 0 then return false end
            local info = M.Items[stack.itemId]
            if not info or not M.ItemUse.hasUse(info) then return false end
            if kind == "wind" then return info.kind == "windCharge" end
            if utility.cosmeticKind(info, stack.itemId) == "pearl" then return true end
            local id = type(stack.itemId) == "string" and stack.itemId:lower():gsub("^minecraft:",""):gsub("[^%w]","") or ""
            return id == "enderpearl" or id == "pearl" or info.kind == "pearl"
        end
        local function findItem(slots,kind)
            for i = 1,9 do
                local stack = slots[i]
                if usable(stack,kind) and not M.Cooldowns.isCoolingDown(stack.itemId) then
                    return {slot=i,id=stack.itemId,count=stack.count,kind=kind}
                end
            end
        end
        local function stillItem(item)
            local stack = M.Inventory.getSelectedStack()
            return M.Inventory.getSelectedSlot_5() == item.slot and stack
                and stack.itemId == item.id and stack.count == item.count and usable(stack,item.kind)
        end
        local function used(item)
            local stack = M.Inventory.getSelectedStack()
            return not stack or (stack.itemId == item.id and stack.count < item.count)
                or M.Cooldowns.isCoolingDown(item.id)
        end
        local function canUse()
            return not M.Movement.isUsingItem() and not M.Keybind.isActionDown("useItem")
                and not M.Keybind.isActionBlocked("useItem") and offhandFree()
                and M.PvpArea.canUseWeaponsAt(M.Movement.getPosition())
        end
        local function restoreLook(t)
            if t and t.rotated then
                t.rotated = false
                if not M.Camera.isViewDetached() then t.setter(t.yaw,t.pitch) end
            end
        end
        local function finish(text, successful)
            local t = combo
            combo = nil
            if t then
                pcall(restoreLook,t)
                -- Do not overwrite a manual slot change made during the sequence.
                local ok,err = pcall(function()
                    if M.Inventory.getSelectedSlot_5() == t.expectedSlot and not M.Inventory.isOpen() then
                        M.Inventory.selectSlot_5(t.original)
                    end
                end)
                if not ok then warn("[LUCID Pearl + Wind restore]",err) end
                utility.busy = false
            end
            nextCombo = time() + .35
            local mode = t and t.mode or "combo"
            if successful and mode == "combo" and settings.comboMace and utility.prepareComboEquipment then
                local result = utility.prepareComboEquipment("equip")
                text = text .. " / " .. result
            end
            message(active(mode) and text or "Disabled",mode)
        end
        local function start(mode)
            if not active(mode) then message("Enable this function",mode); return end
            if combo or utility.busy or time() < nextCombo then return end
            local reason = utility.dependency({"Items","ItemUse","Cooldowns","PvpArea"})
            if reason then message(reason,mode); return end
            reason = readyReason()
            if reason then message(reason,mode); return end
            if not canUse() then message("Use blocked / check offhand",mode); return end
            local slots = readSlots()
            if not slots then message("Hotbar unavailable",mode); return end
            local pearl = findItem(slots,"pearl")
            if not pearl then message("Pearl missing / cooldown",mode); return end
            local wind, setter, detail
            if mode == "combo" then
                wind = findItem(slots,"wind")
                if not wind then message("Wind missing / cooldown",mode); return end
                setter, detail = utility.resolveLookSetter()
                if not setter then message(detail or "Camera unavailable",mode); return end
            end
            local original = M.Inventory.getSelectedSlot_5()
            if type(original) ~= "number" or original < 1 or original > 9 then message("Invalid hotbar slot",mode); return end
            combo = {mode=mode,pearl=pearl,wind=wind,original=original,expectedSlot=pearl.slot,setter=setter,
                stage="pearl-select",readyAt=time()+math.max(.05,tickSeconds()),deadline=time()+1}
            utility.busy = true
            M.Inventory.selectSlot_5(pearl.slot)
            if mode == "combo" then
                combo.yaw,combo.pitch = M.Camera.getYaw(),M.Camera.getPitch()
                combo.upPitch = math.rad(tonumber(settings.comboAngle) or 89)
                combo.rotated = true
                aimUp(combo)
            end
            -- Pearl Throw does not call any camera setter: native use follows the view.
            message(mode == "combo" and "Preparing upward pearl" or "Preparing pearl",mode)
        end
        local function tick()
            local t = combo
            if not t then return end
            local now = time()
            if not active(t.mode) or readyReason() then finish("Cancelled"); return end
            if M.Inventory.getSelectedSlot_5() ~= t.expectedSlot then
                if (t.stage=="pearl-select" or t.stage=="wind-select") and now<t.readyAt then return end
                finish("Slot changed"); return
            end
            if t.stage == "pearl-select" then
                if not stillItem(t.pearl) then finish("Pearl changed"); return end
                aimUp(t)
                if now < t.readyAt then return end
                if not aimedUp(t) or not canUse() or M.Cooldowns.isCoolingDown(t.pearl.id) then
                    if now >= t.deadline then finish("Pearl use blocked") end
                    return
                end
                t.stage="pearl-confirm";t.firedAt=now;t.pearlFiredAt=now;t.deadline=now+1.15
                if t.rotated then
                    local look=M.Movement.getLookVector()
                    if typeof(look)~="Vector3" or look.Magnitude<1e-6 then finish("Pearl direction unavailable");return end
                    local d=look.Unit
                    t.throwYaw=math.atan2(-d.X,-d.Z)
                    t.throwPitch=math.atan2(d.Y,math.sqrt(d.X*d.X+d.Z*d.Z))
                end
                message("Throwing pearl")
                M.Keybind.pressAction_5("useItem")
                return
            end
            if t.stage == "pearl-confirm" then
                aimUp(t)
                local minConfirmation=t.mode=="combo" and tickSeconds() or .08
                if now-t.firedAt>=minConfirmation and used(t.pearl) then
                    if t.mode=="pearl" then finish("Pearl thrown",true);return end
                    local slots=readSlots()
                    local stack=slots and slots[t.wind.slot]
                    if not stack or stack.itemId~=t.wind.id or stack.count~=t.wind.count or not usable(stack,"wind") then
                        finish("Wind changed");return
                    end
                    -- Start switching as soon as the pearl is confirmed. Do not
                    -- add the configured delay again after confirmation.
                    t.expectedSlot=t.wind.slot
                    M.Inventory.selectSlot_5(t.wind.slot)
                    aimUp(t)
                    t.stage="wind-select"
                    local gap=math.clamp(tonumber(settings.comboDelay) or .10,.05,.75)
                    t.readyAt=math.max(now+tickSeconds(),t.pearlFiredAt+gap)
                    t.deadline=t.readyAt+1.2
                    message("Pearl used / preparing wind")
                elseif now>=t.deadline then finish("Pearl not confirmed") end
                return
            end
            if t.stage == "wind-select" then
                if not stillItem(t.wind) then finish("Wind changed"); return end
                aimUp(t)
                if now < t.readyAt then return end
                if not aimedUp(t) or not canUse() or M.Cooldowns.isCoolingDown(t.wind.id) then
                    if now >= t.deadline then finish("Wind use blocked / check aim") end
                    return
                end
                t.stage="wind-confirm";t.firedAt=now;t.deadline=now+1.1
                t.actualGap=now-t.pearlFiredAt
                message("Using Wind Charge / "..string.format("%.2fs",t.actualGap))
                M.Keybind.pressAction_5("useItem")
                return
            end
            if t.stage == "wind-confirm" then
                if now-t.firedAt < .14 then
                    aimUp(t)
                    return
                end
                restoreLook(t)
                if used(t.wind) then
                    if settings.comboMace and M.Movement.isUsingItem() and now < t.deadline then return end
                    finish("Both used / gap "..string.format("%.2fs",t.actualGap),true)
                elseif now >= t.deadline then finish("Wind not confirmed") end
            end
        end
        local function activate(mode)
            local ok,err = pcall(start,mode)
            if not ok then
                if combo then pcall(finish,"Runtime error") end
                warn("[LUCID Pearl Throw / Combo]",err)
                message("Runtime error / console",mode)
            end
        end
        profiles.binds.connect(utility.comboButton,function()
            settings.comboEnabled = not settings.comboEnabled
            if not settings.comboEnabled and combo and combo.mode == "combo" then finish("Disabled") end
            utility.paintCombo(settings.comboEnabled,false)
            message(settings.comboEnabled and "BD: press your key" or "Disabled","combo")
        end)
        profiles.binds.rows[utility.comboButton].keyCallback = function() activate("combo") end
        profiles.binds.connect(utility.pearlThrowButton,function()
            settings.pearlThrowEnabled = not settings.pearlThrowEnabled
            if not settings.pearlThrowEnabled and combo and combo.mode == "pearl" then finish("Disabled") end
            utility.paintPearlThrow(settings.pearlThrowEnabled,false)
            message(settings.pearlThrowEnabled and "BD: press your key" or "Disabled","pearl")
        end)
        profiles.binds.rows[utility.pearlThrowButton].keyCallback = function() activate("pearl") end
        utility.refreshComboStatus = function()
            message(settings.comboEnabled and "BD: press your key" or "Disabled","combo")
            message(settings.pearlThrowEnabled and "BD: press your key" or "Disabled","pearl")
        end
        local conn = profiles.lifecycle.connect(RunService.RenderStepped, function()
            if not combo then return end
            local ok,err = pcall(tick)
            if not ok then
                pcall(finish,"Runtime error")
                combo = nil; utility.busy = false
                warn("[LUCID Pearl + Wind]",err)
            end
        end)
        profiles.lifecycle.onUnload(function()
            conn:Disconnect()
            if combo then pcall(finish,"Disabled") end
        end)
    end)()

    -- Elytra
    ;(function()
        local function initElytra()
            local elytraTransaction = nil
            local lastChestId = nil
            local nextElytra = 0
            local rocketTransaction = nil
            local nextRocket = 0
            local rocketHintUntil = 0
            local function rocketCaption()
                return settings.fireworkUseKey == "Off" and "FIREWORK" or ("FIRE / " .. settings.fireworkUseKey)
            end
            local function rocketMessage(message)
                utility.rocketHint.Text = message
                utility.rocketHint.Visible = utility.elytraEnabled and not menuOpen and not utility.layoutEditing
                rocketHintUntil = time() + 2.5
            end
            local function canonical(value)
                if type(value) ~= "string" then return "" end
                return value:lower():gsub("^minecraft:", ""):gsub("[^%w]", "")
            end
            local function rocketToken(value)
                local name = canonical(value)
                return name == "firework" or name == "fireworks" or name == "fireworkrocket"
                    or name == "fireworksrocket" or name == "rocket" or name:match("^fireworkrocket[123]$") ~= nil
            end
            local function isRocket(stack)
                if type(stack) ~= "table" or type(stack.count) ~= "number" or stack.count <= 0 then return false end
                local info = M.Items and M.Items[stack.itemId]
                if not info or not M.ItemUse or not M.ItemUse.hasUse(info) then return false end
                if settings.fireworkItemId ~= "" then return stack.itemId == settings.fireworkItemId end
                return rocketToken(stack.itemId) or rocketToken(info.kind) or rocketToken(info.name)
                    or rocketToken(info.displayName) or rocketToken(info.heldModel)
            end
            profiles.lifecycle.connect(utility.rocketBindButton.Activated, function()
                local reason = utility.dependency({"Items","ItemUse"})
                if reason then utility.rocketBindButton.Text = reason; return end
                local stack = M.Inventory.getSelectedStack()
                local info = stack and M.Items[stack.itemId]
                if not stack or not utility.validFireworkBinding(stack.itemId) or stack.itemId == ""
                    or not info or not M.ItemUse.hasUse(info) then
                    utility.rocketBindButton.Text = "Hold a usable firework"; return
                end
                settings.fireworkItemId = settings.fireworkItemId == stack.itemId and "" or stack.itemId
                utility.refreshFireworkBinding()
            end)
            local function completeRocket(message)
                local t = rocketTransaction
                rocketTransaction = nil
                if t then
                    if t.ownedOpen and M.Inventory.isOpen() then pcall(M.Inventory.close) end
                    if t.original ~= t.slot and M.Inventory.getSelectedSlot_5() == t.slot and not M.Inventory.isOpen() then
                        local slots = readSlots()
                        if slots and sameStack(slots[t.original],t.originalStack) then
                            M.Inventory.selectSlot_5(t.original)
                        end
                    end
                    utility.busy = false
                end
                utility.mobileRocket.Text = rocketCaption()
                utility.mobileRocket.BackgroundColor3 = profiles.hudPalette.glass
                rocketMessage(message)
                nextRocket = time() + .25
            end
            local function restoreRocketSlots(t)
                local slots = readSlots()
                if not slots or not sameStack(slots[t.source],t.displaced) then return false end
                local remaining = slots[t.slot]
                if remaining and (remaining.itemId ~= t.id or remaining.count > t.count or remaining.count <= 0) then return false end
                if not remaining and not t.displaced then t.moved=false;return true end
                local expected=copyStack(remaining)
                nativeSwap({inventorySlot=t.source},t.slot)
                slots=readSlots()
                if slots and sameStack(slots[t.source],expected) and sameStack(slots[t.slot],t.displaced) then
                    t.moved=false
                    return true
                end
                return false
            end
            local function finishRocket(message, immediate)
                local t=rocketTransaction
                if t and t.source and t.moved then
                    t.finishMessage=t.finishMessage or message
                    if immediate or profiles.lifecycle.state~="active" then
                        -- During unhook, never leave an inventory screen open or
                        -- schedule work that cannot run. Restore only if verifiable.
                        local ok,restored=pcall(function()
                            return M.Inventory.isOpen() and restoreRocketSlots(t)
                        end)
                        completeRocket(ok and restored and message or message.." / check hotbar")
                        return
                    end
                    if t.stage=="restoreOpen" then return end
                    t.stage="restoreOpen";t.deadline=time()+.9
                    if not M.Inventory.isOpen() then
                        t.ownedOpen=false
                        M.Keybind.pressAction_5("openInventory")
                    end
                    return
                end
                completeRocket(message)
            end
            local function rocketOffhandFree()
                local off = M.Inventory.getOffhandStack_5()
                local info = off and M.Items[off.itemId]
                return not info or not M.ItemUse.hasUse(info)
            end
            local function startRocket()
                if not utility.elytraEnabled or menuOpen or utility.layoutEditing then return end
                if utility.busy or rocketTransaction or time() < nextRocket then rocketMessage("Wait"); return end
                local reason = utility.dependency({"Items","ItemUse","Cooldowns"})
                if reason then rocketMessage(reason); return end
                local blocked = readyReason()
                if blocked then rocketMessage(blocked); return end
                if not M.Movement.isGliding() then rocketMessage("Start gliding"); return end
                if M.Movement.isUsingItem() or M.Keybind.isActionDown("useItem") or M.Keybind.isActionBlocked("useItem")
                    or not rocketOffhandFree() then rocketMessage("Native use blocked / check offhand"); return end
                local slots = readSlots()
                if not slots then rocketMessage("Inventory unavailable"); return end
                local original = M.Inventory.getSelectedSlot_5()
                local slot,source
                local function usable(i)
                    return isRocket(slots[i]) and not M.Cooldowns.isCoolingDown(slots[i].itemId)
                end
                if usable(original) then slot=original end
                if not slot then
                    for i=1,9 do if usable(i) then slot=i;break end end
                end
                if not slot then
                    for i=10,36 do if usable(i) then source=i;break end end
                    if not source then rocketMessage("No usable fireworks in inventory");return end
                    reason=utility.dependency({"InventoryRules"})
                    if reason then rocketMessage(reason);return end
                    nativeSwap=nativeSwap or resolveSwap()
                    if not nativeSwap then rocketMessage("Inventory swap unavailable");return end
                    -- Prefer an empty hotbar slot; if full, temporarily use the selected slot.
                    for i=1,9 do if not slots[i] then slot=i;break end end
                    slot=slot or original
                    if type(slot)~="number" or slot<1 or slot>9 then rocketMessage("Hotbar unavailable");return end
                end
                local stack=slots[source or slot]
                rocketTransaction={slot=slot,source=source,
                    original=original,originalStack=copyStack(slots[original]),displaced=source and copyStack(slots[slot]) or nil,
                    expected=copyStack(stack),id=stack.itemId,count=stack.count,
                    stage=source and "prepareOpen" or "select",readyAt=time()+.10,deadline=time()+.9,
                    ownedOpen=false,moved=false}
                utility.busy=true
                utility.mobileRocket.Text="WAIT"
                utility.mobileRocket.BackgroundColor3=profiles.hudPalette.accentDark
                if source then
                    rocketMessage("Taking firework from inventory")
                    M.Keybind.pressAction_5("openInventory")
                else M.Inventory.selectSlot_5(slot) end
            end
            local function rocketTick()
                local t=rocketTransaction
                if not t then return end
                local now=time()
                -- Finish inventory restoration even when the flight mode has been turned off.
                if t.stage=="restoreOpen" then
                    if M.Inventory.isOpen() then
                        t.ownedOpen=true
                        local ok,restored=pcall(restoreRocketSlots,t)
                        completeRocket(ok and restored and t.finishMessage or (t.finishMessage.." / check hotbar"))
                    elseif now>=t.deadline or not M.Physics.isWorldLoaded() then
                        completeRocket(t.finishMessage.." / check hotbar")
                    end
                    return
                end
                if not utility.elytraEnabled
                    or menuOpen or utility.layoutEditing or not M.Physics.isWorldLoaded() then
                    finishRocket("Cancelled");return
                end
                if t.stage=="prepareOpen" then
                    if not M.Inventory.isOpen() then
                        if now>=t.deadline then finishRocket("Inventory did not open") end
                        return
                    end
                    t.ownedOpen=true
                    local slots=readSlots()
                    if not slots or not sameStack(slots[t.source],t.expected) or not sameStack(slots[t.slot],t.displaced) then
                        finishRocket("Inventory changed");return
                    end
                    nativeSwap({inventorySlot=t.source},t.slot)
                    t.moved=true
                    slots=readSlots()
                    if not slots or not sameStack(slots[t.slot],t.expected) or not sameStack(slots[t.source],t.displaced) then
                        finishRocket("Swap not confirmed");return
                    end
                    M.Inventory.close();t.ownedOpen=false
                    t.stage="waitClose";t.deadline=now+.8
                    return
                end
                if t.stage=="waitClose" then
                    if M.Inventory.isOpen() then
                        if now>=t.deadline then finishRocket("Inventory did not close") end
                        return
                    end
                    M.Inventory.selectSlot_5(t.slot)
                    t.stage="select";t.readyAt=now+.1;t.deadline=now+.7
                    return
                end
                if readyReason() then finishRocket("Cancelled");return end
                if t.stage~="confirm" and not M.Movement.isGliding() then
                    finishRocket("Glide ended");return
                end
                local selected=M.Inventory.getSelectedSlot_5()
                local stack=M.Inventory.getSelectedStack()
                if selected~=t.slot then
                    if t.stage=="select" and now<t.readyAt then return end
                    finishRocket("Slot changed");return
                end
                if t.stage=="confirm" then
                    if now-t.firedAt>=.10 and (not stack or stack.itemId~=t.id or stack.count<t.count
                        or (M.Cooldowns.isCoolingDown(t.id) and (not t.source or now-t.firedAt>=.30))) then finishRocket("Firework used");return end
                    if now>=t.deadline then finishRocket("Use not confirmed") end
                    return
                end
                if not stack or stack.itemId~=t.id or stack.count~=t.count or not isRocket(stack) then
                    finishRocket("Firework changed");return
                end
                if now<t.readyAt then return end
                if M.Movement.isUsingItem() or M.Keybind.isActionDown("useItem") or M.Keybind.isActionBlocked("useItem")
                    or not rocketOffhandFree() or M.Cooldowns.isCoolingDown(t.id) then
                    if now>=t.deadline then finishRocket("Use blocked") end
                    return
                end
                t.stage="confirm";t.firedAt=now;t.deadline=now+.85
                M.Keybind.pressAction_5("useItem")
            end
            local function activateRocket()
                local ok,err = pcall(startRocket)
                if not ok then
                    if rocketTransaction then pcall(finishRocket,"Runtime error",true) end
                    rocketTransaction = nil; utility.busy = false
                    rocketMessage("Firework error / console")
                    warn("[LUCID Firework]",err)
                end
            end
            profiles.lifecycle.connect(utility.mobileRocket.Activated, activateRocket)
            utility.refreshFireworkBinding()
            local function elytraCaption()
                return settings.elytraUseKey ~= "Off" and ("ELY / " .. settings.elytraUseKey) or "ELYTRA"
            end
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
                utility.mobileElytra.Text = elytraCaption()
                utility.mobileElytra.BackgroundColor3 = profiles.hudPalette.glass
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
                if not utility.elytraEnabled or menuOpen or utility.layoutEditing then return end
                if utility.busy or time() < nextElytra then elytraMessage("Wait for inventory"); return end
                local reason = utility.dependency({"Items", "InventoryRules", "ArmorSlots"})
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
                utility.mobileElytra.BackgroundColor3 = profiles.hudPalette.accentDark
                elytraMessage("Swapping equipment")
                M.Keybind.pressAction_5("openInventory")
            end
            local function elytraTick()
                local t = elytraTransaction
                if not t then return end
                if M.Inventory.isOpen() then t.opened = true end
                if not utility.elytraEnabled
                    or menuOpen or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then finishElytra("Cancelled"); return end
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
                    if settings.elytraMacePrep == "On" and utility.prepareComboEquipment then
                        local result = utility.prepareComboEquipment(t.equipArmor and "equip" or "return")
                        elytraMessage(message .. " / " .. result)
                    end
                else finishElytra("Equipment swap rejected") end
            end
            profiles.action("elytra", utility.elytraButton, function() return utility.elytraEnabled == true end, function()
                if not utility.elytraEnabled then
                    local reason = utility.dependency({"Items", "InventoryRules", "ArmorSlots"})
                    if reason then utility.elytraStatus.Text = reason; utility.paintElytra(false, true); return end
                end
                utility.elytraEnabled = not utility.elytraEnabled
                if not utility.elytraEnabled and elytraTransaction then finishElytra("Disabled") end
                if not utility.elytraEnabled and rocketTransaction then finishRocket("Disabled") end
                utility.paintElytra(utility.elytraEnabled, false)
                utility.mobileElytra.Visible = utility.layoutEditing or (utility.elytraEnabled and not menuOpen)
                utility.mobileRocket.Visible = utility.mobileElytra.Visible
                if not rocketTransaction then profiles.performance.text(utility.mobileRocket,rocketCaption()) end
                if not elytraTransaction then profiles.performance.text(utility.mobileElytra,elytraCaption()) end
                utility.elytraStatus.Text = utility.elytraEnabled and ("Tap / " .. settings.elytraUseKey .. " to swap") or "Disabled"
            end)
            local function activateElytra()
                local ok, err = pcall(startElytra)
                if not ok then
                    if elytraTransaction then pcall(finishElytra, "Runtime error") end
                    utility.busy = false
                    warn("[LUCID Elytra]", err)
                end
            end
            profiles.lifecycle.connect(utility.mobileElytra.Activated, activateElytra)
            profiles.binds.shortcuts.elytraUseKey.keyCallback = activateElytra
            profiles.binds.shortcuts.fireworkUseKey.keyCallback = activateRocket
            local connection = profiles.lifecycle.connect(RunService.RenderStepped, function()
                if not elytraTransaction then profiles.performance.text(utility.mobileElytra,elytraCaption()) end
                if not rocketTransaction then profiles.performance.text(utility.mobileRocket,rocketCaption()) end
                if time() >= rocketHintUntil then utility.rocketHint.Visible = false end
                if rocketTransaction then
                    local ok,err = pcall(rocketTick)
                    if not ok then
                        pcall(finishRocket,"Runtime error",true)
                        rocketTransaction = nil; utility.busy = false
                        warn("[LUCID Firework]",err)
                    end
                end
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
            profiles.lifecycle.onUnload(function()
                connection:Disconnect()
                utility.elytraEnabled = false
                if elytraTransaction then pcall(finishElytra, "Disabled") end
                if rocketTransaction then pcall(finishRocket, "Disabled") end
            end)
        end
        initElytra()
    end)()

    -- Totem / Potion
    ;(function()
        local function totemTick()
            if time() < nextTotem then return end
            nextTotem = time() + 0.16
            local reason = readyReason()
            if reason then utility.totemStatus.Text = "Paused: " .. reason; return end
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
            if M.Inventory.isOpen() or utility.mouseInputFree() or M.Camera.isViewDetached()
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
                local reason = readyReason()
                if reason then utility.potionStatus.Text = "Paused: " .. reason; return end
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
            local reason = readyReason()
            if reason then beginRestore(t, "Input unavailable: " .. reason); return end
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
                if potionSetter then potionSetter(t.yaw, -math.rad(89)) end
                return
            end
            if t.stage == "aim" then
                local selected = M.Inventory.getSelectedStack()
                if M.Inventory.getSelectedSlot_5() ~= t.hotbar or not selected or selected.itemId ~= t.id then
                    beginRestore(t, "Slot changed"); return
                end
                if not M.Movement.isOnGround() or M.Movement.isUsingItem() then beginRestore(t, "Movement changed"); return end
                if potionSetter then potionSetter(t.yaw, -math.rad(89)) end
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
                    if M.Inventory.getSelectedSlot_5() == t.hotbar and potionSetter then potionSetter(t.yaw, -math.rad(89)) end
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
                local reason = utility.dependency({"Items"})
                if not reason and (type(M.Inventory.getOffhandStack_5) ~= "function"
                    or type(M.Inventory.getOffhandTotemSlot) ~= "function"
                    or type(M.Inventory.bringTotemToOffhand) ~= "function") then reason = "Native totem API unavailable" end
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
                local reason = utility.dependency({"Items", "ItemUse", "Cooldowns", "Effects", "Potions", "PvpArea"})
                if reason then utility.potionStatus.Text = reason; utility.paintPotion(false, true); return end
                if type(M.Keybind.pressAction_5) ~= "function" then
                    utility.paintPotion(false, true); utility.potionStatus.Text = "Native use unavailable"; return
                end
                local setter, setterReason = utility.resolveLookSetter()
                if not setter then
                    utility.paintPotion(false, true); utility.potionStatus.Text = setterReason or "Camera unavailable"; return
                end
                if not readSlots() then
                    utility.paintPotion(false, true); utility.potionStatus.Text = "Inventory snapshot unavailable"; return
                end
                potionSetter = setter
                utility.potionEnabled = true
            end
            nextPotion = 0
            utility.paintPotion(utility.potionEnabled, false)
            utility.potionStatus.Text = utility.potionEnabled and "Checking effects" or "Disabled"
        end)

        profiles.lifecycle.bindRender(UTILITY_STEP, Enum.RenderPriority.Camera.Value + 4, function()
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

        profiles.lifecycle.onUnload(function()
            utility.totemEnabled = false; utility.potionEnabled = false; utility.maceEnabled = false
            profiles.lifecycle.unbindRender(UTILITY_STEP)
            if transaction then pcall(endTransaction, transaction, "Disabled") end
        end)
    end)()
end)()

-- === WIND ===
;(function()
    local nextTap = 0
    local hideAt = 0
    local pending = nil
    local function windMessage(s)
        utility.windStatus.Text = s
        utility.windHint.Text = s
        utility.windHint.Visible = utility.windEnabled and not utility.layoutEditing
        hideAt = time() + 2.5
    end
    local flight
    local function finish(text)
        local f=flight
        if not f then return end
        flight=nil
        utility.busy=false
        nextTap=time()+.32
        if f.turned then pcall(f.setter,f.yaw,f.pitch) end
        if f.slot~=f.previous then
            pcall(function()
                if M.Inventory.getSelectedSlot_5()==f.slot then M.Inventory.selectSlot_5(f.previous) end
            end)
        end
        if text then windMessage(text) end
    end
    local function beginJump()
        if not M.Movement.isOnGround() or M.Keybind.isActionBlocked("jump") or M.Keybind.isActionDown("jump") then
            windMessage("Встань на землю и отпусти прыжок");return
        end
        if not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then windMessage("Здесь бросок запрещён");return end
        local previous=M.Inventory.getSelectedSlot_5()
        local slot,stack=previous,M.Inventory.getSelectedStack()
        local function charge(v)
            return v and v.count>0 and M.Items[v.itemId] and M.Items[v.itemId].kind=="windCharge"
        end
        if not charge(stack) then
            local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
            if slots then
                for i=1,9 do if charge(slots[i]) then slot,stack=i,slots[i];break end end
            end
        end
        if not charge(stack) then windMessage("Положи заряд в хотбар");return end
        if not M.ItemUse.hasUse(M.Items[stack.itemId]) or M.Cooldowns.isCoolingDown(stack.itemId) then
            windMessage("Заряд пока недоступен");return
        end
        local setter=utility.resolveLookSetter()
        if not setter and M.Movement.getLookVector().Y>-.999 then windMessage("Наведи камеру прямо под ноги");return end
        flight={previous=previous,slot=slot,id=stack.itemId,count=stack.count,stage="select",untilTime=time()+1,
            setter=setter,yaw=M.Camera.getYaw(),pitch=M.Camera.getPitch()}
        utility.busy=true
        if slot~=previous then M.Inventory.selectSlot_5(slot) end
        windMessage("Готовлю прыжок")
    end
    local function advanceJump()
        local f=flight
        if not f then return end
        local now=time()
        if not utility.windEnabled or settings.windMode~="Jump" or menuOpen or utility.layoutEditing
            or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
            or M.Entities.isLocalVanished() or M.Inventory.isOpen() or UserInputService:GetFocusedTextBox()
            or M.Keybind.isInputBlocked() then finish("Отмена");return end
        local slot=M.Inventory.getSelectedSlot_5()
        if slot~=f.slot then
            if f.stage=="select" and slot==f.previous and now<f.untilTime then return end
            finish("Слот изменился");return
        end
        local stack=M.Inventory.getSelectedStack()
        if f.stage=="confirm" then
            if not stack or stack.itemId~=f.id or stack.count<f.count or M.Cooldowns.isCoolingDown(f.id) then
                finish("Заряд использован")
            elseif now>=f.untilTime then finish("Бросок не подтверждён") end
            return
        end
        if now>=f.untilTime then finish("Прыжок отменён");return end
        if not stack or stack.itemId~=f.id or stack.count<1 or M.Cooldowns.isCoolingDown(f.id)
            or M.Movement.isUsingItem() or M.Keybind.isActionBlocked("useItem") or M.Keybind.isActionDown("useItem")
            or not M.PvpArea.canUseWeaponsAt(M.Movement.getPosition()) then finish("Заряд недоступен");return end
        if f.setter then f.turned=true;f.setter(f.yaw,-math.rad(89.9)) end
        if f.stage=="select" then f.stage="aim";f.ready=now+.06;return end
        if f.stage=="aim" then
            if not M.Movement.isOnGround() or M.Keybind.isActionBlocked("jump") or M.Keybind.isActionDown("jump") then finish("Прыжок недоступен");return end
            if now<f.ready or M.Movement.getLookVector().Y>-.999 then return end
            f.stage="jump";f.started=now;f.untilTime=now+.32
            M.Keybind.pressAction_5("jump")
            return
        end
        if M.Movement.isOnGround() or now-f.started<tonumber(settings.windDelay)/1000 then return end
        if M.Movement.getLookVector().Y>-.999 or M.Movement.getVelocity().Y<=0 then finish("Бросок отменён");return end
        f.stage="confirm";f.untilTime=now+.45
        M.Keybind.pressAction_5("useItem")
    end
    local function handleWind()
        if not utility.windEnabled or menuOpen or utility.layoutEditing then return end
        if utility.busy or time() < nextTap or pending then return end
        local reason = utility.dependency({"Items", "ItemUse", "Cooldowns", "PvpArea"})
        if reason then windMessage(reason); return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating()
            or M.Entities.isLocalVanished() or M.Inventory.isOpen() or M.Keybind.isInputBlocked()
            or M.Keybind.isActionBlocked("useItem") or M.Keybind.isActionDown("useItem")
            or M.Movement.isUsingItem() or UserInputService:GetFocusedTextBox() ~= nil then windMessage("Use unavailable"); return end
        if settings.windMode=="Jump" then beginJump();return end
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
        local before = utility.windEnabled
        utility.windEnabled = not utility.windEnabled
        if utility.windEnabled == before then
            utility.windStatus.Text = "Toggle failed"; return
        end
        if not utility.windEnabled then finish();pending = nil; utility.windHint.Visible = false end
        utility.paintWind(utility.windEnabled, false)
        utility.mobileWind.Visible = utility.layoutEditing or (utility.windEnabled and not menuOpen)
        utility.windStatus.Text = utility.windEnabled and "WIND / назначенная клавиша" or "Выключено"
    end)
    local function activateWind()
        local ok, err = pcall(handleWind)
        if not ok then finish() end
        if not ok then pending = nil; windMessage("Use error / console"); warn("[LUCID Wind]", err) end
    end
    profiles.lifecycle.connect(utility.mobileWind.Activated, activateWind)
    profiles.binds.shortcuts.windUseKey.keyCallback = activateWind
    local conn = profiles.lifecycle.connect(RunService.RenderStepped, function()
        profiles.performance.text(utility.mobileWind,utility.keyCaption("WIND",settings.windUseKey))
        if flight then
            local ok,err=pcall(advanceJump)
            if not ok then finish("Ошибка прыжка");warn("[LUCID WIND]",err) end
        end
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
    profiles.lifecycle.onUnload(function() conn:Disconnect();finish();pending = nil end)
end)()

-- === AUTO TOOL ===
-- The game handles mining. Auto Tool selects an item and tracks one temporary exchange.
;(function()
    local titles={pickaxe="Кирка",axe="Топор",shovel="Лопата",hoe="Мотыга",shears="Ножницы",sword="Меч"}
    local groups={}
    local function add(kind,words)
        for word in words:gmatch("%S+") do groups[word]=kind end
    end
    add("pickaxe",[[stone cobble cobblestone mossycobblestone smoothstone stonebrick stonebricks
        granite diorite andesite obsidian cryingobsidian sandstone redsandstone endstone deepslate
        cobbleddeepslate netherrack blackstone basalt prismarine terracotta concrete coalblock
        ironblock goldblock diamondblock emeraldblock copperblock netheriteblock lapisblock quartzblock
        redstoneblock amethystblock rawironblock rawgoldblock rawcopperblock blockofiron blockofgold
        blockofdiamond ironbars irontrapdoor irondoor ironore goldore copperore coalore lapisore emeraldore
        redstoneore diamondore quartzore nethergoldore netherquartzore ancientdebris brick bricks anvil
        enchantingtable furnace blastfurnace smoker cauldron hopper rail spawner ice blueice packedice
        dispenser dropper observer piston stickypiston enderchest respawnanchor tuff calcite magma magmablock]])
    add("axe",[[log logs wood planks plank woodenplanks timber stem hyphae craftingtable workbench
        chest trappedchest barrel bookshelf fence ladder sign pumpkin carvedpumpkin melon beehive loom
        jukebox noteblock campfire composter cartographytable fletchingtable smithingtable]])
    add("shovel",[[dirt grass grassblock soil sand redsand gravel clay clayblock mud snow snowblock
        snowlayer powder snowlayerblock powdersnow soulsand soulsoil podzol coarsedirt rooteddirt
        dirtpath grasspath path mycelium farmland concretesand concretepowder]])
    add("hoe",[[hay haybale hayblock sponge wetsponge mossblock sculk sculkcatalyst driedkelpblock netherwartblock]])
    add("shears",[[wool carpet leaves vines vine]])
    add("web",[[web cobweb spiderweb cobwebblock webblock]])
    local function key(s)
        if type(s)~="string" or #s>100 then return "" end
        return (s:lower():gsub("^.-:",""):gsub("[^%w]",""))
    end
    local function tool(s)
        local k=key(s)
        if titles[k] then return k end
        if k:match("pickaxe$") or k:match("pick$") then return "pickaxe" end
        if k:match("axe$") then return "axe" end
        if k:match("shovel$") or k:match("spade$") then return "shovel" end
        if k:match("shears$") or k=="scissors" then return "shears" end
        if k:match("hoe$") then return "hoe" end
        if k:match("sword$") then return "sword" end
    end
    local function block(s)
        local k=key(s)
        if k=="bedrock" or k=="barrier" or k=="air" then return "skip" end
        if groups[k] then return groups[k] end
        if k:match("wool$") or k:match("leaves$") or k:match("carpet$") then return "shears" end
        if k:match("concretepowder$") then return "shovel" end
        if k:match("planks?$") or k:match("log$") or k:match("wood$") or k:match("hyphae$")
            or k:match("stem$") or k:match("fencegate$") or k:match("fence$") then return "axe" end
        if k:match("stone$") or k:match("bricks?$") or k:match("concrete$") or k:match("terracotta$")
            or k:match("deepslate$") or k:match("cobblestonewall$") or k:match("copper$") then return "pickaxe" end
        if k:sub(1,9)=="deepslate" and groups[k:sub(10)]=="pickaxe" then return "pickaxe" end
        local prefix=k:match("^(.-)stairs$") or k:match("^(.-)slab$") or k:match("^(.-)wall$")
        if prefix then
            if groups[prefix] then return groups[prefix] end
            if prefix:match("stone$") or prefix:match("brick$") then return "pickaxe" end
            if prefix=="oak" or prefix=="spruce" or prefix=="birch" or prefix=="jungle" or prefix=="darkoak"
                or prefix=="acacia" or prefix=="cherry" or prefix=="mangrove" or prefix=="bamboo" then return "axe" end
        end
    end
    local function fromInfo(info)
        if type(info)~="table" then return block(info) end
        if info.unbreakable==true or info.breakable==false then return "skip" end
        if info.isCobweb==true or info.isWeb==true then return "web" end
        return tool(info.preferredTool) or tool(info.bestTool) or tool(info.requiredTool)
            or tool(info.harvestTool) or tool(info.toolType) or tool(info.tool)
            or block(info.blockId) or block(info.blockType) or block(info.itemId) or block(info.id)
            or block(info.kind) or block(info.type) or block(info.name) or block(info.displayName)
    end
    local function fromPart(p)
        if typeof(p)~="Instance" then return end
        return tool(p:GetAttribute("PreferredTool")) or tool(p:GetAttribute("RequiredTool"))
            or block(p:GetAttribute("BlockId")) or block(p:GetAttribute("BlockType"))
            or block(p:GetAttribute("BlockName")) or block(p.Name)
    end
    local function wanted(hit)
        local part=hit.part
        local result=fromInfo(hit.info) or fromInfo(hit.blockInfo) or fromInfo(hit.block) or fromInfo(hit)
        if result then return result end
        if not part then return end
        if M.Blocks and M.Blocks.getBlockInfo then
            local ok,info=pcall(M.Blocks.getBlockInfo,part)
            if ok then result=fromInfo(info) end
        end
        if not result and M.BlockPlacement and M.BlockPlacement.isPlacedPart and M.BlockPlacement.getBlockInstance then
            local ok,placed=pcall(M.BlockPlacement.isPlacedPart,part)
            if ok and placed then
                local good,obj=pcall(M.BlockPlacement.getBlockInstance,part)
                if good then result=fromPart(obj) or fromInfo(obj) end
            end
        end
        return result or fromPart(part)
    end
    local function grade(name)
        if name:find("netherite",1,true) then return 6 end
        if name:find("diamond",1,true) then return 5 end
        if name:find("iron",1,true) then return 4 end
        if name:find("stone",1,true) then return 3 end
        if name:find("gold",1,true) then return 2 end
        return 1
    end
    local function choose(slots,selected,kind,first,last)
        local best,highest,picked=nil,-1,nil
        for i=first or 1,last or 9 do
            local stack=slots[i]
            if stack and stack.itemId and (stack.count or 0)>0 and (type(stack.durability)~="number" or stack.durability>0) then
                local info=(M.Items and M.Items[stack.itemId]) or {}
                local name=key(stack.itemId)
                local k=tool(info.toolType) or tool(info.kind) or tool(name)
                    or tool(info.heldModel) or tool(info.name) or tool(info.displayName)
                if k==kind or (kind=="web" and (k=="shears" or k=="sword")) then
                    local score=grade(name..key(info.material)..key(info.name)..key(info.heldModel))
                    if kind=="web" and k=="shears" then score=score+10 end
                    if score>highest or (score==highest and i==selected) then best,highest,picked=i,score,k end
                end
            end
        end
        return best,picked
    end
    local hold
    local function say(msg)
        if utility.autoToolInfo.Text~=msg then utility.autoToolInfo.Text=msg end
    end
    -- One borrowed tool at a time. Never exchange a slot whose contents changed.
    local pending
    local function snapshot(s)
        if not s then return nil end
        return {itemId=s.itemId,count=s.count,durability=s.durability,isCharged=s.isCharged}
    end
    local function same(a,b)
        if not a or not b then return a==b end
        return a.itemId==b.itemId and a.count==b.count and a.durability==b.durability and a.isCharged==b.isCharged
    end
    local function pairOK(slots,b,returning)
        if not slots then return false end
        if not returning then return same(slots[b.source],b.tool) and same(slots[b.dest],b.backup) end
        local worn=slots[b.dest]
        if not same(slots[b.source],b.backup) then return false end
        if not worn then return true end -- A broken tool can leave an empty slot.
        return worn.itemId==b.tool.itemId and worn.count==b.tool.count and worn.isCharged==b.tool.isCharged
            and (worn.durability==b.tool.durability or (type(worn.durability)=="number"
                and type(b.tool.durability)=="number" and worn.durability<=b.tool.durability))
    end
    local function selectOriginal(h)
        if not h.original or h.manual or utility.busy or M.Inventory.isOpen() then return end
        if M.Inventory.getSelectedSlot_5()~=h.expected then return end
        local slots=utility.readHotbarSnapshot()
        local old=slots and slots[h.original]
        local held=slots and slots[h.expected]
        local broken=h.loan and h.loan.dest==h.expected and not held
        if (old and old.itemId or false)==h.originalId and (broken or (held and held.itemId==h.expectedId)) then
            M.Inventory.selectSlot_5(h.original)
        end
    end
    local function endJob(msg)
        local j=pending
        pending=nil
        if j then
            if j.owned then pcall(M.Inventory.close) end
            utility.busy=false
        end
        if msg then hold=nil;say(msg) end
    end
    local function openBag(h,b,returning)
        if pending or utility.busy or M.Inventory.isOpen() or type(M.Keybind.pressAction_5)~="function"
            or type(utility.exchangeTool)~="function" or type(M.Inventory.close)~="function" then return false end
        local selected=M.Inventory.getSelectedSlot_5()
        pending={h=h,bag=b,returning=returning,stage="open",deadline=time()+.9,selected=selected}
        utility.busy=true
        say(returning and "Возвращаю инструмент" or "Беру из инвентаря")
        local ok,result=pcall(M.Keybind.pressAction_5,"openInventory")
        if not ok or result==false then endJob("Инвентарь недоступен");return false end
        return true
    end
    local function finish(restore)
        local h=hold
        if not h then say(settings.autoToolOn and "Ожидание добычи" or "Выключено");return end
        h.ended=true
        h.restore=restore and settings.toolReturn=="Вкл"
        if pending then return end
        if h.restore then
            pcall(selectOriginal,h)
            if h.loan and not menuOpen and not utility.layoutEditing and not utility.busy and not M.Inventory.isOpen() then
                local b=h.loan
                local slots=utility.readHotbarSnapshot()
                if not pairOK(slots,b,true) then hold=nil;say("Слоты изменены");return end
                if slots[b.dest] or b.backup then
                    if openBag(h,b,true) then return end
                    hold=nil;say("Проверь хотбар");return
                end
            end
        end
        hold=nil
        say(settings.autoToolOn and "Ожидание добычи" or "Выключено")
    end
    utility.resetAutoTool=function() finish(true) end
    local function advanceBag()
        local j=pending
        local h,b=j.h,j.bag
        local inv=M.Inventory
        local opened=inv.isOpen()
        if opened and j.stage=="open" then j.owned=true end
        if not M.Physics.isWorldLoaded() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished()
            or M.Camera.isViewDetached() or menuOpen or utility.layoutEditing then endJob("Пауза");return end
        if time()>=j.deadline then endJob("Проверь инвентарь");return end
        if inv.getSelectedSlot_5()~=j.selected then h.manual=true end
        if j.stage=="open" then
            if not opened then return end
            -- A manual choice of a different slot must be preserved during cleanup.
            if (h.manual and (not j.returning or inv.getSelectedSlot_5()==b.dest))
                or (not j.returning and (h.ended or not settings.autoToolOn or settings.toolBag~="Вкл")) then
                endJob("Выбор отменён");return
            end
            local slots=utility.readHotbarSnapshot()
            if not pairOK(slots,b,j.returning) then endJob("Слоты изменены");return end
            j.beforeA=snapshot(slots[b.source])
            j.beforeB=snapshot(slots[b.dest])
            if not utility.exchangeTool(b.source,b.dest) then endJob("Обмен недоступен");return end
            j.stage="verify";j.deadline=time()+.8
        end
        if j.stage=="verify" then
            local slots=utility.readHotbarSnapshot()
            if not slots or not same(slots[b.source],j.beforeB) or not same(slots[b.dest],j.beforeA) then
                if not opened then endJob("Обмен не подтверждён") end
                return
            end
            if j.returning then h.loan=nil else h.loan=b end
            if opened then inv.close() end
            j.owned=false;j.stage="close";j.deadline=time()+.8
        end
        if j.stage=="close" then
            if inv.isOpen() then return end
            endJob()
            if h.ended or h.manual or not settings.autoToolOn then
                if j.returning then hold=nil;say(settings.autoToolOn and "Ожидание добычи" or "Выключено")
                else finish(h.restore~=false) end
                return
            end
            h.kind=nil;h.nextAt=time()+.08
            if j.returning then
                h.expected=inv.getSelectedSlot_5();h.expectedId=nil
                say("Подбор инструмента");return
            end
            local slots=utility.readHotbarSnapshot()
            if not slots or not same(slots[b.dest],b.tool) then hold=nil;say("Слоты изменены");return end
            h.previous=j.selected;h.deadline=time()+.25
            h.expected=b.dest;h.expectedId=b.tool.itemId
            inv.selectSlot_5(b.dest)
            say(titles[b.kind].." · слот "..b.dest)
        end
    end
    local function borrow(h,slots,selected,source,k)
        if h.loan then
            if not pairOK(slots,h.loan,true) then h.manual=true;say("Слоты изменены");return end
            if not openBag(h,h.loan,true) then h.manual=true;say("Обмен недоступен") end
            return
        end
        if not h.original then
            h.original=selected
            h.originalId=slots[selected] and slots[selected].itemId or false
        end
        local dest
        for i=1,9 do if i~=h.original and i~=selected and not slots[i] then dest=i;break end end
        if not dest then
            for i=9,1,-1 do if i~=h.original and i~=selected then dest=i;break end end
        end
        if not dest then say("Нет слота");return end
        local b={source=source,dest=dest,tool=snapshot(slots[source]),backup=snapshot(slots[dest]),kind=k}
        if not openBag(h,b,false) then h.manual=true;say("Обмен недоступен") end
    end
    local function safeContext()
        return not (menuOpen or utility.layoutEditing or utility.busy or M.Inventory.isOpen()
            or M.Keybind.isInputBlocked() or UserInputService:GetFocusedTextBox() or utility.mouseInputFree()
            or M.Camera.isViewDetached() or not M.Physics.isWorldLoaded()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() or M.Movement.isUsingItem())
    end
    local function update()
        local h=hold
        if not h or h.manual then return end
        if not settings.autoToolOn or not safeContext() then finish(false);return end
        local selected=M.Inventory.getSelectedSlot_5()
        if not selected or selected<1 or selected>9 then finish(false);return end
        if h.expected and selected~=h.expected then
            if h.previous and selected==h.previous and time()<h.deadline then return end
            h.manual=true;say("Слот выбран вручную");return
        end
        h.previous=nil
        if not h.expected then h.expected=selected end
        if not M.Build or not M.Build.getTargetedBlock then say("Блоки недоступны");return end
        local hit=M.Build.getTargetedBlock()
        if not hit then h.kind=nil;say("Наведи на блок");return end
        local entity,_,impact=M.Combat.getTargetedEntity_5(4)
        if entity and typeof(impact)=="Vector3" and M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(),impact) then
            finish(true);return
        end
        local kind=wanted(hit)
        if not kind or kind=="skip" then
            h.kind=nil;say(kind=="skip" and "Блок не ломается" or "Блок не распознан");return
        end
        if h.kind==kind and time()<h.refresh then return end
        h.kind=kind;h.refresh=time()+.35
        local slots=utility.readHotbarSnapshot and utility.readHotbarSnapshot()
        if not slots then h.kind=nil;say("Хотбар недоступен");return end
        if h.expectedId and slots[selected] and slots[selected].itemId~=h.expectedId then
            h.manual=true;say("Предмет изменён");return
        end
        local slot,k=choose(slots,selected,kind)
        if not slot and settings.toolBag=="Вкл" then
            local source,other=choose(slots,selected,kind,10,36)
            if source then borrow(h,slots,selected,source,other);return end
        end
        if not slot then say("Нет инструмента");return end
        if selected~=slot then
            if not h.original then
                h.original=selected
                h.originalId=slots[selected] and slots[selected].itemId or false
            end
            h.previous=selected;h.deadline=time()+.20
            h.expected=slot;h.expectedId=slots[slot].itemId
            M.Inventory.selectSlot_5(slot)
        end
        say(titles[k].." · слот "..slot)
    end
    local function guarded()
        if not pcall(update) then finish(false);say("Выбор недоступен") end
    end
    local function attach(signal,fn) profiles.lifecycle.connect(signal,fn) end
    attach(UserInputService.InputBegan,function(input,processed)
        if not settings.autoToolOn or processed or hold or menuOpen or utility.layoutEditing then return end
        local touch=input.UserInputType==Enum.UserInputType.Touch
        if not touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
        if touch and not utility.touchMode then return end
        hold={input=input,touch=touch,start=input.Position,at=time(),nextAt=time()+.06}
        if not touch then guarded() end
    end)
    attach(UserInputService.InputEnded,function(input)
        if hold and (input==hold.input or (not hold.touch and input.UserInputType==Enum.UserInputType.MouseButton1)) then finish(true) end
    end)
    attach(UserInputService.WindowFocusReleased,function() if hold then finish(true) end end)
    attach(RunService.Heartbeat,function()
        if pending then
            if not pcall(advanceBag) then endJob("Проверь инвентарь") end
            return
        end
        local h=hold
        if not h or h.manual then return end
        if h.touch then
            if (h.input.Position-h.start).Magnitude>18 then finish(true);return end
            if time()-h.at<.28 then return end
        end
        if time()<h.nextAt then return end
        h.nextAt=time()+.06
        guarded()
    end)
    profiles.lifecycle.onUnload(function()
        if pending then endJob("Выключено") end
        if hold then pcall(selectOriginal,hold) end
        hold=nil
    end)
    finish(false)
end)()

-- === VIEWMODEL COSMETICS (native items only) ===
;(function()
    local function initCosmeticViewmodel()
        local RESTORE_STEP = "LucidRestoreViewmodel" .. utility.renderSuffix
        local RENDER_STEP = "LucidRenderViewmodel" .. utility.renderSuffix
        local savedParts = {}
        local groupHand = setmetatable({}, {__mode = "k"})
        local warned = false
        local previewRequest = false
        local previewStart = 0
        local previewHand = "Main"
        local okTransforms,transforms=pcall(function() return require(RS.Client.Controller_5.HeldItemTransforms) end)
        if not okTransforms or type(transforms)~="table" then transforms={} end
        if profiles.lifecycle.state ~= "active" then return end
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
            if preset == "Classic" or (M.Camera.getSpectatedPlayer and M.Camera.getSpectatedPlayer()) or state.useTicks ~= nil or state.swingKind == "stab"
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
        local installed, installError = pcall(function()
            assert(type(originalPose)=="function","Pose unavailable")
            transforms.getFirstPersonPose=customPose
        end)
        if not installed then warn("[LUCID Swing]", installError) end
        profiles.lifecycle.onUnload(function()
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
        local function gatherParts(group)
            local result = {}
            if group:IsA("BasePart") then table.insert(result, group) end
            for _, child in ipairs(group:GetDescendants()) do
                if child:IsA("BasePart") then table.insert(result, child) end
            end
            return result
        end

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
            if utility.phoneViewActive then return end
            local mainActive,offActive=transformFor("Main"),transformFor("Offhand")
            if not mainActive and not offActive then return end
            local camera=workspace.CurrentCamera
            if not camera then return end
            local vm=utility.findVisualView()
            local main=vm and (vm:FindFirstChild("Main") or vm:FindFirstChild("MainHand"))
            if vm and (mainActive or offActive) then
            local cameraCF = camera.CFrame
            local groups = {Main = {}, Offhand = {}}
            for _, group in ipairs(vm:GetChildren()) do
                local parts = gatherParts(group)
                if #parts > 0 then
                    local side = determineHand(group, parts, main, cameraCF)
                    for _, part in ipairs(parts) do table.insert(groups[side], part) end
                end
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
            end
        end

        profiles.lifecycle.bindRender(RESTORE_STEP, Enum.RenderPriority.Camera.Value - 2, function()
            if next(savedParts) then restore() end
        end)
        profiles.lifecycle.bindRender(RENDER_STEP, Enum.RenderPriority.Last.Value + 1, function()
            local ok, err = pcall(render)
            if not ok then
                restore()
                vmStatus.Text = "Viewmodel error: see console"
                if not warned then warned = true; warn("[LUCID ViewModel]", err) end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function()
            profiles.lifecycle.unbindRender(RESTORE_STEP)
            profiles.lifecycle.unbindRender(RENDER_STEP)
            restore()
        end)
    end
    local okVM,errVM=pcall(initCosmeticViewmodel)
    if not okVM then vmStatus.Text="Cosmetics error: "..tostring(errVM);warn("[LUCID Cosmetics]",errVM) end
end)()

if profiles.lifecycle.state ~= "active" then return end

-- === TARGET ESP / HUD / DUMMY MARKERS ===
;(function()
    local hudElapsed = 0
    local scanFolder = make("Folder", nil, {Name = "LucidTargetESP"})
    local scanParts = {}
    local ribbon = {segments = {}, used = 0}
    function ribbon.begin(center)
        ribbon.used = 0
        if not ribbon.anchor then
            ribbon.anchor = make("Part", scanFolder, {Name = "RibbonAnchor", Transparency = 1, Anchored = true, CastShadow = false,
                CanCollide = false, CanQuery = false, CanTouch = false, Size = Vector3.new(.05,.05,.05)})
        end
        ribbon.anchor.CFrame = CFrame.new(center)
    end
    function ribbon.finish()
        for i = ribbon.used + 1, #ribbon.segments do ribbon.segments[i].beam.Enabled = false end
    end
    function ribbon.path(point, segments, width, color0, color1, opacity, taper)
        local step = 1 / segments
        local prev = point(0)
        local tangent = (point(step) - point(-step)) * .5
        local function weight(u)
            if taper then return (1 - u) ^ 1.55 end
            return math.sin(math.pi * u) ^ .65
        end
        for i = 1, segments do
            local u, v = (i - 1) * step, i * step
            local nextPoint = point(v)
            local nextTangent = (point(v + step) - prev) * .5
            ribbon.used += 1
            local entry = ribbon.segments[ribbon.used]
            if not entry then
                local a = make("Attachment", ribbon.anchor, {Name = "RibbonStart"})
                local b = make("Attachment", ribbon.anchor, {Name = "RibbonEnd"})
                entry = {a = a, b = b, beam = make("Beam", ribbon.anchor, {Attachment0 = a, Attachment1 = b,
                    Name = "LucidSilk", LightEmission = .86, LightInfluence = 0, FaceCamera = true, Segments = 6})}
                ribbon.segments[ribbon.used] = entry
            end
            local beam = entry.beam
            entry.a.Position = prev; entry.b.Position = nextPoint
            if tangent.Magnitude > .00001 then entry.a.Axis = tangent.Unit end
            if nextTangent.Magnitude > .00001 then entry.b.Axis = nextTangent.Unit end
            beam.CurveSize0 = tangent.Magnitude / 3; beam.CurveSize1 = nextTangent.Magnitude / 3
            if entry.width ~= width or entry.opacity ~= opacity or entry.u ~= u or entry.v ~= v or entry.taper ~= taper then
                entry.width, entry.opacity, entry.u, entry.v, entry.taper = width, opacity, u, v, taper
                local w0, w1 = weight(u), weight(v)
                beam.Width0 = width * (.03 + .97 * w0); beam.Width1 = width * (.03 + .97 * w1)
                beam.Transparency = NumberSequence.new(1 - opacity * w0, 1 - opacity * w1)
                entry.c0 = nil
            end
            if entry.c0 ~= color0 or entry.c1 ~= color1 then
                beam.Color = ColorSequence.new(color0:Lerp(color1, u), color0:Lerp(color1, v))
                entry.c0, entry.c1 = color0, color1
            end
            beam.Enabled = true
            prev, tangent = nextPoint, nextTangent
        end
    end

    local scanTarget, scanStyle, scanPhase = nil, nil, 0
    local function setESP(target)
        if not settings.esp or not target or profiles.performance.pauseTargetEffects() then
            scanTarget = nil; scanPhase = 0
            if scanFolder.Parent then scanFolder.Parent=nil end
            return
        end
        if not scanTarget or scanTarget.id ~= target.id then scanPhase = 0 end
        scanTarget = target
    end
    local function renderScan(dt)
        if not settings.esp or menuOpen or not scanTarget or profiles.performance.pauseTargetEffects() then setESP(nil); return end
        if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then setESP(nil); return end
        local target = M.Entities.getEntityView(scanTarget.id)
        if not target or not utility.isValidTarget(target)
            or type(target.health) ~= "number" or target.health <= 0 then
            setESP(nil); return
        end
        scanTarget = target
        local scale = target.scale or 1
        if type(scale) ~= "number" or not (scale > 0 and scale < math.huge) or typeof(target.position) ~= "Vector3" or not (target.position.Magnitude < math.huge) then setESP(nil); return end
        local block = M.Config.studsPerBlock
        local height = M.Physics.getPoseHeight(target.pose) * scale * block
        local center = target.position * block
        if not (height > 0 and height < math.huge) then setESP(nil); return end
        local width = settings.targetSize == "Slim" and .82 or settings.targetSize == "Wide" and 1.28 or 1
        local radius = (M.Physics.PLAYER_WIDTH * .5 * scale + .22 * width) * block
        local style = settings.targetStyle
        if scanStyle ~= style then scanStyle = style; scanPhase = 0 end
        local speed = ({Slow = .55, Normal = 1, Fast = 1.8})[settings.targetSpeed] or 1
        scanPhase = scanPhase + math.clamp(dt or 0, 0, .1) * speed
        local phase = scanPhase
        local base = utility.visualColor(settings.scanColor)
        local white = Color3.fromRGB(246, 247, 255)
        local used = 0
        local function piece(cf, size, color, material, transparency, shape)
            used = used + 1
            local part = scanParts[used]
            if not part then
                part = make("Part", scanFolder, {Name = "TargetEffect", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false})
                scanParts[used] = part
            end
            part.Size = size; part.CFrame = cf; part.Color = color
            part.Material = material; part.Transparency = transparency
            part.Shape = shape or Enum.PartType.Block
        end
        local function line(a, b, width2, color, alpha)
            if (b - a).Magnitude < .0001 then return end
            piece(CFrame.lookAt((a + b) * .5, b), Vector3.new(width2, width2, (b - a).Magnitude * 1.025), color, Enum.Material.Neon, alpha or .09)
        end
        local unit = block * scale * width
        local neon = Enum.Material.Neon
        local function orbit(a, r, y)
            return center + Vector3.new(math.cos(a) * radius * r, height * y, math.sin(a) * radius * r)
        end
        local function spark(pos, size, tint, fade)
            piece(CFrame.new(pos), Vector3.new(size, size, size) * unit, tint, neon, fade, Enum.PartType.Ball)
        end
        ribbon.begin(center)
        local second = settings.scanColor == "Theme" and palette.secondary or base:Lerp(white, .42)
        local function stroke(path, n, w, tint, tail, taper)
            ribbon.path(path, n, unit * w * 2.7, tint, tail, .19, taper)
            ribbon.path(path, n, unit * w, tint:Lerp(white, .46), tail, .96, taper)
        end
        if style == "Silk" then
            for arm = 0, 2 do
                local offset = arm * math.pi * 2 / 3
                local tint = arm == 1 and second or base
                local function trail(u)
                    local a = phase * 2.05 + offset - u * 2.94
                    local y = .49 + .32 * math.sin(phase * 1.86 + offset - u * 2.36)
                    return orbit(a, 1.22 + .08 * math.sin(a * 2 + phase), y) - center
                end
                stroke(trail, 6, .067, tint, second, true)
                local p = center + trail(0)
                spark(p, .094, white, .04); spark(p, .155, tint, .68)
                for i = 1, 4 do
                    local u = (phase * .52 + i * .25) % 1
                    local offsetY = math.sin(phase * 3 + i * 1.7) * .082 * unit
                    spark(center + trail(u) + Vector3.new(0, offsetY, 0), .043 * (1 - u) + .009, tint, .22 + .73 * u)
                end
            end
        elseif style == "Eclipse" then
            for ring = 0, 1 do
                for arc = 0, 1 do
                    local function arcPoint(u)
                        local a = phase * (ring == 0 and 1.24 or -1.05) + arc * math.pi + u * 2.98
                        local elevation = math.sin(a + phase * .32) * .265 * (ring == 0 and 1 or -1)
                        return orbit(a, 1.28, .49 + elevation) - center
                    end
                    local tint = ring == 0 and base or second
                    stroke(arcPoint, 5, .029, tint, second, false)
                    local pos = center + arcPoint(.5)
                    spark(pos, .061, white, .05); spark(pos, .112, tint, .72)
                end
            end
        elseif style == "Helix" then
            for side = 0, 1 do
                local function turn(u)
                    local a = phase * 1.88 + math.pi * side + u * math.pi * 2.45
                    return orbit(a, 1.12 + .08 * math.cos(u * math.pi * 2), .045 + .91 * u) - center
                end
                stroke(turn, 10, .042, side == 0 and base or second, side == 0 and second or base, false)
                for j = 0, 5 do
                    local u = (j / 6 + phase * .29) % 1
                    local f = math.sin(u * math.pi)
                    spark(center + turn(u), .022 + .033 * f, white, 1 - .94 * f)
                end
            end
        elseif style == "Wisps" then
            for arm = 0, 2 do
                local prev
                for j = 0, 12 do
                    local u = j / 12
                    local a = phase * 2.35 + arm * 2 * math.pi / 3 - u * 1.72
                    local f = 1 - u
                    local p = orbit(a, 1.18 + .08 * math.cos(2 * a), .48 + .32 * math.sin(1.7 * phase + arm * 2 - u * 1.65))
                    if prev then
                        line(prev, p, unit * (.009 + .052 * f * f), base:Lerp(white, .72 * f * f), .06 + .9 * u * u)
                    else
                        spark(p, .105, base:Lerp(white, .85), .03)
                        spark(p, .19, base, .78)
                    end
                    if j % 4 == 2 then spark(p + Vector3.new(0, .06 * unit, 0), .035 * f + .012, base, .22 + .55 * u) end
                    prev = p
                end
            end
        elseif style == "Crystals" then
            for i = 0, 4 do
                local a = phase * 1.32 + i * math.pi * .4
                local y = .48 + .22 * math.sin(phase * 2 + i * 1.9)
                local cf = CFrame.new(orbit(a, 1.22, y)) * CFrame.Angles(.18 * math.sin(a), phase * 2 - a, .26 * math.cos(a))
                local tip = (cf * CFrame.new(0, .19 * unit, 0)).Position
                local foot = (cf * CFrame.new(0, -.16 * unit, 0)).Position
                local tint = base:Lerp(white, .45 + .25 * math.sin(a))
                for j = 0, 3 do
                    local corner = (cf * CFrame.Angles(0, j * math.pi / 2, 0) * CFrame.new(.086 * unit, 0, 0)).Position
                    line(tip, corner, unit * .013, tint, .08)
                    line(foot, corner, unit * .012, base, .22)
                end
                piece(cf, Vector3.new(.077, .19, .077) * unit, base, neon, .26)
                spark(tip, .036, white, .03)
            end
        elseif style == "Lightning" then
            for bolt = 0, 2 do
                local prev
                local pulse = .5 + .5 * math.sin(phase * 8 + bolt * 2)
                for i = 0, 8 do
                    local u = i / 8
                    local a = phase * 1.6 + bolt * math.pi * 2 / 3 + u * .99
                    local reach = 1.15 + .13 * math.sin(i * 12.7 + bolt * 8.2 + phase * 13) + .07 * math.sin(i * 7.9 - phase * 9)
                    local point = orbit(a, reach, .035 + u * .93)
                    if prev then
                        line(prev, point, .054 * unit, base, .84 - .18 * pulse)
                        line(prev, point, .016 * unit, base:Lerp(white, .42 + .45 * pulse), .08)
                        if i == 3 or i == 6 then
                            line(point, orbit(a + .23, reach + .14, u - .12), .011 * unit, base, .36)
                        end
                    end
                    prev = point
                end
            end
        elseif style == "Diamond" then
            local top = orbit(0, 0, 1.04)
            local bottom = orbit(0, 0, .03)
            for i = 0, 3 do
                local a = phase * .9 + i * math.pi / 2
                local p = orbit(a, 1.25, .51)
                local q = orbit(a + math.pi / 2, 1.25, .51)
                local tint = base:Lerp(white, .34 + .32 * math.cos(phase * 3 - i * 1.57))
                line(top, p, .016 * unit, tint, .15)
                line(p, bottom, .016 * unit, base, .22)
                line(p, q, .012 * unit, base, .38)
                spark(p, .067, tint, .02)
                for j = 0, 3 do
                    local f = (phase * .68 + i * .25 - j * .038) % 1
                    local pos = f < .5 and top:Lerp(p, f * 2) or p:Lerp(bottom, f * 2 - 1)
                    spark(pos, .056 - .011 * j, white, .08 + .18 * j)
                end
            end
        else
            local progress = (1 - math.cos(phase * 4.2)) * .5
            local y = .04 + .92 * progress
            local lag = .04 + .92 * (1 - math.cos(phase * 4.2 - .24)) * .5
            for i = 0, 27 do
                local a = i * math.pi / 14
                local b = a + math.pi / 14
                local glow = (.5 + .5 * math.cos(2 * a - phase * 4)) ^ 2
                line(orbit(a, 1, y), orbit(b, 1, y), (.014 + .014 * glow) * unit, base:Lerp(white, .72 * glow), .12)
                line(orbit(a, 1.02, lag), orbit(b, 1.02, lag), .028 * unit, base, .84 - .29 * glow)
            end
        end
        ribbon.finish()
        for i = used + 1, #scanParts do scanParts[i].Transparency = 1 end
        if scanFolder.Parent ~= workspace then scanFolder.Parent = workspace end
    end

    local function clearTarget()
        setESP(nil)
        profiles.targetHud.Visible = false
        profiles.setHealthMeter(0)
        profiles.setPortrait(nil)
    end
    utility.clearTarget = clearTarget

    local function showHud()
        if (not hudOn and (not settings.esp or profiles.performance.pauseTargetEffects())) or menuOpen
            or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
            or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
            clearTarget(); return
        end
        local target = aimEnabled and lastAimTarget or nil
        local displayRange = utility.combatRange("aimRange")
        if not target then
            displayRange = utility.combatRange("triggerRange")
            target = M.Combat.getTargetedEntity_5(displayRange)
        end
        if not target or not utility.isValidTarget(target) then
            clearTarget(); return
        end
        local eye = M.Movement.getEyePosition_5()
        local height = M.Physics.getPoseHeight(target.pose) * (target.scale or 1)
        local delta = target.position + Vector3.new(0, height * 0.55, 0) - eye
        local dist = delta.Magnitude
        if dist < 1e-6 or dist > displayRange or M.Physics.getBlockHitDistance(eye, delta.Unit, dist) ~= nil then
            clearTarget(); return
        end
        setESP(target)
        if not hudOn then profiles.targetHud.Visible = false; return end
        local name = target.model and target.model:GetAttribute(M.Config.world.nametagNameAttribute)
        if type(name) ~= "string" or name == "" then name = utility.targetKind(target) end
        profiles.targetName.Text = name
        local hp = math.max(0, target.health or 0)
        local maxHp = M.Properties.values.maxhealth
        if type(maxHp) ~= "number" or maxHp <= 0 then maxHp = M.Config.combat.maxHealth end
        profiles.targetHP.Text = string.format("%d/%d HP", math.ceil(hp), math.ceil(maxHp))
        profiles.targetMeta.Text = string.format("%.1f blk", dist)
        profiles.setPortrait(target)
        profiles.setHealthMeter(math.clamp(hp / math.max(maxHp, 1), 0, 1))
        profiles.targetHud.Visible = true
    end

    local scanElapsed = 0
    local hudConnection = profiles.lifecycle.connect(RunService.RenderStepped, function(dt)
        hudElapsed += dt
        if hudElapsed >= profiles.performance.interval(.10,.12,.15) then
            hudElapsed = 0
            local good, err = pcall(showHud)
            if not good then
                clearTarget()
                if not utility.hudWarned then
                    utility.hudWarned = true; warn("[LUCID Target HUD]", err)
                end
            else utility.hudWarned = false end
        end
        scanElapsed = scanElapsed + dt
        if scanTarget and scanElapsed >= profiles.performance.interval(0,1/30,1/24) then
            local step = math.min(scanElapsed,.10)
            scanElapsed = 0
            local ok, err = pcall(renderScan, step)
            if not ok then
                setESP(nil)
                if not utility.targetEffectWarned then utility.targetEffectWarned = true; warn("[LUCID Target ESP]", err) end
            else utility.targetEffectWarned = false end
        elseif not scanTarget then scanElapsed = 0 end
    end)
    profiles.lifecycle.onUnload(function()
        enabled = false
        aimEnabled = false
        lookSetter = nil
        hudConnection:Disconnect()
        scanFolder:Destroy()
        if profiles.meterTween and profiles.meterTween() then profiles.meterTween():Cancel() end
        profiles.lifecycle.unbindRender(utility.aimStep)
        profiles.lifecycle.unbindRender(utility.triggerStep)
    end)
end)()

;(function()
    local function initAmbientParticles()
        local rng = Random.new()
        local density = {Light = 34, Normal = 64, Dense = 96}
        local folder
        local particles, parts, frames = {}, {}, {}
        local elapsed = 0
        local lastOrigin
        local block = M.Config.studsPerBlock
        if type(block) ~= "number" or block <= 0 then block = 3 end
        local function clear()
            if folder then folder:Destroy(); folder = nil end
            table.clear(particles); table.clear(parts); table.clear(frames)
            lastOrigin = nil; elapsed = 0
        end
        local function seed(p, camera, initial)
            local cf = camera.CFrame
            local angle = rng:NextNumber(-math.pi, math.pi)
            local look = cf.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if p.front and flat.Magnitude > 0.001 then
                angle = math.atan2(flat.Z, flat.X) + rng:NextNumber(-1.28, 1.28)
            end
            local r = p.near and rng:NextNumber(2.1, 6.6) or rng:NextNumber(6.7, 13.2)
            p.position = cf.Position + Vector3.new(math.cos(angle) * r,
                rng:NextNumber(-1.6, p.near and 2.8 or 5.2), math.sin(angle) * r) * block
            p.velocity = Vector3.new(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0.10, 0.42),
                rng:NextNumber(-0.25, 0.25)) * block
            p.life = rng:NextNumber(5.5, 10)
            p.age = initial and rng:NextNumber(0.4, p.life - 1) or 0
            p.phase = rng:NextNumber(0, 2 * math.pi)
            p.part.CFrame = CFrame.new(p.position)
            p.part.Transparency = initial and 0.18 or 1
        end
        local function ensure(count, camera)
            if not folder then folder = make("Folder", workspace, {Name = "LucidAmbientMotes"}) end
            while #particles > count do
                local p = table.remove(particles)
                p.part:Destroy(); table.remove(parts); table.remove(frames)
            end
            for i = #particles + 1, count do
                local near = i % 3 ~= 0
                local size = block * rng:NextNumber(0.038, 0.078) * (near and 1 or 1.22)
                local part = make("Part", nil, {
                    Name = "AmbientMote", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
                    CastShadow = false, Material = Enum.Material.Neon, Shape = i % 4 == 0 and Enum.PartType.Block or Enum.PartType.Ball,
                    Size = Vector3.new(size, size, size), Color = i % 5 == 0 and palette.text or palette.accent,
                    Transparency = 1,
                })
                local p = {part = part, near = near, front = i % 2 == 0}
                seed(p, camera, true)
                part.Parent = folder
                particles[i], parts[i], frames[i] = p, part, part.CFrame
            end
        end
        local function tick(dt)
            local camera = workspace.CurrentCamera
            if profiles.performance.paused("worldParticles") or not settings.worldParticles or not camera then
                if folder then clear() end
                return
            end
            elapsed = elapsed + dt
            if elapsed < 1 / 30 then return end
            local step = math.min(elapsed, 0.12)
            elapsed = 0
            local origin = camera.CFrame.Position
            if lastOrigin and (origin - lastOrigin).Magnitude > block * 16 then clear() end
            lastOrigin = origin
            local count = density[settings.worldParticleDensity] or density.Normal
            ensure(count, camera)
            for i, p in ipairs(particles) do
                p.part.Color = i % 5 == 0 and palette.text or palette.accent
                p.age = p.age + step
                local offset = p.position - origin
                if p.age >= p.life or offset.Magnitude > block * 15 then
                    seed(p, camera, false)
                else
                    local t = p.age
                    local drift = Vector3.new(math.sin(t * 0.9 + p.phase), 0.18 * math.sin(t * 1.6 + p.phase),
                        math.cos(t * 0.7 + p.phase)) * block * 0.18
                    p.position = p.position + (p.velocity + drift) * step
                end
                local fade = math.min(1, p.age / 0.55, (p.life - p.age) / 0.9)
                local twinkle = 0.76 + 0.24 * math.sin(p.age * 2.7 + p.phase)
                p.part.Transparency = 1 - math.clamp(fade * twinkle, 0, 1) * 0.90
                frames[i] = CFrame.new(p.position) * CFrame.Angles(p.age * 0.35, p.phase + p.age * 0.6, p.phase)
            end
            workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
            utility.worldParticleInfo.Text = string.format("%d particles / theme color", count)
        end
        local conn = profiles.performance.visual("worldParticles",function(dt)
            local ok, err = pcall(tick, dt)
            if not ok then
                clear()
                settings.worldParticles = false
                utility.paintWorldParticles(false, true)
                utility.worldParticleInfo.Text = "Error / see console"
                warn("[LUCID Ambient Particles]", err)
            end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); clear() end)
    end
    local ok, err = pcall(initAmbientParticles)
    if not ok then
        settings.worldParticles = false
        utility.paintWorldParticles(false, true)
        utility.worldParticleInfo.Text = "Unavailable / see console"
        warn("[LUCID Ambient Particles startup]", err)
    end
end)()

;(function()
    local function initDummyMarkers()
        local folder = make("Folder", workspace, {Name = "LucidDummyMarkers"})
        local records = {}
        local elapsed = 0
        local MAX_DISTANCE = 24
        local MAX_MARKERS = 12
        local block = M.Config.studsPerBlock
        local function clear()
            for id, r in pairs(records) do r.part:Destroy(); records[id] = nil end
        end
        local function createMarker(id)
            local p = make("Part", folder, {Name = "DummyMarker", Size = Vector3.new(1,1,1),
                Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1})
            local outline = make("SelectionBox", p, {Adornee = p, Color3 = palette.accent, SurfaceColor3 = palette.accent,
                SurfaceTransparency = 0.93, LineThickness = 0.035, Visible = false})
            local billboard = make("BillboardGui", p, {Adornee = p, Size = UDim2.fromOffset(100,24),
                AlwaysOnTop = false, MaxDistance = MAX_DISTANCE * block, Enabled = false})
            local panel = make("Frame", billboard, {Size = UDim2.fromScale(1,1), BorderSizePixel = 0,
                BackgroundColor3 = palette.glass, BackgroundTransparency = 0.22})
            round(panel, 7)
            local name = label(panel, "Target", 10, UDim2.fromOffset(3,0), UDim2.new(1,-6,.53,0), palette.text, Enum.Font.GothamMedium)
            name.TextXAlignment = Enum.TextXAlignment.Center
            local stats = label(panel, "", 9, UDim2.new(0,3,.53,0), UDim2.new(1,-6,.47,0), palette.accent)
            stats.TextXAlignment = Enum.TextXAlignment.Center
            local record = {part = p, outline = outline, billboard = billboard, name = name, stats = stats}
            records[id] = record
            return record
        end
        local function tick(dt)
            if not (settings.dummyESP or settings.dummyNames or settings.practiceBounds) or menuOpen
                or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                if next(records) then clear() end
                elapsed = 0; return
            end
            elapsed = elapsed + dt
            if elapsed < profiles.performance.interval(1/24,1/12,1/10) then return end
            elapsed = 0
            local eye = M.Movement.getEyePosition_5()
            local aimedId, reach, hitDistance
            if settings.practiceBounds then
                local ok, t, r, d = pcall(function()
                    local target, _, hit = M.Combat.getTargetedEntity_5(utility.combatRange("triggerRange"))
                    if not target or not utility.isValidTarget(target) or typeof(hit) ~= "Vector3" then return end
                    local distance = (hit - eye).Magnitude
                    if not (distance < math.huge) then return end
                    return target.id, M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(), hit) == true, distance
                end)
                if ok then aimedId, reach, hitDistance = t, r, d end
            end
            local choices = {}
            local maxDistance = (settings.dummyESP or settings.dummyNames) and MAX_DISTANCE or math.max(6, utility.combatRange("triggerRange"))
            for _, e in pairs(M.Entities.getEntityViewList_5()) do
                if e.id ~= nil and utility.isValidTarget(e) and typeof(e.position) == "Vector3"
                    and type(e.health) == "number" and e.health > 0 then
                    local scale = type(e.scale) == "number" and e.scale or 1
                    local h = M.Physics.getPoseHeight(e.pose) * scale
                    local center = e.position + Vector3.new(0, h * 0.5, 0)
                    local delta = center - eye
                    local distance = delta.Magnitude
                    if distance > 0.001 and distance <= maxDistance
                        and M.Physics.getBlockHitDistance(eye, delta.Unit, distance) == nil then
                        choices[#choices + 1] = {entity = e, center = center, height = h, scale = scale, distance = distance}
                    end
                end
            end
            table.sort(choices, function(a, b) return a.distance < b.distance end)
            local seen = {}
            for i = 1, math.min(MAX_MARKERS, #choices) do
                local c = choices[i]; local e = c.entity
                seen[e.id] = true
                local r = records[e.id] or createMarker(e.id)
                local w = M.Physics.PLAYER_WIDTH * c.scale * block
                local h = c.height * block
                r.part.Size = Vector3.new(w, h, w)
                r.part.CFrame = CFrame.new(c.center * block)
                r.billboard.StudsOffsetWorldSpace = Vector3.new(0, h * 0.5 + 0.18 * block, 0)
                local tagFactor = settings.nameTagSize == "Tiny" and .82 or settings.nameTagSize == "Medium" and 1.16 or 1
                local distanceFactor = math.clamp(1 - c.distance / 70, .76, 1)
                local tagScale = tagFactor * distanceFactor
                r.billboard.Size = UDim2.fromOffset(math.floor((settings.practiceBounds and 155 or 100) * tagScale), math.floor(24 * tagScale))
                r.name.TextSize = math.max(8, math.floor(10 * tagScale + .5))
                r.stats.TextSize = math.max(8, math.floor(9 * tagScale + .5))
                local color = utility.visualColor(settings.dummyColor)
                if settings.practiceBounds and e.id == aimedId and reach ~= nil then
                    color = reach and Color3.fromRGB(105,240,154) or palette.error
                end
                r.outline.Color3 = color
                r.outline.SurfaceColor3 = color
                r.outline.Visible = settings.dummyESP or settings.practiceBounds
                r.billboard.Enabled = settings.dummyNames or settings.practiceBounds
                local name
                if typeof(e.model) == "Instance" and type(M.Config.world.nametagNameAttribute) == "string" then
                    name = e.model:GetAttribute(M.Config.world.nametagNameAttribute)
                end
                r.name.Text = type(name) == "string" and name ~= "" and name or utility.targetKind(e)
                r.stats.Text = string.format("%d HP · %.1f", math.ceil(e.health), c.distance)
                if settings.practiceBounds then
                    if not settings.dummyNames then r.name.Text = "Hull estimate" end
                    if e.id == aimedId and reach ~= nil and hitDistance then
                        r.stats.Text = string.format("%.2f blk / reach %s", hitDistance, reach and "YES" or "NO")
                        r.stats.TextColor3 = color
                    else
                        r.stats.Text = string.format("%.1f blk / aim to test", c.distance)
                        r.stats.TextColor3 = palette.muted
                    end
                else r.stats.TextColor3 = palette.accent end
            end
            for id, r in pairs(records) do
                if not seen[id] then r.part:Destroy(); records[id] = nil end
            end
        end
        local warned = false
        local conn = profiles.lifecycle.connect(RunService.RenderStepped, function(dt)
            local ok, err = pcall(tick, dt)
            if not ok then
                clear()
                if not warned then warn("[LUCID Dummy Markers]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); clear(); folder:Destroy() end)
    end
    local ok, err = pcall(initDummyMarkers)
    if not ok then warn("[LUCID Dummy Markers startup]", err) end
end)()

-- === WORLD VISUALS ===
;(function()
    local function initPlacementEffect()
        local cfg = M.Config
        local block = cfg.studsPerBlock
        local folder = make("Folder", workspace, {Name = "LucidPlacementEffects"})
        local worlds = {}
        local effects = {}
        local function key(cell) return string.format("%.0f:%.0f:%.0f", cell.X, cell.Y, cell.Z) end
        local function visibleAndNear(center)
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() then return false end
            local eye = M.Movement.getEyePosition_5()
            local delta = center / block - eye
            local distance = delta.Magnitude
            if distance > math.max(1, cfg.building.reach) + 1 or distance <= 0.001 then return false end
            local hit = M.Physics.getBlockHitDistance(eye, delta.Unit, distance)
            return hit == nil or hit >= distance - 0.90
        end
        local function flash(cell)
            local center = (cell + Vector3.new(0.5, 0.5, 0.5)) * block + cfg.building.gridOffset
            if not visibleAndNear(center) then return end
            if #effects >= 24 then table.remove(effects, 1).anchor:Destroy() end
            local anchor = make("Part", folder, {Name = "PlacedCell", Anchored = true, CanCollide = false,
                CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1, Size = Vector3.new(0.1, 0.1, 0.1),
                CFrame = CFrame.new(center)})
            local box = make("BoxHandleAdornment", anchor, {Adornee = anchor, Color3 = palette.accent,
                Size = Vector3.new(block, block, block) * 1.045, Transparency = 0.48, AlwaysOnTop = true, ZIndex = 1})
            effects[#effects + 1] = {anchor = anchor, box = box, started = time(), center = center,
                duration = settings.placeDuration == "Fast" and .3 or settings.placeDuration == "Slow" and .8 or .5}
        end
        local function readModel(model)
            if not model:IsA("Model") then return end
            local cell = model:GetAttribute("cell")
            if typeof(cell) ~= "Vector3" then return end
            return cell, model.Name, model:GetAttribute("blockState")
        end
        local function remember(w, model)
            if profiles.performance.paused("placeEffect") or not settings.placeEffect then return end
            local cell, name, state = readModel(model)
            if not cell then return end
            local k = key(cell)
            w.pending[k] = {cell = cell, name = name, state = state, expires = time() + 2}
        end
        local function confirm(w, model)
            if profiles.performance.paused("placeEffect") or not settings.placeEffect then return end
            local cell, name, state = readModel(model)
            if not cell then return end
            local k = key(cell)
            local p = w.pending[k]
            if not p or time() > p.expires or name ~= p.name or state ~= p.state then return end
            w.pending[k] = nil
            if settings.placeEffect then flash(cell) end
        end
        local function attach(w, child, includeExisting)
            local predicted = child.Name == "PredictedBlocks"
            local confirmed = child.Name == cfg.building.blocksFolderName
            if not (predicted or confirmed) or w.folders[child] then return end
            local cb = predicted and remember or confirm
            w.folders[child] = profiles.lifecycle.connect(child.ChildAdded, function(model)
                if profiles.performance.paused("placeEffect") or not settings.placeEffect then return end
                local ok, err = pcall(cb, w, model)
                if not ok then warn("[LUCID Placement Effect]", err) end
            end)
            if predicted and includeExisting then
                for _, model in ipairs(child:GetChildren()) do remember(w, model) end
            end
        end
        local function detachWorld(world)
            local w = worlds[world]
            if not w then return end
            for _, conn in pairs(w.folders) do conn:Disconnect() end
            for _, conn in ipairs(w.connections) do conn:Disconnect() end
            worlds[world] = nil
        end
        local function attachWorld(world)
            if worlds[world] or not table.find(cfg.world.collisionFolderNameList, world.Name) or world:IsA("Camera") then return end
            local w = {folders = {}, connections = {}, pending = {}}
            worlds[world] = w
            w.connections[1] = profiles.lifecycle.connect(world.ChildAdded, function(child) attach(w, child, true) end)
            w.connections[2] = profiles.lifecycle.connect(world.ChildRemoved, function(child)
                local c = w.folders[child]
                if c then c:Disconnect(); w.folders[child] = nil end
            end)
            for _, child in ipairs(world:GetChildren()) do attach(w, child, false) end
        end
        for _, world in ipairs(workspace:GetChildren()) do attachWorld(world) end
        local added = profiles.lifecycle.connect(workspace.ChildAdded, attachWorld)
        local removed = profiles.lifecycle.connect(workspace.ChildRemoved, detachWorld)
        local paused = false
        local conn = profiles.performance.visual("placeEffect",function()
            if profiles.performance.paused("placeEffect") or not settings.placeEffect then
                if not paused then
                    for _, w in pairs(worlds) do table.clear(w.pending) end
                    for _, effect in ipairs(effects) do effect.anchor:Destroy() end
                    table.clear(effects)
                    paused = true
                end
                return
            end
            paused = false
            local now = time()
            for _, w in pairs(worlds) do
                for k, p in pairs(w.pending) do
                    if not settings.placeEffect or p.expires < now then w.pending[k] = nil end
                end
            end
            for i = #effects, 1, -1 do
                local effect = effects[i]
                local alpha = (now - effect.started) / effect.duration
                if alpha >= 1 or not settings.placeEffect or not visibleAndNear(effect.center) then
                    effect.anchor:Destroy(); table.remove(effects, i)
                else
                    local size = block * 1.045 * math.max(0.02, 1 - alpha)
                    effect.box.Size = Vector3.new(size, size, size)
                    effect.box.Transparency = 0.48 + 0.52 * alpha
                end
            end
        end)
        profiles.lifecycle.onUnload(function()
            conn:Disconnect(); added:Disconnect(); removed:Disconnect()
            for world in pairs(worlds) do detachWorld(world) end
            folder:Destroy()
        end)
    end
    local ok, err = pcall(initPlacementEffect)
    if not ok then warn("[LUCID Placement Effect startup]", err) end
end)()

;(function()
    local function initWorldVisuals()
        local visualsFolder = make("Folder", workspace, {Name = "LucidLocalWorldVisuals"})
        local particlePool = {}
        local random = Random.new()
        local MAX_PARTICLES = 64
        local function emitBurst(position)
            local count = settings.jumpDensity == "Light" and 6 or settings.jumpDensity == "Dense" and 18 or 10
            local block = M.Config.studsPerBlock
            for i = 1, count do
                local record
                for _, p in ipairs(particlePool) do if not p.active then record = p; break end end
                if not record then
                    if #particlePool >= MAX_PARTICLES then break end
                    local part = make("Part", nil, {
                        Name = "LucidParticle", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
                        CastShadow = false, Material = Enum.Material.Neon,
                    })
                    record = {part = part, active = false}
                    particlePool[#particlePool + 1] = record
                end
                local angle = random:NextNumber(0, math.pi * 2)
                local outward = random:NextNumber(0.65, 1.65)
                local y = random:NextNumber(0.5, 0.95)
                local tiny = block * random:NextNumber(0.035, 0.085)
                record.age = 0; record.duration = random:NextNumber(0.30, 0.55); record.size = tiny
                record.position = position * block + Vector3.new(math.cos(angle) * 0.12, 0, math.sin(angle) * 0.12) * block
                record.velocity = Vector3.new(math.cos(angle) * outward, y, math.sin(angle) * outward) * block
                record.spin = random:NextNumber(-8, 8)
                record.active = true
                record.part.Size = Vector3.new(tiny, tiny, tiny)
                record.part.CFrame = CFrame.new(record.position) * CFrame.Angles(angle, angle * 0.5, angle)
                record.part.Color = i % 4 == 0 and palette.text or palette.accent
                record.part.Transparency = 0.05
                record.part.Parent = visualsFolder
            end
        end
        local function updateParticles(dt)
            local step = math.min(dt, 0.10)
            for _, p in ipairs(particlePool) do
                if p.active then
                    p.age = p.age + dt
                    if p.age >= p.duration then
                        p.active = false; p.part.Parent = nil
                    else
                        local f = p.age / p.duration
                        local size = p.size * (1 - 0.60 * f)
                        p.velocity = p.velocity + Vector3.new(0, -M.Config.studsPerBlock * 4 * step, 0)
                        p.position = p.position + p.velocity * step
                        p.part.Size = Vector3.new(size, size, size)
                        p.part.CFrame = CFrame.new(p.position) * CFrame.Angles(p.age * p.spin, p.age * 4, p.age * p.spin * 0.4)
                        p.part.Transparency = 0.08 + f * f * 0.9
                    end
                end
            end
        end
        local previousGround
        local warned, paused = false, false
        local conn = profiles.performance.visual("jumpParticles",function(dt)
            if profiles.performance.paused("jumpParticles") or not settings.jumpParticles then
                if not paused then
                    for _, p in ipairs(particlePool) do
                        if p.active then p.active = false; p.part.Parent = nil end
                    end
                    paused = true
                end
                previousGround = nil
                return
            end
            paused = false
            local ok, err = pcall(function()
                updateParticles(dt)
                if not settings.jumpParticles or menuOpen or not M.Physics.isWorldLoaded()
                    or M.Camera.isViewDetached() or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then
                    previousGround = nil
                    return
                end
                local onGround = M.Movement.isOnGround()
                if previousGround == true and not onGround and M.Movement.getVelocity().Y > 0.02 and not M.Movement.isGliding() then
                    emitBurst(M.Movement.getPosition() + Vector3.new(0, 0.12, 0))
                end
                previousGround = onGround
            end)
            if not ok then
                previousGround = nil
                if not warned then warn("[LUCID Jump Particles]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function()
            conn:Disconnect()
            for _, p in ipairs(particlePool) do p.part:Destroy() end
            visualsFolder:Destroy()
        end)
    end
    local ok, err = pcall(initWorldVisuals)
    if not ok then warn("[LUCID Jump Particles startup]", err) end
end)()

;(function()
    local function initWaterStyle()
        local styles = {
            Crystal = Color3.fromRGB(115,224,255),
            Ocean = Color3.fromRGB(46,111,225),
            Amethyst = Color3.fromRGB(185,126,255),
            Mint = Color3.fromRGB(105,241,192),
        }
        local records = {}
        local lastMode, nextUpdate = nil, 0
        local function restore(object, record)
            pcall(function()
                if object[record.key] == record.applied then object[record.key] = record.original end
            end)
        end
        local function clear()
            for object, record in pairs(records) do restore(object, record); records[object] = nil end
        end
        local function tint(object, key, color, strength, seen)
            local current = object[key]
            local old = records[object]
            if not old or current ~= old.applied then
                old = {original = current, key = key}; records[object] = old
            end
            local applied = old.original:Lerp(color, strength)
            if current ~= applied then object[key] = applied end
            old.applied = applied; seen[object] = true
        end
        local function update()
            local mode = profiles.performance.paused("waterStyle") and "Off" or settings.waterStyle
            if mode ~= lastMode then clear(); lastMode = mode; nextUpdate = 0 end
            local color = styles[mode]
            if not color then return end
            if not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then clear(); return end
            if not M.Blocks or not M.Blocks.getOverlappingParts then return end
            local now = time()
            if now < nextUpdate then return end
            nextUpdate = now + .38
            local camera = workspace.CurrentCamera
            if not camera then clear(); return end
            local block = M.Config.studsPerBlock
            local origin = camera.CFrame.Position
            local radius = Vector3.new(12, 7, 12) * block
            local candidates, unique = {}, {}
            for _, entry in ipairs(M.Blocks.getOverlappingParts(origin - radius, origin + radius)) do
                local part, info = entry.part, entry.info
                if info and info.fluid == "water" and part and part:IsA("BasePart") and part.Parent and not unique[part] then
                    unique[part] = true
                    candidates[#candidates + 1] = {part = part, distance = (part.Position - origin).Magnitude}
                end
            end
            table.sort(candidates, function(a, b) return a.distance < b.distance end)
            local seen = {}
            for i = 1, math.min(#candidates, 96) do
                local part = candidates[i].part
                tint(part, "Color", color, .78, seen)
                for _, obj in ipairs(part:GetChildren()) do
                    if obj:IsA("Texture") or obj:IsA("Decal") then tint(obj, "Color3", color, .8, seen) end
                end
            end
            for object, record in pairs(records) do
                if not seen[object] then restore(object, record); records[object] = nil end
            end
        end
        local warned = false
        local conn = profiles.performance.visual("waterStyle",function()
            local ok, err = pcall(update)
            if not ok then
                clear()
                if not warned then warn("[LUCID Water Style]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); clear() end)
    end
    local ok, err = pcall(initWaterStyle)
    if not ok then warn("[LUCID Water Style startup]", err) end
end)()

;(function()
    local function initAmbientGlow()
        local colors = {Warm = Color3.fromRGB(255,191,120), Ice = Color3.fromRGB(127,212,255)}
        local anchor = make("Part", nil, {
            Name = "LucidAmbientGlow", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
            CastShadow = false, Transparency = 1, Size = Vector3.new(.1, .1, .1),
        })
        local light = make("PointLight", anchor, {Name = "Glow", Enabled = false, Shadows = false, Range = 12, Brightness = .7})
        local function clear()
            light.Enabled = false; anchor.Parent = nil
        end
        local function update()
            local mode = profiles.performance.paused("ambientGlow") and "Off" or settings.ambientGlow
            if mode == "Off" or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then clear(); return end
            local block = M.Config.studsPerBlock
            local bright = settings.glowIntensity == "Bright"
            local eye = M.Movement.getEyePosition_5()
            anchor.Position = (eye - Vector3.new(0, .35, 0)) * block
            light.Color = colors[mode] or palette.accent
            light.Brightness = bright and 1.65 or .75
            light.Range = math.clamp((bright and 6 or 4) * block, 4, 36)
            if not anchor.Parent then anchor.Parent = workspace end
            light.Enabled = true
        end
        local warned = false
        local conn = profiles.performance.visual("ambientGlow",function()
            local ok, err = pcall(update)
            if not ok then
                clear()
                if not warned then warn("[LUCID Ambient Glow]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); anchor:Destroy() end)
    end
    local ok, err = pcall(initAmbientGlow)
    if not ok then warn("[LUCID Ambient Glow startup]", err) end
end)()

;(function()
    local function initBlockOutline()
        local pool = {}
        local folder = make("Folder", workspace, {Name = "LucidBlockOutline"})
        local function hide()
            for _, r in ipairs(pool) do r.edge.Visible = false; r.fill.Visible = false; r.anchor.Parent = nil end
        end
        local function getRecord(i)
            if pool[i] then return pool[i] end
            local anchor = make("Part", nil, {Name = "OutlineAnchor", Anchored = true, CanCollide = false,
                CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1, Size = Vector3.new(.1, .1, .1)})
            local edge = make("SelectionBox", anchor, {Adornee = anchor, LineThickness = .04,
                Color3 = palette.accent, SurfaceTransparency = 1, Visible = false})
            local fill = make("BoxHandleAdornment", anchor, {Adornee = anchor, Size = anchor.Size,
                Color3 = palette.accent, Transparency = .85, AlwaysOnTop = false, Visible = false, ZIndex = 0})
            local r = {anchor = anchor, edge = edge, fill = fill}; pool[i] = r; return r
        end
        local function boxesFor(hit)
            local blocks = M.BlockPlacement
            local part = hit.part
            if not part or not part.Parent then return {} end
            if blocks.isPlacedPart(part) then
                local instance = blocks.getBlockInstance(part)
                local boxes = blocks.getOutlineBoxList(instance)
                if boxes and #boxes > 0 then
                    local result = {}
                    for i = 1, math.min(#boxes, 8) do
                        local b = boxes[i]
                        result[#result + 1] = {cf = CFrame.new((b.boxMin + b.boxMax) / 2), size = b.boxMax - b.boxMin}
                    end
                    return result
                end
                local cf, size = blocks.getOutlineBox(instance)
                return cf and size and {{cf = cf, size = size}} or {}
            end
            local cell = blocks.getClickedCell(hit)
            if not cell then return {} end
            local size = M.Config.studsPerBlock
            local center = blocks.getCellCenter(cell)
            local half = Vector3.new(size, size, size) * .5
            local lo, hi = blocks.getPartBounds(part)
            if not lo or not hi then return {} end
            local min, max = (center - half):Max(lo), (center + half):Min(hi)
            local span = max - min
            if math.min(span.X, span.Y, span.Z) < .005 then return {} end
            return {{cf = CFrame.new((min + max) / 2), size = span}}
        end
        local function update()
            if profiles.performance.paused("blockOutline") or not settings.blockOutline or menuOpen or not M.Build or not M.BlockPlacement
                or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() or M.Inventory.isOpen()
                or M.Entities.isLocalSpectating() or M.Entities.isLocalVanished() then hide(); return end
            local hit = M.Build.getTargetedBlock()
            if not hit then hide(); return end
            local boxes = boxesFor(hit)
            local now = time()
            local color = utility.visualColor(settings.outlineColor, now)
            local mode = settings.outlineStyle
            local pulse = .5 + .5 * math.sin(now * 4)
            local width = ({Thin = .022, Normal = .042, Thick = .065})[settings.outlineWidth] or .042
            local edgeColor = mode == "Gradient" and color:Lerp(Color3.fromRGB(255,255,255), pulse * .6) or color
            for i, b in ipairs(boxes) do
                local r = getRecord(i)
                local padding = math.max(.018, width * .7)
                r.anchor.Size = b.size + Vector3.new(padding, padding, padding)
                r.anchor.CFrame = b.cf
                r.edge.Color3 = edgeColor; r.edge.LineThickness = width; r.edge.Visible = true
                r.fill.Size = r.anchor.Size + Vector3.new(.006, .006, .006)
                r.fill.Color3 = mode == "Gradient" and color:Lerp(edgeColor, .45) or color
                r.fill.Transparency = mode == "Pulse" and (.91 - .20 * pulse) or mode == "Gradient" and (.84 - .12 * pulse) or .79
                r.fill.Visible = mode ~= "Line"
                if not r.anchor.Parent then r.anchor.Parent = folder end
            end
            for i = #boxes + 1, #pool do
                local r = pool[i]; r.anchor.Parent = nil; r.edge.Visible = false; r.fill.Visible = false
            end
        end
        local warned = false
        local conn = profiles.performance.visual("blockOutline",function()
            local ok, err = pcall(update)
            if not ok then
                hide()
                if not warned then warn("[LUCID Block Outline]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function()
            conn:Disconnect(); for _, r in ipairs(pool) do r.anchor:Destroy() end; folder:Destroy()
        end)
    end
    local ok, err = pcall(initBlockOutline)
    if not ok then warn("[LUCID Block Outline startup]", err) end
end)()

;(function()
    local function initAuroraSky()
        local palettes = {
            Mint = {Color3.fromRGB(71,243,173), Color3.fromRGB(84,150,255), Color3.fromRGB(134,255,218)},
            Violet = {Color3.fromRGB(175,99,255), Color3.fromRGB(85,158,246), Color3.fromRGB(240,166,255)},
            Dawn = {Color3.fromRGB(255,132,165), Color3.fromRGB(255,186,98), Color3.fromRGB(184,123,246)},
        }
        local anchor, curtains = nil, {}
        local SEGMENTS = 9
        local lastMode, lastIntensity, nextUpdate = nil, nil, 0
        local function clear()
            if anchor then anchor:Destroy(); anchor = nil end
            curtains = {}; lastMode, lastIntensity = nil, nil; nextUpdate = 0
        end
        local function build()
            anchor = make("Part", nil, {Name = "LucidAuroraSky", Anchored = true, CanCollide = false, CanQuery = false,
                CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(.1, .1, .1)})
            for r = 1, 3 do
                local curtain = {nodes = {}, beams = {}, angle = (r - 1) * math.pi * 2 / 3}
                for j = 1, SEGMENTS + 1 do
                    curtain.nodes[j] = make("Attachment", anchor, {Name = "CurtainNode"})
                end
                for j = 1, SEGMENTS do
                    curtain.beams[j] = make("Beam", anchor, {Name = "AuroraRibbon", Attachment0 = curtain.nodes[j],
                        Attachment1 = curtain.nodes[j + 1], FaceCamera = true, LightEmission = 1, LightInfluence = 0,
                        Segments = 5, Width0 = 1, Width1 = 1})
                end
                curtains[r] = curtain
            end
        end
        local function update()
            local mode = profiles.performance.paused("auroraSky") and "Off" or settings.auroraSky
            local colors = palettes[mode]
            local camera = workspace.CurrentCamera
            if not colors or not camera or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached() then
                if anchor then clear() end
                return
            end
            local now = time()
            if now < nextUpdate and mode == lastMode and settings.auroraIntensity == lastIntensity then return end
            nextUpdate = now + 1 / 24
            if not anchor then build() end
            local change = lastMode ~= mode or lastIntensity ~= settings.auroraIntensity
            lastMode, lastIntensity = mode, settings.auroraIntensity
            local block = M.Config.studsPerBlock
            anchor.CFrame = CFrame.new(camera.CFrame.Position)
            local bright = lastIntensity == "Bright"
            for r, curtain in ipairs(curtains) do
                local radial = Vector3.new(math.cos(curtain.angle), 0, math.sin(curtain.angle))
                local tangent = Vector3.new(-math.sin(curtain.angle), 0, math.cos(curtain.angle))
                local heights = {}
                for j, node in ipairs(curtain.nodes) do
                    local t = (j - 1) / SEGMENTS
                    local arc = math.sin(t * math.pi)
                    local phase = t * math.pi * 2 + r * .95
                    local distance = 44 + 5 * math.sin(phase + now * .17)
                    local y = 22 + 8 * arc + 3 * math.sin(phase * 1.6 + now * .23)
                    node.Position = (radial * distance + tangent * ((t - .5) * 68) + Vector3.new(0, y, 0)) * block
                    heights[j] = (.22 + arc * (bright and 6.8 or 4.6) + math.abs(math.sin(phase + now * .3)) * .75) * block
                end
                for j, beam in ipairs(curtain.beams) do
                    beam.Width0 = heights[j]; beam.Width1 = heights[j + 1]
                    if change then
                        local a, b = (j - 1) / SEGMENTS, j / SEGMENTS
                        local c0 = colors[1]:Lerp(colors[2], .5 + .5 * math.sin(a * math.pi * 2 + r))
                        local c1 = colors[1]:Lerp(colors[2], .5 + .5 * math.sin(b * math.pi * 2 + r))
                        beam.Color = ColorSequence.new(c0:Lerp(colors[3], .24), c1:Lerp(colors[3], .24))
                        local alpha = bright and .27 or .48
                        local left = 1 - (1 - alpha) * math.max(0, math.sin(a * math.pi)) ^ .65
                        local right = 1 - (1 - alpha) * math.max(0, math.sin(b * math.pi)) ^ .65
                        beam.Transparency = NumberSequence.new(left, right)
                    end
                end
            end
            if not anchor.Parent then anchor.Parent = workspace end
        end
        local warned = false
        local conn = profiles.performance.visual("auroraSky",function()
            local ok, err = pcall(update)
            if not ok then
                clear(); if not warned then warn("[LUCID Aurora Sky]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); clear() end)
    end
    local ok, err = pcall(initAuroraSky)
    if not ok then warn("[LUCID Aurora Sky startup]", err) end
end)()

;(function()
    local function initWorldPalette()
        local presets = {
            Pastel = Color3.fromRGB(222,198,226), Twilight = Color3.fromRGB(102,103,156),
            Autumn = Color3.fromRGB(207,133,77), Porcelain = Color3.fromRGB(223,225,230),
        }
        local saved = {}
        local lastMode, lastStrength, nextUpdate = nil, nil, 0
        local function restore(object, record)
            pcall(function() if object[record.key] == record.applied then object[record.key] = record.original end end)
        end
        local function clear()
            for object, record in pairs(saved) do restore(object, record); saved[object] = nil end
            nextUpdate = 0
        end
        local function tint(object, key, mode, color, strength, seen)
            local current = object[key]
            local old = saved[object]
            if not old or current ~= old.applied then
                old = {original = current, key = key}; saved[object] = old
            end
            local base = old.original
            local target = color
            if mode == "Porcelain" then
                local l = base.R * .2126 + base.G * .7152 + base.B * .0722
                target = Color3.new(.31 + .58 * l, .34 + .57 * l, .37 + .56 * l)
            elseif mode == "Pastel" then
                local l = base.R * .2126 + base.G * .7152 + base.B * .0722
                target = color:Lerp(Color3.new(l, l, l), .30)
            end
            object[key] = base:Lerp(target, strength)
            old.applied = object[key]; seen[object] = true
        end
        local function update()
            local mode = profiles.performance.paused("worldPalette") and "Off" or settings.worldPalette
            local changed = mode ~= lastMode or settings.paletteStrength ~= lastStrength
            if changed then clear(); lastMode, lastStrength = mode, settings.paletteStrength end
            local color = presets[mode]
            if not color or not M.Physics.isWorldLoaded() or M.Camera.isViewDetached()
                or not M.Blocks or not M.Blocks.getOverlappingParts then
                if next(saved) then clear() end; return
            end
            local camera = workspace.CurrentCamera
            if not camera then clear(); return end
            local now = time()
            if now < nextUpdate then return end
            nextUpdate = now + .5
            local block = M.Config.studsPerBlock
            local origin = camera.CFrame.Position
            local range = Vector3.new(14, 8, 14) * block
            local candidates, unique = {}, {}
            for _, entry in ipairs(M.Blocks.getOverlappingParts(origin - range, origin + range)) do
                local part, info = entry.part, entry.info
                if info and not info.fluid and part and part.Parent and part:IsA("BasePart")
                    and not unique[part] and not M.Blocks.isInvisibleBarrier(part) and M.Blocks.isSolid(part)
                    and part.Transparency < .99 then
                    unique[part] = true
                    candidates[#candidates + 1] = {part = part, distance = (part.Position - origin).Magnitude}
                end
            end
            table.sort(candidates, function(a, b) return a.distance < b.distance end)
            local seen = {}
            local strength = lastStrength == "Bold" and .61 or .34
            for i = 1, math.min(144, #candidates) do
                local part = candidates[i].part
                tint(part, "Color", mode, color, strength, seen)
                for _, obj in ipairs(part:GetChildren()) do
                    if obj:IsA("Texture") or obj:IsA("Decal") then tint(obj, "Color3", mode, color, strength * .75, seen) end
                end
            end
            for object, record in pairs(saved) do if not seen[object] then restore(object, record); saved[object] = nil end end
        end
        local warned = false
        local conn = profiles.performance.visual("worldPalette",function()
            local ok, err = pcall(update)
            if not ok then clear(); if not warned then warn("[LUCID World Palette]", err); warned = true end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function() conn:Disconnect(); clear() end)
    end
    local ok, err = pcall(initWorldPalette)
    if not ok then warn("[LUCID World Palette startup]", err) end
end)()

-- === IMPACT EFFECTS ===
;(function()
    local folder = make("Folder", workspace, {Name = "LucidImpactEffects"})
    local debris = game:GetService("Debris")
    local previous = {}
    local elapsed = 0
    local warned = false
    local block = M.Config.studsPerBlock
    local rng = Random.new()
    local effects = {}
    local function part(color, size, kind, alpha)
        if #folder:GetChildren() >= 180 then return end
        return make("Part", folder, {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
            CastShadow = false, Material = Enum.Material.Neon, Color = color, Shape = kind or Enum.PartType.Block,
            Size = size * block, Transparency = alpha or .08})
    end
    local function animate(p, duration, fn)
        if not p then return end
        fn(p, 0)
        effects[#effects + 1] = {p = p, start = time(), duration = duration, fn = fn}
        debris:AddItem(p, duration + .2)
    end
    local function spark(origin, velocity, color, life, width, gravity)
        local p = part(color, Vector3.one * width)
        animate(p, life, function(obj, t)
            local sec = t * life
            local pos = origin + (velocity * sec + Vector3.new(0, -gravity * sec * sec / 2, 0)) * block
            local vel = velocity + Vector3.new(0, -gravity * sec, 0)
            local length = math.max(width, vel.Magnitude * .035 * (1 - t))
            obj.CFrame = CFrame.lookAt(pos, pos + (vel.Magnitude > .001 and vel.Unit or Vector3.yAxis))
            obj.Size = Vector3.new(width * (1 - .8 * t), width * (1 - .8 * t), length) * block
            obj.Transparency = .08 + .92 * t ^ 2
        end)
    end
    local function glow(origin, color, radius, life)
        local p = part(color, Vector3.one * .1, Enum.PartType.Ball, 1)
        if not p then return end
        p.Position = origin
        local light = make("PointLight", p, {Color = color, Brightness = 2, Range = radius * block, Shadows = false})
        animate(p, life, function(_, t) light.Brightness = 2 * (1 - t) ^ 2 end)
    end
    local function ring(origin, color, radius, life, n, tilt, delay)
        for i = 1, n do
            local angle = i / n * math.pi * 2
            local p = part(color, Vector3.one * .06)
            animate(p, life + delay, function(obj, t)
                local u = math.clamp((t * (life + delay) - delay) / life, 0, 1)
                local r = .12 + radius * (1 - (1 - u) ^ 3)
                local radial = tilt:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
                local tangent = tilt:VectorToWorldSpace(Vector3.new(-math.sin(angle), 0, math.cos(angle)))
                local pos = origin + radial * r * block
                obj.CFrame = CFrame.lookAt(pos, pos + tangent)
                obj.Size = Vector3.new(.035, .035, math.max(.04, 2 * r * math.pi / n * .94)) * block
                obj.Transparency = t * (life + delay) < delay and 1 or .12 + .88 * u ^ 1.5
            end)
        end
    end
    local function burst(origin, style, death)
        local color = utility.visualColor(settings.impactColor)
        local white = color:Lerp(Color3.new(1,1,1), .8)
        local dark = color:Lerp(Color3.new(.04,.04,.06), .5)
        local count = ({Light = 10, Normal = 18, Dense = 28})[settings.impactDensity] or 18
        local camera = workspace.CurrentCamera
        local facing = camera and camera.CFrame.Rotation or CFrame.identity
        glow(origin, color, death and 6 or 3, death and .65 or .2)
        if not death then
            if style == "Crosscut" then
                for j = 1, 2 do
                    local rot = facing * CFrame.Angles(0, 0, j == 1 and .65 or -.65)
                    for i = 1, 9 do
                        local x = (i - 5) / 4
                        local p = part(i % 3 == 0 and white or color, Vector3.one * .1)
                        animate(p, .36, function(obj, t)
                            local u = math.clamp(t * 1.6 - (i - 1) * .06, 0, 1)
                            local pos = origin + rot:VectorToWorldSpace(Vector3.new(x * .9, .32 * (1 - x * x), 0)) * block
                            obj.CFrame = CFrame.new(pos) * rot * CFrame.Angles(0, 0, -x * .45)
                            obj.Size = Vector3.new(.27, .12 * (1 - u) + .015, .035) * block
                            obj.Transparency = u == 0 and 1 or u ^ 2
                        end)
                    end
                end
            elseif style == "Bubbles" then
                for i = 1, count do
                    local a = rng:NextNumber(0, math.pi * 2)
                    local r = rng:NextNumber(.15, .85)
                    local size = rng:NextNumber(.07, .22)
                    local p = part(i % 3 == 0 and white or color, Vector3.one * size, Enum.PartType.Ball)
                    animate(p, rng:NextNumber(.45, .85), function(obj, t)
                        obj.Position = origin + Vector3.new(math.cos(a + t) * r * t, t * 1.25, math.sin(a + t) * r * t) * block
                        obj.Size = Vector3.one * size * (.6 + math.sin(t * math.pi) * .7) * block
                        obj.Transparency = .2 + .8 * t ^ 2
                    end)
                end
            else
                for i = 1, count do
                    local a = rng:NextNumber(0, math.pi * 2)
                    local speed = rng:NextNumber(2, 5)
                    spark(origin, Vector3.new(math.cos(a) * speed, rng:NextNumber(.4, 3.8), math.sin(a) * speed),
                        i % 3 == 0 and white or color, rng:NextNumber(.24, .48), rng:NextNumber(.025, .065), 9)
                end
            end
        elseif style == "Ascension" then
            local rot = CFrame.Angles(0, 0, math.pi / 2)
            for i = 1, 3 do
                local p = part(i == 1 and white or color, Vector3.one * .1, Enum.PartType.Cylinder)
                animate(p, 1.5, function(obj, t)
                    local width = (.12 + i * .16) * math.sin(math.pi * t) + .015
                    local h = .2 + 4.5 * math.sin(math.pi * math.min(t * 1.3, 1))
                    obj.CFrame = CFrame.new(origin + Vector3.new(0, h / 2 - .6, 0) * block) * rot
                    obj.Size = Vector3.new(h, width, width) * block
                    obj.Transparency = math.clamp((i - 1) * .22 + t ^ 2, 0, 1)
                end)
            end
            ring(origin - Vector3.yAxis * .7 * block, color, 1.7, .85, 20, CFrame.identity, 0)
            for i = 1, count do
                spark(origin, Vector3.new(rng:NextNumber(-.9, .9), rng:NextNumber(2, 5), rng:NextNumber(-.9, .9)),
                    i % 2 == 0 and white or color, rng:NextNumber(.7, 1.35), .045, -.5)
            end
        elseif style == "Vortex" then
            for i = 1, count * 2 do
                local a = i / count * math.pi * 2
                local phase = i % 2 * math.pi
                local p = part(i % 3 == 0 and white or color, Vector3.one * .1)
                animate(p, 1.45, function(obj, t)
                    local angle = a + phase + t * math.pi * 4
                    local r = (1.35 - .95 * t) * math.sin(math.pi * math.min(t + .15, 1))
                    local pos = origin + Vector3.new(math.cos(angle) * r, -.8 + 2.7 * t + (i % count) / count * .7, math.sin(angle) * r) * block
                    obj.CFrame = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(angle), .35, math.cos(angle)))
                    obj.Size = Vector3.new(.06, .06, .36 * (1 - t) + .03) * block
                    obj.Transparency = .12 + .88 * t ^ 3
                end)
            end
        else
            local floor = origin - Vector3.yAxis * .7 * block
            ring(floor, white, 2.4, .75, 24, CFrame.identity, 0)
            ring(floor, color, 3.2, 1.05, 28, CFrame.identity, .13)
            ring(origin, color, 1.8, .65, 20, facing * CFrame.Angles(math.pi / 2, 0, 0), .04)
            for i = 1, count do
                local a = i / count * math.pi * 2
                spark(floor, Vector3.new(math.cos(a) * 3, rng:NextNumber(.8, 2.8), math.sin(a) * 3),
                    i % 2 == 0 and dark or color, .7, .07, 8)
            end
        end
    end
    local render = profiles.performance.visual("impacts",function()
        if profiles.performance.paused("impacts") then
            if #effects > 0 then
                for _, e in ipairs(effects) do e.p:Destroy() end
                table.clear(effects)
            end
            return
        end
        if #effects == 0 then return end
        local now = time()
        for i = #effects, 1, -1 do
            local e = effects[i]
            local t = (now - e.start) / e.duration
            if t >= 1 or not e.p.Parent then
                e.p:Destroy()
                table.remove(effects, i)
            else
                e.fn(e.p, math.clamp(t, 0, 1))
            end
        end
    end)
    local packets = require(RS.Shared.EntityPackets)
    if profiles.lifecycle.state ~= "active" then return end
    local network = M.Network
    local active = true
    local cache = {}
    local function enabled()
        return profiles.lifecycle.state == "active" and active and ((settings.hitEffects and not profiles.performance.paused("hitEffects")) or (settings.killEffects and not profiles.performance.paused("killEffects")))
            and M.Physics.isWorldLoaded() and not M.Entities.isLocalSpectating()
            and not M.Entities.isLocalVanished()
    end
    local function centerFor(e)
        if not e or not utility.isValidTarget(e) then return end
        local pos = M.Entities.getEntityDrawPosition(e.id) or e.position
        if typeof(pos) ~= "Vector3" then return end
        if (pos - M.Movement.getEyePosition_5()).Magnitude > 32 then return end
        return (pos + Vector3.new(0, M.Physics.getPoseHeight(e.pose) * (e.scale or 1) * .5, 0)) * block
    end
    local function remember()
        if not enabled() then table.clear(cache); return end
        local now = time()
        for id, record in pairs(cache) do
            if now - record.at > 2 then cache[id] = nil end
        end
        for _, e in pairs(M.Entities.getEntityViewList_5()) do
            local center = centerFor(e)
            if center then cache[e.id] = {center = center, at = now} else cache[e.id] = nil end
        end
    end
    local function safe(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then warn("[LUCID Impact Effects]", err) end
    end
    local function hurt(payload)
        if not enabled() or not settings.hitEffects then return end
        for _, record in pairs(packets.decodeHurtList(payload)) do
            local e = M.Entities.getEntityView(record.id)
            local center = centerFor(e)
            if center then
                cache[record.id] = {center = center, at = time()}
                burst(center, settings.hitStyle, false)
            end
        end
    end
    local function died(id)
        if not enabled() or not settings.killEffects then return end
        local e = M.Entities.getEntityView(id)
        local center = centerFor(e)
        local old = cache[id]
        if not e and old and time() - old.at <= 2 then center = old.center end
        cache[id] = nil
        if center then burst(center, settings.killStyle, true) end
    end
    local function onHurt(payload)
        if not profiles.performance.paused("hitEffects") and settings.hitEffects then safe(hurt,payload) end
    end
    local function onDied(id)
        if not profiles.performance.paused("killEffects") and settings.killEffects then safe(died,id) end
    end
    network.Connect("server_entity_hurt", onHurt)
    profiles.lifecycle.onUnload(function() network.Disconnect("server_entity_hurt", onHurt) end)
    network.Connect("server_entity_died", onDied)
    profiles.lifecycle.onUnload(function() network.Disconnect("server_entity_died", onDied) end)
    local conn = profiles.lifecycle.connect(RunService.Heartbeat, function(dt)
        if (profiles.performance.paused("hitEffects") or not settings.hitEffects) and (profiles.performance.paused("killEffects") or not settings.killEffects) then
            if next(cache) then table.clear(cache) end
            return
        end
        elapsed += dt
        if elapsed >= .05 then elapsed = 0; safe(remember) end
    end)
    profiles.lifecycle.onUnload(function()
        active = false
        render:Disconnect()
        table.clear(effects)
        conn:Disconnect()
        folder:Destroy()
    end)
end)()

if profiles.lifecycle.state ~= "active" then return end

-- === CONFIGS (themes, profiles, JSON) ===
;(function()
    -- Backgrounds are included in every preset; accent and background can
    -- also be set independently using a six-digit RGB hex value.
    local themes = {
        Lagoon={0x66E6D7,0x71AEFF,0x12363F}, Iris={0xB19CFF,0x90D5FF,0x11131E},
        Coral={0xFF9480,0xFFD08A,0x572A31}, Frost={0x2377B5,0x197F93,0xDAEAF5},
        Rose={0xFF8FBB,0xFFBBC7,0x4D2445}, Matcha={0xA6E594,0xE2E995,0x213B35},
        Solar={0xFFD26B,0xFF964F,0x4C3523}, Mono={0xEFF1F8,0xA4AEC3,0x171A24},
    }
    local order={"Lagoon","Iris","Coral","Frost","Rose","Matcha","Solar","Mono"}
    local function rgb(n)
        return Color3.fromRGB(math.floor(n/65536)%256,math.floor(n/256)%256,n%256)
    end
    local function normalizeHex(value)
        if type(value)~="string" then return nil end
        local hex=value:match("^%s*#?(%x%x%x%x%x%x)%s*$")
        return hex and ("#"..hex:upper()) or nil
    end
    local function hexColor(value,fallback)
        local hex=normalizeHex(value)
        return rgb(hex and tonumber(hex:sub(2),16) or fallback)
    end
    local function toHex(c)
        return string.format("#%02X%02X%02X",math.floor(c.R*255+.5),math.floor(c.G*255+.5),math.floor(c.B*255+.5))
    end
    local function luminance(c)
        local function linear(n) return n<=.04045 and n/12.92 or ((n+.055)/1.055)^2.4 end
        return .2126*linear(c.R)+.7152*linear(c.G)+.0722*linear(c.B)
    end
    local function readable(c)
        return luminance(c)>.179 and rgb(0x12131A) or rgb(0xF5F6FF)
    end
    local function buildPalette(name,background,foreground)
        local theme=themes[name] or themes.Iris
        local base=hexColor(background,theme[3])
        local accent=hexColor(foreground,theme[1])
        local text=readable(base)
        local surface=base:Lerp(text,.075)
        return {
            glass=base,surface=surface,line=base:Lerp(text,.36),
            text=text,muted=base:Lerp(text,.73),accent=accent,
            accentDark=surface:Lerp(accent,.24),secondary=rgb(theme[2]),
            error=rgb(0xEB7575),
        }
    end
    local swatches={}
    local refreshControls
    local colorRoles=setmetatable({}, {__mode="k"})
    local function applyTheme(name)
        profiles.motion.finishColors()
        settings.theme=name
        local hudPalette=profiles.hudPalette
        local menuNext=buildPalette(settings.theme,settings.guiBackground,settings.guiAccent)
        local hudNext=buildPalette(settings.hudTheme,settings.hudBackground,settings.hudAccent)
        local roles={"glass","surface","line","text","muted","accent","accentDark","secondary","error"}
        local function tint(obj,key,old,new)
            local oldColor=obj[key]
            local records=colorRoles[obj]
            local known=records and records[key]
            if known and oldColor==known.last then
                obj[key]=new[known.role];known.last=new[known.role];return
            end
            for _,role in ipairs(roles) do
                if old[role]~=nil and oldColor==old[role] then
                    obj[key]=new[role]
                    if not records then records={};colorRoles[obj]=records end
                    records[key]={role=role,last=new[role]}
                    return
                end
            end
            if records then records[key]=nil end
        end
        for _,obj in ipairs(gui:GetDescendants()) do
            local isMenu=obj==frame or obj:IsDescendantOf(frame)
            local old,new=isMenu and palette or hudPalette,isMenu and menuNext or hudNext
            if obj:IsA("GuiObject") then
                tint(obj,"BackgroundColor3",old,new)
                if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                    tint(obj,"TextColor3",old,new)
                    if obj:IsA("TextBox") then tint(obj,"PlaceholderColor3",old,new) end
                end
                if obj:IsA("ScrollingFrame") then tint(obj,"ScrollBarImageColor3",old,new) end
            elseif obj:IsA("UIStroke") then tint(obj,"Color",old,new) end
        end
        for k,value in pairs(menuNext) do palette[k]=value end
        for k,value in pairs(hudNext) do hudPalette[k]=value end
        utility.syncTouch()
        profiles.binds.dirty=true
        for _,entry in ipairs(profiles.binds.order) do profiles.binds.caption(entry) end
        local badge=profiles.badge
        badge.edge.Color=hudPalette.line;badge.first.BackgroundColor3=hudPalette.accent
        badge.second.BackgroundColor3=hudPalette.glass
        badge.word.TextColor3=readable(hudPalette.accent);badge.metricLabel.TextColor3=hudPalette.muted
        profiles.meterFill.BackgroundColor3=hudPalette.error:Lerp(hudPalette.accent,math.min(1,(profiles.healthFraction or 1)*2))
        profiles.targetPortrait.BackgroundColor3=hudPalette.surface
        profiles.targetHud.BackgroundColor3=hudPalette.glass
        profiles.targetIcon.TextColor3=hudPalette.accent
        profiles.targetHP.TextColor3=(profiles.healthFraction or 1)<.25 and hudPalette.error or hudPalette.text
        if refreshControls then refreshControls() end
    end
    local http = game:GetService("HttpService")
    local slot = 1
    local page = profiles.page
    local function capture()
        local result = {format = "LUCID98", options = table.clone(settings), actions = {}, positions = {},
            watermark = watermarkOn, hud = hudOn, binds = profiles.binds.capture(), friends = profiles.friendMarks.capture()}
        for _, hand in ipairs({"Main", "Offhand"}) do result.options[hand] = table.clone(settings[hand]) end
        for key, action in pairs(profiles.actions) do result.actions[key] = action.read() end
        for key, p in pairs(savedMobileLayout) do result.positions[key] = {x = p.X, y = p.Y} end
        return result
    end
    local defaults = capture()
    defaults.positions = {}
    defaults.binds = {}
    defaults.friends = {}
    defaults.options = profiles.defaults
    defaults.watermark, defaults.hud = true, true
    for key in pairs(defaults.actions) do defaults.actions[key] = false end
    local function number(n, lo, hi) return type(n) == "number" and n >= lo and n <= hi end
    local function valid(data)
        if type(data) ~= "table" or data.format ~= "LUCID98" or type(data.options) ~= "table" or
            type(data.positions) ~= "table" or type(data.actions) ~= "table" or
            type(data.watermark) ~= "boolean" or type(data.hud) ~= "boolean" then return false end
        for key,value in pairs(profiles.extraVisuals) do
            if data.options[key]==nil then data.options[key]=value end
        end
        local removedOptions={"swordSkin","maceSkin","appleSkin","pearlSkin","totemSkin","glintColor","glintSpeed","skinAnchor","keep_skins","autoCombatRange","autoCombatMode","autoCombatReturnView","eatHP",
            "elytraTargetEnabled","elytraTargetRange","elytraRocketInterval","crystalObsidianSlot","crystalItemSlot","crystalBlastKey",
            "quickMaceEnabled","quickMaceMode","maceUseKey","spearMaceSpearSlot","spearMaceMaceSlot","spearLunge"}
        for _,key in ipairs(removedOptions) do data.options[key]=nil end
        data.positions.Mace=nil
        data.actions.autoCombat=nil;data.actions.eat=nil
        if type(data.binds)=="table" then
            for _,name in ipairs({"Auto Combat","Auto Eat","Elytra Target","Crystal Aura","Crystal Blast","Mace Swap"}) do data.binds[name]=nil end
        end
        if type(data.binds)=="table" and data.binds["Траектория"] then
            data.binds["Траектория перла"]=data.binds["Траектория перла"] or data.binds["Траектория"]
            data.binds["Траектория"]=nil
        end
        if not profiles.binds.valid(data.binds) or not profiles.friendMarks.valid(data.friends) then return false end
        if data.actions.aura==nil then data.actions.aura=false end
        if data.options.auraRange==nil then data.options.auraRange=defaults.options.auraRange end
        if data.options.auraAutoJump==nil then data.options.auraAutoJump=defaults.options.auraAutoJump end
        if data.options.auraCameraMode==nil then data.options.auraCameraMode=defaults.options.auraCameraMode end
        for _,key in ipairs({"hudTheme","guiBackground","guiAccent","hudBackground","hudAccent","auraReturnView"}) do
            if data.options[key]==nil then data.options[key]=defaults.options[key] end
        end
        if data.options.fpsBoost == nil then data.options.fpsBoost = defaults.options.fpsBoost end
        for _,key in ipairs({"performanceLevel","reduceGraphics"}) do
            if data.options[key]==nil then data.options[key]=defaults.options[key] end
        end
        if data.options.friendMarksEnabled == nil then data.options.friendMarksEnabled = defaults.options.friendMarksEnabled end
        for key in pairs(data.options) do if defaults.options[key] == nil then return false end end
        for key, default in pairs(defaults.options) do
            local value = data.options[key]
            if type(value) ~= type(default) then return false end
            local field=profiles.visualFields[key]
            if field then
                if field.min then
                    if not number(value,field.min,field.max) then return false end
                elseif normalizeHex(value)~=value then return false end
            elseif key == "theme" or key=="hudTheme" then
                if not themes[value] then return false end
            elseif key=="guiBackground" or key=="guiAccent" or key=="hudBackground" or key=="hudAccent" then
                if value~="Auto" and normalizeHex(value)~=value then return false end
            elseif key == "appleBinding" or key == "pearlBinding" then
                if not utility.validCosmeticBinding(value) then return false end
            elseif key == "fireworkItemId" then
                if not utility.validFireworkBinding(value) then return false end
            elseif profiles.binds.shortcuts[key] then
                if value ~= "Off" and not profiles.binds.keyFromName(value) then return false end
            elseif type(default) == "string" then
                local option = profiles.options[key]
                if not option or not table.find(option.values, value) then return false end
            elseif type(default) == "table" then
                for field in pairs(value) do if not profiles.ranges[field] then return false end end
                for field, range in pairs(profiles.ranges) do
                    local v = value[field]
                    if not number(v, range[1], range[2]) then return false end
                    local index = (v - range[1]) / range[3]
                    if math.abs(index - math.round(index)) > .0001 then return false end
                end
            end
        end
        if data.options.appleBinding ~= "" and data.options.appleBinding == data.options.pearlBinding then return false end
        for k, v in pairs(data.positions) do
            if (k ~= "Launcher" and k ~= "Elytra" and k ~= "Wind" and k ~= "Rocket" and k ~= "Air" and k ~= "Aim" and k ~= "Trigger" and k ~= "F5") or type(v) ~= "table"
                or not number(v.x, 0, 1) or not number(v.y, 0, 1) then return false end
        end
        for k in pairs(data.actions) do if not profiles.actions[k] then return false end end
        for k in pairs(profiles.actions) do if type(data.actions[k]) ~= "boolean" then return false end end
        return true
    end
    local function apply(data)
        profiles.binds.apply(data.binds)
        if data.friends ~= nil then profiles.friendMarks.apply(data.friends) end
        for k, v in pairs(data.options) do settings[k] = type(v) == "table" and table.clone(v) or v end
        utility.resetLastHit()
        utility.refreshWeb()
        utility.resetAutoTool()
        profiles.binds.syncShortcuts()
        utility.updateTouchMode()
        utility.updateMenuBlur(menuOpen)
        for _, key in ipairs({"weather", "shader", "sky"}) do
            if not onWorldSettingsChanged(key) then error("Cannot apply " .. key, 0) end
        end
        utility.refreshVisualFields()
        if utility.updateOutfit then utility.updateOutfit() end
        if utility.updateWear then utility.updateWear() end
        if utility.presenceOn then utility.presenceOn=false;utility.presence();utility.paintPresence(false,false) end
        profiles.performance.dirty=true
        profiles.performance.appliedBoost=settings.fpsBoost
        applyTheme(settings.theme)
        for k, entry in pairs(profiles.options) do entry.label.Text = tostring(settings[k]) end
        utility.refreshFireworkBinding()
        utility.updateAspect()
        utility.resetComboEquipment()
        for _, refresh in pairs(valueLabels) do refresh() end
        for k, paint in pairs(profiles.switches) do paint(settings[k], false) end
        if utility.refreshComboStatus then utility.refreshComboStatus() end
        utility.paintWorldParticles(settings.worldParticles, false)
        utility.worldParticleInfo.Text = settings.worldParticles and "Floating particles / theme color" or "Disabled"
        paintESP(settings.esp, false)
        watermarkOn, hudOn = data.watermark, data.hud
        paintWatermark(watermarkOn, false); paintHud(hudOn, false)
        watermark.Visible = watermarkOn
        if utility.clearTarget then utility.clearTarget() end
        for _, key in ipairs({"Launcher", "Elytra", "Wind", "Rocket", "Air", "Aim", "Trigger", "F5"}) do
            local p = data.positions[key]
            savedMobileLayout[key] = p and Vector2.new(p.x, p.y) or nil
            gui:SetAttribute("LucidPosition" .. key, savedMobileLayout[key])
        end
        utility.resizeMobile("elytraButtonSize"); utility.resizeMobile("windButtonSize"); utility.refreshLayout()
        for _, key in ipairs({"aim", "trigger", "aura", "mace", "totem", "potion", "elytra", "wind"}) do
            local action = profiles.actions[key]
            if action.read() ~= data.actions[key] then
                action.toggle()
                if action.read() ~= data.actions[key] then error("Unavailable: " .. key, 0) end
            end
        end
    end
    local function restore(data)
        if not valid(data) then return false, "Invalid profile or version" end
        if utility.busy or utility.layoutEditing then return false, "Finish current action first" end
        local previous = capture()
        local ok, err = pcall(apply, data)
        if not ok then
            local undone = pcall(apply, previous)
            return false, undone and tostring(err) or "Restore incomplete. Check settings."
        end
        return true
    end
    local function decode(raw)
        if type(raw) ~= "string" or #raw == 0 or #raw > 16384 then return nil end
        local ok, v = pcall(http.JSONDecode, http, raw)
        if not ok then return nil end
        if type(v) == "table" and v.format == "LUCID98" and type(v.options) == "table" then
            for _, key in ipairs({"aimRange", "triggerRange", "appleSkin", "pearlSkin", "appleBinding", "pearlBinding",
                "practiceBounds", "aspectMode", "aspectWidth", "aspectHeight", "elytraMacePrep", "elytraUseKey", "fireworkUseKey", "fireworkItemId", "keyBindPosition", "keyBindSize", "comboEnabled", "comboMace", "comboDelay", "comboAngle", "pearlThrowEnabled", "menuUseKey", "airUseKey", "windUseKey"}) do
                if v.options[key] == nil then v.options[key] = defaults.options[key] end
            end
        end
        if valid(v) then return v end
    end
    local function encode()
        local data = capture()
        assert(valid(data), "Invalid setting")
        local raw = http:JSONEncode(data)
        assert(decode(raw), "Profile validation failed")
        return raw
    end
    local function filename(i) return "LUCID_98_profile_" .. i .. ".json" end
    local function save(i)
        local raw = encode()
        profiles.cache[i] = raw
        gui:SetAttribute("Lucid98Slot" .. i, raw)
        if type(writefile) == "function" and type(readfile) == "function" then
            local ok = pcall(function()
                local path = filename(i)
                local exists, old = pcall(readfile, path)
                if exists and old ~= nil and not decode(old) then error("Unknown file") end
                if not exists and type(isfile) == "function" and isfile(path) then error("Cannot read") end
                writefile(path, raw)
                assert(readfile(path) == raw)
            end)
            if ok then return "Saved " .. i .. " to disk" end
        end
        return "Slot " .. i .. " saved in session only"
    end
    local function load(i)
        local raw = profiles.cache[i]
        if not raw and type(readfile) == "function" then
            local ok, value = pcall(readfile, filename(i))
            if ok then raw = value end
        end
        if not raw then return false, "Empty or unreadable slot" end
        local ok, err = restore(decode(raw))
        return ok, err or "Loaded " .. i
    end
    local function control(text, x, y, width)
        local button=plainButton(page,text,UDim2.fromOffset(x,y),UDim2.fromOffset(width,34))
        utility.explain(button,({GUI="Настроить цвета меню.",HUD="Настроить цвета экранных индикаторов.",
            ["Apply colors"]="Применить введённые цвета фона и акцента.",["Use preset"]="Вернуть цвета выбранной темы.",
            ["Slot 1  >"]="Выбрать слот настроек.",Save="Сохранить текущие настройки в выбранный слот.",
            Load="Загрузить настройки выбранного слота.",Reset="Вернуть исходные настройки.",
            ["Export JSON"]="Вывести настройки в текстовое поле для копирования.",
            ["Apply JSON"]="Загрузить настройки из вставленного текста."})[text] or "Применить эту цветовую тему.")
        button.BackgroundTransparency=.14;button.TextSize=13;profiles.motion.hover(button)
        return button
    end
    local editingHUD=false
    local function selectedKeys()
        if editingHUD then return "hudTheme","hudBackground","hudAccent" end
        return "theme","guiBackground","guiAccent"
    end
    label(page,"Customize colors",13,UDim2.fromOffset(3,0),UDim2.fromOffset(172,23),palette.text,Enum.Font.GothamBold)
    local guiChoice=control("GUI",180,0,57)
    local hudChoice=control("HUD",242,0,72)
    guiChoice.Size=UDim2.fromOffset(57,24);hudChoice.Size=UDim2.fromOffset(72,24)
    for i,name in ipairs(order) do
        local button=control(name,3+((i-1)%4)*79,28+math.floor((i-1)/4)*40,74)
        button.TextSize=12
        local line=make("Frame",button,{Name="PresetColor",BorderSizePixel=0,Position=UDim2.fromOffset(8,29),
            Size=UDim2.fromOffset(58,2),BackgroundColor3=rgb(themes[name][1])})
        make("UIStroke",button,{Name="BorderMark",ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1,Transparency=.2})
        swatches[name]=button
        profiles.lifecycle.connect(button.Activated,function()
            local themeKey,bgKey,accentKey=selectedKeys()
            settings[themeKey]=name;settings[bgKey]="Auto";settings[accentKey]="Auto"
            applyTheme(settings.theme)
        end)
    end
    local function colorField(title,x)
        label(page,title,11,UDim2.fromOffset(x,110),UDim2.fromOffset(148,18),palette.muted)
        local box=make("TextBox",page,{Text="",TextSize=13,Font=Enum.Font.Code,ClearTextOnFocus=false,
            PlaceholderText="#RRGGBB",PlaceholderColor3=palette.muted,TextColor3=palette.text,
            Position=UDim2.fromOffset(x,130),Size=UDim2.fromOffset(150,33),BackgroundColor3=palette.surface,BorderSizePixel=0})
        round(box,8);return box
    end
    local backgroundField=colorField("Background",3)
    local accentField=colorField("Accent",163)
    local applyColors=control("Apply colors",3,171,150)
    local resetColors=control("Use preset",163,171,150)
    local colorStatus=label(page,"HEX colors · #RRGGBB",11,UDim2.fromOffset(3,207),UDim2.fromOffset(310,19),palette.muted)
    refreshControls=function()
        local themeKey=selectedKeys()
        local selected=editingHUD and profiles.hudPalette or palette
        backgroundField.Text=toHex(selected.glass);accentField.Text=toHex(selected.accent)
        for _,info in ipairs({{guiChoice,not editingHUD},{hudChoice,editingHUD}}) do
            info[1].BackgroundColor3=info[2] and palette.accentDark or palette.surface
            info[1].TextColor3=info[2] and palette.text or palette.muted
        end
        for id,button in pairs(swatches) do
            local active=id==settings[themeKey]
            button.BackgroundColor3=active and palette.accentDark or palette.surface
            button.TextColor3=active and palette.text or palette.muted
            button:FindFirstChild("BorderMark").Enabled=active
            button:FindFirstChild("BorderMark").Color=palette.accent
            button:FindFirstChild("PresetColor").BackgroundColor3=rgb(themes[id][1])
        end
        colorStatus.Text="HEX colors · #RRGGBB";colorStatus.TextColor3=palette.muted
    end
    profiles.lifecycle.connect(guiChoice.Activated,function() editingHUD=false;refreshControls() end)
    profiles.lifecycle.connect(hudChoice.Activated,function() editingHUD=true;refreshControls() end)
    profiles.lifecycle.connect(applyColors.Activated,function()
        local bg,ac=normalizeHex(backgroundField.Text),normalizeHex(accentField.Text)
        if not bg or not ac then colorStatus.Text="Use six HEX digits, e.g. #7855D8";colorStatus.TextColor3=palette.error;return end
        local _,bgKey,accentKey=selectedKeys()
        settings[bgKey]=bg;settings[accentKey]=ac;applyTheme(settings.theme)
        colorStatus.Text="Colors applied";colorStatus.TextColor3=palette.text
    end)
    profiles.lifecycle.connect(resetColors.Activated,function()
        local _,bgKey,accentKey=selectedKeys();settings[bgKey]="Auto";settings[accentKey]="Auto";applyTheme(settings.theme)
    end)
    local message=label(page,"Choose a slot to save or load",12,UDim2.fromOffset(340,0),UDim2.fromOffset(367,24),palette.muted)
    local selector=control("Slot 1  >",341,31,86)
    local saveBtn=control("Save",433,31,86)
    local loadBtn=control("Load",525,31,86)
    local resetBtn=control("Reset",617,31,86)
    local transfer = make("TextBox", page, {Name = "ProfileJSON", PlaceholderText = "Paste profile JSON here", Text = "",
        ClearTextOnFocus = false, MultiLine = false, TextWrapped = false, TextSize = 11, Font = Enum.Font.Code, TextColor3 = palette.text,
        Position=UDim2.fromOffset(341,77),Size=UDim2.fromOffset(362,36), TextXAlignment = Enum.TextXAlignment.Left,
        ClipsDescendants = true, BackgroundColor3 = palette.surface, BorderSizePixel = 0})
    round(transfer, 5)
    make("UIPadding", transfer, {PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7)})
    local exportBtn=control("Export JSON",341,123,178)
    local importBtn=control("Apply JSON",525,123,178)
    local help = label(page, "Save replaces the selected slot. Load and Apply restore all switches. Reset restores defaults without erasing slots. If disk access is unavailable, export before leaving.", 11,
        UDim2.fromOffset(342,170),UDim2.fromOffset(359,87),palette.muted)
    help.TextWrapped = true; help.TextTruncate = Enum.TextTruncate.None
    local working = false
    local function bind(btn, run)
        profiles.lifecycle.connect(btn.Activated, function()
            if working then return end
            working = true
            local ok, success, text = pcall(run)
            working = false
            message.TextColor3 = ok and success and palette.accent or palette.error
            message.Text = ok and text or "Profile error. Check console."
            if not ok then warn("[LUCID Configs]", success) end
        end)
    end
    bind(selector, function()
        slot = slot % 3 + 1; selector.Text = "Slot " .. slot .. "  >"
        return true, "Selected slot " .. slot
    end)
    bind(saveBtn, function() return true, save(slot) end)
    bind(loadBtn, function() return load(slot) end)
    bind(resetBtn, function()
        local ok, err = restore(defaults)
        return ok, err or "Defaults restored"
    end)
    bind(exportBtn, function()
        local raw = encode()
        transfer.Text = raw
        if type(setclipboard) == "function" and pcall(setclipboard, raw) then return true, "Profile copied" end
        transfer:CaptureFocus(); transfer.CursorPosition = #raw + 1; transfer.SelectionStart = 1
        return true, "Copy selected JSON"
    end)
    bind(importBtn, function()
        local ok, err = restore(decode(transfer.Text))
        return ok, err or "Applied. Save to keep it."
    end)
    applyTheme(settings.theme)
end)()

;(function()
    for _,object in ipairs(frame:GetDescendants()) do
        if object:IsA("TextButton") and not object.Name:match("^Function:") then profiles.motion.hover(object) end
    end
end)()
scopeLabel.Text = "READY  /  9.25"
print("[LUCID 9.25-fixed] Core and visuals initialized")
