-- LUCID Visual Studio | all 14 modules in one LocalScript
-- Install in StarterPlayer > StarterPlayerScripts; press LUCID to open.
-- World Particles is deliberately separate.
-- Optional game data (confirmed by your own controllers):
-- ReplicatedStorage.LucidVisualDamage RemoteEvent: FireClient(player, amount, worldPosition, critical)
-- ReplicatedStorage.LucidVisualTotem RemoteEvent: FireClient(player)
-- Local alternatives: same-named BindableEvents in PlayerGui (Fire, no player argument).
-- Player.LucidTotemSerial: increment after a confirmed totem activation.
-- Player or PlayerGui.LucidTarget (ObjectValue): selected Player/Model/Humanoid. View mode uses raycast.
-- Player or Character.LucidEffects: children with name, ExpiresAt (workspace:GetServerTimeNow()+duration), Level.
-- Tool/Accessory/Model/BasePart.LucidEnchanted=true: mark an actual equipped item.
-- ScreenGui.LucidStyleable=true: opt in to theme and font changes in "Мои GUI".
-- Preview buttons demonstrate effects when game data has not been connected.
-- Standard Roblox APIs only. No server logic or changes to combat.
local RunService=game:GetService("RunService")
local GUI=game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local jobs={}
local sharedRender={}
local connection
function sharedRender:Connect(fn)
    local key={}
    jobs[key]=fn
    if not connection then
        connection=RunService.RenderStepped:Connect(function(dt)
            for _,callback in pairs(jobs) do
                local ok,err=pcall(callback,dt)
                if not ok then warn("[LUCID visual update]",err) end
            end
        end)
    end
    return {Disconnect=function()
        jobs[key]=nil
        if not next(jobs) and connection then connection:Disconnect();connection=nil end
    end}
end
local modules={}
modules["Crosshair"]=function()
-- LUCID Visual Studio / Custom Crosshair
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="Crosshair"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Custom Crosshair",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Custom Crosshair",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("shape","Форма",{"Cross","Circle","Diamond","Dot","Corners"},"Cross",{"Крест","Круг","Ромб","Точка","Уголки"})
option("size","Размер",{7,11,15,21,29},15)
option("gap","Разрыв",{0,3,5,8,12},5)
option("thick","Толщина",{1,2,3,4},2)
option("dynamic","Движение",{false,true},true,{"Статично","Динамика"})
local center=make("Frame",hud,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=U(0,0),BackgroundTransparency=1})
local lines={}
for i=1,8 do lines[i]=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0}) end
local ring=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1})
round(ring,100);local stroke=make("UIStroke",ring,{Thickness=2,Color=accent()})
local dot=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),Size=U(3,3),BorderSizePixel=0});round(dot,10)
local spread=0
local function draw()
    for _,o in ipairs(lines) do o.Visible=false;o.BackgroundColor3=accent() end
    local l,g,t=opt.size,opt.gap+spread,opt.thick
    ring.Visible=opt.shape=="Circle";ring.Size=U(2*(l+g),2*(l+g));stroke.Color=accent();stroke.Thickness=t
    dot.BackgroundColor3=accent();dot.Size=U(t+2,t+2);dot.Visible=opt.shape~="Corners"
    if opt.shape=="Cross" or opt.shape=="Diamond" then
        for i=1,4 do
            local a=(i-1)*math.pi/2+(opt.shape=="Diamond" and math.pi/4 or 0)
            local o=lines[i];o.Visible=true;o.Size=U(l,t);o.Rotation=math.deg(a)
            o.Position=U(math.cos(a)*(g+l/2),math.sin(a)*(g+l/2))
        end
    elseif opt.shape=="Corners" then
        for i=1,4 do
            local x=i%2==0 and 1 or -1;local y=i>2 and 1 or -1
            local a,b=lines[i*2-1],lines[i*2]
            a.Visible=true;b.Visible=true;a.Rotation=0;b.Rotation=0
            a.Size=U(l,t);b.Size=U(t,l)
            a.Position=U(x*(g+l/2),y*(g+l));b.Position=U(x*(g+l),y*(g+l/2))
        end
    end
end
onChange=function()if not opt.dynamic then spread=0 end;draw()end
onTick=function(dt)
    if not opt.dynamic then return end
    local r=root();local speed=r and r.AssemblyLinearVelocity.Magnitude or 0
    local next=spread+(math.min(speed*.25,9)-spread)*math.min(dt*12,1)
    if math.abs(next-spread)>.04 then spread=next;draw() end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["ChinaHat"]=function()
-- LUCID Visual Studio / China Hat
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="ChinaHat"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"China Hat",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"China Hat",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Форма",{"Cone","Halo","Crown"},"Cone",{"Конус","Нимб","Корона"})
option("radius","Размер",{1.65,2.1,2.6,3.1},2.1)
option("speed","Вращение",{0,.5,1,2},1)
local folder,parts,t=nil,{},0
local function clear()if folder then folder:Destroy();folder=nil end;table.clear(parts)end
onStop=clear
onChange=function()clear()end
onTick=function(dt)
    local c=char();local head=c and c:FindFirstChild("Head")
    if not head then clear();return end
    local camera=workspace.CurrentCamera
    if not camera or (camera.CFrame.Position-head.Position).Magnitude<2 then clear();return end
    local n=Input.TouchEnabled and 18 or 28
    if not folder then
        folder=make("Folder",workspace,{Name="LucidHat"})
        for i=1,n do parts[i]=localPart(folder,V(.06,.06,1),accent()) end
        for i=1,n do parts[n+i]=localPart(folder,V(.06,.06,1),accent():Lerp(white,.45)) end
    end
    t+=dt*opt.speed
    local center=head.Position+V(0,head.Size.Y/2+.2,0)
    local frames={}
    local function segment(p,a,b)
        local d=b-a;p.Size=V(.055,.055,math.max(.05,d.Magnitude));frames[#frames+1]=CFrame.lookAt((a+b)/2,b)
    end
    local points={}
    for i=1,n do
        local a=t+i*2*math.pi/n
        local h=opt.style=="Crown" and (i%2==0 and .48 or .07) or .06
        points[i]=center+V(math.cos(a)*opt.radius,h,math.sin(a)*opt.radius)
    end
    for i=1,n do segment(parts[i],points[i],points[i%n+1]) end
    for i=1,n do
        local b=opt.style=="Cone" and center+V(0,.95,0) or center+(points[i]-center)*1.03+V(0,.16,0)
        segment(parts[n+i],points[i],b)
    end
    workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["Wings"]=function()
-- LUCID Visual Studio / Wings
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="Wings"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Wings",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Wings",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Angel","Crystal","Solar"},"Angel",{"Ангел","Кристалл","Солнечные"})
option("size","Размах",{.75,1,1.35,1.65},1)
option("speed","Анимация",{.5,1,1.8},1)
local folder,parts,t=nil,{},0
local function clear()if folder then folder:Destroy();folder=nil end;table.clear(parts)end
onChange=clear;onStop=clear
onTick=function(dt)
    local c=char();local torso=c and (c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso"))
    local camera=workspace.CurrentCamera
    if not torso or not camera or (camera.CFrame.Position-torso.Position).Magnitude<2 then clear();return end
    local n=Input.TouchEnabled and 7 or 11
    if not folder then
        folder=make("Folder",workspace,{Name="LucidWings"})
        for i=1,n*2 do
            local shade=accent():Lerp(white,((i-1)%n)/(n-1)*.7)
            local p=localPart(folder,V(.1,.1,.1),shade)
            local mesh=make("SpecialMesh",p,{MeshType=opt.style=="Angel" and Enum.MeshType.Sphere or Enum.MeshType.Brick})
            local k=(i-1)%n/(n-1)
            mesh.Scale=V(.32+k*.14,2.65-k*.98,.13)*opt.size
            parts[i]=p
        end
    end
    t+=dt*opt.speed
    local frames={}
    for i=1,n*2 do
        local side=i<=n and -1 or 1
        local k=(i-1)%n/(n-1)
        local swing=.28*math.sin(t*3.2)+.19
        local base=torso.CFrame*CFrame.new(side*.55,.3,.68)*CFrame.Angles(0,side*swing,side*.12)
        local spread=opt.style=="Solar" and .72 or 1
        frames[i]=base*CFrame.new(side*(.44+k*2.5)*opt.size*spread,(.92-k*.9+math.sin(k*3)*.28)*opt.size,.14+k*.17)
            *CFrame.Angles(.14+k*.24,0,side*(-.83+k*.56))
    end
    workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["DamageIndicators"]=function()
-- LUCID Visual Studio / Damage Indicators
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="DamageIndicators"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Damage Indicators",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Damage Indicators",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Number","Critical","Compact"},"Critical",{"Число","Крит","Компакт"})
option("life","Время",{.6,1,1.4},1)
option("size","Текст",{18,24,30},24)
local records={}
local function clear()for _,r in ipairs(records)do r.gui:Destroy();r.anchor:Destroy()end;table.clear(records)end
local function emit(amount,pos,critical)
    if not opt.enabled or type(amount)~="number" or amount<=0 or amount~=amount or amount>1e6 or typeof(pos)~="Vector3" then return end
    local cam=workspace.CurrentCamera
    if not cam or (pos-cam.CFrame.Position).Magnitude>120 then return end
    if #records>=24 then local r=table.remove(records,1);r.gui:Destroy();r.anchor:Destroy()end
    local a=localPart(workspace,V(.05,.05,.05),accent());a.Transparency=1;a.Position=pos
    local g=make("BillboardGui",pg,{Adornee=a,Size=U(130,54),AlwaysOnTop=false,MaxDistance=120,StudsOffset=V(0,.2,0)})
    local prefix=opt.style=="Compact" and "" or "−"
    local txt=label(g,prefix..string.format("%.1f",amount):gsub("%.0$",""),opt.size,U(0,0),UDim2.fromScale(1,1))
    txt.TextColor3=critical and opt.style=="Critical" and C(255,201,95) or accent()
    txt.TextStrokeTransparency=.3;txt.Font=Enum.Font.GothamBold
    records[#records+1]={gui=g,anchor=a,txt=txt,age=0,life=opt.life}
end
hookData("LucidVisualDamage",emit)
action("Предпросмотр",function()local r=root();if r then emit(7.5,r.Position+V(0,3,0),true)end end)
onChange=function()if not opt.enabled then clear()end end;onStop=clear
onTick=function(dt)
    for i=#records,1,-1 do
        local r=records[i];r.age+=dt
        if r.age>=r.life then r.gui:Destroy();r.anchor:Destroy();table.remove(records,i)
        else local u=r.age/r.life;r.gui.StudsOffset=V(.25*math.sin(u*3),.2+2.2*(1-(1-u)^2),0);r.txt.TextTransparency=u^3;r.txt.TextStrokeTransparency=.3+.7*u end
    end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["Footprints"]=function()
-- LUCID Visual Studio / Footprints
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="Footprints"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Footprints",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Footprints",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Вид",{"Sole","Rune","Spark"},"Sole",{"След","Руна","Искра"})
option("life","Время",{.8,1.6,2.5,4},2.5)
option("size","Размер",{.65,1,1.3},1)
local folder,records,last,side,acc=nil,{},nil,1,0
local function clear()if folder then folder:Destroy();folder=nil end;table.clear(records);last=nil end
onChange=clear;onStop=clear
onTick=function(dt)
    acc+=dt;if acc<.05 then return end
    local elapsed=acc;acc=0
    for i=#records,1,-1 do
        local r=records[i];r.age+=elapsed
        if r.age>=opt.life then r.part:Destroy();table.remove(records,i)
        else r.part.Transparency=.22+.78*(r.age/opt.life)^2;if r.rune then r.rune.TextTransparency=(r.age/opt.life)^2 end end
    end
    local r=root();if not r then last=nil;return end
    local pos=r.Position
    if not last or (pos-last).Magnitude>20 then last=pos;return end
    if (pos-last).Magnitude<1.45 or r.AssemblyLinearVelocity.Magnitude<2 then return end
    last=pos
    local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={char(),folder or screen}
    local hit=workspace:Raycast(pos+r.CFrame.RightVector*(side*.48),V(0,-5,0),params)
    if not hit or hit.Normal.Y<.65 then return end
    side=-side
    if not folder then folder=make("Folder",workspace,{Name="LucidFootprints"}) end
    if #records>=40 then records[1].part:Destroy();table.remove(records,1) end
    local p=localPart(folder,V(.37,.025,.72)*opt.size,accent())
    if opt.style~="Sole" then p.Shape=Enum.PartType.Cylinder;p.Size=V(.025,.82,.82)*opt.size end
    local cf=CFrame.new(hit.Position+V(0,.025,0))*r.CFrame.Rotation
    p.CFrame=opt.style=="Sole" and cf or cf*CFrame.Angles(0,0,math.pi/2)
    if opt.style=="Spark" then p.Size*=.4 end
    local rune
    if opt.style=="Rune" then
        local surface=make("SurfaceGui",p,{Face=Enum.NormalId.Right,CanvasSize=Vector2.new(96,96),LightInfluence=0,AlwaysOnTop=false})
        rune=label(surface,"✧",74,U(0,0),UDim2.fromScale(1,1))
        rune.TextColor3=white;rune.TextStrokeTransparency=.45
    end
    records[#records+1]={part=p,age=0,rune=rune}
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["HandGlow"]=function()
-- LUCID Visual Studio / Hand Glow
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="HandGlow"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Hand Glow",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Hand Glow",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Mist","Sparks","Pulse"},"Mist",{"Мягкий","Искры","Пульс"})
option("power","Яркость",{.5,1,1.6},1)
local objects,host,elapsed={},nil,0
local function clear()for _,o in ipairs(objects)do o:Destroy()end;table.clear(objects);host=nil end
onStop=clear;onChange=clear
onTick=function(dt)
    elapsed+=dt;if elapsed<.12 then return end;elapsed=0
    local c=char()
    local tool=c and c:FindFirstChildOfClass("Tool")
    local hand=tool and tool:FindFirstChild("Handle") or c and (c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm"))
    if hand and not hand:IsA("BasePart") then hand=nil end
    if hand~=host then
        clear();host=hand
        if hand then
            local a=make("Attachment",hand,{Name="LucidHandGlow"});objects[#objects+1]=a
            local light=make("PointLight",a,{Color=accent(),Brightness=.65*opt.power,Range=5,Shadows=false})
            local e=make("ParticleEmitter",a,{Color=ColorSequence.new(accent(),white),Rate=opt.style=="Sparks" and 18 or 9,
                Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.11),NumberSequenceKeypoint.new(1,0)}),
                Speed=NumberRange.new(.25,1.25),Lifetime=NumberRange.new(.3,.7),SpreadAngle=Vector2.new(180,180),
                LightEmission=.8,LightInfluence=0,Transparency=NumberSequence.new(.15,1)})
            objects.light=light
        end
    end
    if objects.light and opt.style=="Pulse" then objects.light.Brightness=opt.power*(.6+.4*math.sin(os.clock()*5)) end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["EnchantGlint"]=function()
-- LUCID Visual Studio / Enchant Glint
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="EnchantGlint"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Enchant Glint",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Enchant Glint",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Rune","Prism","Pulse"},"Prism",{"Руны","Призма","Пульс"})
option("strength","Яркость",{.25,.5,.8},.5)
option("scope","Предметы",{"Marked","Tools"},"Marked",{"Зачарованные","В руке"})
local map,t,scan={},0,0
local function clear()for _,h in pairs(map)do h:Destroy()end;table.clear(map)end
onStop=clear;onChange=clear
onTick=function(dt)
    t+=dt;scan+=dt
    if scan>=.3 then
        scan=0
        local c=char();local desired={}
        if c then
            for _,o in ipairs(c:GetChildren()) do
                if (o:IsA("Tool") or o:IsA("Accessory") or o:IsA("Model") or o:IsA("BasePart")) and
                    (o:GetAttribute("LucidEnchanted")==true or opt.scope=="Tools" and o:IsA("Tool")) then
                    local a=(o:IsA("Tool") or o:IsA("Accessory")) and o:FindFirstChild("Handle") or o
                    if a and (a:IsA("BasePart") or a:IsA("Model") or a:IsA("Accessory")) then desired[a]=true end
                end
            end
        end
        for o,h in pairs(map)do if not desired[o] then h:Destroy();map[o]=nil end end
        local n=0
        for o in pairs(desired)do
            n+=1;if n>16 then break end
            if not map[o] then map[o]=make("Highlight",o,{Adornee=o,DepthMode=Enum.HighlightDepthMode.Occluded,OutlineTransparency=.7}) end
        end
    end
    for _,h in pairs(map)do
        local tint=opt.style=="Prism" and Color3.fromHSV(t*.12%1,.55,1) or accent()
        h.FillColor=tint;h.OutlineColor=tint:Lerp(white,.55)
        h.FillTransparency=1-opt.strength*(.34+.15*math.sin(t*(opt.style=="Pulse" and 7 or 2)))
        h.OutlineTransparency=opt.style=="Rune" and .28 or .66
    end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["CustomTotem"]=function()
-- LUCID Visual Studio / Custom Totem
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="CustomTotem"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Custom Totem",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Custom Totem",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Bloom","Orbit","Burst"},"Bloom",{"Цветение","Орбита","Вспышка"})
option("duration","Время",{.8,1.3,2},1.3)
local icon=make("Frame",hud,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.45),Size=U(88,88),BackgroundTransparency=1,Visible=false})
local gem=make("Frame",icon,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=U(47,47),Rotation=45,BorderSizePixel=0});round(gem,8)
local gemStroke=make("UIStroke",gem,{Color=white,Thickness=2})
local caption=label(icon,"TOTEM",14,UDim2.new(.5,-75,1,12),U(150,25));caption.Font=Enum.Font.GothamBold
local dots={}
for i=1,18 do
    local p=make("Frame",icon,{AnchorPoint=Vector2.new(.5,.5),Size=U(6,6),BorderSizePixel=0});round(p,4);dots[i]=p
end
local age=math.huge
local function play()if opt.enabled then age=0;icon.Visible=true end end
hookData("LucidVisualTotem",play)
action("Предпросмотр",play)
connect(player:GetAttributeChangedSignal("LucidTotemSerial"),play)
onChange=function()if not opt.enabled then icon.Visible=false;age=math.huge end end
onTick=function(dt)
    if not icon.Visible then return end
    age+=dt;local u=age/opt.duration
    if u>=1 then icon.Visible=false;return end
    local fade=math.min(1,u*12,(1-u)*5)
    gem.BackgroundColor3=accent();gem.BackgroundTransparency=1-fade*.85;gem.Rotation=45+math.sin(u*6)*12
    gem.Size=U(48+18*math.sin(u*math.pi),48+18*math.sin(u*math.pi));gemStroke.Transparency=1-fade;caption.TextTransparency=1-fade
    for i,p in ipairs(dots)do
        local a=i*math.pi*2/#dots+(opt.style=="Orbit" and u*5 or u*.6)
        local radius=opt.style=="Orbit" and 65+22*math.sin(u*math.pi) or 20+u*(opt.style=="Burst" and 142 or 102)
        p.Position=UDim2.new(.5,math.cos(a)*radius,.5,math.sin(a)*radius)
        p.BackgroundColor3=accent():Lerp(white,(i%3)*.3);p.BackgroundTransparency=1-fade*(1-u*.35)
    end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["TargetHUD"]=function()
-- LUCID Visual Studio / Target HUD
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="TargetHUD"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Target HUD",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Target HUD",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Стиль",{"Glass","Bar","Portrait"},"Portrait",{"Стекло","Полоса","Портрет"})
option("source","Цель",{"Game","View"},"Game",{"Игра","Под прицелом"})
option("scale","Размер",{.8,1,1.2},1)
local card=make("Frame",hud,{Position=UDim2.new(0,16,.65,0),Size=U(238,76),BackgroundColor3=C(22,24,36),BackgroundTransparency=.13,BorderSizePixel=0,Visible=false})
round(card,12);local us=make("UIScale",card,{Scale=1})
local avatar=make("ImageLabel",card,{Position=U(9,10),Size=U(53,53),BackgroundColor3=C(46,47,62),Image=""});round(avatar,10)
local title=label(card,"",14,U(69,6),U(158,24));title.TextXAlignment=Enum.TextXAlignment.Left
local hp=label(card,"",12,U(69,29),U(158,19));hp.TextXAlignment=Enum.TextXAlignment.Left
local bar=make("Frame",card,{Position=U(69,54),Size=U(157,8),BackgroundColor3=C(52,54,68),BorderSizePixel=0});round(bar,5)
local fill=make("Frame",bar,{Size=UDim2.fromScale(1,1),BackgroundColor3=accent(),BorderSizePixel=0});round(fill,5)
local scan,fraction,goal,prev,id=0,1,1,nil,nil
local preview=0
action("Предпросмотр",function()preview=3 end)
local function resolve()
    local v=player:FindFirstChild("LucidTarget")
    if not v then v=pg:FindFirstChild("LucidTarget")end
    local model
    if opt.source=="Game" and v and v:IsA("ObjectValue") then
        local o=v.Value
        if o then model=o:IsA("Player") and o.Character or o:IsA("Humanoid") and o.Parent or o:IsA("Model") and o end
    elseif opt.source=="View" and workspace.CurrentCamera then
        local camera=workspace.CurrentCamera
        local p=RaycastParams.new();p.FilterType=Enum.RaycastFilterType.Exclude;p.FilterDescendantsInstances={char()}
        local hit=workspace:Raycast(camera.CFrame.Position,camera.CFrame.LookVector*45,p)
        model=hit and hit.Instance:FindFirstAncestorOfClass("Model")
    end
    if model==char() then return end
    return humanoid(model),model
end
onChange=function()us.Scale=opt.scale;fill.BackgroundColor3=accent();avatar.Visible=opt.style=="Portrait";local x=avatar.Visible and 69 or 12;title.Position=U(x,6);hp.Position=U(x,29);bar.Position=U(x,54);title.Size=U(226-x,24);hp.Size=U(226-x,19);bar.Size=U(226-x,8);card.BackgroundTransparency=opt.style=="Glass" and .3 or .12;if not opt.enabled then card.Visible=false end end
onTick=function(dt)
    preview=math.max(0,preview-dt);scan+=dt
    if scan>=.12 then
        scan=0;local h,c=resolve()
        if preview>0 then
            title.Text="Тренировочная цель";hp.Text="14 / 20 HP";goal=.7;card.Visible=true;avatar.Image="";prev=nil
        elseif h and h.Health>0 then
            card.Visible=true;goal=math.clamp(h.Health/math.max(1,h.MaxHealth),0,1)
            local p=Players:GetPlayerFromCharacter(c)
            title.Text=p and p.DisplayName or c.Name;hp.Text=string.format("%d / %d HP",math.ceil(h.Health),math.ceil(h.MaxHealth))
            if prev~=c then
                prev=c;fraction=goal;avatar.Image=p and ("rbxthumb://type=AvatarHeadShot&id="..p.UserId.."&w=150&h=150") or ""
            end
        else card.Visible=false;prev=nil end
    end
    if card.Visible then fraction+=(goal-fraction)*math.min(dt*10,1);fill.Size=UDim2.fromScale(fraction,1)end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["Keystrokes"]=function()
-- LUCID Visual Studio / Keystrokes
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="Keystrokes"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Keystrokes",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Keystrokes",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("layout","Вид",{"Full","Compact"},"Full",{"Полный","Компакт"})
option("size","Размер",{.75,1,1.25},1)
local card=make("Frame",hud,{AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-15,1,-92),Size=U(139,112),BackgroundColor3=C(22,24,36),BackgroundTransparency=.2,BorderSizePixel=0})
round(card,12);local us=make("UIScale",card,{Scale=1})
local keys={}
for i,k in ipairs({"W","A","S","D"})do
    local x=i==1 and 48 or 7+(i-2)*41;local y=i==1 and 6 or 47
    keys[k]=button(card,k,U(x,y),U(38,38));keys[k].Active=false
end
local cps=label(card,"0 CPS",13,U(7,86),U(125,22))
local taps,lastScan={},0
connect(Input.InputBegan,function(i,processed)
    if not opt.enabled or processed then return end
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        if #taps<100 then taps[#taps+1]=os.clock()end
    end
end)
onChange=function()us.Scale=opt.size;card.Size=U(139,opt.layout=="Full" and 112 or 34);cps.Position=U(7,opt.layout=="Full" and 86 or 6);for _,b in pairs(keys)do b.Visible=opt.layout=="Full" end;table.clear(taps)end
onTick=function(dt)
    lastScan+=dt;if lastScan<.05 then return end;lastScan=0
    local now=os.clock();while taps[1] and now-taps[1]>1 do table.remove(taps,1)end
    cps.Text=#taps..(Input.TouchEnabled and " кас./с" or " CPS")
    local h=humanoid(char());local camera=workspace.CurrentCamera
    local dir=h and h.MoveDirection or V(0,0,0)
    local forward=camera and dir:Dot(camera.CFrame.LookVector) or 0
    local right=camera and dir:Dot(camera.CFrame.RightVector) or 0
    local mobileState={W=forward>.25,S=forward<-.25,A=right<-.25,D=right>.25}
    for k,b in pairs(keys)do
        local pressed=Input:IsKeyDown(Enum.KeyCode[k]) or (Input.TouchEnabled and mobileState[k])
        b.BackgroundColor3=pressed and accent():Lerp(C(22,24,36),.25) or C(43,46,60)
    end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["PotionHUD"]=function()
-- LUCID Visual Studio / Potion HUD
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="PotionHUD"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Potion HUD",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Potion HUD",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Вид",{"Cards","Compact"},"Cards",{"Карточки","Строки"})
option("size","Размер",{.75,1,1.2},1)
local box=make("Frame",hud,{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-15,0,140),Size=U(178,270),BackgroundTransparency=1})
local us=make("UIScale",box,{Scale=1})
make("UIListLayout",box,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
local rows,elapsed,preview={},0,0
local function clear()for _,r in pairs(rows)do r.frame:Destroy()end;table.clear(rows)end
onStop=clear
action("Предпросмотр",function()preview=8 end)
onChange=function()us.Scale=opt.size;clear()end
onTick=function(dt)
    elapsed+=dt;preview=math.max(0,preview-dt);if elapsed<.2 then return end;elapsed=0
    local items={}
    local folder=player:FindFirstChild("LucidEffects") or (char() and char():FindFirstChild("LucidEffects"))
    local now=workspace:GetServerTimeNow()
    if folder then for _,o in ipairs(folder:GetChildren())do
        local at=o:GetAttribute("ExpiresAt")
        if type(at)=="number" and at>now then items[#items+1]={o.Name,at-now,o:GetAttribute("Level")}end
    end end
    if preview>0 then items={{"Скорость",preview,2},{"Регенерация",preview+4,1}}end
    table.sort(items,function(a,b)return a[2]<b[2]end)
    local seen={}
    for i=1,math.min(8,#items)do
        local item=items[i];local key=item[1];seen[key]=true
        local r=rows[key]
        if not r then
            local f=make("Frame",box,{Size=U(178,opt.style=="Cards" and 33 or 24),BackgroundColor3=C(22,24,36),BackgroundTransparency=.15,BorderSizePixel=0})
            round(f,7);local a=label(f,"",12,U(8,0),U(110,24));a.TextXAlignment=Enum.TextXAlignment.Left
            local b=label(f,"",12,U(118,0),U(53,24));b.TextColor3=accent()
            r={frame=f,a=a,b=b};rows[key]=r
        end
        r.frame.LayoutOrder=i;r.a.Text=key..(type(item[3])=="number" and " "..item[3] or "")
        local sec=math.ceil(item[2]);r.b.Text=string.format("%d:%02d",math.floor(sec/60),sec%60)
    end
    for k,r in pairs(rows)do if not seen[k] then r.frame:Destroy();rows[k]=nil end end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["DynamicIsland"]=function()
-- LUCID Visual Studio / Dynamic Island
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="DynamicIsland"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Dynamic Island",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Dynamic Island",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Форма",{"Capsule","Glass","Minimal"},"Capsule",{"Капсула","Стекло","Минимал"})
option("metric","Данные",{"Both","FPS","Ping"},"Both",{"FPS + пинг","FPS","Пинг"})
option("clock","Часы",{true,false},true,{"Да","Нет"})
local island=button(hud,"",UDim2.new(.5,0,0,12),U(246,38));island.AnchorPoint=Vector2.new(.5,0)
local inner=label(island,"",13,U(8,0),UDim2.new(1,-16,1,0))
local expanding=false;local elapsed,frames,fps=0,0,0
connect(island.Activated,function()expanding=not expanding end)
onChange=function()
    island.BackgroundColor3=opt.style=="Glass" and accent():Lerp(C(18,20,28),.8) or C(18,20,28)
    island.BackgroundTransparency=opt.style=="Minimal" and .6 or .04
end
onTick=function(dt,rawDt)
    frames+=1;elapsed+=rawDt or dt
    if elapsed>=.5 then
        fps=math.round(frames/elapsed);frames=0;elapsed=0
        local ping=0;local ok,p=pcall(function()return player:GetNetworkPing()*2000 end);if ok then ping=math.round(p) end
        local values={}
        if opt.metric~="Ping" then values[#values+1]=fps.." FPS" end
        if opt.metric~="FPS" then values[#values+1]=ok and ping.." ms" or "— ms"end
        if opt.clock then values[#values+1]=os.date("%H:%M")end
        inner.Text="LUCID  ·  "..table.concat(values,"  ·  ")..(expanding and "\n"..player.DisplayName or "")
        inner.TextColor3=accent():Lerp(white,.6);inner.TextWrapped=expanding
        island.Size=U(math.clamp(30+#inner.Text*5.5,164,300),expanding and 58 or 38)
    end
end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["GUIStyles"]=function()
-- LUCID Visual Studio / GUI Styles
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="GUIStyles"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"GUI Styles",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"GUI Styles",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("style","Тема",{"Obsidian","Aurora","Paper","Mist","Retro"},"Aurora",{"Обсидиан","Аврора","Светлая","Дымка","Ретро"})
option("opacity","Прозрачность",{0,.12,.25,.4},.12)
option("scope","Область",{"Lucid","Tagged"},"Lucid",{"LUCID","Мои GUI"})
local themes={
    Obsidian={C(10,11,17),C(31,32,43),C(225,229,240)},
    Aurora={C(22,20,43),C(43,38,70),C(243,236,255)},
    Paper={C(226,230,239),C(197,205,222),C(26,33,47)},
    Mist={C(26,43,55),C(41,64,76),C(223,251,255)},
    Retro={C(36,30,22),C(70,50,30),C(255,226,169)}
}
local saved={}
local function write(o,k,v)
    local rec=saved[o] or {};saved[o]=rec
    local old=rec[k]
    if not old or o[k]~=old[2] then rec[k]={o[k],v} else old[2]=v end
    o[k]=v
end
local function restore()
    for o,rec in pairs(saved)do
        if o.Parent then for k,p in pairs(rec)do if o[k]==p[2] then o[k]=p[1]end end end
    end
    table.clear(saved)
end
local function apply()
    restore();if not opt.enabled then return end
    local theme=themes[opt.style]
    for _,s in ipairs(pg:GetChildren())do
        if s:IsA("ScreenGui") and (s:GetAttribute("LucidVisualUI") or opt.scope=="Tagged" and s:GetAttribute("LucidStyleable")) then
            for _,o in ipairs(s:GetDescendants())do
                if o:IsA("Frame") or o:IsA("ScrollingFrame") or o:IsA("TextButton") then
                    if o.BackgroundTransparency<.65 then
                        write(o,"BackgroundColor3",o:IsA("TextButton") and theme[2]:Lerp(accent(),.1) or theme[1])
                        write(o,"BackgroundTransparency",opt.opacity)
                    end
                end
                if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then write(o,"TextColor3",theme[3]) end
                if o:IsA("UIStroke") then write(o,"Color",accent()) end
            end
        end
    end
end
local dirty=false;local timer=0
connect(pg.ChildAdded,function()dirty=true end)
action("Применить заново",apply)
onChange=apply;onStop=restore
onTick=function(dt)if dirty then timer+=dt;if timer>.5 then dirty=false;timer=0;apply()end end end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
modules["CustomFont"]=function()
-- LUCID Visual Studio / Custom Font
-- Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local name="CustomFont"
local old=pg:FindFirstChild("Lucid_"..name)
if old then
    local stop=old:FindFirstChild("Stop")
    if stop then stop:Fire();task.wait() end
    if old.Parent then old:Destroy() end
end
local C=Color3.fromRGB
local V=Vector3.new
local U=UDim2.fromOffset
local white=C(240,244,255)
local colors={C(164,132,255),C(66,227,211),C(255,134,174),C(255,193,92),C(240,245,255),C(93,166,255)}
local hues={"Ирис","Лагуна","Сакура","Янтарь","Белый","Лёд"}
local opt={enabled=true,color=1}
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o,r) make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)}) end
local function label(parent,text,size,position,extent)
    return make("TextLabel",parent,{BackgroundTransparency=1,Text=text,Font=Enum.Font.GothamMedium,
        TextSize=size,TextColor3=white,Position=position,Size=extent,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function button(parent,text,position,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=white,
        BackgroundColor3=C(43,46,60),BorderSizePixel=0,Position=position,Size=extent,AutoButtonColor=true})
    round(b,8)
    return b
end
local screen=make("ScreenGui",pg,{Name="Lucid_"..name,ResetOnSpawn=false,DisplayOrder=28,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
screen:SetAttribute("LucidVisualUI",true)
local signal=make("BindableEvent",screen,{Name="Stop"})
local hud=make("Frame",screen,{Name="View",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
    Size=UDim2.new(.91,0,.68,0),BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(314,340)})
round(panel,14)
local rim=make("UIStroke",panel,{Color=colors[1],Transparency=.6,Thickness=1})
local title=label(panel,"Custom Font",15,U(13,3),UDim2.new(1,-90,0,35))
title.TextXAlignment=Enum.TextXAlignment.Left
local close=button(panel,"−",UDim2.new(1,-74,0,5),U(32,31))
local unloadBtn=button(panel,"×",UDim2.new(1,-38,0,5),U(32,31))
local power=button(panel,"ВКЛ",U(10,43),U(75,34))
local status=label(panel,"",11,U(92,43),UDim2.new(1,-102,0,34))
status.TextColor3=C(171,179,202)
local list=make("ScrollingFrame",panel,{Position=U(10,84),Size=UDim2.new(1,-20,1,-94),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
make("UIListLayout",list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
-- All scripts share a small collapsible launcher. Each feature owns only its own entry.
local dock=pg:FindFirstChild("LucidVisualDock")
if not dock then
    dock=make("ScreenGui",pg,{Name="LucidVisualDock",ResetOnSpawn=false,DisplayOrder=32})
    dock:SetAttribute("LucidVisualUI",true)
    local open=button(dock,"LUCID",UDim2.new(0,12,0,78),U(76,34))
    local menu=make("ScrollingFrame",dock,{Name="Entries",Position=U(12,118),Size=UDim2.new(0,156,.61,0),
        CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
        BackgroundColor3=C(22,24,36),BorderSizePixel=0,Visible=false})
    round(menu,10)
    make("UIPadding",menu,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)})
    make("UIListLayout",menu,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.Name})
    open.Activated:Connect(function() menu.Visible=not menu.Visible end)
end
local entries=dock:WaitForChild("Entries")
local entry=button(entries,"Custom Font",U(0,0),UDim2.new(1,-4,0,33))
entry.Name=name
local wires={}
local dead=false
local onChange,onTick,onStop=function()end,function()end,function()end
local function connect(s,fn)
    local c=s:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function change()
    status.Text=opt.enabled and "Активно" or "Выключено"
    power.Text=opt.enabled and "ВКЛ" or "ВЫКЛ"
    power.BackgroundColor3=opt.enabled and colors[opt.color]:Lerp(C(22,24,36),.63) or C(43,46,60)
    rim.Color=colors[opt.color]
    hud.Visible=opt.enabled
    onChange()
end
local function option(key,title,values,default,names)
    opt[key]=default
    local row=make("Frame",list,{Name=key,Size=UDim2.new(1,-5,0,39),BackgroundTransparency=1})
    local lab=label(row,title,12,U(2,0),UDim2.new(.40,-3,1,0));lab.TextXAlignment=Enum.TextXAlignment.Left
    local left=button(row,"‹",UDim2.new(.40,0,0,0),U(31,39))
    local right=button(row,"›",UDim2.new(1,-31,0,0),U(31,39))
    local value=button(row,"",UDim2.new(.40,34,0,0),UDim2.new(.60,-68,1,0))
    local i=table.find(values,default) or 1
    local function paint() value.Text=tostring(names and names[i] or values[i]) end
    local function cycle(d)
        i=(i-1+d)%#values+1;opt[key]=values[i];paint();change()
    end
    connect(left.Activated,function()cycle(-1)end)
    connect(right.Activated,function()cycle(1)end)
    connect(value.Activated,function()cycle(1)end)
    paint()
end
local function action(text,fn)
    local b=button(list,text,U(0,0),UDim2.new(1,-5,0,36))
    connect(b.Activated,fn)
end
local function accent()return colors[opt.color]end
option("color","Цвет",{1,2,3,4,5,6},1,hues)
local function stop(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    table.clear(wires)
    local ok,err=pcall(onStop)
    if not ok then warn("[LUCID "..name.."]",err) end
    entry:Destroy()
    if not external then screen:Destroy() end
    local used=false
    for _,o in ipairs(entries:GetChildren()) do if o:IsA("TextButton") then used=true end end
    if not used and dock.Parent then dock:Destroy() end
end
connect(signal.Event,function()stop(false)end)
connect(screen.Destroying,function()stop(true)end)
connect(unloadBtn.Activated,function()stop(false)end)
connect(close.Activated,function()panel.Visible=false end)
connect(power.Activated,function()opt.enabled=not opt.enabled;change()end)
connect(entry.Activated,function()
    local visible=not panel.Visible
    for _,o in ipairs(pg:GetChildren()) do
        if o:GetAttribute("LucidVisualUI") then
            local p=o:FindFirstChild("Settings")
            if p then p.Visible=false end
        end
    end
    panel.Visible=visible;entries.Visible=false
end)
local function char()return player.Character end
local function root()
    local c=char();return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid") end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,
        Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,Transparency=0})
end
local function hookData(name,fn)
    local seen={}
    local function attach(o)
        if not o or seen[o] or o.Name~=name then return end
        if o:IsA("BindableEvent") and o.Parent==pg then seen[o]=true;connect(o.Event,fn)
        elseif o:IsA("RemoteEvent") and o.Parent==RS then seen[o]=true;connect(o.OnClientEvent,fn) end
    end
    attach(pg:FindFirstChild(name));attach(RS:FindFirstChild(name))
    connect(pg.ChildAdded,attach);connect(RS.ChildAdded,attach)
end
option("font","Шрифт",{"Gotham","GothamBold","BuilderSans","Code","Arcade","SourceSans","Oswald"},"Gotham",{"Gotham","Жирный","Builder","Mono","Pixel","Source","Oswald"})
option("size","Размер",{.85,1,1.12,1.25},1)
option("scope","Область",{"Lucid","Tagged"},"Lucid",{"LUCID","Мои GUI"})
local saved={}
local function restore()
    for o,r in pairs(saved)do
        if o.Parent then
            if o.FontFace==r.applied then o.FontFace=r.font end
            if o.TextSize==r.appliedSize then o.TextSize=r.size end
        end
    end
    table.clear(saved)
end
local function apply()
    restore();if not opt.enabled then return end
    local face=Font.fromEnum(Enum.Font[opt.font])
    for _,s in ipairs(pg:GetChildren())do
        if s:IsA("ScreenGui") and (s:GetAttribute("LucidVisualUI") or opt.scope=="Tagged" and s:GetAttribute("LucidStyleable"))then
            for _,o in ipairs(s:GetDescendants())do
                if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
                    local r={font=o.FontFace,size=o.TextSize}
                    o.FontFace=face
                    if not o.TextScaled then o.TextSize=math.clamp(math.round(o.TextSize*opt.size),9,72) end
                    r.applied=o.FontFace;r.appliedSize=o.TextSize;saved[o]=r
                end
            end
        end
    end
end
local dirty=false;local elapsed=0
connect(pg.ChildAdded,function()dirty=true end)
action("Применить заново",apply)
onChange=apply;onStop=restore
onTick=function(dt)if dirty then elapsed+=dt;if elapsed>.5 then dirty=false;elapsed=0;apply()end end end

change()
connect(sharedRender,function(dt)
    if not screen.Parent then stop(true);return end
    if not opt.enabled then return end
    local ok,err=pcall(onTick,math.min(dt,.1),dt)
    if not ok then
        warn("[LUCID "..name.."]",err)
        opt.enabled=false;change();status.Text="Ошибка: Output"
    end
end)

end
local order={"Crosshair","ChinaHat","Wings","DamageIndicators","Footprints","HandGlow","EnchantGlint","CustomTotem","TargetHUD","Keystrokes","PotionHUD","DynamicIsland","GUIStyles","CustomFont"}

for _,key in ipairs(order) do
    local ok,err=pcall(modules[key])
    if not ok then
        warn("[LUCID startup "..key.."]",err)
        local screen=GUI:FindFirstChild("Lucid_"..key)
        local stop=screen and screen:FindFirstChild("Stop")
        if stop then stop:Fire() end
    end
end
table.clear(modules)
local dock=GUI:FindFirstChild("LucidVisualDock")
if dock then
    local existing=dock:FindFirstChild("StopAllVisuals")
    if existing then existing:Destroy() end
    local button=Instance.new("TextButton")
    button.Name="StopAllVisuals"
    button.Text="×"
    button.Font=Enum.Font.GothamBold
    button.TextSize=18
    button.TextColor3=Color3.fromRGB(240,244,255)
    button.BackgroundColor3=Color3.fromRGB(43,46,60)
    button.BorderSizePixel=0
    button.Position=UDim2.fromOffset(92,78)
    button.Size=UDim2.fromOffset(34,34)
    local corner=Instance.new("UICorner")
    corner.CornerRadius=UDim.new(0,8)
    corner.Parent=button
    button.Parent=dock
    button.Activated:Connect(function()
        for i=#order,1,-1 do
            local screen=GUI:FindFirstChild("Lucid_"..order[i])
            local stop=screen and screen:FindFirstChild("Stop")
            if stop then stop:Fire() end
        end
    end)
end
