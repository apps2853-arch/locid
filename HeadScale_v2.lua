-- HeadScale v2 | LocalScript | RightShift: menu, H: on/off, End: unload.
-- Width is in studs. This edits local geometry only.
local Settings = {
    Width = 5, Min = 1, Max = 30,
    Menu = Enum.KeyCode.RightShift, Toggle = Enum.KeyCode.H, Unload = Enum.KeyCode.End,
}
-- Dump_108419873026523.zip, SHA256 D4AA9686D5BC12E2E887104C8BB33065A1A7C2E7E402B035CEA3A55C680940AB
-- Shared.Places (IDs only), Shared.Hitbox, Shared.Teams, EnemyMarkers.mine and instances.txt.
-- The snapshot contains lobby geometry only. Match geometry is checked at runtime.
local Build = {
    Places = {[108419873026523]=true, [138616630774448]=true, [86419587696388]=true},
    Bodies = "Combatants", Proxies = "Proxies", Head = "Head", Box = "HitboxHead",
    Regular = Vector3.new(3.2, 3, 3.2), Ranked = Vector3.new(2.4, 2.3, 2.4),
    Owner = "HeadScale_108419873026523",
}
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Storage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
if not Run:IsClient() or not player then
    warn("[HeadScale] Run on the client")
    return
end
local host = player:WaitForChild("PlayerGui", 10)
if not host then warn("[HeadScale] PlayerGui not found") return end
local previous = player:FindFirstChild(Build.Owner)
if previous and previous:IsA("BindableEvent") then
    previous:Fire()
    if previous.Parent then Run.Heartbeat:Wait() end
end
if player:FindFirstChild(Build.Owner) then
    warn("[HeadScale] Previous instance still running")
    return
end

local function create(class, parent, props)
    local object = Instance.new(class)
    for k, v in props do object[k] = v end
    object.Parent = parent
    return object
end
local owner = create("BindableEvent", player, {Name=Build.Owner})
local links, saved = {}, {}
local stopped, enabled, dragging = false, true, nil
local width = Settings.Width
local function listen(signal, handler)
    table.insert(links, signal:Connect(handler))
end
local function close(a,b) return (a-b).Magnitude < 0.001 end
local function release(part)
    local record = saved[part]
    if record and close(part.Size,record.applied) then part.Size = record.base end
    saved[part] = nil
end
local function restore()
    for part in saved do release(part) end
end
local gui
local function stop()
    if stopped then return end
    stopped, dragging = true, nil
    for _, link in links do link:Disconnect() end
    restore()
    if gui then gui:Destroy() end
    owner:Destroy()
end
listen(owner.Event, stop)

-- A part can be replaced, resized by the game, or still have our previous width.
local function resize(part, isBox, keep)
    if not part or not part:IsA("BasePart") then return false end
    local record = saved[part]
    local current = part.Size
    if record and not close(current,record.applied) then
        saved[part], record = nil, nil
    end
    local base = record and record.base or current
    if isBox then
        if not part.CanQuery or not (close(base,Build.Regular) or close(base,Build.Ranked)) then
            return false
        end
    elseif not (base.X > 0.1 and base.Y > 0.1 and base.Z > 0.1 and base.Magnitude < 6) then
        return false
    end
    local target = base * (width / base.X)
    if not close(current,target) then
        saved[part] = {base=base, applied=target}
        part.Size = target
        if not close(part.Size,target) then return false end
    end
    keep[part] = true
    return true
end

local selfId = "P" .. player.UserId
local function mine(m)
    return m == player.Character or m:GetAttribute("UserId") == player.UserId
        or m:GetAttribute("CombatantId") == selfId
end
-- Same model-only cases as Shared.Teams.allies. No module load during startup.
local function allies(m,me,practice)
    local a,b = m:GetAttribute("DuelId"),me:GetAttribute("DuelId")
    if a ~= nil or b ~= nil then
        if a ~= b then return true end
        local side = m:GetAttribute("DuelSide")
        return side ~= nil and side == me:GetAttribute("DuelSide")
    end
    local team = m:GetAttribute("Team")
    if (team == "Red" or team == "Blue") and team == me:GetAttribute("Team") then return true end
    return practice and m:GetAttribute("IsBot") ~= true and m:GetAttribute("UserId") ~= nil
        and me:GetAttribute("IsBot") ~= true and me:GetAttribute("UserId") ~= nil
end
local function update()
    if not Build.Places[game.PlaceId] then
        restore()
        return "Неизвестный PlaceId", "PlaceId " .. tostring(game.PlaceId)
    end
    local camera = workspace.CurrentCamera
    local folders = {workspace:FindFirstChild(Build.Bodies), camera and camera:FindFirstChild(Build.Proxies)}
    local models, me = {}, nil
    for index=1,2 do
        local folder = folders[index]
        if not folder then continue end
        for _, m in folder:GetChildren() do
            if not m:IsA("Model") then continue end
            if mine(m) then
                if not me or m == player.Character then me = m end
            else
                table.insert(models,m)
            end
        end
    end
    if not folders[1] and not folders[2] then restore() return "Жду Combatants / Proxies" end
    if not me and player.Character and player.Character.Parent then me = player.Character end
    if not me then restore() return "Жду своего персонажа" end
    local match = Storage:FindFirstChild("MatchState")
    local practice = match and match:GetAttribute("LocalPractice") == true
    local keep = {}
    local heads, boxes, targets = 0,0,0
    for _, m in models do
        if m:GetAttribute("Alive") == false or allies(m,me,practice) then continue end
        local head,box = m:FindFirstChild(Build.Head),m:FindFirstChild(Build.Box)
        if not box and m:GetAttribute("Alive") ~= true then continue end
        targets += 1
        if resize(box,true,keep) then boxes += 1 end
        if resize(head,false,keep) then heads += 1 end
    end
    for part in saved do
        if not keep[part] then release(part) end
    end
    if targets == 0 then return "Жду противников" end
    return string.format("Головы %d   ·   Хитбоксы %d/%d", heads,boxes,targets)
end

local function setup()
    local rgb = Color3.fromRGB
    local mint, dark, ink = rgb(100,233,193), rgb(17,21,30), rgb(236,242,250)
    local muted, control = rgb(163,176,197), rgb(36,44,59)
    local function round(obj,r)
        create("UICorner",obj,{CornerRadius=UDim.new(0,r)})
        return obj
    end
    gui = create("ScreenGui",host,{
        Name="HeadScaleMenu", ResetOnSpawn=false, DisplayOrder=50,
        ZIndexBehavior=Enum.ZIndexBehavior.Sibling,
    })
    local panel = round(create("Frame",gui,{
        Name="Panel", BackgroundColor3=dark, BorderSizePixel=0, Active=true,
        AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-16,0.5,0),
        Size=UDim2.fromOffset(238,178),
    }),14)
    create("UIStroke",panel,{Color=rgb(61,74,93),Thickness=1})
    local function item(class,name,label,x,y,w,h,size,bg,fg)
        local object = create(class,panel,{
            Name=name, Text=label, TextColor3=fg or ink, Font=Enum.Font.GothamMedium,
            TextSize=size, BorderSizePixel=0, BackgroundTransparency=bg and 0 or 1,
            BackgroundColor3=bg or dark, Position=UDim2.fromOffset(x,y), Size=UDim2.fromOffset(w,h),
            TextXAlignment=class=="TextLabel" and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
        })
        if bg then round(object,8) end
        return object
    end
    item("TextLabel","Title","Голова",15,10,118,26,17)
    local toggle = item("TextButton","Toggle","ВКЛ",133,11,53,24,12,mint,dark)
    local hide = item("TextButton","Hide","×",194,10,29,26,21,control)
    hide.Modal = true
    item("TextLabel","Units","Ширина",15,49,82,28,14,nil,muted)
    local minus = item("TextButton","Minus","−",100,48,30,30,20,control)
    local field = item("TextBox","Width","",135,48,53,30,16,control,mint)
    field.ClearTextOnFocus = true
    local plus = item("TextButton","Plus","+",193,48,30,30,19,control)
    local slider = item("TextButton","Slider","",15,85,208,26,12)
    slider.AutoButtonColor = false
    local track = round(create("Frame",slider,{
        Name="Track", Position=UDim2.fromOffset(6,11), Size=UDim2.new(1,-12,0,4),
        BorderSizePixel=0, BackgroundColor3=control,
    }),2)
    local fill = round(create("Frame",track,{
        Name="Fill", BackgroundColor3=mint,BorderSizePixel=0,
    }),2)
    round(create("Frame",fill,{
        Name="Thumb", Size=UDim2.fromOffset(12,12), AnchorPoint=Vector2.new(0.5,0.5),
        Position=UDim2.fromScale(1,0.5),BorderSizePixel=0, BackgroundColor3=mint,
    }),6)
    local status = item("TextLabel","Status","",15,115,208,22,13,nil,ink)
    item("TextLabel","Hint","1–30 studs    ·    RShift  скрыть",15,141,208,24,12,nil,muted)
    local function paint()
        field.Text = tostring(width)
        toggle.Text = enabled and "ВКЛ" or "ВЫКЛ"
        toggle.BackgroundColor3 = enabled and mint or control
        toggle.TextColor3 = enabled and dark or muted
        fill.Size = UDim2.fromScale((width-Settings.Min)/(Settings.Max-Settings.Min),1)
    end
    local function refresh()
        if stopped then return end
        if not enabled then
            restore()
            status.Text = "Исходные размеры"
            return
        end
        local ok, message, detail = pcall(update)
        if not ok then
            enabled = false
            restore()
            warn("[HeadScale] " .. tostring(message))
            status.Text = "Ошибка · см. F9"
            paint()
        elseif status.Text ~= message then
            status.Text = message
            print("[HeadScale] " .. (detail or message))
        end
    end
    local function setWidth(n)
        if n and n == n and math.abs(n) < math.huge then
            width = math.clamp(math.floor(n+0.5),Settings.Min,Settings.Max)
        end
        paint()
        refresh()
    end
    local function setOpen(open)
        dragging = nil
        if not open and Input:GetFocusedTextBox()==field then field:ReleaseFocus() end
        hide.Modal = open
        gui.Enabled = open
    end
    local function switch()
        enabled = not enabled
        paint()
        refresh()
    end
    local function slide(x)
        if track.AbsoluteSize.X <= 0 then return end
        local t = math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
        local n = math.floor(Settings.Min+t*(Settings.Max-Settings.Min)+0.5)
        if n ~= width then setWidth(n) end
    end
    local touch, mouse = Enum.UserInputType.Touch, Enum.UserInputType.MouseButton1
    listen(slider.InputBegan,function(key)
        if key.UserInputType == touch or key.UserInputType == mouse then
            dragging = key
            slide(key.Position.X)
        end
    end)
    listen(Input.InputChanged,function(key)
        if not dragging then return end
        if key==dragging or (dragging.UserInputType==mouse and key.UserInputType==Enum.UserInputType.MouseMovement) then
            slide(key.Position.X)
        end
    end)
    listen(Input.InputEnded,function(key)
        if dragging and (key==dragging or (dragging.UserInputType==mouse and key.UserInputType==mouse)) then
            dragging = nil
        end
    end)
    listen(Input.WindowFocusReleased,function() dragging=nil end)
    listen(field.FocusLost,function()
        local value = string.match(field.Text,"^%s*(%d+)%s*$")
        setWidth(tonumber(value or ""))
    end)
    listen(minus.Activated,function() setWidth(width-1) end)
    listen(plus.Activated,function() setWidth(width+1) end)
    listen(toggle.Activated,switch)
    listen(hide.Activated,function() setOpen(false) end)
    listen(Input.InputBegan,function(key,processed)
        local typing = Input:GetFocusedTextBox()
        if key.KeyCode == Settings.Menu and (not typing or typing == field) then
            setOpen(not gui.Enabled)
        elseif not typing and not processed then
            if key.KeyCode == Settings.Toggle then switch()
            elseif key.KeyCode == Settings.Unload then stop() end
        end
    end)
    local elapsed = 0
    listen(Run.Heartbeat,function(dt)
        elapsed += dt
        if elapsed < 0.15 then return end
        elapsed = 0
        if not player.Parent or owner.Parent~=player or gui.Parent~=host or host.Parent~=player then
            stop()
        elseif enabled then
            refresh()
        end
    end)
    if typeof(script)=="Instance" and script:IsA("LocalScript") then
        listen(script.Destroying,stop)
    end
    paint()
    refresh()
end
local ok, failure = pcall(setup)
if not ok then
    stop()
    warn("[HeadScale] UI: " .. tostring(failure))
end
