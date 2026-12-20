-- LUCID 9.25 | Touch + Visuals | Wings and cosmetic fixes
-- SWILL rewrite: original LUCID-9.24 with dummy-only filters removed.
-- ALL top-level blocks wrapped in (function() ... end)() to avoid
-- "Out of local registers exceeded limit 200".
-- Targets: dummy, bot (NPC), player.
-- Full single-file build (15 parts merged). Patches:
--   * offhand/main skin resolution relaxed
--   * slot/swap/look-setter resolution: debug first, then public API fallbacks
--   * practice gate relaxed (PRACTICE_RELAXED)
--   * wind toggle diagnostics
--   * totem/potion ready() diagnostics
--   * clearTarget restored in apply()
--   * render() warns once on missing main/offhand model

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- LUCID | Optional presence relay. Install the same source as a Script in
-- ServerScriptService in a place you control. The server runs only this branch.
if RunService:IsServer() then
    local name="LucidPresenceV1"
    if RS:FindFirstChild(name) then return end
    local event=Instance.new("RemoteEvent")
    event.Name=name
    local live,last={},{}
    local function leave(p)
        if not live[p] then return end
        live[p]=nil
        for viewer in pairs(live) do event:FireClient(viewer,p.UserId,false) end
    end
    event.OnServerEvent:Connect(function(p,enabled)
        if type(enabled)~="boolean" then return end
        if not enabled then leave(p);return end
        local now=time()
        if now-(last[p] or -10)<1 then return end
        last[p]=now
        if not live[p] then
            for other in pairs(live) do
                event:FireClient(other,p.UserId,true)
                event:FireClient(p,other.UserId,true)
            end
        end
        live[p]=now
        event:FireClient(p,p.UserId,true)
    end)
    Players.PlayerRemoving:Connect(function(p) leave(p);last[p]=nil end)
    local elapsed=0
    RunService.Heartbeat:Connect(function(dt)
        elapsed=elapsed+dt
        if elapsed<5 then return end
        elapsed=0
        for p,t in pairs(live) do if time()-t>35 then leave(p) end end
    end)
    event.Parent=RS
    return
end

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
local savedMobileLayout = {}
local profiles = {cache={}, options={}, switches={}, ranges={}, actions={}}

for _, key in ipairs({"Launcher","Elytra","Wind","Mace","Rocket","Air","Aim","Trigger"}) do
    local value = playerGui:GetAttribute("LucidSessionPosition"..key)
    if typeof(value) == "Vector2" then savedMobileLayout[key] = value end
end
for i = 1, 3 do
    local data = playerGui:GetAttribute("LucidSessionSlot"..i)
    if type(data) == "string" and #data <= 16384 then profiles.cache[i] = data end
end
if old then
    for _, key in ipairs({"Launcher","Elytra","Wind","Mace","Rocket","Air","Aim","Trigger"}) do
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
        for _, key in ipairs({"Launcher","Elytra","Wind","Mace","Rocket","Air","Aim","Trigger"}) do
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
local watermark=make("Frame",root,{Name="LucidRibbon",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-12,0,49),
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
local titleLabel=label(frame,"LUCID",21,UDim2.fromOffset(16,7),UDim2.fromOffset(120,37),palette.text,Enum.Font.GothamBold)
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
utility.quickMaceButton, utility.quickMaceStatus, utility.paintQuickMace = createSwitch(combatPage, "Mace Swap", "Disabled", 500, 40)
utility.mobileMace = plainButton(root, "MACE", UDim2.fromScale(.79,.60), UDim2.fromOffset(76,43))
utility.mobileMace.AnchorPoint = Vector2.new(.5,.5)
utility.mobileMace.Visible = false
utility.mobileMace.ZIndex = 4
glass(utility.mobileMace,10,.04)
utility.mobileMace.Font=Enum.Font.Code;utility.mobileMace.TextSize=12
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
    theme = "Iris", hudTheme = "Lagoon", guiBackground = "Auto", guiAccent = "Auto", hudBackground = "Auto", hudAccent = "Auto", targetSize = "Normal", fpsBoost = false, performanceLevel = "Balanced", reduceGraphics = "On", friendMarksEnabled = true,
    hitEffects = false, killEffects = false, hitStyle = "Starburst", killStyle = "Ascension", impactColor = "Theme", impactDensity = "Normal",
    butterflies = false, wingColor = "Iris", swarmSize = "Normal",
    footprints = false, printColor = "Cyan", printLife = "Normal",
    constellations = false, starColor = "White", starLines = "Fine",
    weatherLevel = "Normal", rainPuddles = "Auto", wetShine = "Silk",
    weather = "Off", shader = "Natural", sky = "Default", swing = "Classic",
    swordSkin = "Default", maceSkin = "Default", totemSkin = "Default", appleSkin = "Default", pearlSkin = "Default",
    appleBinding = "", pearlBinding = "", practiceBounds = false, glintColor = "Off", glintSpeed = "Normal", nameTagSize = "Compact",
    worldFog = "Off", fogColor = "Mist", waterStyle = "Off", ambientGlow = "Off", glowIntensity = "Soft",
    blockOutline = false, outlineColor = "Theme", outlineStyle = "Pulse", outlineWidth = "Normal",
    auroraSky = "Off", auroraIntensity = "Soft", wetGround = false, wetDensity = "Normal",
    worldPalette = "Off", paletteStrength = "Soft", jumpDensity = "Normal",
    placeDuration = "Normal", scanColor = "Theme", targetStyle = "Silk", targetSpeed = "Normal", dummyColor = "Theme", watermarkStyle = "FPS + Ping", hudSize = "Normal",
    elytraButtonSize = "Normal", elytraUseKey = "Off", fireworkUseKey = "Off", fireworkItemId = "", windButtonSize = "Normal",
    menuUseKey = "RightShift", maceUseKey = "Off", airUseKey = "Off", windUseKey = "Off",
    keyBindPosition = "Top right", keyBindSize = "Normal",
    comboEnabled = false, comboMace = false, comboDelay = "0.10", comboAngle = "89", pearlThrowEnabled = false,
    aimRange = "3", triggerRange = "3", auraRange="3", auraAutoJump="On", auraReturnView="On", auraCameraMode="Fixed",
    aspectMode = "Native", aspectWidth = "16", aspectHeight = "9",
    quickMaceEnabled = false, quickMaceMode = "Manual", elytraMacePrep = "Off",
    esp = false, worldParticles = true, worldParticleDensity = "Normal", jumpParticles = false, dummyESP = false, dummyNames = false, placeEffect = true, hand = "Main",
    Main = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
    Offhand = {x=0,y=0,z=0,size=1,pitch=0,yaw=0,roll=0},
}
-- Additional visual settings share the existing profile and input system.
profiles.extraVisuals={
    outfitOn=false,outfitStyle="Фиолетовый страж",outfitMotion="On",
    petOn=false,hatOn=false,petKind="Cat",petSize="1",petSide="Left",hatKind="Crown",hatHeight="Normal",wearTint="Violet",presenceMode="Server",
    windMode="Jump",windDelay="40",season="None",seasonStrength="70%",skyLight="0",skyHour="12",skyMinute="00",
    aspectStrength="100%",wingHideElytra="On",
    wingGuard="On",wingGap="Armor",wingsOn=false,wingDesign="Seraph",wingRate=1,wingTint="#AA89FF",wingScale=1,wingMotion="Flap",
    leftHandGlow=1.3,rightHandGlow=1.3,skinAnchor="Auto",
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
    {"skins","Keep Item skins","On"},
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

cycleRow(combatPage, "Swap input", "quickMaceMode", {"Manual","Practice click"}, 544, 30)
cycleRow(combatPage, "Mace on chest swap", "elytraMacePrep", {"Off","On"}, 578, 30)
profiles.switches.quickMaceEnabled = utility.paintQuickMace
profiles.binds.connect(utility.quickMaceButton, function()
    settings.quickMaceEnabled = not settings.quickMaceEnabled
    utility.paintQuickMace(settings.quickMaceEnabled, false)
    if not settings.quickMaceEnabled and utility.clearQuickMace then utility.clearQuickMace() end
    utility.quickMaceStatus.Text = settings.quickMaceEnabled and "Tap MACE / assigned key" or "Disabled"
end)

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
utility.shortcutRow(combatPage,"Mace action key","maceUseKey",940,"Mace equip",function() return settings.quickMaceEnabled end)
utility.shortcutRow(combatPage,"Air action key","airUseKey",970,"Air hold",function() return profiles.binds.rows[utility.airButton].on end)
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
    cycleRow(visualPage,"Персонаж","outfitStyle",{"Фиолетовый страж","Кот-пиццайоло","Лягушка-песто","Пингвин-джелато"},0,36,refreshOutfit)
    cycleRow(visualPage,"Анимация тела","outfitMotion",{"On","Off"},0,36,refreshOutfit)
    toggle("Питомец","petOn","Спутник рядом с тобой",refreshWear)
    toggle("Шляпа","hatOn","Головной убор",refreshWear)
    cycleRow(visualPage,"Вид питомца","petKind",{"Cat","Fox","Bunny"},0,36,refreshWear)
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
cycleRow(vmPage,"Skin anchor","skinAnchor",{"Auto","Camera","Model"},0,36)
cycleRow(vmPage, "Sword skin", "swordSkin", {"Default","Prism","Katana","Obsidian","Frostbite","Void Fang","Solar"}, 344, 27)
cycleRow(vmPage, "Mace skin", "maceSkin", {"Default","Astral","Ironclad","Glacier","Regal"}, 374, 27)
cycleRow(vmPage, "Totem skin", "totemSkin", {"Default","Astral","Ironclad","Glacier","Regal","Void"}, 404, 27)
;(function()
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
end)()
cycleRow(vmPage, "Custom glint", "glintColor", {"Off","Violet","Cyan","Pink","Gold","Rainbow","Emerald","Crimson","Pearl","Aurora","Sunset"}, 374, 27)
cycleRow(vmPage, "Glint speed", "glintSpeed", {"Normal","Slow","Fast"}, 404, 27)
local vmStatus = label(vmPage, "Waiting for viewmodel", 10, UDim2.fromOffset(2,435), UDim2.new(1,-8,0,20), palette.muted)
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
        ["Питомец"]="Выбери кота, лисёнка или кролика. Он летит рядом с тобой и плавно догоняет после поворотов. Вид от третьего лица.",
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
        ["Mace Swap"]="По нажатию выбирает булаву или возвращает прежний предмет.",
        ["Wind Charge"]="Включи модуль, выбери Jump и назначь Wind use key. Клавиша или кнопка WIND запускает прыжок и бросок под ноги. Нужен заряд в хотбаре.",
        ["Pearl + Wind"]="Бросает жемчуг вверх, затем выпускает заряд ветра в том же направлении.",
        ["Pearl Throw"]="По бинду бросает жемчуг туда, куда направлен прицел.",
        ["AirStuck"]="Пытается ненадолго задержать персонажа в воздухе рядом с целью.",
        ["Combat Check"]="Показывает состояние боя и причину, по которой действие недоступно.",
        ["Screen buttons"]="Открывает режим перемещения экранных кнопок мышкой или пальцем.",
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
        ["Skin display"]="Определяет, к чему прикрепить скин предмета. Auto выбирает автоматически.",
        ["Sword skin"]="Меняет внешний вид меча на твоём экране.",
        ["Mace skin"]="Меняет внешний вид булавы на твоём экране.",
        ["Totem skin"]="Меняет оформление тотема в руке.",
        ["Golden apple"]="Меняет вид золотого яблока. Если оно не определилось, возьми его в руку и нажми Bind.",
        ["Ender pearl"]="Меняет вид жемчуга. Если он не определился, возьми его в руку и нажми Bind.",
        ["Custom glint"]="Добавляет переливающийся блеск на предмет. Можно настроить цвет и скорость.",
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
        ["Swap input"]="Выбор способа переключения булавы.",
        ["Mace action key"]="Клавиша выбора или возврата булавы.",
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
        ["Skin anchor"]="Способ привязки скина к предмету или камере.",
        ["Apple skin"]="Внешний вид золотого яблока.",
        ["Bind held golden apple"]="Запомнить яблоко в руке.",
        ["Pearl skin"]="Внешний вид жемчуга.",
        ["Bind held ender pearl"]="Запомнить жемчуг в руке.",
        ["Glint speed"]="Скорость переливания блеска.",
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
        ["Keep Item skins"]="On сохраняет скины предметов при FPS Boost. Сам эффект нужно включить отдельно.",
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
        local panelTitle=label(panel,"Settings",17,UDim2.fromOffset(14,7),UDim2.new(1,-28,0,32),palette.text,Enum.Font.GothamMedium)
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
                motion.tween(card.frame,"selection",{BackgroundTransparency=active and .03 or 1},.15)
                motion.tween(card.plus,"selection",{Rotation=active and 180 or 0,TextColor3=active and palette.accent or palette.muted},.17)
                card.content.Visible=active
            end
        end
        local function open(card)
            if selected==card then selected=nil else selected=card end
            paintSelection()
            empty.Visible=selected==nil
            panelTitle.Text=selected and selected.title or "Settings"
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
        {"Aim assist", {"Aim range"}, "Visible targets. Search distance in blocks."},
        {"Trigger", {"Trigger range"}, "Search distance only. Native item reach still applies."},
        {"Kill Aura", {"Aura range","Aura auto jump","Aura camera","Return view"}, "Fixed never rotates your camera and requires the native ray to hit a target. Smooth uses gradual real aim instead of a snap. Auto jump confirms a reachable target and uses the native jump action."},
        {"Friend Mark", {"Clear friends"}, "Aim at a player, press BD key to mark / unmark. Marked friends are skipped by all automated attacks, even with arrows hidden. Switch hides arrows without clearing the list."},
        {"Auto Mace", {}, "Available; normal item rules."},
        {"Auto Totem", {}, "Utility; requires the item."},
        {"Auto Potion", {}, "Utility; requires matching potions."},
        {"Elytra Swap", {"Elytra button size", "Swap key", "Firework key", "Bind held firework", "Mace on chest swap"}, "Assign separate BD keys for equipment swap and firework use."},
        {"Mace Swap", {"Swap input", "Mace action key"}, "Assign an action key to equip or return. Practice click prepares a mace; it does not send an attack."},
        {"Wind Charge", {"Wind mode","Wind use key","Wind delay (ms)","Wind button size"}, "Назначь клавишу действия в Wind use key."},
        {"Pearl + Wind", {"Equip mace after combo", "Combo delay (s)", "Upward angle"}, "Throws pearl then Wind Charge along the confirmed first throw direction. Delay is the minimum time between uses; actual slot/cooldown still apply."},
        {"Pearl Throw", {}, "Enable and assign BD. One pearl in your current look direction; no aim adjustment."},
        {"AirStuck", {"Air action key"}, "Assign an action key. Near any valid target. Up to 3 seconds."},
        {"Combat Check", {}, "Close the menu and aim at a target to read the live status."},
        {"Screen buttons", {"Move screen buttons"}},
    })
    local cosmetics={
        {"Мой облик",{"Персонаж","Анимация тела"}},
        {"Wings", {"Wing style","Wing color","Wing size","Отступ от спины","Защита у стен","Wing motion","Flap speed","Hide elytra"}, "Local wings. Zoom out to third person. Size from 0.5 to 2. During Boost enable Keep Wings."},
        {"Питомец",{"Вид питомца","Размер питомца","Сторона"}},
        {"Шляпа",{"Головной убор","Посадка"}},
        {"Цвет аксессуаров",{"Цвет аксессуаров"}},
        {"Логотип LUCID",{"Связь"}},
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
        {"FPS Boost", {"Visual selection","Performance level","Pause target effects","Keep Aspect Ratio","Keep Wings","Keep Outfit","Keep Pet","Keep Hat","Keep Left Hand","Keep Right Hand","Keep Item skins","Keep Custom Fog","Keep World Fog","Keep Atmosphere","Keep Shaders","Keep Sky","Keep World Particles","Keep Jump particles","Keep Place Effect","Keep Water Style","Keep Ambient Glow","Keep Block Outline","Keep Aurora Sky","Keep World Palette","Keep Hit Effects","Keep Kill Effects","Keep Menu blur"}, "Keep On lets an enabled effect run during Boost. Enable the effect separately. Off pauses it until Boost ends."},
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
        {"Skin display", {"Skin anchor"}, "Auto follows the held item and falls back to a camera pose. Camera forces that pose. Model needs a recognized held model."},
        {"Sword skin", {"Sword skin"}},
        {"Mace skin", {"Mace skin"}},
        {"Totem skin", {"Totem skin"}, "Main hand / offhand"},
        {"Golden apple", {"Apple skin", "Bind held golden apple"}, "If not detected, hold the apple and tap Bind."},
        {"Ender pearl", {"Pearl skin", "Bind held ender pearl"}, "If not detected, hold the pearl and tap Bind."},
        {"Custom glint", {"Custom glint", "Glint speed"}, "Pulse only"},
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
local function openTab(which)
    local motion=profiles.motion
    if motion.activeTab==which then return end
    motion.activeTab=which
    local pages={combat=combatPage,visual=visualPage,vm=vmPage,cos=profiles.cosPage,configs=profiles.page}
    local titles={combat="Combat modules",visual="Visual modules",vm="ViewModel modules",cos="Косметика",configs="Configuration"}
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
        motion.tween(tab,"selected",{BackgroundTransparency=1,TextColor3=active and palette.text or palette.muted},.16)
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
    local function create(key,title)
        local b=plainButton(root,"",UDim2.fromScale(.2,.45),UDim2.fromOffset(94,44))
        b.Name="Touch"..title
        b.AnchorPoint=Vector2.new(.5,.5)
        b.Visible=false
        b.ZIndex=4
        b.BackgroundTransparency=.05
        b.Font=Enum.Font.GothamMedium
        local edge=make("UIStroke",b,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1,Transparency=.2})
        local function sync()
            local action=profiles.actions[key]
            local isOn=action and action.read()
            local theme=profiles.hudPalette
            b.Text=title..(not action and "  ..." or isOn and "  ON" or "  OFF")
            b.BackgroundColor3=isOn and theme.accentDark or theme.glass
            b.TextColor3=theme.text
            edge.Color=isOn and theme.accent or theme.line
            b.Visible=utility.touchMode and (utility.layoutEditing or not menuOpen)
        end
        profiles.lifecycle.connect(b.Activated,function()
            if menuOpen or utility.layoutEditing or not utility.touchMode or not b.Visible then return end
            local action=profiles.actions[key]
            if not action then return end
            local ok,err=pcall(action.toggle)
            sync()
            if not ok then warn("[LUCID Touch]",title,err) end
        end)
        return b,sync
    end
    local aim,syncAim=create("aim","Aim")
    local trigger,syncTrigger=create("trigger","Trigger")
    utility.mobileAim,utility.mobileTrigger=aim,trigger
    function utility.syncTouch()
        syncAim()
        syncTrigger()
    end
    local function updateInput()
        utility.touchMode=touchMode()
        gui:SetAttribute("LucidTouchMode",utility.touchMode)
        utility.syncTouch()
        if utility.applyMobileLayout then utility.applyMobileLayout() end
    end
    if hasPreferred then profiles.lifecycle.connect(preferredSignal,updateInput) end
    for _,property in ipairs({"TouchEnabled","KeyboardEnabled","MouseEnabled"}) do
        profiles.lifecycle.connect(input:GetPropertyChangedSignal(property),updateInput)
    end
    updateInput()
end)()

local function setMenu(value)
    if not value then profiles.binds.cancel() end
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
    utility.mobileMace.Visible = utility.layoutEditing or (utility.touchMode and settings.quickMaceEnabled and not value)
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
    local controls = {Launcher = launcher, Elytra = utility.mobileElytra, Wind = utility.mobileWind, Mace = utility.mobileMace, Rocket = utility.mobileRocket, Air = utility.mobileAir, Aim = utility.mobileAim, Trigger = utility.mobileTrigger}
    local overlays = {}
    local activeDrag = nil
    for _, button in pairs(controls) do button.AnchorPoint = Vector2.new(.5,.5) end

    local function defaultPosition(key, bounds, button)
        local wide = bounds.X > bounds.Y
        if key == "Launcher" then
            return Vector2.new(1 - (12 + button.AbsoluteSize.X / 2) / bounds.X, (13 + button.AbsoluteSize.Y / 2) / bounds.Y)
        end
        if key == "Aim" or key == "Trigger" then
            local x=wide and .37 or .18
            local y=wide and .34 or .43
            return Vector2.new(x,y+(key=="Trigger" and 52/bounds.Y or 0))
        end
        if key == "Air" then return Vector2.new(.19,.32) end
        if key == "Mace" then return Vector2.new(wide and .79 or .83, wide and .61 or .57) end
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
        utility.layoutEditing = value
        activeDrag = nil
        for _, overlay in pairs(overlays) do overlay.Visible = value end
        utility.layoutDone.Visible = value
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
        watermark.Position = UDim2.new(1, -12, 0, 13 + 35 * hudScale)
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
    local function build(base,scale)
        clearWings()
        anchor,builtScale,shade=base,scale,settings.wingTint
        design=settings.wingDesign
        local accent=Color3.fromHex(shade:sub(2))
        local dark=Color3.fromRGB(20,19,45)
        local white=Color3.fromRGB(232,249,255)
        wings=make("Folder",nil,{Name="LucidWings"})
        panels={}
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
        local function build(mode,u)
            remove()
            unit,style=u,mode
            shell=make("Folder",nil,{Name="LucidOutfit"})
            groups={}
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
        local function build(style,scale,color,accessory)
            local model=make("Model",nil,{Name="Lucid"..style})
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
                    piece(side*.185,-.56,-.056,.196,.15,.25,cream)
                end
                piece(0,-.344,.062,.64,.086,.54,color)
                piece(0,-.39,-.22,.11,.11,.06,gold,45)
                piece(.25,-.26,.46,.22,bunny and .23 or .55,.25,bunny and cream or coat,-24)
                if not bunny then piece(.38,.01,.46,.21,.17,.24,cream,-24) end
            end
            model.WorldPivot=CFrame.identity
            return model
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
                local goal=CFrame.new(eye)*cf.Rotation*CFrame.new(dir*unit*.88,unit*(-.30+.055*math.sin(time()*2.9)),-unit*.13)
                if space(eye,goal.Position-eye)<1 then
                    pet.Parent=nil;follow=nil;return
                end
                if not follow or (follow.Position-goal.Position).Magnitude>unit*4 then follow=goal
                else follow=follow:Lerp(goal,1-math.exp(-11*dt)) end
                pet:PivotTo(follow*CFrame.Angles(0,-dir*.18,.04*math.sin(time()*2.2)))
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
        profiles.lifecycle.onUnload(stop)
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
    utility.quickMaceStatus.Text = "Module error"
    utility.auraStatus.Text = "Module error"
    warn("[DummyTrigger]", modules)
    return
end

local M = modules
profiles.M = M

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

;(function()
    local function bind(button, key, other, expected)
        profiles.lifecycle.connect(button.Activated, function()
            local ok2, err = pcall(function()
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
            if not ok2 then button.Text = "Binding unavailable"; warn("[LUCID Item binding]", err) end
        end)
    end
    bind(utility.appleBindButton, "appleBinding", "pearlBinding", "apple")
    bind(utility.pearlBindButton, "pearlBinding", "appleBinding", "pearl")
end)()

function utility.mouseInputFree()
    if utility.touchMode then return false end
    return M.MouseLock.isFree()
end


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
        local relay,receive,chat,loop,removal
        local lastPing,ack,elapsed=-20,nil,0
        local function status(s)
            if utility.presenceInfo.Text~=s then utility.presenceInfo.Text=s end
        end
        local function drop(id)
            if badges[id] then badges[id]:Destroy();badges[id]=nil end
            peers[id]=nil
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
            local event=RS:FindFirstChild("LucidPresenceV1")
            if not event or not event:IsA("RemoteEvent") then status("Нет сервера · выбери Chat");return end
            relay=event
            receive=profiles.lifecycle.connect(event.OnClientEvent,function(id,enabled)
                if type(id)~="number" or type(enabled)~="boolean" then return end
                if id==Players.LocalPlayer.UserId then ack=time();status("Сервер подключён");return end
                if enabled then peers[id]=math.huge else drop(id) end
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
                if now-lastPing>=10 then
                    lastPing=now
                    if not relay then connect() end
                    if relay then
                        if not ack or now-ack>32 then clear();status("Ожидание сервера") end
                        relay:FireServer(true)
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
                                local part=badge(p.UserId)
                                part.Position=point
                                if not part.Parent then part.Parent=workspace end
                                seen[p.UserId]=true
                            end
                        end
                    end
                end
            end
            for id,part in pairs(badges) do if not seen[id] then part.Parent=nil end end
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
        if not settings.friendMarksEnabled then friends.status("Enable Friend Mark first"); return end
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
        if lockedId~=nil then
            local entity=M.Entities.getEntityView(lockedId)
            local point,distance=candidate(entity,range)
            if point then return entity,point,distance end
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
        local alpha = 1 - math.exp(-AIM_SMOOTH * math.max(dt, 0))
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
    local function tick(maceMode,auto)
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
        if M.Movement.isUsingItem() or M.Powertool.isHoldingPowertool()
            or M.Combat.hasPendingSwing() then return "Busy" end

        local range = auto and auto.range or utility.combatRange("triggerRange")
        local target, _, hit = M.Combat.getTargetedEntity_5(range)
        if not target or typeof(hit) ~= "Vector3" or not utility.isValidTarget(target) then
            return "Aim at target"
        end
        local friendState=utility.friendAttackState(target)
        if friendState==true then return "Friend / skipped" end
        if friendState==nil then return "Player identity unavailable" end
        if auto and target.id~=auto.id then return "Aligning target" end
        local eye = M.Movement.getEyePosition_5()
        if typeof(eye) ~= "Vector3" or not ((hit - eye).Magnitude <= range + 0.0001) then
            return "Out of search range"
        end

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
        if maceMode then utility.lastMace = time() end
        return maceMode and ("Mace / " .. mode) or mode
    end
    utility.tick = tick

    profiles.action("mace", utility.maceButton, function() return utility.maceEnabled == true end, function()
        utility.maceEnabled = not utility.maceEnabled
        utility.lastMace = -math.huge
        utility.paintMace(utility.maceEnabled, false)
        utility.maceStatus.Text = utility.maceEnabled and "Hold mace" or "Disabled"
    end)

    profiles.lifecycle.bindRender(utility.triggerStep, Enum.RenderPriority.Camera.Value + 3, function()
        if not enabled and not utility.maceEnabled then return end
        local success, result = pcall(function()
            local item = M.Inventory.getSelectedItemInfo()
            local maceMode = utility.maceEnabled and item and item.kind == "mace"
            if utility.maceEnabled and not maceMode then utility.maceStatus.Text = "Hold mace" end
            if not enabled and not maceMode then return end
            local message = tick(maceMode)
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
        if not valid(target) then return end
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

-- === UTILITIES (Totem / Potion / Elytra / QuickMace / Wind) ===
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

    -- QuickMace
    ;(function()
        local function initQuickMace()
            local restoreSlot = nil
            local function stackMatches(a, b)
                if a == nil or b == nil then return a == b end
                return a.itemId == b.itemId and a.count == b.count and a.durability == b.durability
                    and a.isCharged == b.isCharged
            end
            local function isMace(stack)
                if type(stack) ~= "table" or not M.Items or type(M.Items) ~= "table" then return false end
                local ok, info = pcall(function() return M.Items[stack.itemId] end)
                if not ok or not info then return false end
                return info.kind == "mace" and type(stack.count) == "number"
                    and stack.count > 0 and stack.count < math.huge
                    and (stack.durability == nil or (type(stack.durability) == "number" and stack.durability > 0))
            end
            utility.clearQuickMace = function() restoreSlot = nil; utility.mobileMace.Text = utility.keyCaption("MACE",settings.maceUseKey) end
            local function selectSlot(i, expected)
                M.Inventory.selectSlot_5(i)
                return M.Inventory.getSelectedSlot_5() == i and stackMatches(M.Inventory.getSelectedStack(), expected)
            end
            local function quickSelect(mode)
                if menuOpen or utility.layoutEditing or utility.busy then return "Paused / menu" end
                local reason = utility.dependency({"Items"})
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
                utility.mobileMace.Text = restoreSlot and utility.keyCaption("BACK",settings.maceUseKey) or utility.keyCaption("MACE",settings.maceUseKey)
                return result
            end
            profiles.lifecycle.connect(utility.mobileMace.Activated, function()
                if settings.quickMaceEnabled then utility.quickMaceSelect("toggle") end
            end)
            profiles.binds.shortcuts.maceUseKey.keyCallback = function()
                if settings.quickMaceEnabled and not menuOpen and not utility.layoutEditing then
                    utility.quickMaceSelect("toggle")
                end
            end
            local input = profiles.lifecycle.connect(UserInputService.InputBegan, function(event, processed)
                if processed or not settings.quickMaceEnabled or menuOpen or utility.layoutEditing then return end
                if event.UserInputType ~= Enum.UserInputType.MouseButton1 or settings.quickMaceMode ~= "Practice click" then return end
                local ok, target = pcall(function()
                    if utility.mouseInputFree() then return nil end
                    local e, _, hit = M.Combat.getTargetedEntity_5(3)
                    if e and utility.isAttackTarget(e) and typeof(hit) == "Vector3"
                        and M.Combat.isInItemRange(M.Inventory.getSelectedItemInfo(), hit) then return e end
                end)
                if ok and target then utility.quickMaceSelect("equip") end
            end)
            local conn = profiles.lifecycle.connect(RunService.RenderStepped, function()
                utility.mobileMace.Visible = utility.layoutEditing or (utility.touchMode and settings.quickMaceEnabled and not menuOpen)
                if not settings.quickMaceEnabled and settings.elytraMacePrep ~= "On" then restoreSlot = nil end
                if restoreSlot and M.Inventory.getSelectedSlot_5() ~= restoreSlot.maceSlot then restoreSlot = nil end
                profiles.performance.text(utility.mobileMace,utility.keyCaption(restoreSlot and "BACK" or "MACE",settings.maceUseKey))
            end)
            profiles.lifecycle.onUnload(function() input:Disconnect(); conn:Disconnect(); restoreSlot = nil end)
        end
        initQuickMace()
    end)()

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
            if successful and mode == "combo" and settings.comboMace and utility.quickMaceSelect then
                local result = utility.quickMaceSelect("equip")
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
                    if settings.elytraMacePrep == "On" and utility.quickMaceSelect then
                        local result = utility.quickMaceSelect(t.equipArmor and "equip" or "return")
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

-- === VIEWMODEL COSMETICS (swing + skins + glint) ===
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
        local restoreCosmeticAppearance = function() end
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
        local token=utility.visualToken
        local function classify(value)
            if type(value)~="string" then return end
            local n=token(value)
            if n:find("sword",1,true) or n=="katana" then return "sword" end
            if n:find("mace",1,true) then return "mace" end
            if n:find("totem",1,true) then return "totem" end
            if n:find("goldenapple",1,true) or n=="gapple" or n=="egapple" then return "apple" end
            if n:find("enderpearl",1,true) or n=="pearl" then return "pearl" end
        end
        local function read(fn,...)
            if type(fn)=="function" then
                local ok,v=pcall(fn,...)
                if ok then return v end
            end
        end
        local function itemData(off)
            local stack
            if off then stack=read(M.Inventory.getOffhandStack_5)
            else stack=read(M.Inventory.getSelectedStack) end
            local id=type(stack)=="table" and (stack.itemId or stack.id)
            local info
            if not off then info=read(M.Inventory.getSelectedItemInfo) end
            if type(info)~="table" then info=id and M.Items and M.Items[id] end
            if type(info)~="table" then info={} end
            local kind=utility.cosmeticKind(info,id) or classify(id) or classify(info.kind)
                or classify(info.heldModel) or classify(info.name) or classify(info.displayName)
            return info,kind,id
        end
        local function shown(off)
            local getter=M.Viewmodel and M.Viewmodel.getShownItemModel
            local held
            if off then held=read(getter,"offhand")
            else held=read(getter) or read(getter,"main") end
            if typeof(held)=="Instance" then return held end
            if type(held)=="table" then return held.model or held.Model or held.itemModel or held.part end
        end
        local function itemModel(vm,off,other,info,kind,id)
            local function eligible(obj)
                if typeof(obj)~="Instance" or not obj.Parent or obj==other or utility.armSide(obj) then return false end
                if not (obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Folder") or obj:IsA("Tool")) then return false end
                if other and (obj:IsDescendantOf(other) or other:IsDescendantOf(obj)) then return false end
                if not obj:IsDescendantOf(vm) then return false end
                if obj.Name:sub(1,5)=="Lucid" or obj.Name=="CosmeticDetail" then return false end
                if not obj:IsA("BasePart") and not obj:FindFirstChildWhichIsA("BasePart",true) then return false end
                for _,p in ipairs(obj:GetDescendants()) do
                    if p:IsA("BasePart") and utility.armSide(p) then return false end
                end
                return true
            end
            local native=shown(off)
            if eligible(native) then return native end
            local best,score=nil,0
            local wanted=token(info.heldModel or "")
            local key=token(id or "")
            for _,obj in ipairs(vm:GetDescendants()) do
                local n=token(obj.Name)
                local hand=n:find("offhand",1,true) or n=="leftitem" or n=="lefthelditem"
                local right=n=="main" or n=="mainhand" or n=="rightitem" or n=="mainitem"
                local value=0
                if (off and hand) or (not off and right) then value=8
                elseif (not off and hand) or (off and right) then value=0
                elseif n~="" and (n==wanted or n==key) then value=7
                elseif kind and classify(n)==kind then value=6
                elseif not off and (n=="helditem" or n=="item" or n=="weapon" or n=="itemmodel") then value=5
                elseif not off and obj:IsA("Tool") then value=4 end
                if value>score and eligible(obj) then best,score=obj,value end
            end
            return best
        end
        local lookup={expires=0}
        local function resolve(vm)
            local info,kind,id=itemData(false)
            local offInfo,offKind,offId=itemData(true)
            local now=time()
            if now>=lookup.expires or lookup.vm~=vm or id~=lookup.id or kind~=lookup.kind or offId~=lookup.offId or offKind~=lookup.offKind
                or (lookup.main and not lookup.main:IsDescendantOf(vm)) or (lookup.off and not lookup.off:IsDescendantOf(vm)) then
                local main=itemModel(vm,false,nil,info,kind,id)
                local off=offKind and itemModel(vm,true,main,offInfo,offKind,offId) or nil
                lookup={vm=vm,id=id,kind=kind,offId=offId,offKind=offKind,main=main,off=off,expires=now+.16}
            end
            local main,off=lookup.main,lookup.off
            if not kind and main then kind=classify(main.Name) end
            return main,info,kind,off,offInfo,offKind
        end
        local function gatherParts(group)
            local result = {}
            if group:IsA("BasePart") then table.insert(result, group) end
            for _, child in ipairs(group:GetDescendants()) do
                if child:IsA("BasePart") then table.insert(result, child) end
            end
            return result
        end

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
            state.up, state.back, state.length = nil, nil, nil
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

        local function renderSkin(state, source, info, camera, color, speed, now, kind)
            local parts = source and gatherParts(source) or {}
            local hasSource=#parts>0
            local style, definition
            if kind == "mace" then style = settings.maceSkin; definition = maceDefinitions[style]
            elseif kind == "sword" then style = settings.swordSkin; definition = skinDefinitions[style]
            elseif kind == "totem" then style = settings.totemSkin; definition = totemDefinitions[style]
            elseif kind == "apple" then style = settings.appleSkin; definition = appleDefinitions[style]
            elseif kind == "pearl" then style = settings.pearlSkin; definition = pearlDefinitions[style] end
            if not definition then clearSkin(state); return false, source, parts end
            if not state.model or state.model.Parent~=camera or state.style ~= style or state.kind ~= kind or state.camera ~= camera or state.source ~= source then
                buildSkin(state, camera, style, source, definition, kind)
            end
            local cf,length
            if hasSource and settings.skinAnchor~="Camera" then
                cf,length=heldItemFrame(state,parts,camera)
                if cf then
                    local localPos=camera.CFrame:PointToObjectSpace(cf.Position)
                    if localPos.Z>=-.05 or localPos.Magnitude>15 or length<.12 then cf=nil end
                end
            end
            if not cf and settings.skinAnchor~="Model" then
                local side=state==skins.Main and 1 or -1
                local weapon=kind=="sword" or kind=="mace"
                local shift=settings[side==1 and "Main" or "Offhand"]
                cf=camera.CFrame*CFrame.new(side*.74+shift.x,-.44+shift.y,-1.56+shift.z)
                    *CFrame.Angles(math.rad(shift.pitch),math.rad(shift.yaw),math.rad(shift.roll-(weapon and 24*side or 0)))
                length=(weapon and 1.32 or .71)*shift.size
                state.fixed=true
            else state.fixed=false end
            if not cf then clearSkin(state);return false,source,parts end
            local pulse = color and (.08+.20*(.5+.5*math.sin(now*speed*3))) or 0
            local resize=not state.length or math.abs(length-state.length)>.0005
            if resize then state.length=length end
            for _,p in ipairs(state.pieces) do
                if resize then
                    p.part.Size=p.size*length
                    p.localFrame=CFrame.new(p.offset*length)*p.rotation
                end
                p.part.CFrame=cf*p.localFrame
                if color or state.hadColor then p.part.Color=color and p.baseColor:Lerp(color,pulse) or p.baseColor end
            end
            state.hadColor=color~=nil
            for _, part in ipairs(parts) do rememberProperty(part, "LocalTransparencyModifier", 1) end
            for _, child in ipairs(source and source:GetDescendants() or {}) do
                if child:IsA("SurfaceGui") then rememberProperty(child, "Enabled", false)
                elseif child:IsA("Decal") or child:IsA("Texture") then rememberProperty(child, "Transparency", 1) end
            end
            return true, state.model, parts
        end

        local function drawCosmetics(main,camera,info,kind,offModel,offInfo,offKind)
            local now=time()
            local color,speed=glintColor(now)
            local custom,target,parts=renderSkin(skins.Main,main,info,camera,color,speed,now,kind)
            local offCustom=renderSkin(skins.Offhand,offModel,offInfo,camera,color,speed,now,offKind)
            if vmPage.Visible and menuOpen then
                local text=custom and (kind.." / "..skins.Main.style..(skins.Main.fixed and " / camera" or " / model"))
                    or (kind and (kind.." / "..(main and "original" or "model missing")) or "Select an item")
                if offCustom then text=text.." + "..offKind end
                profiles.performance.text(vmStatus,text)
            end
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
            local mainActive = transformFor("Main")
            local offActive = transformFor("Offhand")
            if not mainActive and not offActive and settings.swordSkin=="Default" and settings.maceSkin=="Default"
                and settings.totemSkin=="Default" and settings.appleSkin=="Default" and settings.pearlSkin=="Default"
                and settings.glintColor=="Off" then
                if skins.Main.model or skins.Offhand.model or glint then clearCosmetics() end
                if vmPage.Visible and menuOpen then profiles.performance.text(vmStatus,"Choose a skin and hold the item") end
                return
            end
            local camera=workspace.CurrentCamera
            if not camera or read(M.Camera.getSpectatedPlayer) then clearCosmetics();return end
            local vm=utility.findVisualView()
            local rootModel=vm or Players.LocalPlayer.Character or camera
            local main,info,kind,offModel,offInfo,offKind=resolve(rootModel)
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
            if profiles.performance.paused("skins") then
                if skins.Main.model or skins.Offhand.model or glint then clearCosmetics() end
                return
            end
            drawCosmetics(main,camera,info,kind,offModel,offInfo,offKind)
        end

        profiles.lifecycle.bindRender(RESTORE_STEP, Enum.RenderPriority.Camera.Value - 2, function()
            if next(savedParts) or next(appearanceSaved) then restore() end
        end)
        profiles.lifecycle.bindRender(RENDER_STEP, Enum.RenderPriority.Last.Value + 1, function()
            local ok, err = pcall(render)
            if not ok then
                restore()
                clearCosmetics()
                vmStatus.Text = "Viewmodel error: see console"
                if not warned then warned = true; warn("[LUCID ViewModel]", err) end
            else warned = false end
        end)
        profiles.lifecycle.onUnload(function()
            profiles.lifecycle.unbindRender(RESTORE_STEP)
            profiles.lifecycle.unbindRender(RENDER_STEP)
            restore()
            clearCosmetics()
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
        Lagoon={0x66E6D7,0x71AEFF,0x12363F}, Iris={0xB499FF,0xF4A9F2,0x30214A},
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
        local surface=base:Lerp(text,.085)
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
        local removedOptions={"autoCombatRange","autoCombatMode","autoCombatReturnView","eatHP",
            "elytraTargetEnabled","elytraTargetRange","elytraRocketInterval","crystalObsidianSlot","crystalItemSlot","crystalBlastKey"}
        for _,key in ipairs(removedOptions) do data.options[key]=nil end
        data.actions.autoCombat=nil;data.actions.eat=nil
        if type(data.binds)=="table" then
            for _,name in ipairs({"Auto Combat","Auto Eat","Elytra Target","Crystal Aura","Crystal Blast"}) do data.binds[name]=nil end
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
            if (k ~= "Launcher" and k ~= "Elytra" and k ~= "Wind" and k ~= "Mace" and k ~= "Rocket" and k ~= "Air" and k ~= "Aim" and k ~= "Trigger") or type(v) ~= "table"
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
        profiles.binds.syncShortcuts()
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
        utility.refreshCosmeticBindings()
        utility.refreshFireworkBinding()
        utility.updateAspect()
        if not settings.quickMaceEnabled and utility.clearQuickMace then utility.clearQuickMace() end
        utility.quickMaceStatus.Text = settings.quickMaceEnabled and "Tap MACE / assigned key" or "Disabled"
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
        for _, key in ipairs({"Launcher", "Elytra", "Wind", "Mace", "Rocket", "Air", "Aim", "Trigger"}) do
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
                "practiceBounds", "aspectMode", "aspectWidth", "aspectHeight", "quickMaceEnabled", "quickMaceMode", "elytraMacePrep", "elytraUseKey", "fireworkUseKey", "fireworkItemId", "keyBindPosition", "keyBindSize", "comboEnabled", "comboMace", "comboDelay", "comboAngle", "pearlThrowEnabled", "menuUseKey", "maceUseKey", "airUseKey", "windUseKey"}) do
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
