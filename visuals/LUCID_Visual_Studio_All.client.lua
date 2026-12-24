-- LUCID / Visual Studio 2. LocalScript, StarterPlayerScripts.
-- Local visuals only. Public client modules are optional, no client requests.
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local C,V,U=Color3.fromRGB,Vector3.new,UDim2.fromOffset
local white=C(242,246,255)
local colors={C(135,227,206),C(170,154,255),C(255,148,179),C(255,195,111),white,C(107,189,255)}
local hues={"Мята","Ирис","Роза","Янтарь","Белый","Лёд"}
local dead,wires,all,order=false,{},{},{}
local function connect(signal,fn)
    local c=signal:Connect(function(...) if not dead then fn(...) end end)
    table.insert(wires,c);return c
end
local function make(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent;return o
end
local function round(o,r)return make("UICorner",o,{CornerRadius=UDim.new(0,r or 10)})end
local function label(parent,text,size,pos,extent)
    return make("TextLabel",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=size,TextColor3=white,
        TextTruncate=Enum.TextTruncate.AtEnd,BackgroundTransparency=1,Position=pos,Size=extent})
end
local function button(parent,text,pos,extent)
    local b=make("TextButton",parent,{Text=text,Font=Enum.Font.GothamMedium,TextSize=13,TextColor3=white,
        BackgroundColor3=C(33,39,52),Position=pos,Size=extent,BorderSizePixel=0})
    round(b,9);return b
end
local function localPart(parent,size,color,material)
    return make("Part",parent,{Size=size,Color=color,Material=material or Enum.Material.Neon,Anchored=true,
        CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false})
end
local old=pg:FindFirstChild("LucidVisualV2")
if old then local s=old:FindFirstChild("Stop");if s then s:Fire();task.wait() end;if old.Parent then old:Destroy()end end
local closing=false
for _,name in ipairs({"Crosshair","ChinaHat","Wings","Footprints","HandGlow","EnchantGlint","DamageIndicators","CustomTotem","Keystrokes","PotionHUD","TargetHUD","DynamicIsland","GUIStyles","CustomFont"}) do
    local ui=pg:FindFirstChild("Lucid_"..name)
    if ui and ui:GetAttribute("LucidVisualUI")==true then
        local stop=ui:FindFirstChild("Stop")
        if stop and stop:IsA("BindableEvent") then stop:Fire();closing=true end
    end
end
if closing then task.wait() end
local function fit()
    local camera=workspace.CurrentCamera
    local size=camera and camera.ViewportSize
    if typeof(size)~="Vector2" then return Input.TouchEnabled and .8 or 1 end
    return math.clamp(math.min(size.Y/540,size.X/500),.68,1)
end
local screen=make("ScreenGui",pg,{Name="LucidVisualV2",ResetOnSpawn=false,DisplayOrder=48,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local signal=make("BindableEvent",screen,{Name="Stop"})
local sight=make("ScreenGui",pg,{Name="LucidReticleV2",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=24})
local function skin(frame)
    round(frame,13)
    make("UIStroke",frame,{Color=C(133,163,205),Transparency=.64,Thickness=1})
    make("UIGradient",frame,{Color=ColorSequence.new(white,C(186,200,235)),Rotation=75})
end
local M={}
local function read(key,method,...)
    local m=M[key]
    local f=m and (m[method] or m[(method:gsub("_5$",""))])
    if type(f)=="function" then
        local ok,a,b,c=pcall(f,...)
        if ok then return a,b,c end
    end
end
local dirs={Client={body="PlayerBodies",cam="CameraController",move="MovementController_5",view="ViewmodelController",
    fx="ActiveEffects",entity="EntityRenderer",combat="CombatController_5",inv="InventoryController_5",glint="GlintRenderer"},
    Shared={cfg="Config",pot="PotionEffects",net="Network",prop="PropertyValues"}}
local loading={}
local function discover()
    for d,files in pairs(dirs) do
        local folder=RS:FindFirstChild(d)
        if folder and d=="Client" then folder=folder:FindFirstChild("Controller_5") or folder:FindFirstChild("Controller") end
        if folder then for k,n in pairs(files) do
            local obj=folder:FindFirstChild(n) or folder:FindFirstChild((n:gsub("_5$","")))
            if obj and obj:IsA("ModuleScript") and not M[k] and not loading[k] then
                loading[k]=true
                task.spawn(function()
                    local ok,data=pcall(require,obj)
                    if ok and type(data)=="table" then M[k]=data else warn("[LUCID] "..n,tostring(data)) end
                    loading[k]=nil
                end)
            end
        end end
    end
end
local function block()return M.cfg and tonumber(M.cfg.studsPerBlock) or 3 end
local function char()
    local obj=read("body","getBody",player)
    if typeof(obj)=="table" then obj=obj.model or obj.body end
    if typeof(obj)=="Instance" then return obj end
    return player.Character
end
local function humanoid(c)return c and c:FindFirstChildOfClass("Humanoid")end
local function root()
    local c=player.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function motion()
    local pos=read("move","getRenderPosition") or read("move","getPosition")
    if typeof(pos)=="Vector3" then
        local look=read("move","getLookVector") or V(0,0,-1)
        local flat=V(look.X,0,look.Z)
        if flat.Magnitude<.001 then flat=V(0,0,-1) end
        local point=pos*block()
        return point,CFrame.lookAt(point,point+flat),true
    end
    local r=root()
    if r then return r.Position,r.CFrame,false end
end
local function bodyPart(name)
    local c=char()
    local p=c and (c:FindFirstChild(name) or (name=="Torso" and c:FindFirstChild("UpperTorso")))
    if p and p:IsA("BasePart") and p.Parent and p:IsDescendantOf(workspace) then return p end
    local pos,cf,custom=motion()
    if custom then
        local f=cf*CFrame.new(0,(name=="Head" and 1.54 or 1.03)*block(),0)
        return {Position=f.Position,CFrame=f,Size=V(1,.51*block(),1)}
    end
end
local function held()
    local model=read("view","getShownItemModel")
    if type(model)=="table" and typeof(model)~="Instance" then model=model.model or model.itemModel end
    if typeof(model)=="Instance" and model.Parent then return model end
    local cam=workspace.CurrentCamera
    local vm=cam and cam:FindFirstChild("Viewmodel")
    if vm then return vm:FindFirstChild("MainHand",true) or vm:FindFirstChild("Item",true) or vm:FindFirstChild("RightArm",true) or vm end
end
local function firstPart(o)
    if not o then return end
    if o:IsA("BasePart") then return o end
    return o:FindFirstChildWhichIsA("BasePart",true)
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
local suppressed={}
local function hideNative(name,active)
    local prev=suppressed[name]
    local g=pg:FindFirstChild(name)
    if prev and (not active or prev.gui~=g) then
        if prev.watch then prev.watch:Disconnect() end
        if prev.gui.Parent then prev.gui.Enabled=prev.enabled end
        suppressed[name]=nil
    end
    if active and g and g:IsA("ScreenGui") then
        if not suppressed[name] then
            local state={gui=g,enabled=g.Enabled}
            suppressed[name]=state
            if g.GetPropertyChangedSignal then
                state.watch=g:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if not dead and suppressed[name]==state and g.Enabled then g.Enabled=false end
                end)
            end
        end
        if g.Enabled then g.Enabled=false end
    end
end
local target,prior,untilTime,health,damage,totem=nil,nil,0,nil,nil,nil
local function pollTarget()
    local e=read("combat","getTargetedEntity_5",6)
    if type(e)~="table" or e.id==nil or e.isHidden or e.isInvisible or e.isVanished then e=nil end
    target=e
    local now=os.clock()
    if e and e.id~=prior then prior=e.id;health=nil end
    if e then untilTime=now+.55 end
    if not prior or now>untilTime then prior=nil;health=nil;return end
    local item=e or read("entity","getEntityView",prior)
    if not item or item.isHidden or item.isInvisible or item.isVanished then return end
    local hp=tonumber(item.health)
    if hp and health and hp<health and damage then
        local pos=read("entity","getEntityDrawPosition",prior) or item.position
        if typeof(pos)=="Vector3" then damage(health-hp,(pos+V(0,1.86*(item.scale or 1),0))*block(),false) end
    end
    if hp then health=hp end
end
local netConnected=false
local function used(id)
    if dead or not totem then return end
    local mine=read("entity","getLocalEntityId")
    if mine~=nil and mine==id then totem() end
end
local function listenTotem()
    if not netConnected and M.net and type(M.net.Connect)=="function" then
        netConnected=pcall(M.net.Connect,"server_totem_used",used)
    end
end
local themes={
    Aurora={C(20,28,44),C(36,49,69),white},Obsidian={C(13,14,19),C(32,33,40),white},
    Paper={C(232,238,244),C(205,216,230),C(26,35,47)},Mist={C(26,44,55),C(40,67,80),white},
    Retro={C(42,31,29),C(76,51,42),C(255,227,180)}
}
local launch=button(screen,"LUCID   /   2",U(12,68),U(103,36))
launch.ZIndex=12
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,10,.5,0),
    Size=UDim2.new(.94,0,.92,0),BorderSizePixel=0,ZIndex=40,Visible=false})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(340,418)})
skin(panel)
local heading=label(panel,"LUCID",16,U(16,6),UDim2.new(1,-116,0,36))
heading.TextXAlignment=Enum.TextXAlignment.Left
local back=button(panel,"‹",UDim2.new(1,-110,0,7),U(32,33))
local fold=button(panel,"−",UDim2.new(1,-74,0,7),U(32,33))
local exit=button(panel,"×",UDim2.new(1,-38,0,7),U(32,33))
local info=label(panel,"",11,U(16,41),UDim2.new(1,-28,0,24))
info.TextXAlignment=Enum.TextXAlignment.Left
local function page()
    local s=make("ScrollingFrame",panel,{Size=UDim2.new(1,-22,1,-80),Position=U(12,68),CanvasSize=UDim2.new(),
        AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,Visible=false})
    make("UIListLayout",s,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
    return s
end
local index=page()
local current
local function show(m)
    if current then current.page.Visible=false end
    current=m;index.Visible=not m;back.Visible=m~=nil
    heading.Text=m and m.title or "LUCID   /   VISUALS"
    if m then m.page.Visible=true end
    info.Text=m and m.note or "14 функций   •   Настройки"
end
connect(launch.Activated,function()panel.Visible=true;launch.Visible=false;show(nil)end)
connect(back.Activated,function()show(nil)end)
connect(fold.Activated,function()panel.Visible=false;launch.Visible=true end)
connect(Input.InputBegan,function(i,g)
    if not g and i.KeyCode==Enum.KeyCode.RightShift and not Input:GetFocusedTextBox() then
        panel.Visible=not panel.Visible;launch.Visible=not panel.Visible
    end
end)
local function style()
    local m=all.GUIStyles
    local theme=themes[m and m.opt.enabled and m.opt.style or "Obsidian"]
    local tint=m and m.opt.enabled and colors[m.opt.color] or colors[1]
    panel.BackgroundColor3=theme[1];panel.BackgroundTransparency=m and m.opt.enabled and m.opt.opacity or 0
    launch.BackgroundColor3=theme[1];launch.TextColor3=tint:Lerp(theme[3],.45)
    for _,o in ipairs(panel:GetDescendants()) do
        if o:IsA("TextButton") then o.BackgroundColor3=theme[2];o.TextColor3=theme[3]
        elseif o:IsA("TextLabel") then o.TextColor3=theme[3] end
    end
    for _,f in ipairs(order) do
        f.power.Text=f.opt.enabled and "ВКЛ" or "ВЫКЛ"
        f.power.BackgroundColor3=f.opt.enabled and tint or theme[2]
        f.power.TextColor3=f.opt.enabled and C(20,26,38) or theme[3]
    end
end
local function install(id,title,group,fn)
    local panelPage=page()
    local row=make("Frame",index,{BackgroundTransparency=1,Size=UDim2.new(1,-5,0,40),LayoutOrder=#order+1})
    local entry=button(row,title, U(0,0),UDim2.new(1,-72,1,0))
    local power=button(row,"ВКЛ",UDim2.new(1,-66,0,0),U(66,40))
    local opt={enabled=true,color=1}
    local m={id=id,title=title,opt=opt,page=panelPage,power=power,entry=entry,note=group}
    order[#order+1]=m;all[id]=m
    local hud=make("Frame",id=="Crosshair" and sight or screen,{Name=id,BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
    m.hud=hud
    local function accent()return colors[opt.color] end
    local count=0
    local function change()
        hud.Visible=opt.enabled
        if m.change then m.change() end
        style()
    end
    local function toggle()m.error=nil;opt.enabled=not opt.enabled;change()end
    connect(entry.Activated,function()show(m)end);connect(power.Activated,toggle)
    local function option(key,title,values,default,names)
        opt[key]=default;local i=table.find(values,default) or 1
        count+=1
        local r=make("Frame",panelPage,{Name=key,BackgroundTransparency=1,Size=UDim2.new(1,-5,0,40),LayoutOrder=count})
        local l=label(r,title,12,U(2,0),UDim2.new(.39,-2,1,0));l.TextXAlignment=Enum.TextXAlignment.Left
        local left=button(r,"‹",UDim2.new(.39,0,0,0),U(32,40))
        local right=button(r,"›",UDim2.new(1,-32,0,0),U(32,40))
        local value=button(r,"",UDim2.new(.39,35,0,0),UDim2.new(.61,-70,1,0))
        local function update(d)
            i=(i-1+d)%#values+1;opt[key]=values[i]
            value.Text=tostring(names and names[i] or values[i])
            if d~=0 then change() end
        end
        connect(left.Activated,function()update(-1)end);connect(right.Activated,function()update(1)end)
        connect(value.Activated,function()update(1)end);update(0)
    end
    local function action(text,cb)
        count+=1;local b=button(panelPage,text,U(0,0),UDim2.new(1,-5,0,38));b.LayoutOrder=count
        connect(b.Activated,cb)
    end
    option("color","Цвет",{1,2,3,4,5,6},1,hues)
    fn(m,opt,hud,accent,option,action)
    action("Включить / выключить",toggle)
    if m.change then m.change() end
end

install("Crosshair","Custom Crosshair","Заменяет игровой прицел",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
onChange=function()hideNative("Crosshair",opt.enabled);if not opt.dynamic then spread=0 end;draw()end
onTick=function(dt)
    if not opt.dynamic then return end
    local r=root();local v=read("move","getVelocity");local speed=v and v.Magnitude*30 or r and r.AssemblyLinearVelocity.Magnitude or 0
    local next=spread+(math.min(speed*.25,9)-spread)*math.min(dt*12,1)
    if math.abs(next-spread)>.04 then spread=next;draw() end
end

onStop=function()hideNative("Crosshair",false)end
m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("ChinaHat","China Hat","Видно от третьего лица",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Форма",{"Cone","Halo","Crown"},"Cone",{"Конус","Нимб","Корона"})
option("radius","Размер",{1.65,2.1,2.6,3.1},2.1)
option("speed","Вращение",{0,.5,1,2},1)
local folder,parts,t=nil,{},0
local function clear()if folder then folder:Destroy();folder=nil end;table.clear(parts)end
onStop=clear
onChange=function()clear()end
onTick=function(dt)
    local head=bodyPart("Head")
    if not head then clear();return end
    local camera=workspace.CurrentCamera
    if read("cam","isFirstPerson") or not camera or (camera.CFrame.Position-head.Position).Magnitude<2 then clear();return end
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

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("Wings","Wings","Видно от третьего лица",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Стиль",{"Angel","Crystal","Solar"},"Angel",{"Ангел","Кристалл","Солнечные"})
option("size","Размах",{.75,1,1.35,1.65},1)
option("speed","Анимация",{.5,1,1.8},1)
local folder,parts,t=nil,{},0
local function clear()if folder then folder:Destroy();folder=nil end;table.clear(parts)end
onChange=clear;onStop=clear
onTick=function(dt)
    local torso=bodyPart("Torso")
    local camera=workspace.CurrentCamera
    if read("cam","isFirstPerson") or not torso or not camera or (camera.CFrame.Position-torso.Position).Magnitude<2 then clear();return end
    local n=Input.TouchEnabled and 7 or 11
    if not folder then
        folder=make("Folder",workspace,{Name="LucidWings"})
        for i=1,n*2 do
            local shade=accent():Lerp(white,((i-1)%n)/(n-1)*.7)
            local p=localPart(folder,V(1,1,1),shade)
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
        local base=torso.CFrame*CFrame.new(side*.62,.35,.79)*CFrame.Angles(0,side*swing,side*.12)
        local spread=opt.style=="Solar" and .72 or 1
        frames[i]=base*CFrame.new(side*(.44+k*2.5)*opt.size*spread,(.92-k*.9+math.sin(k*3)*.28)*opt.size,.14+k*.17)
            *CFrame.Angles(.14+k*.24,0,side*(-.83+k*.56))
    end
    workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("Footprints","Footprints","Появляются при ходьбе по земле",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
    local pos,cf,custom=motion()
    if not pos then last=nil;return end
    if not last or (pos-last).Magnitude>20 then last=pos;return end
    if (pos-last).Magnitude<1.65 then return end
    last=pos
    if custom and not read("move","isOnGround") then return end
    local point=pos+cf.RightVector*(side*.49)
    if not custom then
        local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={char()}
        local hit=workspace:Raycast(point,V(0,-5,0),params)
        if not hit or hit.Normal.Y<.65 then return end
        point=hit.Position
    end
    side=-side
    if not folder then folder=make("Folder",workspace,{Name="LucidFootprints"}) end
    if #records>=40 then records[1].part:Destroy();table.remove(records,1) end
    local p=localPart(folder,V(.37,.025,.72)*opt.size,accent())
    if opt.style~="Sole" then p.Shape=Enum.PartType.Cylinder;p.Size=V(.025,.82,.82)*opt.size end
    local cf=CFrame.new(point+V(0,.042,0))*cf.Rotation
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

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("HandGlow","Hand Glow","Рука и активная модель предмета",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Стиль",{"Mist","Sparks","Pulse"},"Mist",{"Мягкий","Искры","Пульс"})
option("power","Яркость",{.5,1,1.6},1)
local objects,host,elapsed={},nil,0
local function clear()for _,o in ipairs(objects)do o:Destroy()end;table.clear(objects);host=nil end
onStop=clear;onChange=clear
onTick=function(dt)
    elapsed+=dt;if elapsed<.12 then return end;elapsed=0
    local c=char()
    local tool=c and c:FindFirstChildOfClass("Tool")
    local hand=firstPart(held()) or tool and tool:FindFirstChild("Handle") or c and (c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm") or c:FindFirstChild("RightArm"))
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

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("EnchantGlint","Enchant Glint","Оружие и броня · свечение по контуру",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Стиль",{"Rune","Prism","Pulse"},"Prism",{"Руны","Призма","Пульс"})
option("strength","Яркость",{.25,.5,.8},.5)
option("scope","Предметы",{"Marked","Tools"},"Tools",{"Зачарованные","Всё"})
local map,t,scan={},0,0
local function clear()for _,h in pairs(map)do h:Destroy()end;table.clear(map)end
onStop=clear;onChange=clear
onTick=function(dt)
    t+=dt;scan+=dt
    if scan>=.3 then
        scan=0
        local c=char();local desired={}
        local heldModel=held()
        local stack=read("inv","getSelectedStack")
        if heldModel and (opt.scope=="Tools" or read("glint","isEnchanted",stack)) then
            local o=heldModel:IsA("Model") and heldModel or firstPart(heldModel)
            if o then desired[o]=true end
        end
        if c then
            local armor=c:FindFirstChild("Armor",true)
            if armor then
                local n=0
                for _,node in ipairs(armor:GetDescendants()) do
                    if node:IsA("BasePart") and (opt.scope=="Tools" or node:GetAttribute("LucidEnchanted") or node:FindFirstChild("Glint")) then
                        desired[node]=true;n+=1;if n>=12 then break end
                    end
                end
            end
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

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("DamageIndicators","Damage Indicators","Потеря HP у цели под прицелом",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
damage=emit
hookData("LucidVisualDamage",function(...)if not M.combat then emit(...) end end)
action("Предпросмотр",function()local c=workspace.CurrentCamera;if c then emit(7.5,c.CFrame.Position+c.CFrame.LookVector*9,true)end end)
onChange=function()if not opt.enabled then clear()end end;onStop=clear
onTick=function(dt)
    for i=#records,1,-1 do
        local r=records[i];r.age+=dt
        if r.age>=r.life then r.gui:Destroy();r.anchor:Destroy();table.remove(records,i)
        else local u=r.age/r.life;r.gui.StudsOffset=V(.25*math.sin(u*3),.2+2.2*(1-(1-u)^2),0);r.txt.TextTransparency=u^3;r.txt.TextStrokeTransparency=.3+.7*u end
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("CustomTotem","Custom Totem","Анимация при срабатывании тотема",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
totem=play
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

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("Keystrokes","Keystrokes","Движение и нажатия за секунду",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("layout","Вид",{"Full","Compact"},"Full",{"Полный","Компакт"})
option("size","Размер",{.75,1,1.25},1)
local card=make("Frame",hud,{Position=U(12,112),Size=U(139,112),BackgroundColor3=C(22,24,36),BackgroundTransparency=.2,BorderSizePixel=0})
skin(card);local us=make("UIScale",card,{Scale=1})
local keys={}
for i,k in ipairs({"W","A","S","D"})do
    local x=i==1 and 48 or 7+(i-2)*41;local y=i==1 and 6 or 47
    keys[k]=label(card,k,14,U(x+2,y),U(38,38));keys[k].BackgroundTransparency=.06;round(keys[k],9)
end
local cps=label(card,"0 CPS",13,U(7,86),U(125,22))
local taps,lastScan={},0
connect(Input.InputBegan,function(i,processed)
    if not opt.enabled or panel.Visible or Input:GetFocusedTextBox() then return end
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        if #taps<100 then taps[#taps+1]=os.clock()end
    end
end)
onChange=function()us.Scale=opt.size;card.Size=U(139,opt.layout=="Full" and 112 or 34);cps.Position=U(7,opt.layout=="Full" and 86 or 6);for _,b in pairs(keys)do b.Visible=opt.layout=="Full" end;table.clear(taps)end
onTick=function(dt)
    lastScan+=dt;if lastScan<.05 then return end;lastScan=0
    us.Scale=opt.size*fit();cps.TextColor3=accent()
    local now=os.clock();while taps[1] and now-taps[1]>1 do table.remove(taps,1)end
    cps.Text=#taps..(Input.TouchEnabled and " кас./с" or " CPS")
    local h=humanoid(char());local camera=workspace.CurrentCamera
    local dir=read("move","getMoveDirection") or h and h.MoveDirection or V(0,0,0)
    if typeof(dir)=="Vector2" then dir=V(dir.X,0,dir.Y) end
    local forward=camera and dir:Dot(camera.CFrame.LookVector) or 0
    local right=camera and dir:Dot(camera.CFrame.RightVector) or 0
    local mobileState={W=forward>.25,S=forward<-.25,A=right<-.25,D=right>.25}
    for k,b in pairs(keys)do
        local pressed=Input:IsKeyDown(Enum.KeyCode[k]) or (Input.TouchEnabled and mobileState[k])
        b.TextColor3=pressed and C(15,22,34) or white
        b.BackgroundColor3=pressed and accent() or C(43,46,60)
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("PotionHUD","Potion HUD","Активные эффекты и время действия",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Вид",{"Cards","Compact"},"Cards",{"Карточки","Строки"})
option("size","Размер",{.75,1,1.2},1)
local box=make("Frame",hud,{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-15,0,104),Size=U(178,270),BackgroundTransparency=1})
local us=make("UIScale",box,{Scale=1})
make("UIListLayout",box,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
local rows,elapsed,preview={},0,0
local function clear()for _,r in pairs(rows)do r.frame:Destroy()end;table.clear(rows)end
onStop=function()clear();hideNative("EffectHud",false)end
action("Предпросмотр",function()preview=8 end)
onChange=function()us.Scale=opt.size;clear();if not opt.enabled then hideNative("EffectHud",false)end end
onTick=function(dt)
    elapsed+=dt;preview=math.max(0,preview-dt);if elapsed<.2 then return end;elapsed=0
    us.Scale=opt.size*fit()
    local items={}
    local folder=player:FindFirstChild("LucidEffects") or (char() and char():FindFirstChild("LucidEffects"))
    local now=workspace:GetServerTimeNow()
    local effects=read("fx","getEffectLookup")
    if type(effects)=="table" then
        for key,e in pairs(effects) do
            if type(e)=="table" and tonumber(e.durationTicks) and tonumber(e.durationTicks)>0 then
                local id=e.effectId or key
                local meta=read("pot","getEffectInfo",id)
                local title=meta and meta.displayName or tostring(id)
                items[#items+1]={title,e.durationTicks/(M.pot and M.pot.TICKS_PER_SECOND or 20),(tonumber(e.amplifier) or 0)+1}
            end
        end
    end
    hideNative("EffectHud",#items>0 and opt.enabled and effects~=nil)
    if not effects and folder then for _,o in ipairs(folder:GetChildren())do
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
            skin(f);local a=label(f,"",12,U(8,0),U(110,24));a.TextXAlignment=Enum.TextXAlignment.Left
            local b=label(f,"",12,U(118,0),U(53,24));b.TextColor3=accent()
            local line=make("Frame",f,{BackgroundColor3=accent(),BorderSizePixel=0,Position=UDim2.new(0,7,1,-5),Size=U(0,2),Visible=opt.style=="Cards"})
            r={frame=f,a=a,b=b,line=line,initial=item[2]};rows[key]=r
        end
        r.initial=math.max(r.initial,item[2]);r.line.Size=U(164*item[2]/r.initial,2);r.frame.LayoutOrder=i;r.a.Text=key..(type(item[3])=="number" and " "..item[3] or "")
        local sec=math.ceil(item[2]);r.b.TextColor3=sec<=5 and C(255,150,112) or accent();r.line.BackgroundColor3=r.b.TextColor3;r.b.Text=string.format("%d:%02d",math.floor(sec/60),sec%60)
    end
    for k,r in pairs(rows)do if not seen[k] then r.frame:Destroy();rows[k]=nil end end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("TargetHUD","Target HUD","Имя, HP и дистанция до видимой цели",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Стиль",{"Glass","Bar","Portrait"},"Portrait",{"Стекло","Полоса","Портрет"})
option("source","Цель",{"Game","View"},"Game",{"Игра","Под прицелом"})
option("scale","Размер",{.8,1,1.2},1)
local card=make("Frame",hud,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.fromScale(.5,.64),Size=U(238,76),BackgroundColor3=C(22,24,36),BackgroundTransparency=.13,BorderSizePixel=0,Visible=false})
skin(card);local us=make("UIScale",card,{Scale=1})
local avatar=make("ImageLabel",card,{Position=U(9,10),Size=U(53,53),BackgroundColor3=C(46,47,62),Image=""});round(avatar,10)
local title=label(card,"",14,U(69,6),U(158,24));title.TextXAlignment=Enum.TextXAlignment.Left
local hp=label(card,"",12,U(69,29),U(158,19));hp.TextXAlignment=Enum.TextXAlignment.Left
local bar=make("Frame",card,{Position=U(69,54),Size=U(157,8),BackgroundColor3=C(52,54,68),BorderSizePixel=0});round(bar,5)
local trail=make("Frame",bar,{Size=UDim2.fromScale(1,1),BackgroundColor3=C(255,157,124),BorderSizePixel=0});round(trail,5)
local fill=make("Frame",bar,{Size=UDim2.fromScale(1,1),BackgroundColor3=accent(),BorderSizePixel=0});round(fill,5)
make("UIGradient",fill,{Color=ColorSequence.new(C(185,202,255),white)})
local scan,fraction,goal,prev,id=0,1,1,nil,nil
local monogram=label(avatar,"",20,U(0,0),UDim2.fromScale(1,1))
local preview=0
action("Предпросмотр",function()preview=3 end)
local function resolve()
    local v=player:FindFirstChild("LucidTarget")
    if not v then v=pg:FindFirstChild("LucidTarget")end
    local model
    if opt.source=="Game" and v and v:IsA("ObjectValue") then
        local o=v.Value
        if o then model=o:IsA("Player") and o.Character or o:IsA("Humanoid") and o.Parent or o:IsA("Model") and o end
    elseif workspace.CurrentCamera then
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
        scan=0;us.Scale=opt.scale*fit()
        local native=target
        local h,c
        if not native or opt.source=="View" then h,c=resolve() end
        if h and opt.source=="View" then native=nil end
        monogram.Text=""
        if preview>0 then
            title.Text="Тренировочная цель";hp.Text="14 / 20 HP";goal=.7;card.Visible=true;avatar.Image="";prev=nil
        elseif native and tonumber(native.health) and native.health>0 then
            local e=native
            local p=read("entity","getEntityPlayer",e.id) or e.player
            if type(p)=="number" then p=Players:GetPlayerByUserId(p) end
            if typeof(p)~="Instance" or not p:IsA("Player") then p=nil end
            local max=tonumber(e.maxHealth) or (M.prop and M.prop.values and tonumber(M.prop.values.maxhealth)) or 20
            local titleText=p and p.DisplayName or e.displayName or e.name or (type(e.player)=="string" and e.player) or "Бот"
            title.Text=tostring(titleText)
            goal=math.clamp(e.health/math.max(1,max),0,1)
            local eye=read("move","getEyePosition_5")
            local dist=eye and e.position and (eye-e.position).Magnitude
            hp.Text=string.format("%.1f / %d HP",e.health,max)..(dist and string.format("   %.1f бл.",dist) or "")
            if prev~=e.id then
                prev=e.id;fraction=goal
                avatar.Image=p and ("rbxthumb://type=AvatarHeadShot&id="..p.UserId.."&w=150&h=150") or ""
            end
            if not p then monogram.Text="◆";monogram.TextColor3=accent() end
            card.Visible=true
        elseif h and h.Health>0 then
            card.Visible=true;goal=math.clamp(h.Health/math.max(1,h.MaxHealth),0,1)
            local p=Players:GetPlayerFromCharacter(c)
            title.Text=p and p.DisplayName or c.Name;hp.Text=string.format("%d / %d HP",math.ceil(h.Health),math.ceil(h.MaxHealth))
            if prev~=c then
                prev=c;fraction=goal;avatar.Image=p and ("rbxthumb://type=AvatarHeadShot&id="..p.UserId.."&w=150&h=150") or ""
            end
        else card.Visible=false;prev=nil end
    end
    if card.Visible then fraction+=(goal-fraction)*math.min(dt*5,1);trail.Size=UDim2.fromScale(math.max(fraction,goal),1);fill.Size=UDim2.fromScale(math.min(goal,fraction),1);fill.BackgroundColor3=C(255,111,131):Lerp(accent(),fraction)end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("DynamicIsland","Dynamic Island","Нажми на ватермарк для раскрытия",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Форма",{"Capsule","Glass","Minimal"},"Capsule",{"Капсула","Стекло","Минимал"})
option("metric","Данные",{"Both","FPS","Ping"},"Both",{"FPS + пинг","FPS","Пинг"})
option("clock","Часы",{true,false},true,{"Да","Нет"})
local island=button(hud,"",UDim2.new(.5,0,0,12),U(246,38));island.AnchorPoint=Vector2.new(.5,0)
island:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
local border=make("UIStroke",island,{Thickness=1,Transparency=.48,Color=accent()})
local scale=make("UIScale",island,{Scale=fit()})
local beacon=make("Frame",island,{Position=U(14,16),Size=U(7,7),BackgroundColor3=accent(),BorderSizePixel=0});round(beacon,7)
local brand=label(island,"LUCID",13,U(25,0),U(48,38))
local inner=label(island,"",12,U(75,0),UDim2.new(1,-86,0,38))
local identity=label(island,player.DisplayName,12,U(10,33),UDim2.new(1,-20,0,19))
identity.Visible=false
local w,h=246,38
local expanding=false;local elapsed,frames,fps=0,0,0
connect(island.Activated,function()expanding=not expanding end)
onChange=function()
    island.BackgroundColor3=opt.style=="Glass" and accent():Lerp(C(18,20,28),.8) or C(18,20,28)
    island.BackgroundTransparency=opt.style=="Minimal" and .6 or .04
end
onTick=function(dt,rawDt)
    local goal=expanding and 60 or 38
    identity.Visible=h>52
    if math.abs(h-goal)>.1 then h+=(goal-h)*math.min(dt*14,1);island.Size=U(w,h) end
    frames+=1;elapsed+=rawDt or dt
    if elapsed>=.5 then
        fps=math.round(frames/elapsed);frames=0;elapsed=0
        local ping=0;local ok,p=pcall(function()return player:GetNetworkPing()*2000 end);if ok then ping=math.round(p) end
        local values={}
        if opt.metric~="Ping" then values[#values+1]=fps.." FPS" end
        if opt.metric~="FPS" then values[#values+1]=ok and ping.." ms" or "— ms"end
        if opt.clock then values[#values+1]=os.date("%H:%M")end
        inner.Text=table.concat(values,"  ·  ")
        scale.Scale=fit();brand.TextColor3=accent();beacon.BackgroundColor3=accent()
        inner.TextColor3=accent():Lerp(white,.6);inner.TextWrapped=expanding
        w=math.min(300,math.max(164,100+#inner.Text*6.4));island.Size=U(w,h);border.Color=accent()
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("GUIStyles","GUI Styles","Внешний вид меню и HUD",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
    style()
    restore();if not opt.enabled then return end
    local theme=themes[opt.style]
    for _,s in ipairs(pg:GetChildren())do
        if s:IsA("ScreenGui") and (opt.scope=="Tagged" and s:GetAttribute("LucidStyleable")) then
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
connect(pg.ChildAdded,function(o)if o:IsA("ScreenGui") then dirty=true end end)
action("Применить заново",apply)
onChange=apply;onStop=restore
onTick=function(dt)if dirty then timer+=dt;if timer>.5 then dirty=false;timer=0;apply()end end end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("CustomFont","Custom Font","Внешний вид меню и HUD",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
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
        if s:IsA("ScreenGui") and (s==screen or opt.scope=="Tagged" and s:GetAttribute("LucidStyleable"))then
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
local dirty=true;local elapsed=0
connect(pg.ChildAdded,function(o)if o:IsA("ScreenGui") then dirty=true end end)
action("Применить заново",apply)
onChange=apply;onStop=restore
onTick=function(dt)if dirty then elapsed+=dt;if elapsed>.5 then dirty=false;elapsed=0;apply()end end end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)
local function unload(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    if netConnected then pcall(M.net.Disconnect,"server_totem_used",used) end
    for i=#order,1,-1 do local m=order[i];if m.stop then pcall(m.stop)end end
    for key in pairs(suppressed) do hideNative(key,false) end
    sight:Destroy()
    if not external then screen:Destroy() end
end
connect(exit.Activated,function()unload(false)end)
connect(signal.Event,function()unload(false)end)
connect(screen.Destroying,function()unload(true)end)
local age,poll,check=0,0,5
local function report()
    if current then
        local k=current.id
        local hints={TargetHUD="combat",DamageIndicators="combat",PotionHUD="fx",HandGlow="view",CustomTotem="net",Footprints="move",Wings="body",ChinaHat="body",EnchantGlint="view"}
        local note=current.note
        if current.error then note="Ошибка · см. Output"
        elseif not current.opt.enabled then note="Выключено"
        elseif hints[k] and not M[hints[k]] then note="Ожидание · "..hints[k].." / стандартный режим"
        elseif (k=="Wings" or k=="ChinaHat") and read("cam","isFirstPerson") then note="Переключись на вид от третьего лица" end
        info.Text=note
    else
        local count=0
        for _ in pairs(M) do count+=1 end
        info.Text="14 функций    /    "..(count>0 and ("Модули игры · "..count.."/12") or "Стандартный Roblox")
    end
end
style();show(nil)
connect(Run.RenderStepped,function(dt)
    if not screen.Parent then unload(true);return end
    age+=dt;check+=dt;poll+=dt
    if check>=4 then check=0;discover() end
    if age>.25 then
        age=0;listenTotem()
        if all.Crosshair.opt.enabled then hideNative("Crosshair",true) end
        if panel.Visible then report() end
    end
    if poll>=.05 then
        poll=0
        if all.DamageIndicators.opt.enabled or all.TargetHUD.opt.enabled then pollTarget() end
    end
    for _,m in ipairs(order)do
        if m.opt.enabled and m.tick then
            local ok,err=pcall(m.tick,math.min(.1,dt),dt)
            if not ok then
                m.error=err;m.opt.enabled=false;m.hud.Visible=false
                warn("[LUCID "..m.id.."]",err)
                if m.stop then pcall(m.stop)end
                style()
            end
        end
    end
end)
