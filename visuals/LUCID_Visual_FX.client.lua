-- LUCID / FX Lite. LocalScript, StarterPlayerScripts.
-- Local visuals only. Public client modules are optional, no client requests.
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local C,V,U=Color3.fromRGB,Vector3.new,UDim2.fromOffset
local white=C(242,246,255)
local colors={C(110,240,208),C(170,154,255),C(255,148,179),C(255,195,111),white,C(107,189,255),C(197,247,126),C(255,126,96)}
local hues={"Мята","Ирис","Роза","Янтарь","Белый","Лёд","Лайм","Коралл"}
local slowFrames=false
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
for _,name in ipairs({"Crosshair","ChinaHat","Wings","EnchantGlint","Keystrokes","PotionHUD","TargetHUD","DynamicIsland","GUIStyles","CustomFont"}) do
    local ui=pg:FindFirstChild("Lucid_"..name)
    if ui and ui:GetAttribute("LucidVisualUI")==true then
        local stop=ui:FindFirstChild("Stop")
        if stop and stop:IsA("BindableEvent") then stop:Fire();closing=true end
    end
end
if closing then task.wait() end
local function density()
    local ui=all.GUIStyles
    return ui and ui.opt.enabled and ui.opt.density or 1
end
local function fit()
    local camera=workspace.CurrentCamera
    local size=camera and camera.ViewportSize
    if typeof(size)~="Vector2" then return density()*(Input.TouchEnabled and .8 or 1) end
    return math.clamp(math.min(size.Y/525,size.X/475)*density(),.63,1.15)
end
local screen=make("ScreenGui",pg,{Name="LucidVisualV2",ResetOnSpawn=false,DisplayOrder=48,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local signal=make("BindableEvent",screen,{Name="Stop"})
local sight=make("ScreenGui",pg,{Name="LucidReticleV2",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=24})
-- Liquid glass is a layered optical treatment. The world behind a pane stays visible.
local glass={panes=setmetatable({},{__mode="k"}),enabled=true,amount=.46,tint=colors[1],phase=0,elapsed=0}
local function transparency(points)
    local seq={}
    for i=1,#points,2 do seq[#seq+1]=NumberSequenceKeypoint.new(points[i],points[i+1]) end
    return NumberSequence.new(seq)
end
local edgeMask=transparency({0,.07,.17,.48,.42,.88,.71,.64,.91,.14,1,.48})
local lightMask=transparency({0,.69,.07,.86,.27,.965,.61,1,.88,.96,1,.8})
local function polish(f)
    local p=glass.panes[f]
    if not p then return end
    local active=glass.enabled
    p.shine.Visible=active
    p.edge.Enabled=active
    p.rim.Thickness=active and 1.15 or 1
    p.rim.Transparency=active and .04 or p.alpha
    p.rim.Color=active and white or p.color
    if active then
        local tint=glass.tint
        local amount=math.clamp(glass.amount+p.extra,0,.7)
        f.BackgroundColor3=C(15,24,44):Lerp(tint,.042)
        f.BackgroundTransparency=amount
        p.shine.BackgroundColor3=white:Lerp(tint,.19)
    elseif p.kind=="hud" or p.kind=="board" then
        f.BackgroundColor3=p.base;f.BackgroundTransparency=p.transparency
    end
end
local function plate(f,kind,rim,corner)
    local ref=rim or make("UIStroke",f,{Thickness=1,Color=C(210,222,247),Transparency=.85})
    local edge=make("UIGradient",ref,{Color=ColorSequence.new(white,C(177,223,255)),Rotation=42,Transparency=edgeMask})
    local shine=make("Frame",f,{Name="Reflection",Size=UDim2.fromScale(1,1),BorderSizePixel=0,
        Active=false,BackgroundColor3=white})
    round(shine,corner)
    local grad=make("UIGradient",shine,{Rotation=89,Transparency=lightMask})
    glass.panes[f]={rim=ref,edge=edge,shine=shine,grad=grad,kind=kind,alpha=ref.Transparency,color=ref.Color,
        base=f.BackgroundColor3,transparency=f.BackgroundTransparency,extra=kind=="panel" and -.14 or 0}
    polish(f)
end
local function tune(f,base,amount,extra)
    local p=glass.panes[f]
    p.base=base;p.transparency=amount;p.extra=extra
    polish(f)
end
local function reflect(dt)
    if not glass.enabled then return end
    glass.elapsed+=dt
    if glass.elapsed<(slowFrames and .25 or .11) then return end
    glass.phase+=glass.elapsed;glass.elapsed=0
    local t=glass.phase
    local angle=42+18*math.sin(t*.56)
    local roll=90+3*math.sin(t*.42)
    for f,p in pairs(glass.panes)do
        if not f.Parent then glass.panes[f]=nil
        elseif f.Visible and p.kind~="board" and (p.kind~="hud" or f.Parent.Visible) then
            p.edge.Rotation=angle;p.grad.Rotation=roll
        end
    end
end

local surfaces=setmetatable({},{__mode="k"})
local surfaceColor=C(20,28,44)
local function skin(frame)
    surfaces[frame]=true
    frame.BackgroundColor3=surfaceColor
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
local dirs={Client={equipment="CharacterEquipment",body="PlayerBodies",cam="CameraController",move="MovementController_5",view="ViewmodelController",
    fx="ActiveEffects",entity="EntityRenderer",combat="CombatController_5",inv="InventoryController_5",glint="GlintRenderer"},
    Shared={notice="Network",sounds="SoundIds",items="ItemLookup",cfg="Config",pot="PotionEffects",prop="PropertyValues"}}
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
local target
local function pollTarget()
    local e=read("combat","getTargetedEntity_5",6)
    target=type(e)=="table" and e.id~=nil and not e.isHidden and not e.isInvisible and not e.isVanished and e or nil
end
local themes={
    Liquid={C(18,30,51),C(60,77,102),white},
    Aurora={C(20,28,44),C(36,49,69),white},Obsidian={C(13,14,19),C(32,33,40),white},
    Paper={C(232,238,244),C(205,216,230),C(26,35,47)},Mist={C(26,44,55),C(40,67,80),white},
    Retro={C(42,31,29),C(76,51,42),C(255,227,180)}
}
local launch=button(screen," LUCID FX 7",U(12,68),U(108,37))
local jewel=make("Frame",launch,{Size=U(8,8),Position=U(11,14),Rotation=45,BorderSizePixel=0});round(jewel,2)
local launchRim=make("UIStroke",launch,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Transparency=.56})
local groupOf={Hotbar=2,Scoreboard=2,Crosshair=2,Keystrokes=2,DynamicIsland=2,TargetHUD=2,PotionHUD=2,
    ChinaHat=3,Wings=3,EnchantGlint=3,TotemCubes=3,ArmorBreak=3,Streamer=4,NameTags=2,FriendLooks=3,WorldParticles=3,HitParticles=3,AfterImage=3,HandTrail=3,WeaponInspect=3,
    GUIStyles=4,CustomFont=4}
local initials={Hotbar="HB",Scoreboard="SB",Crosshair="CH",Keystrokes="KS",DynamicIsland="DI",TargetHUD="TG",PotionHUD="FX",
    ChinaHat="HT",Wings="WG",EnchantGlint="GL",TotemCubes="TC",ArmorBreak="AB",Streamer="SM",NameTags="NT",FriendLooks="FR",WorldParticles="WP",HitParticles="HP",AfterImage="AI",HandTrail="TR",WeaponInspect="3D",
    GUIStyles="UI",CustomFont="Aa"}
local defaultColors={ChinaHat=2,Wings=6,EnchantGlint=2}
local function paint(id)
    local f=all[id]
    local ui=all.GUIStyles
    if ui and ui.opt.enabled and ui.opt.sync and id~="GUIStyles" then return colors[ui.opt.color] end
    return colors[f and f.opt.color or 1]
end
launch.ZIndex=12
local panel=make("Frame",screen,{Name="Settings",AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,10,.5,0),
    Size=UDim2.new(.94,0,.92,0),BorderSizePixel=0,ZIndex=40,Visible=false})
make("UISizeConstraint",panel,{MaxSize=Vector2.new(366,463)})
skin(panel)
plate(panel,"panel",panel:FindFirstChildOfClass("UIStroke"),13)
plate(launch,"launch",launchRim,9)
local flare=make("Frame",panel,{Position=U(19,0),Size=UDim2.new(1,-38,0,2),BorderSizePixel=0,BackgroundColor3=white})
local gloss=make("UIGradient",flare,{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.45,0),NumberSequenceKeypoint.new(1,1)})})
local tabs=make("Frame",panel,{Position=U(12,68),Size=UDim2.new(1,-24,0,35),BackgroundTransparency=1})
local categories,selected={},1
for i,name in ipairs({"Все","HUD","Эффекты","Стиль"}) do
    categories[i]=button(tabs,name,UDim2.new((i-1)/4,1,0,0),UDim2.new(.25,-4,1,0))
end
local heading=label(panel,"LUCID",16,U(16,6),UDim2.new(1,-116,0,36))
heading.TextXAlignment=Enum.TextXAlignment.Left
local back=button(panel,"‹",UDim2.new(1,-110,0,7),U(32,33))
local fold=button(panel,"−",UDim2.new(1,-74,0,7),U(32,33))
local exit=button(panel,"×",UDim2.new(1,-38,0,7),U(32,33))
local info=label(panel,"",12,U(16,41),UDim2.new(1,-28,0,24))
info.TextXAlignment=Enum.TextXAlignment.Left
local function page()
    local s=make("ScrollingFrame",panel,{Size=UDim2.new(1,-22,1,-80),Position=U(12,68),CanvasSize=UDim2.new(),
        AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,Visible=false})
    make("UIListLayout",s,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
    return s
end
local index=page()
index.Position=U(12,112);index.Size=UDim2.new(1,-22,1,-124)
local demo=button(index,"Предпросмотр HUD    ›",U(0,0),UDim2.new(1,-5,0,40))
demo.LayoutOrder=-1
local current
local enter=0
local function filter(i)
    selected=i;demo.Visible=i<=2
    for _,f in ipairs(order)do f.row.Visible=i==1 or groupOf[f.id]==i end
    index.CanvasPosition=Vector2.new(0,0)
end
local function show(m)
    if current then current.page.Visible=false end
    tabs.Visible=not m;enter=1
    current=m;index.Visible=not m;back.Visible=m~=nil
    heading.Text=m and m.title or "LUCID    /    FX"
    if m then m.page.Visible=true end
    info.Text=m and m.note or tostring(#order).." функций   •   Настройки"
end
connect(launch.Activated,function()panel.Visible=true;launch.Visible=false;show(nil)end)
connect(back.Activated,function()show(nil)end)
connect(fold.Activated,function()panel.Visible=false;launch.Visible=true end)
connect(Input.InputBegan,function(i,g)
    if not g and i.KeyCode==Enum.KeyCode.RightShift and not Input:GetFocusedTextBox() then
        enter=1;panel.Visible=not panel.Visible;launch.Visible=not panel.Visible
    end
end)
local function style()
    local m=all.GUIStyles
    local theme=themes[m and m.opt.enabled and m.opt.style or "Obsidian"]
    local tint=m and m.opt.enabled and colors[m.opt.color] or colors[1]
    glass.enabled=m~=nil and m.opt.enabled and m.opt.style=="Liquid"
    glass.amount=glass.enabled and m.opt.opacity or .46
    glass.tint=tint
    surfaceColor=theme[1]==themes.Paper[1] and C(48,59,78) or theme[1]
    for o in pairs(surfaces)do
        if o.Parent then o.BackgroundColor3=surfaceColor else surfaces[o]=nil end
    end
    panel.BackgroundColor3=theme[1];panel.BackgroundTransparency=m and m.opt.enabled and m.opt.opacity or 0
    jewel.BackgroundColor3=tint;launchRim.Color=tint
    gloss.Color=ColorSequence.new(tint,colors[2])
    launch.BackgroundTransparency=0;launch.BackgroundColor3=theme[1];launch.TextColor3=tint:Lerp(theme[3],.45)
    for _,o in ipairs(panel:GetDescendants()) do
        if o:IsA("TextButton") then
            o.BackgroundColor3=theme[2];o.TextColor3=theme[3]
            o.BackgroundTransparency=glass.enabled and .53 or 0
        elseif o:IsA("TextLabel") then o.TextColor3=theme[3] end
    end
    local ink=C(17,25,37)
    for i,b in ipairs(categories) do
        b.BackgroundTransparency=glass.enabled and (i==selected and .12 or .58) or 0
        b.BackgroundColor3=i==selected and tint or theme[2]
        b.TextColor3=i==selected and ink or theme[3]
    end
    info.TextColor3=theme[3]:Lerp(theme[1],.24)
    demo.BackgroundColor3=theme[2]:Lerp(tint,.14)
    demo.TextColor3=theme[3]
    for _,f in ipairs(order) do
        local on=f.opt.enabled
        local hue=paint(f.id)
        f.entry.BackgroundColor3=theme[2]:Lerp(hue,on and .065 or 0)
        f.caption.TextColor3=on and theme[3] or theme[3]:Lerp(theme[2],.42)
        f.badge.BackgroundTransparency=glass.enabled and .33 or 0
        f.badge.BackgroundColor3=theme[2]:Lerp(hue,on and .22 or .06)
        f.badge.TextColor3=theme[3]==white and hue or theme[3]
        f.power.BackgroundColor3=theme[2]
        f.track.BackgroundColor3=on and hue or theme[3]:Lerp(theme[2],.76)
        f.knob.BackgroundColor3=on and ink or theme[3]
        f.click=on and 1 or 0
        if not panel.Visible then
            f.slide=f.click;f.knob.Position=U(3+18*f.slide,3)
        end
        if f.chip then f.chip.BackgroundColor3=hue end
        if f.switch then
            f.switch.BackgroundTransparency=glass.enabled and (on and .38 or .08) or 0
            f.switch.Text=on and "Выключить" or "Включить"
            f.switch.BackgroundColor3=on and theme[2] or hue
            f.switch.TextColor3=on and theme[3] or ink
        end
    end
    for f in pairs(glass.panes)do
        if f.Parent then polish(f) else glass.panes[f]=nil end
    end
end
for i,b in ipairs(categories)do connect(b.Activated,function()filter(i);style();enter=.5 end)end
local function animateMenu(dt)
    if not panel.Visible then return end
    if enter>0 then
        enter=math.max(0,enter-dt*6)
        panel.Position=UDim2.new(0,10-9*enter^2,.5,0)
    end
    for _,f in ipairs(order)do
        if f.slide~=f.click then
            f.slide+=(f.click-f.slide)*math.min(1,dt*21)
            if math.abs(f.slide-f.click)<.015 then f.slide=f.click end
            f.knob.Position=U(3+18*f.slide,3)
        end
    end
end
-- Scoped local overrides, restored only while the last value still belongs to us.
local function changes()
    local edits,created={},{}
    local function set(o,key,value)
        if not o then return end
        local rec=edits[o] or {};edits[o]=rec
        local old=rec[key]
        if not old or old[2]~=o[key] then rec[key]={o[key],value} else old[2]=value end
        if o[key]~=value then o[key]=value end
    end
    local function own(obj)created[#created+1]=obj;return obj end
    local function reset()
        for o,rec in pairs(edits)do
            for key,entry in pairs(rec)do
                if o[key]==entry[2] then pcall(function()o[key]=entry[1]end)end
            end
        end
        for i=#created,1,-1 do created[i]:Destroy()end
        table.clear(edits);table.clear(created)
    end
    return set,own,reset
end


local function install(id,title,group,fn)
    local panelPage=page()
    local row=make("Frame",index,{BackgroundTransparency=1,Size=UDim2.new(1,-5,0,48),LayoutOrder=#order+1})
    local entry=button(row,"",U(0,0),UDim2.new(1,-68,1,0))
    local badge=label(entry,initials[id],11,U(8,8),U(32,32))
    badge.BackgroundTransparency=0;badge.BorderSizePixel=0;round(badge,8)
    local caption=label(entry,title,14,U(49,0),UDim2.new(1,-72,1,0));caption.TextXAlignment=Enum.TextXAlignment.Left
    label(entry,"›",18,UDim2.new(1,-23,0,0),U(20,48))
    local power=button(row,"",UDim2.new(1,-63,0,0),U(63,48))
    local track=make("Frame",power,{Position=U(11,13),Size=U(40,22),BorderSizePixel=0});round(track,12)
    local knob=make("Frame",track,{Position=U(21,3),Size=U(16,16),BorderSizePixel=0});round(knob,9)
    local opt={enabled=true,color=defaultColors[id] or 1}
    local m={id=id,title=title,opt=opt,page=panelPage,power=power,entry=entry,note=group,
        row=row,badge=badge,caption=caption,track=track,knob=knob,slide=1,click=1}
    order[#order+1]=m;all[id]=m
    local hud=make("Frame",id=="Crosshair" and sight or screen,{Name=id,BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
    m.hud=hud
    local function accent()return paint(id) end
    local count=0
    local function change()
        hud.Visible=opt.enabled
        if m.change then m.change() end
        if id=="GUIStyles" then
            for _,f in ipairs(order) do
                if f.id~=id and f.id~="CustomFont" and f.lastColor~=paint(f.id) then
                    if f.change then f.change() end
                    f.lastColor=paint(f.id)
                end
            end
        end
        m.lastColor=paint(id)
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
        if key=="color" then
            m.chip=make("Frame",r,{Position=UDim2.new(.39,-24,0,13),Size=U(14,14),BorderSizePixel=0})
            round(m.chip,7)
        end
        local function update(d)
            i=(i-1+d)%#values+1;opt[key]=values[i]
            value.Text=tostring(names and names[i] or values[i])
            if d~=0 then
                if key=="color" and id~="GUIStyles" and all.GUIStyles and all.GUIStyles.opt.sync then
                    if all.GUIStyles.unsync then all.GUIStyles.unsync() end
                end
                change()
            end
        end
        if key=="sync" then m.unsync=function()if opt.sync then update(1)end end end
        connect(left.Activated,function()update(-1)end);connect(right.Activated,function()update(1)end)
        connect(value.Activated,function()update(1)end);update(0)
    end
    local function action(text,cb)
        if text=="Предпросмотр" then m.demo=cb end
        count+=1;local b=button(panelPage,text,U(0,0),UDim2.new(1,-5,0,38));b.LayoutOrder=count
        connect(b.Activated,cb);return b
    end
    if id~="CustomFont" and id~="Streamer" and id~="FriendLooks" then option("color","Цвет",{1,2,3,4,5,6,7,8},opt.color,hues) end
    fn(m,opt,hud,accent,option,action)
    m.switch=action("Включить / выключить",toggle);m.lastColor=paint(id)
    if m.change then m.change() end
end

install("Crosshair","Custom Crosshair","Заменяет игровой прицел",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("shape","Форма",{"Cross","Circle","Diamond","Dot","Corners"},"Cross",{"Крест","Круг","Ромб","Точка","Уголки"})
option("size","Размер",{7,11,15,21,29},15)
option("gap","Разрыв",{0,3,5,8,12},5)
option("thick","Толщина",{1,2,3,4},2)
option("dynamic","Движение",{false,true},true,{"Статично","Динамика"})
option("outline","Контур",{true,false},true,{"Тёмный","Нет"})
local center=make("Frame",hud,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=U(0,0),BackgroundTransparency=1})
local lines={}
for i=1,8 do lines[i]=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0}) end
local ring=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1})
round(ring,100);local stroke=make("UIStroke",ring,{Thickness=2,Color=accent()})
local dot=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),Size=U(3,3),BorderSizePixel=0});round(dot,10)
local edges={}
for _,node in ipairs(lines) do
    edges[#edges+1]=make("UIStroke",node,{Color=C(9,14,23),Transparency=.23,Thickness=1})
end
edges[#edges+1]=make("UIStroke",dot,{Color=C(9,14,23),Transparency=.2,Thickness=1})
local ringBack=make("Frame",center,{AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1})
round(ringBack,100)
local backStroke=make("UIStroke",ringBack,{Thickness=4,Color=C(9,14,23),Transparency=.24})
ring.ZIndex=2;dot.ZIndex=3
local spread=0
local function draw()
    for _,o in ipairs(lines) do o.Visible=false;o.BackgroundColor3=accent() end
    local l,g,t=opt.size,opt.gap+spread,opt.thick
    ring.Visible=opt.shape=="Circle";ring.Size=U(2*(l+g),2*(l+g));stroke.Color=accent();stroke.Thickness=t
    ringBack.Visible=ring.Visible and opt.outline;ringBack.Size=ring.Size;backStroke.Thickness=t+2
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
onChange=function()
    for _,edge in ipairs(edges) do edge.Enabled=opt.outline end
    hideNative("Crosshair",opt.enabled);if not opt.dynamic then spread=0 end;draw()end
onTick=function(dt)
    if not opt.dynamic then return end
    local v=read("move","getVelocity");local r=not v and root()
    local speed=v and v.Magnitude*30 or r and r.AssemblyLinearVelocity.Magnitude or 0
    local next=spread+(math.min(speed*.25,9)-spread)*math.min(dt*12,1)
    if math.abs(next-spread)>.04 then
        spread=next
        local l,g=opt.size,opt.gap+spread
        if opt.shape=="Circle" then
            ring.Size=U(2*(l+g),2*(l+g));ringBack.Size=ring.Size
        elseif opt.shape=="Cross" or opt.shape=="Diamond" then
            for i=1,4 do
                local a=(i-1)*math.pi/2+(opt.shape=="Diamond" and math.pi/4 or 0)
                lines[i].Position=U(math.cos(a)*(g+l/2),math.sin(a)*(g+l/2))
            end
        elseif opt.shape=="Corners" then
            for i=1,4 do
                local x=i%2==0 and 1 or -1;local y=i>2 and 1 or -1
                lines[i*2-1].Position=U(x*(g+l/2),y*(g+l))
                lines[i*2].Position=U(x*(g+l),y*(g+l/2))
            end
        end
    end
end

onStop=function()hideNative("Crosshair",false)end
m.change,m.stop,m.tick=onChange,onStop,onTick
end)

local looks={}
do
-- Local world effects. Geometry is built in local space once, then moved by joint.
local pi,sin,cos=math.pi,math.sin,math.cos
local cf,rot=CFrame.new,CFrame.Angles
local mobile=Input.TouchEnabled
local black=C(12,16,35)
local function seq(a,b,c,at)
    return NumberSequence.new({NumberSequenceKeypoint.new(0,a),NumberSequenceKeypoint.new(at or .36,b),NumberSequenceKeypoint.new(1,c)})
end
local function socket(p,offset)
    return make("Attachment",p,{CFrame=offset})
end
local function ribbon(p,w,tint,life,alpha)
    local a=socket(p,cf(0,-w/2,0))
    local b=socket(p,cf(0,w/2,0))
    return make("Trail",p,{Attachment0=a,Attachment1=b,Lifetime=life,MinLength=.025,MaxLength=5,
        WidthScale=NumberSequence.new(1,0),Transparency=NumberSequence.new(alpha,1),
        Color=ColorSequence.new(white,tint),FaceCamera=true,LightEmission=.85,LightInfluence=0})
end
local function sparkles(a,tint,rate,size,speed,life)
    return make("ParticleEmitter",a,{Texture="rbxasset://textures/particles/sparkles_main.dds",
        Rate=rate,Size=seq(.01,size,0),Color=ColorSequence.new(white,tint),Transparency=seq(1,.06,1),
        Rotation=NumberRange.new(0,360),RotSpeed=NumberRange.new(-100,100),Speed=NumberRange.new(speed*.4,speed),
        Lifetime=NumberRange.new(life*.62,life),SpreadAngle=Vector2.new(180,180),LightEmission=1,LightInfluence=0})
end
local function rig(name)
    local folder=make("Folder",workspace,{Name=name})
    local parts,poses,locals,joints={},{},{},{}
    local function add(p,frame,joint,alpha)
        local i=#parts+1
        parts[i]=p;locals[i]=frame;joints[i]=joint
        p.Transparency=alpha
        return p
    end
    local r={folder=folder,bases={}}
    function r.box(j,frame,size,color,alpha,material)
        return add(localPart(folder,size,color,material),frame,j,alpha)
    end
    function r.gem(j,pos,radius,color,alpha)
        local p=r.box(j,cf(pos),V(radius,radius,radius),color,alpha or 0)
        p.Shape=Enum.PartType.Ball
        return p
    end
    function r.line(j,a,b,w,color,alpha)
        return r.box(j,CFrame.lookAt((a+b)*.5,b),V(w,w,math.max(.01,(b-a).Magnitude)),color,alpha or 0)
    end
    function r.tri(j,a,b,c,color,alpha,material)
        -- Split at the altitude to the longest edge. Two mirrored wedges meet on it.
        local ab,ac,bc=b-a,c-a,c-b
        if ab.Magnitude>ac.Magnitude and ab.Magnitude>bc.Magnitude then c,a=a,c
        elseif ac.Magnitude>bc.Magnitude then b,a=a,b end
        ab,ac,bc=b-a,c-a,c-b
        local cross=ac:Cross(ab)
        if cross.Magnitude<.00001 then return end
        local normal,axis=cross.Unit,bc.Unit
        local up=axis:Cross(normal)
        local height=math.abs(ab:Dot(up))
        local function piece(pos,sign,d)
            if d<.005 then return end
            local p=make("WedgePart",folder,{Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,CastShadow=false,
                Size=V(.018,height,d),Material=material or Enum.Material.SmoothPlastic,Color=color})
            add(p,CFrame.fromMatrix(pos,normal*sign,up,axis*sign),j,alpha)
        end
        piece((a+b)*.5,1,math.abs(ab:Dot(axis)))
        piece((a+c)*.5,-1,math.abs(ac:Dot(axis)))
    end
    function r.ring(j,rad,y,n,w,tint,axis,skip)
        for i=0,n-1 do
            if not skip or i%skip~=0 then
                local u,v=i*2*pi/n,(i+1)*2*pi/n
                local function point(t)
                    if axis then return V(rad*cos(t),rad*sin(t),y) end
                    return V(rad*cos(t),y,rad*sin(t))
                end
                r.line(j,point(u),point(v),w,tint,.08)
            end
        end
    end
    function r.flush()
        if #parts==0 then return end
        for i=1,#parts do poses[i]=r.bases[joints[i]]*locals[i] end
        workspace:BulkMoveTo(parts,poses,Enum.BulkMoveMode.FireCFrameChanged)
    end
    return r
end
local function speedSample(last,position,dt,previous)
    if not last or dt<=0 then return 0 end
    local d=(position-last).Magnitude
    if d>12 then return 0 end
    return previous+(math.min(d/dt/19,1)-previous)*(1-math.exp(-dt*6))
end

looks.ChinaHat=function(m,opt,hud,accent,option,action,peer)
local onChange,onStop,onTick
option("style","Форма",{"Cone","Lotus","Eclipse","Pagoda","Halo","Crown"},"Lotus",{"Конус","Лотос","Затмение","Пагода","Нимб","Корона"})
option("radius","Размер",{1.65,2.1,2.6,3.1},2.1)
option("speed","Вращение",{0,.5,1,2},1)
local model,last,velocity,time=nil,nil,0,0
local function clear()
    if model then model.folder:Destroy();model=nil end
    last=nil;velocity=0
end
onChange=clear;onStop=clear
local function build()
    local r=rig("LucidHat");model=r
    local hue=accent()
    local silk=black:Lerp(hue,.18)
    local ice=hue:Lerp(white,.69)
    local rad=opt.radius
    local function point(a,y,scale)
        return V(cos(a)*rad*scale,y,sin(a)*rad*scale)
    end
    local n=mobile and 12 or 20
    if opt.style=="Cone" then
        -- Faceted silk canopy with a lacquered rim and two jointed pendants.
        local tip=V(0,rad*.45,0)
        for i=1,n do
            local a,b=2*pi*i/n,2*pi*(i+1)/n
            local p,q=point(a,0,1),point(b,0,1)
            r.tri(1,p,q,tip,silk:Lerp(hue,i%2==1 and .12 or .025),.1)
            r.line(1,p,q,.045,hue,.04)
            if i%2==0 then
                r.line(1,p,tip,.022,ice,.43)
                r.line(1,point(a,.063*rad,.88),point(b,.063*rad,.88),.038,hue,.09)
            end
        end
        r.gem(1,tip,.15,ice)
        for j=2,3 do
            r.line(j,V(0,0,0),V(0,-.39,0),.025,hue)
            r.box(j,cf(0,-.46,0)*rot(0,0,pi/4),V(.14,.14,.14),ice,.05)
            for k=-1,1 do r.line(j,V(0,-.55,0),V(.06*k,-.84+.09*math.abs(k),0),.034,hue,.12) end
        end
    elseif opt.style=="Lotus" then
        -- Overlapping layers of folded petals.
        for j=1,2 do
            local petals=j==1 and 8 or 6
            local scale=j==1 and 1 or .69
            for i=1,petals do
                local a=2*pi*i/petals
                local base=point(a,.065,.09)
                local left=point(a-.37,rad*.17,scale*.64)
                local right=point(a+.37,rad*.17,scale*.64)
                local tip=point(a,rad*(j==1 and .23 or .43),scale)
                local mid=point(a,rad*.09,scale*.48)
                local shade=silk:Lerp(hue,j==1 and .43 or .79)
                r.tri(j,base,left,mid,shade,.17)
                r.tri(j,base,right,mid,shade,.17)
                r.tri(j,mid,left,tip,shade,.21)
                r.tri(j,mid,right,tip,shade:Lerp(ice,.35),.17)
                r.line(j,mid,tip,.027,ice,.13)
                if j==2 then r.gem(j,tip,.079,white)end
            end
        end
        r.gem(2,V(0,.47,0),.32,ice)
    elseif opt.style=="Eclipse" then
        r.ring(1,rad*.56,.23,n,.044,ice)
        for j=2,3 do
            for i=1,n do
                local a,b=pi*1.54*(i-1)/n,pi*1.54*i/n
                local p,q=point(a,.27,1),point(b,.27,1)
                local tip=point((a+b)*.5,.27,1-.225*sin(pi*(i-.5)/n))
                r.tri(j,p,q,tip,j==2 and hue or ice,.11,Enum.Material.Neon)
                r.line(j,p,q,.033,j==2 and ice or hue)
            end
            local gem=r.gem(j,point(0,.27,1),.14,ice)
            ribbon(gem,.1,hue,.32,.14)
        end
    elseif opt.style=="Pagoda" then
        for layer=0,2 do
            local base=layer*.295
            local scale=1-layer*.26
            for i=1,8 do
                local a,b=i*pi/4,(i+1)*pi/4
                local p,q=point(a,base+.1,scale),point(b,base+.1,scale)
                local eave=point((a+b)/2,base,scale*.89)
                local summit=V(0,base+.48,0)
                r.tri(1,p,eave,summit,silk,.04)
                r.tri(1,eave,q,summit,silk:Lerp(hue,.17),.04)
                r.line(1,p,eave,.035,hue);r.line(1,eave,q,.035,hue)
                if layer==0 and i%2==0 then
                    r.line(1,p,p+V(0,-.3,0),.021,ice)
                    r.gem(1,p+V(0,-.34,0),.113,ice)
                end
            end
        end
        r.box(1,cf(0,1.12,0)*rot(.7,.7,.7),V(.18,.18,.18),ice,0)

    elseif opt.style=="Halo" then
        r.ring(1,rad*.88,0,n+4,.044,hue)
        r.ring(2,rad*.68,0,n,.035,ice,false,4)
        r.ring(3,rad*.99,0,n,.023,hue,false,3)
        for i=1,6 do
            local a=i*pi/3
            local gem=r.gem(3,point(a,0,.99),i%2==0 and .135 or .077,ice)
            if i%2==0 then ribbon(gem,.1,hue,.24,.28) end
            r.box(2,cf(point(a,0,.68))*rot(0,-a,.785),V(.105,.105,.105),hue,.02)
        end
    else
        local count=mobile and 6 or 8
        for i=1,count do
            local a,b=i*2*pi/count,(i+1)*2*pi/count
            local left,right=point(a,0,.8),point(b,0,.8)
            local mid=(a+b)/2
            local top=point(mid,rad*(i%2==1 and .58 or .39),.92)
            local gem=point(mid,.29,.82)
            r.tri(1,left,right,top,silk,.13)
            r.line(1,left,right,.065,hue)
            r.line(1,left,top,.04,ice)
            r.line(1,right,top,.04,hue)
            r.box(1,cf(gem)*rot(0,-mid,0)*rot(.785,0,0),V(.075,.17,.17),hue,0)
            r.gem(1,top,.115,ice)
        end
        r.ring(2,.76*rad,.13,n,.032,hue)
    end
end
onTick=function(dt)
    if not peer and read("cam","isFirstPerson") then if model then clear()end;return end
    local head=peer and peer.head or (not peer and bodyPart("Head"))
    local camera=workspace.CurrentCamera
    if not head or not camera or (camera.CFrame.Position-head.Position).Magnitude<2 then
        if model then clear() end;return
    end
    if not model then build() end
    velocity=speedSample(last,head.Position,dt,velocity);last=head.Position
    time+=dt*opt.speed
    local t=time
    local center=cf(head.Position+V(0,head.Size.Y/2+.22+.05*sin(t*2),0))
    local b=model.bases
    b[1]=center*rot(0,t*.57,0)
    if opt.style=="Cone" then
        local swing=.13*sin(t*2.7)+velocity*.36
        b[2]=b[1]*cf(opt.radius,0,0)*rot(swing,0,.12*cos(t*3))
        b[3]=b[1]*cf(-opt.radius,0,0)*rot(swing,0,-.12*cos(t*3))
    elseif opt.style=="Eclipse" then
        b[2]=center*rot(.28,-t*.54,.1)
        b[3]=center*rot(-.22,t*.72,-.16)
    elseif opt.style=="Lotus" then
        b[2]=center*cf(0,.085+.075*sin(t*1.6),0)*rot(0,-t*.27,0)
    elseif opt.style=="Halo" then
        b[2]=center*rot(.23,-t*1.28,.12)
        b[3]=center*rot(-.18,t*.96,-.08)
    else b[2]=center*rot(0,-t*.6,0) end
    model.flush()
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end
install("ChinaHat","China Hat","Видно от третьего лица",looks.ChinaHat)

looks.Wings=function(m,opt,hud,accent,option,action,peer)
local onChange,onStop,onTick
option("style","Стиль",{"Angel","Moth","Dragon","Ribbon","Crystal","Solar"},"Moth",{"Ангел","Мотылёк","Дракон","Ленты","Кристалл","Солнечные"})
option("size","Размах",{.75,1,1.35,1.65},1)
option("speed","Анимация",{.5,1,1.8},1)
local model,previous,time,speed,lift=nil,nil,0,0,0
local function clear()
    if model then model.folder:Destroy();model=nil end
    previous=nil;speed=0;lift=0
end
onChange=clear;onStop=clear
local sides={-1,1}
local function build()
    local r=rig("LucidWings");model=r
    local hue,z=accent(),opt.size
    local bright,deep=hue:Lerp(white,.72),black:Lerp(hue,.45)
    r.box(1,rot(0,0,pi/4),V(.42,.42,.14)*z,deep,.03)
    r.box(1,cf(0,0,.1*z)*rot(0,0,pi/4),V(.25,.25,.1)*z,bright,0)
    for index,side in ipairs(sides)do
        local inner,outer=index*2,index*2+1
        local function pt(x,y,d)return V(x*side,y,d or 0)*z end
        local function ray(j,a,b,w,c,alpha)return r.line(j,a,b,w*z,c,alpha)end
        local function orb(j,p,w,c)return r.gem(j,p,w*z,c)end
        if opt.style=="Angel" then
            -- Two articulated fans. Each feather is a tapered spline with a pale rachis.
            local root=r.box(inner,cf(),V(.04,.04,.04),hue,1)
            local tip=r.box(outer,cf(),V(.04,.04,.04),hue,1)
            local function feather(parent,a,b,width,tone,bend,vein)
                local d=b-a
                local angle=math.atan2(d.Y,d.X)
                local from=socket(parent,cf(a)*rot(0,0,angle+side*bend))
                local to=socket(parent,cf(b)*rot(0,0,angle-side*bend*.56))
                local function band(w,start,finish,alpha,offset)
                    make("Beam",parent,{Attachment0=from,Attachment1=to,Width0=w*z,Width1=.012*z,
                        CurveSize0=d.Magnitude*.43,CurveSize1=d.Magnitude*.31,
                        FaceCamera=true,Segments=mobile and 5 or 9,Color=ColorSequence.new(start,finish),
                        Transparency=NumberSequence.new(alpha,alpha+.09),LightInfluence=0,LightEmission=offset>0 and .65 or .22,
                        ZOffset=offset})
                end
                band(width,tone,bright,.055,0)
                if vein then band(.036,bright,white,.16,.012) end
            end
            local n=mobile and 7 or 11
            for i=0,n do
                local u=i/n
                local a=pt(.03+1.19*u,.07+.87*u,.07)
                local b=pt(.36+1.67*u,-1.23+.95*u+.24*sin(u*pi),.1+.12*u)
                feather(root,a,b,.29+.12*u,deep:Lerp(hue,u),.35,i%2==0)
                local a2=pt(1.61*u,.28*sin(pi*u)+.43*u,.06)
                local b2=pt(.64+2.17*u,-1.38+2.34*u^1.38,.13+.24*u)
                feather(tip,a2,b2,.47-.14*u,hue:Lerp(white,.44*u),.49,i%2==1)
                if i%2==0 or not mobile then
                    feather(tip,a2+pt(0,.05,.09),a2+pt(.61,-.69+.87*u,.14),.31,bright,.47,false)
                end
            end
            local join=pt(1.25,.95,0)
            ray(inner,pt(0,0,0),join,.095,bright,.08)
            orb(inner,join,.16,white)
            local endPoint=pt(2.81,.96,.37)
            feather(tip,pt(0,0,.12),endPoint,.16,bright,.42,true)
            local pin=orb(outer,endPoint,.085,bright)
            ribbon(pin,.11*z,hue,.24,.24)
            sparkles(socket(pin,cf()),hue,3,.17*z,.29,.63)
        elseif opt.style=="Moth" then
            -- A luna moth silhouette. Both pairs emerge at the shoulder.
            local function membrane(j,outline,shade)
                local root=pt(.02,0,0)
                for k=1,#outline-1 do
                    local a,b=outline[k],outline[k+1]
                    local fade=.5+.5*cos(k*.91)
                    r.tri(j,root,a,b,shade:Lerp(hue,.19+.42*fade),.19)
                    ray(j,a,b,.033,bright,.12)
                    if k%2==0 then ray(j,root,a,.021,deep,.09)end
                end
            end
            local top={pt(.35,.76,0),pt(.89,1.52,.09),pt(1.7,2.1,.15),pt(2.61,2.4,.22),
                pt(3.41,2.48,.3),pt(3.21,1.87,.29),pt(3.07,1.28,.26),pt(2.72,.67,.22),
                pt(2.24,.35,.15),pt(1.4,.15,.07),pt(.64,-.03,.02)}
            local lower={pt(.41,.21,.03),pt(1.61,.25,.19),pt(2.35,.27,.25),pt(2.61,-.12,.28),
                pt(2.32,-.64,.26),pt(1.94,-.84,.22),pt(1.83,-1.34,.27),pt(1.99,-2.14,.42),
                pt(1.43,-1.43,.28),pt(1.13,-1.15,.22),pt(.67,-.95,.12),pt(.28,-.45,.04)}
            membrane(inner,top,deep);membrane(outer,lower,black)
            ray(inner,pt(.02,0,0),top[1],.049,bright)
            for k=3,7 do
                local p=top[k]*.89+pt(0,0,.043)
                orb(inner,p,k==5 and .13 or .079,bright)
            end
            -- Concentric markings rest on the membrane, never on a separate floating plane.
            local function eye(j,p,width)
                for k,v in ipairs({deep,bright,black,hue}) do
                    local scale=({1,.79,.63,.32})[k]*width
                    local bit=r.box(j,cf(p+pt(0,0,.019*k))*rot(0,0,side*.54),V(1,1,1),v,.03)
                    make("SpecialMesh",bit,{MeshType=Enum.MeshType.Sphere,Scale=V(scale,scale*1.28,.052)*z})
                end
            end
            eye(inner,pt(2.04,1.18,.207),.53)
            eye(outer,pt(1.51,-.47,.208),.42)
            local pin=orb(outer,lower[8],.094,bright)
            ribbon(pin,.098*z,hue,.23,.33)
        elseif opt.style=="Dragon" then
            -- Bent leading edge, hooked thumb, scalloped membrane and raised ribs.
            local shoulder=pt(.03,0,0)
            local joint=pt(1.25,.95,0)
            local root=pt(0,0,0)
            local spine=pt(.75,1.04,.08)
            local hook=pt(1.04,1.36,.1)
            local innerTail=pt(.58,-.59,.18)
            r.tri(inner,shoulder,joint,innerTail,deep,.18)
            ray(inner,shoulder,joint,.129,deep)
            ray(inner,shoulder,joint+pt(0,.041,.039),.038,bright)
            ray(inner,shoulder,innerTail,.057,hue)
            local border={pt(-.67,-1.54,.18),pt(-.09,-2.5,.51),pt(1.34,-2.19,.67),
                pt(2.32,-1.41,.56),pt(2.86,-.25,.37),pt(2.46,.63,.19),spine}
            for k=1,#border-1 do
                local a,b=border[k],border[k+1]
                local notch=(a+b)*(k<5 and .37 or .5)+pt(0,k<5 and .1 or .03,.045)
                r.tri(outer,root,a,notch,black:Lerp(hue,.19+.04*k),.16)
                r.tri(outer,root,notch,b,black:Lerp(hue,.32+.04*k),.16)
                ray(outer,a,notch,.029,hue,.06);ray(outer,notch,b,.029,hue,.06)
                ray(outer,root,a,.075,deep)
                ray(outer,root,a+pt(0,0,.046),.022,bright,.09)
                if k>1 and k<6 then
                    local barb=a+a.Unit*(.25*z)
                    r.tri(outer,a+pt(-.06,.02,.02),a+pt(.07,.01,.03),barb,bright,.05,Enum.Material.Neon)
                end
            end
            ray(outer,root,spine,.118,deep)
            ray(outer,spine,border[6],.103,hue)
            ray(outer,spine,hook,.067,bright)
            ray(outer,hook,hook+pt(.16,-.04,.04),.048,bright)
            orb(outer,root,.16,bright)
            orb(outer,spine,.17,hue)
        elseif opt.style=="Ribbon" then
            -- Each silk streamer has a continuous tangent at its two moving spans.
            local hub=r.box(inner,cf(),V(.06,.06,.06),hue,1)
            local fan=r.box(outer,cf(),V(.06,.06,.06),hue,1)
            local function knot(part,p,slope)
                return socket(part,cf(p)*rot(0,0,side*slope+(side<0 and pi or 0)))
            end
            local function band(a,b,w1,w2,d1,d2,c1,c2,alpha)
                make("Beam",hub,{Attachment0=a,Attachment1=b,FaceCamera=true,Segments=mobile and 12 or 20,
                    CurveSize0=d1*z,CurveSize1=d2*z,Width0=w1*z,Width1=w2*z,
                    LightInfluence=0,LightEmission=.57,Color=ColorSequence.new(c1,c2),
                    Transparency=NumberSequence.new(alpha,alpha+.08)})
            end
            for i=0,4 do
                local u=i/4
                local width=.245-.099*u
                local shade=hue:Lerp(bright,u*.72)
                local a=knot(hub,pt(.01,.24-u*.48,.02*i),1.2-1.95*u)
                local bend=pt(1.43+.22*sin(pi*u),1.18-2.27*u,.21+.27*cos(u*pi))
                local b=knot(fan,bend,-.46+.47*u)
                local tip=pt(3.94-u*1.07,2.02-4.1*u,.52+.29*sin(i))
                local c=knot(fan,tip,1.04-u*2.18)
                band(a,b,.055,width,.8,.69,deep,shade,.13)
                band(b,c,width,.009,.91,1.04,shade,bright,.21)
                local light=orb(outer,tip,.074,bright)
                if i%2==0 then
                    ribbon(light,.105*z,hue,.33,.2)
                    local spark=knot(fan,bend+pt(0,.13,.025),-.46+.47*u)
                    band(a,spark,.016,.028,.8,.69,bright,white,.16)
                    band(spark,c,.028,.004,.91,1.04,white,bright,.11)
                end
            end
            r.box(inner,rot(.4,.55,.72),V(.23,.23,.23)*z,bright,.07)

        elseif opt.style=="Crystal" then
            -- Raised ridges and differently lit facets keep the shards legible from both sides.
            local function shard(j,a,b,width,shade)
                local d=b-a
                local normal=V(-d.Y,d.X,0).Unit*width*z
                local mid=a+d*.37
                local left,right=mid+normal,mid-normal
                local ridge=mid+pt(0,0,width*.69)
                r.tri(j,a,left,ridge,deep,.09)
                r.tri(j,a,right,ridge,shade,.11)
                r.tri(j,left,ridge,b,shade,.06)
                r.tri(j,right,ridge,b,shade:Lerp(white,.55),.12,Enum.Material.Neon)
                ray(j,ridge,b,.028,white,.08)
            end
            local n=mobile and 3 or 4
            for i=0,n-1 do
                local u=i/(n-1)
                shard(inner,pt(.1,.16,.05),pt(.79+.91*u,-1.39+2.57*u,.09+.08*i),.175,hue:Lerp(white,u*.34))
                shard(outer,pt(.04,.11,.08*i),pt(1.13+1.42*sin(u*1.67),-1.71+3.28*u,.13+.13*i),.225,hue:Lerp(white,.24*u))
            end
            ray(inner,pt(0,0,0),pt(1.25,.95,0),.082,hue)
            for i=1,3 do
                local p=r.box(outer,cf(pt(2.36+.32*cos(i),1.33-i*.69,.31))*rot(.68,.45,.7),V(.145,.145,.145)*z,bright,.06)
                if i==1 then ribbon(p,.105*z,hue,.28,.25)end
            end
        else
            -- A pair of eclipses with orbiting spokes and a second counter-rotating rim.
            ray(inner,pt(0,0,0),pt(1.25,.95,0),.055,hue)
            local pivot=pt(1.25,.95,.04)
            orb(inner,pivot,.44,deep);orb(inner,pivot+pt(0,0,.18),.21,white)
            local n=mobile and 12 or 18
            r.ring(outer,.62*z,0,n,.05*z,bright,true)
            r.ring(outer,1.08*z,0,n,.032*z,hue,true,3)
            for i=1,n do
                local a=i*2*pi/n
                local length=i%2==1 and 1.43 or 1.97
                local from=pt(cos(a)*.73,sin(a)*.73,.03)
                local dest=pt(cos(a+.14)*length,sin(a+.14)*length,.04)
                ray(outer,from,dest,i%2==0 and .075 or .035,i%2==0 and hue or bright,.09)
                if i%3==0 then
                    local sun=orb(outer,dest,.12,bright)
                    if i%6==0 then ribbon(sun,.12*z,hue,.32,.21)end
                end
            end
        end
    end
end
onTick=function(dt)
    if not peer and read("cam","isFirstPerson") then if model then clear()end;return end
    local torso=peer and peer.torso or (not peer and bodyPart("Torso"))
    local cam=workspace.CurrentCamera
    if not torso or not cam or (cam.CFrame.Position-torso.Position).Magnitude<2 then
        if model then clear() end;return
    end
    if not model then build()end
    speed=speedSample(previous,torso.Position,dt,speed)
    local rising=previous and math.clamp((torso.Position.Y-previous.Y)/math.max(.01,dt*17),-1,1) or 0
    lift+=(rising-lift)*(1-math.exp(-dt*7))
    previous=torso.Position;time+=dt*opt.speed*(2.3+speed*.94)
    local b,z=model.bases,opt.size
    local origin=torso.CFrame*cf(0,.19,.86)
    b[1]=origin
    for index,side in ipairs(sides)do
        local stroke=sin(time)
        local fold=.24+speed*.28+stroke*(opt.style=="Moth" and .31 or .145)
        local hinge=origin*cf(side*.15,0,.04)*rot(0,-side*fold,side*(.075*stroke+.14*lift))
        local joint=hinge*cf(side*1.25*z,.95*z,0)
        b[index*2]=hinge
        if opt.style=="Moth" then
            b[index*2+1]=hinge*rot(0,side*.14*sin(time-.84),side*(.06*sin(time-.64)-.06))
        elseif opt.style=="Ribbon" then
            b[index*2+1]=hinge*rot(0,side*.18*cos(time*.75),side*(.12*sin(time-.71)+lift*.1))
        elseif opt.style=="Dragon" then
            b[index*2+1]=joint*rot(0,-side*(.075+.095*sin(time-.76)),side*(.053*sin(time-.83)-.045*speed))

        elseif opt.style=="Solar" then
            b[index*2+1]=joint*rot(.08,0,side*time*.29)
        else
            b[index*2+1]=joint*rot(0,-side*(.08+.15*sin(time-.64)),side*(.14*sin(time-.85)-.16*speed+.12*lift))
        end
    end
    model.flush()
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end
install("Wings","Wings","С элитрами и без · вид от третьего лица",looks.Wings)

-- Shared lightweight light bloom. No texture downloads or physics.
local function glow(part,size,color)
    local board=make("BillboardGui",part,{Size=UDim2.fromScale(size,size),AlwaysOnTop=false,LightInfluence=0,MaxDistance=135})
    local out={}
    for i=1,3 do
        local d=1/(1+(i-1)*.86)
        local disk=make("Frame",board,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(d,d),
            BackgroundColor3=color,BorderSizePixel=0,BackgroundTransparency=1})
        round(disk,500);out[i]=disk
    end
    return function(k)
        for i,disk in ipairs(out)do disk.BackgroundTransparency=1-math.clamp(k,0,1)*(.034*i*i) end
    end
end
install("WorldParticles","World Particles","Объёмные частицы вокруг персонажа",function(m,opt,hud,accent,option,action)
    option("style","Форма",{"Firefly","Sakura","Stardust","Comet"},"Firefly",{"Светлячки","Сакура","Звёзды","Кометы"})
    option("amount","Плотность",{24,48,80,120},48)
    option("radius","Радиус",{12,20,32,44},20)
    option("speed","Скорость",{.5,1,1.6,2.2},1)
    option("scale","Размер",{.65,1,1.5,2},1)
    local field,origin,items,clock,elapsed=nil,nil,{},0,0
    local rng=Random.new()
    local function clear()
        if field then field:Destroy()end
        field=nil;origin=nil;table.clear(items)
    end
    local function spawn(at,i)
        local style=opt.style
        local s=rng:NextNumber(.6,1.32)*opt.scale
        local hue=accent():Lerp(white,rng:NextNumber(.04,.62))
        if style=="Sakura" then hue=C(255,144,191):Lerp(hue,.27) end
        local dim=style=="Sakura" and V(.144,.032,.27) or V(.084,.084,.084)
        local part=localPart(field,dim*s,hue,style=="Sakura" and Enum.Material.SmoothPlastic or Enum.Material.Neon)
        part.Transparency=1
        local a={p=part,offset=V(rng:NextNumber(-1,1),rng:NextNumber(-1,1),rng:NextNumber(-1,1))*opt.radius+at,
            phase=rng:NextNumber(0,2*pi),speed=rng:NextNumber(.7,1.4),s=s,age=0}
        if style=="Sakura" then
            a.fold=localPart(field,V(.11,.028,.235)*s,hue:Lerp(white,.4),Enum.Material.SmoothPlastic)
            a.fold.Transparency=1
        else
            part.Shape=Enum.PartType.Ball
            if style=="Comet" then a.tail=ribbon(part,.12*s,hue,.28,.14)
            elseif style=="Stardust" then
                a.star=localPart(field,V(.026,.42,.026)*s,white)
                a.cross=localPart(field,V(.25,.023,.023)*s,hue)
                a.star.Transparency=1;a.cross.Transparency=1
            end
            if not mobile or i%2==1 then a.light=glow(part,1.18*s,hue)end
        end
        return a
    end
    m.tick=function(dt,raw)
        elapsed=elapsed+(raw or dt)
        if elapsed<(slowFrames and .048 or .022)then return end
        local step=math.min(.1,elapsed)*opt.speed;elapsed=0;clock=clock+step
        local cam=workspace.CurrentCamera
        if not cam then return end
        local at=cam.CFrame.Position
        local r=opt.radius
        if origin and (origin-at).Magnitude>r then clear()end
        origin=at
        field=field or make("Folder",workspace,{Name="LucidAir"})
        local limit=math.min(opt.amount,mobile and 48 or 120)
        local face=cam.CFrame.Rotation
        for i=1,limit do
            local a=items[i] or spawn(at,i);items[i]=a
            local t=clock*a.speed+a.phase
            local drift=V(.51*sin(t*.71),.37*cos(t*.85)+.12,.42*sin(t))
            if opt.style=="Sakura" then drift=V(1.34+.85*sin(t),-1.6+.64*sin(t*2),.53*cos(t*.7))
            elseif opt.style=="Comet" then drift=V(5.5,-8.7,1.5)
            elseif opt.style=="Stardust" then drift=V(.18*sin(t),.27,.12*cos(t)) end
            local nextPos=a.offset+drift*step*a.speed
            local d=nextPos-at
            local function wrap(x)return (x+r)%(2*r)-r end
            if math.max(math.abs(d.X),math.abs(d.Y),math.abs(d.Z))>r then
                nextPos=at+V(wrap(d.X),wrap(d.Y),wrap(d.Z))
                if a.tail then a.tail:Clear()end
                a.age=0
            end
            a.age=a.age+step;a.offset=nextPos
            local distance=(nextPos-at).Magnitude
            local k=math.clamp(math.min((1-distance/r)*4,(distance-1.4)*.7,a.age*4),0,1)
            local blink=.48+.52*(.5+.5*sin(t*3))^2
            local pose=cf(nextPos)
            if a.fold then
                pose=pose*rot(.5*sin(t*2),t*.85,t*2.15)
                a.fold.CFrame=pose*cf(.097*a.s,.017*a.s,0)*rot(0,.14,.45)
                a.fold.Transparency=1-.91*k
            elseif a.star then
                local f=pose*face*rot(0,0,.33*sin(t))
                a.star.CFrame=f;a.cross.CFrame=f
                a.star.Transparency=1-k*blink;a.cross.Transparency=1-k*blink
            end
            a.p.CFrame=pose;a.p.Transparency=1-k*(a.fold and .95 or blink)
            if a.light then a.light(k*blink)end
            if a.tail then a.tail.Enabled=k>.15 end
        end
    end
    m.stop=clear;m.change=clear
end)

install("HitParticles","Hit Particles","Частицы при падении HP у цели",function(m,opt,hud,accent,option,action)
    option("style","Форма",{"Prism","Stars","Orbit","Embers"},"Prism",{"Призма","Звёзды","Орбита","Искры"})
    option("count","Количество",{8,14,22,32},14)
    option("scale","Размер",{.65,1,1.5,2},1)
    option("duration","Секунды",{.35,.55,.8,1.2},.55)
    option("power","Разлёт",{.65,1,1.4},1)
    local bursts={}
    local rng=Random.new()
    local function remove(i)local event=table.remove(bursts,i);event.folder:Destroy()end
    local function clear()while #bursts>0 do remove(1)end end
    local function emit(pos)
        if not opt.enabled or not workspace.CurrentCamera then return end
        while #bursts>=(mobile and 2 or 4)do remove(1)end
        local view=workspace.CurrentCamera.CFrame.Rotation
        local b={age=0,folder=make("Folder",workspace,{Name="LucidImpact"}),nodes={},pos=pos,view=view}
        table.insert(bursts,b)
        local n=math.min(opt.count,mobile and 16 or 32)
        local phase=rng:NextNumber(-pi,pi)
        local center=localPart(b.folder,V(.06,.06,.06),white)
        center.CFrame=cf(pos);center.Transparency=1
        b.light=glow(center,3.8*opt.scale,accent())
        for i=1,n do
            local angle=i*2*pi/n+phase+rng:NextNumber(-.14,.14)
            local dir=view:VectorToWorldSpace(V(cos(angle),sin(angle),rng:NextNumber(-.52,.62))).Unit
            local hue=accent():Lerp(white,rng:NextNumber(.08,.81))
            local s=opt.scale*rng:NextNumber(.63,1.33)
            local size=opt.style=="Prism" and V(.13,.25,.13) or opt.style=="Stars" and V(.064,.46,.05) or V(.105,.105,.105)
            local p=localPart(b.folder,size*s,hue)
            local node={p=p,dir=dir,angle=angle,radius=rng:NextNumber(1.12,3.55)*opt.power,s=s,size=size*s,spin=rng:NextNumber(-6,6)}
            p.CFrame=cf(pos)
            if opt.style=="Stars" then
                node.cross=localPart(b.folder,V(.36,.064,.05)*s,white)
                node.cross.CFrame=p.CFrame
            elseif opt.style=="Orbit" or opt.style=="Embers" then
                p.Shape=Enum.PartType.Ball
                ribbon(p,s*.13,hue,opt.duration*.34,.08)
            else
                ribbon(p,s*.087,hue,opt.duration*.23,.17)
            end
            b.nodes[i]=node
        end
    end
    m.burst=emit
    action("Предпросмотр",function()
        local cam=workspace.CurrentCamera
        if cam and opt.enabled then
            panel.Visible=false;launch.Visible=true
            emit(cam.CFrame.Position+cam.CFrame.LookVector*7)
        end
    end)
    m.tick=function(dt,raw)
        for i=#bursts,1,-1 do
            local b=bursts[i];b.age=b.age+(raw or dt)
            local u=b.age/opt.duration
            if u>=1 then remove(i)
            else
                local out=1-(1-u)^3
                b.light((1-u)^8)
                for _,a in ipairs(b.nodes)do
                    local t=u*a.spin
                    local pos=b.pos+a.dir*a.radius*out
                    if opt.style=="Orbit" then
                        local theta=a.angle+3.6*u
                        pos=b.pos+b.view:VectorToWorldSpace(V(cos(theta),sin(theta)*.67,.42*sin(theta*2)))*out*a.radius
                    elseif opt.style=="Embers" then pos=pos+V(.34*sin(t)*u,1.85*u*u,0)
                    else pos=pos-V(0,1.72*u*u,0)end
                    local f=cf(pos)*b.view*rot(0,0,t+a.angle)
                    a.p.CFrame=a.cross and f or f*rot(t,.7+t,.78)
                    a.p.Size=a.size*math.max(.06,1-u*u)
                    a.p.Transparency=u^2.4
                    if a.cross then
                        a.cross.CFrame=f;a.cross.Size=V(.36,.064,.05)*a.s*math.max(.06,1-u*u)
                        a.cross.Transparency=a.p.Transparency
                    end
                end
            end
        end
    end
    m.change=clear;m.stop=clear
end)

install("AfterImage","After Image","След движения · от третьего лица",function(m,opt,hud,accent,option,action)
    option("style","Материал",{"Ghost","Neon","Ice"},"Ghost",{"Тень","Неон","Лёд"})
    option("life","Секунды",{.25,.45,.7,1},.45)
    option("threshold","Скорость",{4,10,16,24},10)
    option("interval","Интервал",{.07,.12,.19,.3},.12)
    local ghosts,last,elapsed,owner={},nil,0,nil
    local function remove(i)local g=table.remove(ghosts,i);g.folder:Destroy()end
    local function clear()
        while #ghosts>0 do remove(1)end
        last=nil;elapsed=0;owner=nil
    end
    local function snapshot(body)
        while #ghosts>=(mobile and 3 or 6)do remove(1)end
        local g={folder=make("Folder",workspace,{Name="LucidEcho"}),parts={},age=0}
        table.insert(ghosts,g)
        local hue=accent()
        local material=opt.style=="Ghost" and Enum.Material.SmoothPlastic or opt.style=="Ice" and Enum.Material.Glass or Enum.Material.Neon
        for _,q in ipairs(body:GetChildren())do
            local name=q.Name:lower()
            if q:IsA("BasePart") and q.Transparency<.95 and q.LocalTransparencyModifier<.95 and
                (name=="head" or name:find("torso") or name:find("arm") or name:find("leg") or name:find("foot") or name:find("hand")) then
                local p=localPart(g.folder,q.Size*.98,hue:Lerp(white,name=="head" and .42 or .06),material)
                p.Transparency=.65;p.CFrame=q.CFrame
                g.parts[#g.parts+1]=p
            end
        end
    end
    local preview=0
    action("Предпросмотр",function()if opt.enabled then preview=2.2;panel.Visible=false;launch.Visible=true end end)
    m.tick=function(dt,raw)
        local body=char()
        local cam=workspace.CurrentCamera
        local t=body and (body:FindFirstChild("Torso") or body:FindFirstChild("UpperTorso"))
        if not t or not cam or read("cam","isFirstPerson") or (cam.CFrame.Position-t.Position).Magnitude<2 then clear();return end
        if owner~=body then clear();owner=body end
        local delta=raw or dt
        local dist=last and (last-t.Position).Magnitude or 0
        elapsed=elapsed+delta;last=t.Position
        if dist>12 then clear();return end
        if elapsed>=opt.interval and (preview>0 or dist>opt.threshold*delta) then
            snapshot(body);elapsed=0
            if preview>0 then
                for _,p in ipairs(ghosts[#ghosts].parts)do p.CFrame=p.CFrame+cam.CFrame.RightVector*(2.45*sin(preview*3))end
            end
        end
        preview=math.max(0,preview-delta)
        for i=#ghosts,1,-1 do
            local g=ghosts[i];g.age=g.age+delta
            local u=g.age/opt.life
            if u>=1 then remove(i)
            else
                for _,p in ipairs(g.parts)do
                    p.Transparency=1-.39*(1-u)^1.55
                end
            end
        end
    end
    m.stop=clear;m.change=clear
end)

install("EnchantGlint","Enchant Glint","Оружие и броня · свечение по контуру",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Материал",{"Liquid","Nebula","Glow","Frost","Rune","Prism","Pulse"},"Liquid",{"Поток","Туманность","Сияние","Иней","Руны","Призма","Пульс"})
option("strength","Яркость",{.25,.5,.8,1},.8)
option("speed","Скорость",{.5,1,1.5,2},1)
option("scale","Узор",{.5,1,1.75},1,{"Мелкий","Средний","Крупный"})
option("scope","Предметы",{"Marked","Tools"},"Tools",{"Зачарованные","Всё"})
local patterns={Liquid=true,Nebula=true,Glow=true,Frost=true}
local N=mobile and 24 or 32
local size=Vector2.new(N,N)
local floor,clamp,abs=math.floor,math.clamp,math.abs
local channel,failed,stamp,dirty=nil,false,-1,true
local faces={Enum.NormalId.Top,Enum.NormalId.Bottom,Enum.NormalId.Left,Enum.NormalId.Right,Enum.NormalId.Front,Enum.NormalId.Back}
local function detach(rec)
    for _,tile in ipairs(rec.tiles)do tile:Destroy()end
    for _,p in ipairs(rec.pixels)do p.textured=nil;p.faces=nil end
    table.clear(rec.tiles);dirty=true
end
local function dropImage()
    if channel then channel.image:Destroy();channel=nil end
    stamp=-1;dirty=true
end
-- Use the same tiled functions as the main visual script, with a single image for all local equipment.
local function byte(v) return floor(clamp(v,0,1)*255+.5) end
-- Geometry-independent sample coordinates. Retain the repeating
-- pattern and tile scale at all distances.
local angle,sines,cosines,seeds={},{},{},{}
local beam,glow={},{}
for x=0,N-1 do
    local u=x*(math.pi*2/N)
    angle[x]=u;sines[x]=sin(u);cosines[x]=cos(u)
    for y=0,N-1 do
        local seed=(x*131+y*733+x*y*47)%997
        if seed<12 then seeds[y*N+x]=seed end
    end
end
local function update(c,style,a,b,now)
    local pixels,ramp=c.pixels,c.ramp
    if c.a~=a or c.b~=b or c.style~=style then
        for j=0,127 do
            local v=j/127
            local ca=a:Lerp(b,.16+.77*v)
            local light=.83*math.max(0,(v-.72)/.28)^2
            local k=.27+.85*v
            local opacity=style=="Glow" and .13+.52*v or .66+.32*v
            ramp[j]=byte(ca.R*k+light)+byte(ca.G*k+light)*256+
                byte(ca.B*k+light)*65536+byte(opacity)*16777216
        end
        c.a=a;c.b=b;c.style=style
    end
    local t=now
    local write=buffer.writeu32
    if style=="Glow" then
        for i=0,N-1 do
            beam[i]=.56*(.5+.5*cos(angle[i]+1.55*t))^5
            glow[i]=.26+.18*sin(angle[i]+.5*t)
        end
        for y=0,N-1 do
            local row=y*N
            local offset=glow[y]
            for x=0,N-1 do
                local f=offset+beam[(x+y)%N]
                write(pixels,(row+x)*4,ramp[floor(clamp(f,0,1)*127)])
            end
        end
    elseif style=="Liquid" then
        for y=0,N-1 do
            local v=angle[y]
            local curl=sin(2*v+1.31*t)
            local stripe=2*v-1.9*t+1.13*curl
            local drift=curl+1.2*t
            local row=y*N
            for x=0,N-1 do
                local u=angle[x]
                local g=u+stripe+1.35*sin(2*u+drift)
                local f=.41+.27*sin(g+.45)+.48*(1-abs(sin(g)))^3
                write(pixels,(row+x)*4,ramp[floor(clamp(f,0,1)*127)])
            end
        end
    elseif style=="Frost" then
        for y=0,N-1 do
            local v=angle[y]
            for x=0,N-1 do
                local u=angle[x]
                local d=abs(sin(u*2+v+t*.52)+.62*cos(2*v-u-t*.41))
                local ice=math.max(0,1-5*d)^2
                local f=.34+.17*cos(u+v-t)+.18*sin(3*v-2*u+t*.91)+ice*.69
                write(pixels,(y*N+x)*4,ramp[floor(clamp(f,0,1)*127)])
            end
        end
    else
        local noise=math.noise
        local z=t*.22
        for y=0,N-1 do
            local v=angle[y]
            local wave=v+1.6*sin(2*v+1.31*t)+t*.4
            local stripe=t*.7-2*v
            local dx,dy=.4*sines[y],cosines[y]
            local row=y*N
            for x=0,N-1 do
                local u=angle[x]
                local p=sin(u+wave)
                local cloud=noise(cosines[x]+dx,sines[x]+dy,z)
                local f=.35+.30*p+.52*cloud+.16*sin(3*u+stripe+3*p)
                local seed=seeds[row+x]
                if seed then f=math.max(f,.85+.15*sin(t*2.6+seed*82)) end
                write(pixels,(row+x)*4,ramp[floor(clamp(f,0,1)*127)])
            end
        end
    end
    c.image:WritePixelsBuffer(Vector2.zero,size,pixels)
end
-- Assign the first surface of each item before filling in fine detail.
-- Keep existing textures on the unchanged hand while the other one swaps.
local lean,stress=false,0
local function bind(map,opt)
    local budget=lean and (mobile and 4 or 6) or (mobile and 7 or 12)
    local ordered={}
    for _,rec in pairs(map)do ordered[#ordered+1]=rec end
    table.sort(ordered,function(a,b)
        if a.side==b.side then return a.rank<b.rank end
        return a.side<b.side
    end)
    local chosen={}
    local function reserve(pixel)
        if not pixel or budget<=0 or chosen[pixel] then return end
        local p=pixel.part
        if p.Parent and p.Transparency<.98 and p.Size.Magnitude>.01 then
            chosen[pixel]=true;budget-=1
        end
    end
    for _,rec in ipairs(ordered)do reserve(rec.pixels[1])end
    local i=2
    while budget>0 do
        local more=false
        for _,rec in ipairs(ordered)do
            if rec.pixels[i] then more=true;reserve(rec.pixels[i])end
        end
        if not more then break end
        i+=1
    end
    for _,rec in ipairs(ordered)do
        for _,pixel in ipairs(rec.pixels)do
            if pixel.faces and not chosen[pixel] then
                for _,tile in ipairs(pixel.faces) do tile:Destroy()end
                pixel.faces=nil;pixel.textured=nil
            end
        end
        table.clear(rec.tiles)
        for _,pixel in ipairs(rec.pixels)do
            if pixel.faces then
                for _,tile in ipairs(pixel.faces)do table.insert(rec.tiles,tile)end
            end
        end
    end
    for _,rec in ipairs(ordered)do
        for _,pixel in ipairs(rec.pixels)do
            if chosen[pixel] and not pixel.faces then
                local p=pixel.part
                local l=p.Size
                local pitch=math.clamp(math.max(l.X,l.Y,l.Z)*.81,.12,1.68)*opt.scale
                pixel.faces={}
                for _,face in ipairs(faces)do
                    local tile=Instance.new("Texture")
                    table.insert(rec.tiles,tile);table.insert(pixel.faces,tile)
                    tile.Name="LucidGlint";tile.Archivable=false
                    tile.Face=face;tile.ZIndex=7
                    tile.StudsPerTileU=pitch;tile.StudsPerTileV=pitch
                    tile.Transparency=1-.89*opt.strength
                    if not pcall(function()tile.ColorMapContent=channel.content end)then tile.TextureContent=channel.content end
                    tile.Parent=p
                end
                pixel.textured=true
            end
        end
    end
end

local function draw(map,now,style,hue,opt)
    if not channel then
        local image=game:GetService("AssetService"):CreateEditableImage({Size=size})
        assert(image,"EditableImage unavailable")
        channel={image=image}
        channel.content=Content.fromObject(image);channel.pixels=buffer.create(N*N*4);channel.ramp={}
    end
    if dirty then
        bind(map,opt);dirty=false
    end
    local nextFrame=floor(now*(lean and 10 or mobile and 12 or 18)/opt.speed)
    if stamp==nextFrame then return end
    stamp=nextFrame
    local second=style=="Nebula" and C(127,221,255) or style=="Frost" and C(210,247,255) or hue:Lerp(white,.72)
    update(channel,style,black:Lerp(hue,.56),second,now)
end
local function render(map,now,style,hue,opt)
    if failed then return end
    local ok,err=pcall(draw,map,now,style,hue,opt)
    if not ok then
        failed=true;m.note="Узор недоступен · включены переливы"
        for _,rec in pairs(map)do detach(rec)end
        dropImage()
        warn("[LUCID FX] Резервный режим переливов",err)
    end
end

local map,clock,scan,refresh={},0,1,0
local function restore(pixel)
    local p=pixel.part
    if pixel.written and p.Color==pixel.written then p.Color=pixel.base end
end
local function remove(rec)
    if rec.added then rec.added:Disconnect();rec.removed:Disconnect() end
    detach(rec)
    for _,pixel in ipairs(rec.pixels)do restore(pixel)end
    if rec.star then rec.star:Destroy()end
    rec.outline:Destroy()
end
local function clear()
    for _,rec in pairs(map)do remove(rec)end
    table.clear(map);scan=1;dropImage();failed=false;clock=0;m.note="Оружие и броня · свечение по контуру"
end
onChange=clear;onStop=clear
local function marked(o)
    return o:GetAttribute("LucidEnchanted")==true or o:FindFirstChild("Glint")~=nil
end
local function visible(p)
    return p:IsA("BasePart") and p.Transparency<.98 and (p.LocalTransparencyModifier or 0)<.98
end
local function enroll(o,weapon)
    local h=make("Highlight",o,{Adornee=o,DepthMode=Enum.HighlightDepthMode.Occluded,OutlineTransparency=1,FillTransparency=1})
    local rec={outline=h,pixels={},offset=0,weapon=weapon,tiles={}}
    map[o]=rec;dirty=true
    local limit=weapon and (mobile and 36 or 64) or 1
    local function add(p)
        if not visible(p) then return end
        rec.pixels[#rec.pixels+1]={part=p,base=p.Color}
    end
    if o:IsA("BasePart") then add(o)
    else
        local function invalidate(child)
            if child:IsA("BasePart") then rec.invalid=true end
        end
        rec.added=o.DescendantAdded:Connect(invalidate)
        rec.removed=o.DescendantRemoving:Connect(invalidate)
        for _,p in ipairs(o:GetDescendants()) do
            add(p);if #rec.pixels>=limit then break end
        end
    end
    table.sort(rec.pixels,function(a,b)return a.part.Size.Magnitude>b.part.Size.Magnitude end)
    -- Project pixels into the local weapon plane. Sweep coordinates stay fixed through swings.
    local first=rec.pixels[1]
    if not first then rec.empty=true;return end
    local min,max=math.huge,-math.huge
    local longest=first.part
    for _,pixel in ipairs(rec.pixels)do
        local p=pixel.part
        if p.Size.Magnitude>longest.Size.Magnitude then longest=p end
        local q=first.part.CFrame:PointToObjectSpace(p.Position)
        pixel.u=q.Y+.56*q.X-.34*q.Z
        min=math.min(min,pixel.u);max=math.max(max,pixel.u)
    end
    for _,pixel in ipairs(rec.pixels)do pixel.u=(pixel.u-min)/math.max(.001,max-min)end
    if weapon and not patterns[opt.style] and longest.Size.Magnitude>.18 then
        local size=longest.Size
        rec.span=size.Y>=size.X and size.Y>=size.Z and V(0,size.Y,0) or
            size.X>=size.Z and V(size.X,0,0) or V(0,0,size.Z)
        rec.star=socket(longest,cf())
        rec.dust=sparkles(rec.star,accent(),0,math.clamp(size.Magnitude*.15,.055,.23),.15,.32)
    end
end
-- getShownItemModel is main-hand only. Resolve the other item separately.
local function norm(v)return (tostring(v or ""):lower():gsub("@.*",""):gsub("[^%w]",""))end
local function stackKey(s)
    if type(s)=="table" then return norm(s.itemId or s.id or s.name)end
    return norm(s)
end
local limbs={arm=true,leftarm=true,rightarm=true,righthand=true,lefthand=true,sleeve=true,skin=true}
local function modelKey(stack)
    if type(stack)~="table" or type(stack.itemId)~="string" or not M.items then return "" end
    local entry=M.items[(stack.itemId:gsub("@.*",""))]
    return norm(type(entry)=="table" and entry.heldModel or "")
end
local function hands(want,every)
    local cam=workspace.CurrentCamera
    local vm=cam and (cam:FindFirstChild("Viewmodel") or cam:FindFirstChild("ViewModel") or cam:FindFirstChild("viewmodel") or cam:FindFirstChild("Viewmodel",true))
    local shown=read("view","getShownItemModel")
    if typeof(shown)=="table" then shown=shown.model or shown.itemModel end
    if typeof(shown)~="Instance" or not shown.Parent or limbs[norm(shown.Name)] then shown=nil end
    local secondary=read("view","getShownItemModel","offhand")
    if typeof(secondary)=="table" then secondary=secondary.model or secondary.itemModel end
    if typeof(secondary)~="Instance" or not secondary.Parent or secondary==vm or secondary==shown
        or limbs[norm(secondary.Name)] or (vm and not secondary:IsDescendantOf(vm))
        or (shown and (secondary:IsDescendantOf(shown) or shown:IsDescendantOf(secondary))) then secondary=nil end
    local right=read("inv","getHandStack_5","main") or read("inv","getSelectedStack")
    local left=read("inv","getOffhandStack_5") or read("inv","getHandStack_5","offhand")
    local idL,idR=stackKey(left),stackKey(right)
    if idL=="" then idL=norm(player:GetAttribute("offhandItemId")) end
    local modelL,modelR=modelKey(left),modelKey(right)
    local function use(o,side)
        local stack=right
        if side==2 then stack=left end
        if every or marked(o) or (stack and read("glint","isEnchanted",stack)) then
            if o:IsA("Model") or o:IsA("BasePart") then want(o,true,side)
            elseif o:IsA("Folder") or o:IsA("Tool") then
                for _,p in ipairs(o:GetChildren())do
                    if p:IsA("Model") or visible(p) then want(p,true,side) end
                end
            end
        end
    end
    if shown and shown~=vm then
        local key=norm(shown.Name):gsub("^item","")
        use(shown,(idL~="" and key==idL and idR~=idL) and 2 or 1)
    end
    if secondary then use(secondary,2)end
    if not vm then return end
    local function visit(parent,inherited,depth,insideArm)
        if depth>5 then return end
        for _,o in ipairs(parent:GetChildren())do
            local group=o:IsA("Model") or o:IsA("Tool") or o:IsA("Folder")
            if (group or visible(o)) and o~=shown and o~=secondary and not (shown and shown~=vm and o:IsDescendantOf(shown)) then
                local name=norm(o.Name)
                local hand=norm(o:GetAttribute("hand") or o:GetAttribute("Hand"))
                local id=norm(o:GetAttribute("itemId") or o:GetAttribute("ItemId"))
                local side=inherited
                local arm=limbs[name] or name:find("sleeve",1,true)
                if name=="secondary" or hand=="offhand" or hand=="left" or name:find("offhand",1,true) or name:find("left",1,true) then side=2
                elseif name=="main" or name=="helditem" and not side or hand=="main" or hand=="right" or name:find("mainhand",1,true) or name:find("right",1,true) then side=1 end
                local item=id~="" and id or name:gsub("^item",""):gsub("inhand$","")
                local matchesL=idL~="" and (item==idL or item:find(idL,1,true))
                local matchesR=idR~="" and (item==idR or item:find(idR,1,true))
                if not side then
                    if matchesL or name==modelL then side=2
                    elseif matchesR or name==modelR then side=1
                    elseif name:find("totem",1,true) then side=2 end
                end
                local contains=(shown and shown~=vm and shown:IsDescendantOf(o)) or (secondary and secondary:IsDescendantOf(o))
                if contains or arm or o:IsA("Folder") then
                    if group then visit(o,side,depth+1,insideArm or arm)end
                elseif insideArm and not (matchesL or matchesR or name==modelL or name==modelR or name=="tool" or name=="helditem"
                    or name:find("item",1,true) or name:find("totem",1,true) or id~="" or marked(o)) then
                    if group then visit(o,side,depth+1,true)end
                elseif side or name:sub(1,4)=="item" or id~="" or o:IsA("Tool") or marked(o) then
                    use(o,side or (shown and shown~=vm and 2 or 1))
                elseif group then
                    -- Nested unnamed containers may hold both items.
                    visit(o,nil,depth+1)
                elseif shown==vm and parent==vm and (name=="part" or name=="handle") then
                    use(o,1)
                end
            end
        end
    end
    visit(vm,nil,1)
end

looks.eachHand=hands
-- Rebuild the first offhand binding once after the viewmodel settles.
local settled=setmetatable({},{__mode="k"})
local function rescan()
    local desired,count={},0
    local function want(o,weapon,side)
        if not o or desired[o] or (o:IsA("BasePart") and not visible(o)) or count>=(mobile and 7 or 10) then return end
        count+=1;desired[o]=true
        local rec=map[o]
        if side==2 and weapon and patterns[opt.style] and not settled[o] then
            if rec and rec.rebindAt and clock>=rec.rebindAt and #rec.tiles>0 then
                settled[o]=true
                rec.invalid=true
            end
        end
        if rec and rec.empty then
            local sample=o:IsA("BasePart") and o or o:FindFirstChildWhichIsA("BasePart",true)
            if sample and visible(sample) then rec.invalid=true end
        end
        if rec and (rec.invalid or rec.outline.Parent~=o or (rec.pixels[1] and (not rec.pixels[1].part.Parent or not visible(rec.pixels[1].part))))then
            remove(rec);map[o]=nil
        end
        if not map[o] then enroll(o,weapon)end
        local active=map[o]
        if side==2 and not settled[o] and not active.rebindAt then active.rebindAt=clock+.65 end
        active.side=side or (weapon and 3 or 4)
        active.rank=count
        active.offset=weapon and 0 or count*.074
    end
    local c=not read("cam","isFirstPerson") and char()
    local every=opt.scope=="Tools"
    hands(want,every)
    if c then
        for _,o in ipairs(c:GetChildren())do
            if o:IsA("Tool") or o:IsA("Accessory") then
                if marked(o) or every and o:IsA("Tool") then want(o:FindFirstChild("Handle"),true)end
            elseif (o:IsA("BasePart") or o:IsA("Model")) and marked(o) then want(o,false)end
        end
        local armor=c:FindFirstChild("Armor") or c:FindFirstChild("Armor",true)
        if armor then
            for _,p in ipairs(armor:GetDescendants())do
                if p:IsA("BasePart") and (every or marked(p) or marked(armor))then want(p,false) end
                if count>=(mobile and 7 or 10) then break end
            end
        end
    end
    for o,rec in pairs(map)do
        if not desired[o] or not o.Parent or rec.outline.Parent~=o or
            (#rec.pixels>0 and not rec.pixels[1].part.Parent) then
            remove(rec);map[o]=nil
        end
    end
end
onTick=function(dt)
    clock+=dt;scan+=dt;refresh+=dt
    if slowFrames~=lean then
        stress+=dt
        if stress>=(lean and 3 or .65) then lean=slowFrames;stress=0;dirty=true end
    else stress=0 end
    if scan>=.12 then scan=0;rescan()end
    local interval=slowFrames and 1/12 or (mobile and 1/20 or 1/30)
    if refresh<interval and not (dirty and not failed and patterns[opt.style] and next(map)) then return end
    refresh=math.clamp(refresh-interval,0,interval*.5)
    if not next(map) then if channel then dropImage()end;return end
    local hue=accent()
    local style=opt.style
    local shader=patterns[style]
    local now=clock*opt.speed
    if shader and next(map) then render(map,now,style,hue,opt) elseif channel then dropImage() end
    local prism=style=="Prism"
    local rune=opt.style=="Rune"
    local tint=prism and hue:Lerp(Color3.fromHSV(now*.115%1,.68,1),.56) or hue
    local high=tint:Lerp(white,.69)
    local cycle=now*(rune and .61 or .46)
    for o,rec in pairs(map) do
        if not o.Parent then remove(rec);map[o]=nil
        else
            local phase=(cycle+rec.offset)%1
            if shader then phase=(now*.46+rec.offset)%1 end
            local crest=(.5+.5*sin(now*5-rec.offset*7))^3
            local h=rec.outline
            if rec.hue~=tint then h.FillColor=tint;h.OutlineColor=high;rec.hue=tint end
            h.FillTransparency=1-opt.strength*(#rec.tiles>0 and .08 or .14+.24*crest)
            h.OutlineTransparency=1-opt.strength*((rune and .88 or .54)+.22*crest)
            for _,pixel in ipairs(rec.pixels)do
                local p=pixel.part
                if p.Parent then
                    if p.Color~=pixel.written then pixel.base=p.Color end
                    local d=math.abs(phase*1.64-.32-pixel.u)
                    local weight
                    local light=high
                    if shader then
                        local u=pixel.u*6.283+rec.offset*4
                        local v=now*2-u
                        if style=="Liquid" then
                            local w=sin(v+1.4*sin(u*2+now))
                            weight=.14+.25*(w+1)+.33*(1-math.abs(w))^3
                        elseif style=="Nebula" then
                            weight=.35+.26*sin(v)+.23*cos(3*u+now)
                            light=hue:Lerp(C(182,140,255),.54+.34*sin(v))
                        elseif style=="Frost" then
                            weight=.11+.8*math.abs(cos(v+sin(u*3)))^8
                        else weight=.1+.83*(.5+.5*cos(v))^5 end
                        weight=math.max(0,weight)*(pixel.textured and .19 or 1)
                    elseif prism then weight=math.max(0,1-d*4.2)^2
                    elseif rune then weight=math.max(0,1-math.abs(d-.13)*15)
                    else weight=crest end
                    if weight>.005 then
                        p.Color=pixel.base:Lerp(light,opt.strength*weight*.79)
                        pixel.written=p.Color
                    elseif pixel.written then restore(pixel);pixel.written=nil end
                end
            end
            if rec.star and rec.star.Parent then
                rec.star.Position=rec.span*(phase-.5)
                local step=math.floor(phase*(rune and 6 or 3))
                if step~=rec.step then rec.step=step;rec.dust:Emit(1)end
            end
        end
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

-- Shared, read-only view of the two rendered items.
do
local function itemsInHands()
    local out={}
    local camera=workspace.CurrentCamera
    local function consider(o,_,side)
        if not o or not o.Parent or (side~=1 and side~=2) then return end
        local pieces,main,weight={},nil,0
        local function collect(p)
            if not p:IsA("BasePart") or p.Transparency>=.98 or p.LocalTransparencyModifier>=.98 or
                p.Name=="LineAnchor" or p.Name=="HumanoidRootPart" then return end
            if #pieces>=96 then return end
            pieces[#pieces+1]=p
            local d=p.Size.Magnitude
            if d>weight then main=p;weight=d end
        end
        if o:IsA("BasePart") then collect(o) else
            for _,p in ipairs(o:GetDescendants())do collect(p) end
        end
        if not main then return end
        local view=camera and main:IsDescendantOf(camera)
        local score=weight+(view and 1000 or 0)
        if not out[side] or score>out[side].score then
            out[side]={main=main,parts=pieces,view=view,source=o,score=score,side=side}
        end
    end
    looks.eachHand(consider,true)
    local equipment=read("equipment","findEquipmentModel",player)
    if typeof(equipment)=="Instance" then
        if not out[1] then consider(equipment:FindFirstChild("HeldItem"),true,1)end
        if not out[2] then consider(equipment:FindFirstChild("OffhandItem"),true,2)end
    end
    if not out[1] and player.Character then consider(player.Character:FindFirstChildOfClass("Tool"),true,1) end
    return out
end

install("HandTrail","Hand Trail","Шлейф за предметом при движении",function(m,opt,hud,accent,option,action)
    option("side","Рука",{1,2,3},1,{"Правая","Левая","Обе"})
    option("style","Лента",{"Silk","Split","Ember"},"Silk",{"Шёлк","Двойная","Искры"})
    option("life","Секунды",{.1,.18,.27,.4},.18)
    option("width","Ширина",{.45,.75,1,1.5},.75)
    option("trigger","Движение",{.11,.42,1.1},.42,{"Любое","Взмах","Резкое"})
    local channels,items={},{}
    local scan,age,demo=0,0,0
    local function drop(side)
        local e=channels[side]
        if e then e.anchor:Destroy();channels[side]=nil end
    end
    local function clear()
        drop(1);drop(2);items={};scan=0;demo=0
    end
    local function create(side,source,space)
        local anchor=localPart(workspace,V(.025,.025,.025),white)
        anchor.Name="LucidHandTrail";anchor.Transparency=1
        local e={anchor=anchor,source=source,space=space,points={},rows={},lastAt=-1,lastSpark=-1}
        channels[side]=e
        local n=mobile and 7 or 13
        local hue=accent()
        local function layer(offset,width,color,opacity)
            local row={offset=offset,width=width,nodes={},lines={}}
            e.rows[#e.rows+1]=row
            for i=1,n+1 do row.nodes[i]=socket(anchor,cf())end
            for i=1,n do
                local t=(i-1)/n
                local a=1-(1-t)^1.55*opacity
                local b=1-(1-i/n)^1.55*opacity
                row.lines[i]=make("Beam",anchor,{Name="Silk",Attachment0=row.nodes[i],Attachment1=row.nodes[i+1],
                    Enabled=false,FaceCamera=true,Segments=1,LightInfluence=0,LightEmission=.83,
                    Color=ColorSequence.new(color:Lerp(white,.38*(1-t)),color),
                    Transparency=NumberSequence.new(a,b)})
            end
        end
        if opt.style=="Split" then
            layer(-.32,.24,hue,.95);layer(.32,.14,hue:Lerp(white,.65),.9)
        else
            layer(0,1.2,hue,.38);layer(0,.29,hue:Lerp(white,.48),.94)
        end
        if opt.style=="Ember" then
            e.tip=socket(anchor,cf());e.spark=sparkles(e.tip,hue,0,.066,.61,.16)
        end
        return e
    end
    local function update(side,cam)
        local item=items[side]
        local object=item and item.main
        local point,axis,unit,space,source
        if demo>0 then
            local q=(side==2 and -1 or 1)
            local phase=demo*5
            space=true;source="demo";unit=.65
            point=V(q*(.68+.46*sin(phase)),.23*sin(phase*2)-.08,-2.8)
            axis=V(cos(phase),sin(phase),0)
        elseif object and object.Parent and object.Transparency<.98 and object.LocalTransparencyModifier<.98 then
            space=item.view;source=object
            local pose=space and cam.CFrame:ToObjectSpace(object.CFrame) or object.CFrame
            local s=object.Size
            unit=math.max(s.X,s.Y,s.Z)
            local x,y,z=s.X,s.Y,s.Z
            if x>=y and x>=z then axis=pose.RightVector
            elseif y>=z then axis=pose.UpVector else axis=pose.LookVector end
            point=pose.Position+axis*(unit*.39)
        else drop(side);return end
        local e=channels[side]
        if e and (e.source~=source or e.space~=space) then drop(side);e=nil end
        e=e or create(side,source,space)
        local origin=space and cam.CFrame or cf(point)
        e.anchor.CFrame=origin
        local history=e.points
        local n=#e.rows[1].lines
        local width=math.clamp(unit*.143,.028,.43)*opt.width
        if age-e.lastAt>=opt.life/n*.86 then
            local d=e.last and (point-e.last).Magnitude or 0
            local delta=age-e.lastAt
            if d>math.max(unit*1.35,.8) or delta>opt.life then table.clear(history)end
            if e.last and d>unit*opt.trigger*delta and d<=math.max(unit*1.35,.8) then
                if #history==0 then history[1]={point=e.last,axis=axis,at=e.lastAt} end
                table.insert(history,1,{point=point,axis=axis,at=age})
                if e.spark and age-e.lastSpark>.042 then
                    e.tip.Position=space and point or V(0,0,0)
                    e.spark:Emit(1);e.lastSpark=age
                end
            end
            e.last=point;e.lastAt=age
        end
        while #history>0 and (age-history[#history].at>=opt.life or #history>n+1) do table.remove(history)end
        for _,row in ipairs(e.rows)do
            for i,q in ipairs(history)do
                row.nodes[i].Position=(space and q.point or q.point-point)+q.axis*(row.offset*width)
            end
            for i,line in ipairs(row.lines)do
                local a,b=history[i],history[i+1]
                if b then
                    line.Width0=width*row.width*(1-(age-a.at)/opt.life)
                    line.Width1=width*row.width*(1-(age-b.at)/opt.life)
                    line.Enabled=true
                elseif line.Enabled then line.Enabled=false end
            end
        end
    end
    action("Предпросмотр",function()
        if opt.enabled then clear();demo=2.6;panel.Visible=false;launch.Visible=true end
    end)
    m.tick=function(dt,raw)
        local cam=workspace.CurrentCamera
        if not cam then clear();return end
        local elapsed=raw or dt
        age=age+elapsed;scan=scan-elapsed;demo=math.max(0,demo-elapsed)
        if scan<=0 and demo<=0 then items=itemsInHands();scan=.12 end
        for side=1,2 do
            if opt.side==3 or opt.side==side then update(side,cam)else drop(side)end
        end
    end
    m.stop=clear;m.change=clear
end)

install("WeaponInspect","Weapon Inspect","J · осмотр предмета",function(m,opt,hud,accent,option,action)
    option("key","Клавиша",{"J","K","B","V","P","F4"},"J")
    option("side","Рука",{0,1,2},0,{"Авто","Правая","Левая"})
    option("turn","Вращение",{0,.45,.95,1.65},.45,{"Вручную","Плавно","Обычно","Быстро"})
    option("zoom","Масштаб",{.8,1,1.15,1.32},1)
    option("touch","Кнопка",{true,false},mobile,{"Да","Нет"})
    local open=button(hud,"3D",U(13,112),U(44,34))
    open.Name="InspectButton"
    local card=make("Frame",hud,{Name="InspectCard",Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),
        Size=U(332,354),BackgroundColor3=C(12,18,32),BackgroundTransparency=.055,BorderSizePixel=0,Visible=false})
    round(card,20)
    local rim=make("UIStroke",card,{Thickness=1.2,Transparency=.28})
    local scale=make("UIScale",card,{Scale=fit()})
    local heading=label(card,"",15,U(19,8),U(244,34));heading.TextXAlignment=Enum.TextXAlignment.Left
    local close=button(card,"×",U(285,8),U(36,34));close.TextSize=20
    local canvas=make("Frame",card,{Position=U(12,48),Size=U(308,242),BorderSizePixel=0,BackgroundColor3=C(24,36,55),ClipsDescendants=true})
    round(canvas,14)
    local wash=make("UIGradient",canvas,{Rotation=65})
    for i=1,3 do
        local size=82+i*55
        local ring=make("Frame",canvas,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=U(size,size),BackgroundTransparency=1})
        round(ring,150);make("UIStroke",ring,{Color=white,Transparency=.89+.016*i,Thickness=1})
    end
    local view=make("ViewportFrame",canvas,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=true,
        Ambient=C(190,197,213),LightColor=C(255,251,242),LightDirection=V(-.4,-.9,-1)})
    local camera=make("Camera",view,{FieldOfView=36})
    view.CurrentCamera=camera
    local world=make("WorldModel",view,{Name="ItemStage"})
    local help=label(canvas,"",12,U(12,88),U(284,66));help.TextWrapped=true;help.Visible=false
    local prev=button(card,"‹",U(14,300),U(42,40));prev.TextSize=21
    local nextHand=button(card,"›",U(276,300),U(42,40));nextHand.TextSize=21
    local mode=label(card,"",13,U(60,296),U(212,25))
    local hint=label(card,"Поверни мышью или пальцем",11,U(48,319),U(236,19));hint.TextColor3=C(181,196,217)
    local item,side,drag,start,yaw,pitch,distance,rest,basis,opened
    local function destroy()
        if item then item:Destroy();item=nil end
        drag=nil;start=nil
    end
    local function stop()card.Visible=false;destroy()end
    local function display(which)
        destroy()
        local pair=itemsInHands()
        side=which==0 and (pair[1] and 1 or pair[2] and 2 or 1) or which
        local src=pair[side]
        heading.Text="Осмотр предмета"
        mode.Text=side==1 and "Правая рука" or "Левая рука"
        help.Visible=true;help.Text="Предмет не виден. Возьми его в руку или переключи вид камеры."
        yaw=-.35;pitch=.12;rest=0;opened=0
        if not src then return end
        local obj=src.main
        local name=player:GetAttribute(side==1 and "heldItemId" or "offhandItemId")
        if type(name)~="string" or name=="" then name=src.source.Name end
        name=name:gsub("@.*",""):gsub("^item(%u)","%1"):gsub("_"," "):gsub("(%l)(%u)","%1 %2")
        heading.Text=name:sub(1,1):upper()..name:sub(2)
        item=make("Model",world,{Name="Preview"})
        local base=obj.CFrame
        local count=0
        for _,p in ipairs(src.parts)do
            local ok,copy=pcall(function()return p:Clone()end)
            if ok and copy then
                -- Retain only visual children before the copy enters the preview.
                for _,q in ipairs(copy:GetDescendants())do
                    if q.Name=="LucidGlint" or not (q:IsA("DataModelMesh") or q:IsA("SurfaceAppearance") or q:IsA("Decal") or q:IsA("Texture")) then
                        q:Destroy()
                    end
                end
                copy.Anchored=true;copy.CanCollide=false;copy.CanQuery=false;copy.CanTouch=false
                copy.LocalTransparencyModifier=0
                copy.CFrame=base:ToObjectSpace(p.CFrame)
                copy.Parent=item
                count=count+1
            end
        end
        if count==0 then destroy();help.Text="Модель недоступна для копирования.";return end
        local bounds,size=item:GetBoundingBox()
        item.WorldPivot=cf(bounds.Position)
        basis=cf()
        if size.X<size.Y and size.X<size.Z then basis=rot(0,pi/2,0)
        elseif size.Y<size.Z and size.Y<size.X then basis=rot(pi/2,0,0)end
        distance=math.max(.04,size.Magnitude*.55)/math.sin(math.rad(camera.FieldOfView*.5))
        help.Visible=false
    end
    local function toggle()
        if not opt.enabled then return end
        if card.Visible then stop();return end
        panel.Visible=false;launch.Visible=true
        card.Visible=true
        local ok,err=pcall(display,opt.side)
        if not ok then stop();warn("[LUCID] Inspect",err)end
    end
    local function swap()
        if card.Visible then display(side==1 and 2 or 1) end
    end
    connect(close.Activated,stop);connect(open.Activated,toggle)
    connect(prev.Activated,swap);connect(nextHand.Activated,swap)
    action("Осмотреть предмет",toggle)
    connect(Input.InputBegan,function(input,processed)
        if not opt.enabled or not screen.Enabled or Input:GetFocusedTextBox()then return end
        if input.KeyCode==Enum.KeyCode.Escape and card.Visible then stop()
        elseif not processed and input.KeyCode==Enum.KeyCode[opt.key] then toggle()end
    end)
    connect(view.InputBegan,function(input)
        local k=input.UserInputType
        if card.Visible and (k==Enum.UserInputType.MouseButton1 or k==Enum.UserInputType.Touch)then
            drag=input;start=input.Position
        end
    end)
    connect(Input.InputChanged,function(input)
        if not drag or not item or not start then return end
        if drag==input or (drag.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement) then
            local d=input.Position-start;start=input.Position
            yaw=yaw+d.X*.017;pitch=math.clamp(pitch+d.Y*.013,-1.45,1.45);rest=1.7
        end
    end)
    connect(Input.InputEnded,function(input)
        if drag==input or input.UserInputType==Enum.UserInputType.MouseButton1 then drag=nil;start=nil end
    end)
    m.tick=function(dt)
        if not card.Visible then return end
        if panel.Visible or not screen.Enabled then stop();return end
        opened=math.min(1,opened+dt*5)
        local size=hud.AbsoluteSize
        scale.Scale=math.max(.3,math.min(fit(),(size.X-18)/332,(size.Y-20)/354))*(1-.09*(1-opened)^3)
        if not item then return end
        rest=math.max(0,rest-dt)
        if not drag and rest==0 then yaw=yaw+dt*opt.turn end
        item:PivotTo(rot(pitch,yaw,0)*basis)
        camera.CFrame=cf(0,0,distance*(1+.25*(1-opened)^3)/opt.zoom)
    end
    m.stop=stop
    m.change=function()
        stop();open.Visible=opt.touch
        rim.Color=accent();open.TextColor3=accent();mode.TextColor3=accent()
        wash.Color=ColorSequence.new(accent():Lerp(white,.72),C(67,83,120))
        m.note=opt.key.." · осмотр и вращение предмета"
    end
end)
end

end

-- Compact, passive HUD surfaces use the same material as the island.
local originalLabel=label
local function label(parent,text,size,pos,extent)
    local t=originalLabel(parent,text,size,pos,extent)
    t.TextStrokeColor3=C(6,11,20);t.TextStrokeTransparency=.63
    return t
end
local ink=C(10,12,17)
local muted=C(201,211,227)
local function capsule(parent,pos,extent)
    local f=make("Frame",parent,{Position=pos,Size=extent,BackgroundColor3=ink,BorderSizePixel=0,BackgroundTransparency=.055})
    round(f,100)
    plate(f,"hud",nil,100)
    return f
end
local function pip(parent,x,y,tint)
    local p=make("Frame",parent,{Position=U(x,y),Size=U(6,6),BorderSizePixel=0,BackgroundColor3=tint})
    round(p,6);return p
end

do
local function container(name)
    local root=pg:FindFirstChild("Hud")
    local frame=root and root:FindFirstChild(name)
    return frame and frame:FindFirstChild("Container")
end
local function rounded(o,radius,own,set)
    local corner=o:FindFirstChildOfClass("UICorner")
    if corner then set(corner,"CornerRadius",UDim.new(0,radius))else own(round(o,radius))end
end
local function nativeSkin(m,opt,find,build,update)
    local set,own,restore=changes()
    local current,view,elapsed=nil,nil,1
    local function clear()
        restore();current=nil;view=nil;elapsed=1
    end
    m.stop=clear;m.change=clear
    m.tick=function(dt)
        elapsed+=dt
        if elapsed>.32 or (current and not current.Parent)then
            local o=find()
            if o~=current or (o and not view) then
                clear();current=o
                if o then view=build(o,set,own)end
            end
            elapsed=0
        end
        if current and view and update then update(view,dt,set)end
    end
end
install("Hotbar","Custom Hotbar","Девять слотов и вторая рука",function(m,opt,hud,accent,option)
    option("style","Материал",{"Glass","Dark","Line"},"Glass",{"Стекло","Графит","Линия"})
    option("speed","Подсветка",{9,17,32},17)
    local function build(c,set,own)
        local tint=accent()
        local alpha=opt.style=="Dark" and .08 or opt.style=="Glass" and .33 or .6
        local function glassFrame(frame)
            if frame:IsA("ImageLabel") or frame:IsA("ImageButton")then set(frame,"ImageTransparency",1)end
            set(frame,"BackgroundColor3",ink)
            set(frame,"BackgroundTransparency",alpha)
            set(frame,"BorderSizePixel",0)
            rounded(frame,9,own,set)
            own(make("UIStroke",frame,{Thickness=1,Color=white,Transparency=.69}))
            if not frame:FindFirstChildOfClass("UIGradient")then
                own(make("UIGradient",frame,{Color=ColorSequence.new(white,C(140,179,214)),Rotation=86,Transparency=transparency({0,.17,.22,0,1,.04})}))
            end
        end
        glassFrame(c)
        local sel=c:FindFirstChild("Selector")
        local off=c:FindFirstChild("Offhand")
        local picture=off and off:FindFirstChild("Picture")
        local outline=off and off:FindFirstChild("Outline")
        -- The left slot is a separate crop of the vanilla hotbar atlas.
        -- Keep Item, TotemHint and all native touch targets in place.
        if off and off:IsA("GuiObject") then
            local surface=picture and picture:IsA("GuiObject") and picture or off
            glassFrame(surface)
            if outline and outline:IsA("GuiObject") then set(outline,"Visible",false)end
            if picture then
                for _,obj in ipairs(picture:GetDescendants())do
                    if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then set(obj,"ImageTransparency",1)end
                end
            end
        end
        if sel then
            local function hide(o)
                if o:IsA("GuiObject") then set(o,"BackgroundTransparency",1)end
                if o:IsA("ImageLabel") or o:IsA("ImageButton")then set(o,"ImageTransparency",1)end
                if o:IsA("UIStroke")then set(o,"Enabled",false)end
            end
            hide(sel)
            for _,o in ipairs(sel:GetDescendants())do hide(o)end
        end
        -- Selector.Size precedes UIAspectRatioConstraint and may span the whole bar.
        local mark=own(make("Frame",c,{Name="LucidSelection",Active=false,Visible=false,
            AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,BackgroundColor3=tint,BackgroundTransparency=.82,
            Size=UDim2.fromScale(19/182,.87),ZIndex=c.ZIndex+1}))
        round(mark,7)
        if opt.style~="Line" then make("UIStroke",mark,{Color=tint,Thickness=1.5,Transparency=.12}) end
        local stripe=make("Frame",mark,{Name="Underline",Position=UDim2.fromScale(.21,.89),
            Size=UDim2.fromScale(.58,.062),BackgroundColor3=tint,BorderSizePixel=0,ZIndex=mark.ZIndex})
        round(stripe,5)
        for i=1,8 do
            own(make("Frame",c,{Name="LucidDivider",Size=UDim2.new(0,1,.46,0),Position=UDim2.fromScale((1+20*i)/182,.27),BackgroundColor3=white,BackgroundTransparency=.81,BorderSizePixel=0}))
        end
        return {c=c,selector=sel,mark=mark,off=off,picture=picture,outline=outline,probe=0,flash=0}
    end
    nativeSkin(m,opt,function()return container("Hotbar")end,build,function(v,dt)
        local c,sel=v.c,v.selector
        v.probe+=dt
        if v.probe>=.25 or (sel and sel.Parent~=c) or (v.off and v.off.Parent~=c) then
            v.probe=0
            local off=c:FindFirstChild("Offhand")
            if c:FindFirstChild("Selector")~=sel or off~=v.off or (off and
                (off:FindFirstChild("Picture")~=v.picture or off:FindFirstChild("Outline")~=v.outline)) then
                m.change();return
            end
        end
        local slot=read("inv","getSelectedSlot_5")
        local width=c.AbsoluteSize.X
        if type(slot)~="number" or slot%1~=0 or slot<1 or slot>9 then
            if sel and width>0 then
                local w=sel.AbsoluteSize.X
                local center=(sel.AbsolutePosition.X-c.AbsolutePosition.X+.5*w)/width
                if w>0 and w<width*.18 and center>=0 and center<=1 then
                    slot=math.clamp(math.round((center*182-11)/20)+1,1,9)
                else
                    local x=sel.Position.X
                    local design=c.Size.X.Offset
                    local offset=x.Offset/(design>0 and design or width)
                    slot=math.clamp(math.round((x.Scale+offset)*182/20)+1,1,9)
                end
            else slot=v.slot end
        end
        local show=slot~=nil and (not sel or sel.Visible)
        if v.mark.Visible~=show then v.mark.Visible=show end
        if not show then return end
        if slot~=v.slot or width~=v.width or v.probe==0 then
            local x=(11+20*(slot-1))/182
            local cell=c:FindFirstChild("Item"..slot)
            if cell and cell:IsA("GuiObject") and width>0 and cell.AbsoluteSize.X>0 then
                local measured=(cell.AbsolutePosition.X-c.AbsolutePosition.X+.5*cell.AbsoluteSize.X)/width
                if math.abs(measured-x)<1.6/182 then x=measured end
            end
            if v.x~=x then v.mark.Position=UDim2.fromScale(x,.5);v.x=x end
            if v.slot~=slot then v.flash=1 end
            v.slot=slot;v.width=width
        end
        if v.flash>0 then
            v.flash=math.max(0,v.flash-dt*opt.speed*.34)
            v.mark.BackgroundTransparency=.82-.22*v.flash*v.flash
        end
    end)
end)
install("Scoreboard","Custom Scoreboard","Статистика и статус боя из игрового табло",function(m,opt,hud,accent,option)
    option("style","Вид",{"Glass","Compact","Dark"},"Glass",{"Стекло","Компакт","Графит"})
    option("scale","Размер",{.8,1,1.15},1)
    local function build(c,set,own)
        local list={}
        for _,k in ipairs({"Level","Progress","Gold","Kills","Killstreak","Playtime","Group","Status"})do
            local row=c:FindFirstChild(k)
            local main=row and row:FindFirstChild("main")
            if main and main:IsA("TextLabel")then
                table.insert(list,{key=k,row=row,source=main})
            end
        end
        if #list==0 then return end
        for _,o in ipairs(c:GetDescendants())do
            if o:IsA("TextLabel")then set(o,"TextTransparency",1);set(o,"TextStrokeTransparency",1)end
            if o:IsA("ImageLabel")then set(o,"ImageTransparency",1)end
            if o:IsA("GuiObject")then set(o,"BackgroundTransparency",1)end
        end
        set(c,"BackgroundTransparency",1)
        if c:IsA("ImageLabel")then set(c,"ImageTransparency",1)end
        local panel=own(make("Frame",c,{Name="LucidBoard",Size=U(196,172),BackgroundColor3=ink,BorderSizePixel=0,BackgroundTransparency=.1,ZIndex=(c.ZIndex or 1)+4}))
        round(panel,15);plate(panel,"hud",nil,15);glass.panes[panel].kind="board"
        tune(panel,ink,.12,opt.style=="Dark" and -.34 or -.06)
        local scale=make("UIScale",panel,{Scale=opt.scale})
        local title=c:FindFirstChild("Title")
        local source=title and title:FindFirstChild("TextLabel")
        local tag=label(panel,"",13,U(13,5),U(169,22));tag.TextXAlignment=Enum.TextXAlignment.Left;tag.TextColor3=accent();tag.ZIndex=panel.ZIndex+1
        for _,row in ipairs(list)do
            row.line=label(panel,"",12,U(12,30),U(172,18))
            row.line.TextXAlignment=Enum.TextXAlignment.Left;row.line.RichText=true;row.line.ZIndex=tag.ZIndex
        end
        return {list=list,title=tag,source=source,panel=panel,scale=scale,c=c}
    end
    local elapsed=1
    nativeSkin(m,opt,function()return container("Scoreboard")end,build,function(v,dt)
        elapsed+=dt;if elapsed<.2 then return end;elapsed=0
        v.title.Text=v.source and (v.source.ContentText or v.source.Text) or "LUCID"
        local y=29
        for _,row in ipairs(v.list)do
            local text=row.source.Text
            local visible=row.row.Visible and row.source.Visible and text~="" and (opt.style~="Compact" or row.key~="Group" and row.key~="Progress" and row.key~="Playtime")
            if row.line.Visible~=visible then row.line.Visible=visible end
            if visible then
                if row.line.Text~=text then row.line.Text=text end
                if row.y~=y then row.line.Position=U(12,y);row.y=y end
                y+=19
            end
        end
        if v.y~=y then v.panel.Size=U(196,y+9);v.y=y end
        v.scale.Scale=math.min(opt.scale,math.max(.55,v.c.AbsoluteSize.X/196),math.max(.55,v.c.AbsoluteSize.Y/(y+9)))
    end)
end)
end

install("Keystrokes","Keystrokes","Движение и нажатия за секунду",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("layout","Вид",{"Full","Compact","Keys"},"Full",{"Клавиши + CPS","Только CPS","Клавиши"})
option("size","Размер",{.75,1,1.25},1)
local card=capsule(hud,U(12,114),U(202,38))
local us=make("UIScale",card,{Scale=fit()})
local keys={}
for i,k in ipairs({"W","A","S","D"})do
    local cell=label(card,k,13,U(6+(i-1)*29,6),U(26,26))
    cell.BackgroundTransparency=1;cell.BorderSizePixel=0;round(cell,13)
    keys[k]={view=cell,alpha=0}
end
local separator=make("Frame",card,{Position=U(125,12),Size=U(1,14),BackgroundColor3=muted,BackgroundTransparency=.65,BorderSizePixel=0})
local cps=label(card,"",12,U(130,0),U(65,38))
local taps,lastScan={},0
connect(Input.InputBegan,function(i)
    if not opt.enabled or panel.Visible or Input:GetFocusedTextBox()then return end
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        if #taps<100 then taps[#taps+1]=os.clock()end
    end
end)
onChange=function()
    local compact=opt.layout=="Compact"
    card.Size=U(compact and 84 or opt.layout=="Keys" and 125 or 202,38)
    separator.Visible=opt.layout=="Full";cps.Visible=opt.layout~="Keys"
    cps.Position=U(compact and 9 or 130,0)
    for _,v in pairs(keys)do v.view.Visible=not compact;v.alpha=0;v.tint=nil end
    table.clear(taps);lastScan=.04
end
onTick=function(dt)
    lastScan+=dt;if lastScan<.032 then return end
    local blend=1-math.exp(-lastScan*22);lastScan=0
    local now=os.clock();while taps[1] and now-taps[1]>1 do table.remove(taps,1)end
    local scale=fit()*opt.size
    us.Scale=math.min(scale,math.max(.6,(hud.AbsoluteSize.X-24)/card.Size.X.Offset))
    cps.Text=#taps..(Input.TouchEnabled and " кас/с" or " CPS")
    cps.TextColor3=#taps>0 and accent() or muted
    if opt.layout=="Compact" then return end
    local forward,right=0,0
    if Input.TouchEnabled then
        local h=humanoid(char())
        local camera=workspace.CurrentCamera
        local dir=read("move","getMoveDirection") or h and h.MoveDirection
        if typeof(dir)=="Vector2" then forward=-dir.Y;right=dir.X
        elseif typeof(dir)=="Vector3" and camera then
            forward=dir:Dot(camera.CFrame.LookVector);right=dir:Dot(camera.CFrame.RightVector)
        end
    end
    local active={W=forward>.24,S=forward<-.24,A=right<-.24,D=right>.24}
    for k,v in pairs(keys)do
        local pressed=active[k] or Input:IsKeyDown(Enum.KeyCode[k])
        local old=v.alpha
        local a=v.alpha+((pressed and 1 or 0)-v.alpha)*blend
        v.alpha=a<.01 and 0 or a>.99 and 1 or a
        if v.tint~=accent() or old~=v.alpha then
            v.tint=accent();v.view.BackgroundColor3=v.tint
            v.view.BackgroundTransparency=1-v.alpha
            v.view.TextColor3=white:Lerp(ink,v.alpha)
        end
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("PotionHUD","Potion HUD","Активные эффекты и время действия",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Вид",{"Cards","Compact"},"Cards",{"Капсулы","Компакт"})
option("size","Размер",{.75,1,1.2},1)
local box=make("Frame",hud,{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-12,0,104),Size=U(184,300),BackgroundTransparency=1})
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
    local folder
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
    if not effects then
        local model=char()
        folder=player:FindFirstChild("LucidEffects") or (model and model:FindFirstChild("LucidEffects"))
    end
    if not effects and folder then for _,o in ipairs(folder:GetChildren())do
        local at=o:GetAttribute("ExpiresAt")
        if type(at)=="number" and at>now then items[#items+1]={o.Name,at-now,o:GetAttribute("Level")}end
    end end
    if preview>0 then items={{"Скорость",preview,2},{"Регенерация",preview+4,1}}end
    table.sort(items,function(a,b)if a[2]==b[2] then return tostring(a[1])<tostring(b[1]) end;return a[2]<b[2]end)
    local seen={}
    local count=math.min(8,#items)
    local narrow=hud.AbsoluteSize.X<535
    local top=narrow and all.Keystrokes.opt.enabled and 164 or 104
    box.Position=UDim2.new(1,-12,0,top)
    local height=hud.AbsoluteSize.Y
    if count>0 and height>top then
        us.Scale=math.min(us.Scale,(height-top-4)/(count*(opt.style=="Cards" and 40 or 32)))
    end
    for i=1,count do
        local item=items[i];local key=item[1];seen[key]=true
        local r=rows[key]
        if not r then
            local large=opt.style=="Cards"
            local f=capsule(box,U(0,0),U(184,large and 36 or 28))
            local pin=pip(f,13,large and 13 or 11,accent())
            local a=label(f,"",12,U(26,0),U(98,large and 31 or 28));a.TextXAlignment=Enum.TextXAlignment.Left
            local b=label(f,"",12,U(126,0),U(44,large and 31 or 28));b.TextXAlignment=Enum.TextXAlignment.Right
            local line=make("Frame",f,{BackgroundColor3=accent(),BorderSizePixel=0,Position=U(26,28),Size=U(0,2),Visible=large})
            round(line,2)
            r={frame=f,a=a,b=b,line=line,initial=item[2],pin=pin};rows[key]=r
        end
        local sec=math.ceil(item[2])
        local color=sec<=5 and C(255,154,120) or accent()
        r.initial=math.max(r.initial,item[2]);r.line.Size=U(138*item[2]/r.initial,2)
        r.frame.LayoutOrder=i;r.a.Text=tostring(key)..(type(item[3])=="number" and item[3]>1 and " "..item[3] or "")
        r.b.TextColor3=sec<=5 and color or muted
        r.line.BackgroundColor3=color;r.pin.BackgroundColor3=color
        r.b.Text=string.format("%d:%02d",math.floor(sec/60),sec%60)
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
option("position","Позиция",{.64,.21,.73},.64,{"По центру","Сверху","Снизу"})
option("segments","Шкала",{10,0,5},0,{"10 делений","Сплошная","5 делений"})
local card=capsule(hud,UDim2.fromScale(.5,.64),U(236,62))
card.AnchorPoint=Vector2.new(.5,0);card.Visible=false
local us=make("UIScale",card,{Scale=fit()})
local avatar=make("ImageLabel",card,{Position=U(9,10),Size=U(42,42),BackgroundColor3=C(34,39,48),Image="",BorderSizePixel=0});round(avatar,24)
local title=label(card,"",14,U(61,5),U(114,21));title.TextXAlignment=Enum.TextXAlignment.Left
local hp=label(card,"",11,U(61,25),U(154,16));hp.TextColor3=muted;hp.TextXAlignment=Enum.TextXAlignment.Left
local bar=make("Frame",card,{Position=U(61,45),Size=U(151,4),BackgroundColor3=C(47,51,60),BorderSizePixel=0});round(bar,5)
local trail=make("Frame",bar,{Size=UDim2.fromScale(1,1),BackgroundColor3=C(255,157,124),BorderSizePixel=0});round(trail,5)
local fill=make("Frame",bar,{Size=UDim2.fromScale(1,1),BackgroundColor3=accent(),BorderSizePixel=0});round(fill,5)
make("UIGradient",fill,{Color=ColorSequence.new(C(185,202,255),white)})
local segments={}
for i=1,9 do
    segments[i]=make("Frame",bar,{Position=UDim2.fromScale(i/10,0),Size=UDim2.new(0,1,1,0),BackgroundColor3=C(14,19,32),BackgroundTransparency=.24,BorderSizePixel=0,ZIndex=2})
end
local percent=label(card,"",12,UDim2.new(1,-63,0,6),U(43,20))
percent.TextXAlignment=Enum.TextXAlignment.Right
local rim=make("UIStroke",avatar,{Thickness=1,Transparency=.42})
local scan,fraction,goal,prev,id=0,1,1,nil,nil
local monogram=label(avatar,"",20,U(0,0),UDim2.fromScale(1,1))
local preview=0
action("Предпросмотр",function()preview=5 end)
local ray=RaycastParams.new()
ray.FilterType=Enum.RaycastFilterType.Exclude
local ignore
local function resolve()
    local v=player:FindFirstChild("LucidTarget")
    if not v then v=pg:FindFirstChild("LucidTarget")end
    local model
    if opt.source=="Game" and v and v:IsA("ObjectValue") then
        local o=v.Value
        if o then model=o:IsA("Player") and o.Character or o:IsA("Humanoid") and o.Parent or o:IsA("Model") and o end
    elseif workspace.CurrentCamera then
        local camera=workspace.CurrentCamera
        local own=char()
        if own~=ignore then ignore=own;ray.FilterDescendantsInstances={own}end
        local hit=workspace:Raycast(camera.CFrame.Position,camera.CFrame.LookVector*45,ray)
        model=hit and hit.Instance:FindFirstAncestorOfClass("Model")
    end
    if model==char() then return end
    return humanoid(model),model
end
onChange=function()
    id=nil;us.Scale=opt.scale*fit()
    fill.BackgroundColor3=accent()
    avatar.Visible=opt.style=="Portrait"
    local x=avatar.Visible and 61 or 20
    local short=opt.style=="Bar"
    local w=avatar.Visible and 236 or 206
    card.Size=U(w,short and 44 or 62)
    card.Position=UDim2.fromScale(.5,opt.position)
    title.Position=U(x,5);hp.Position=U(x,25);bar.Position=U(x,short and 30 or 45)
    title.Size=U(w-x-67,21);hp.Size=U(w-x-19,16);bar.Size=U(w-x-22,4)
    hp.Visible=not short
    tune(card,ink,opt.style=="Glass" and .28 or .055,opt.style=="Glass" and .08 or 0)
    for i,sep in ipairs(segments)do sep.Visible=opt.segments==10 or opt.segments==5 and i%2==0 end
    if not opt.enabled then card.Visible=false;preview=0;prev=nil end
end
onTick=function(dt)
    preview=math.max(0,preview-dt);scan+=dt
    if scan>=.12 then
        scan=0;us.Scale=math.min(opt.scale*fit(),math.max(.5,(hud.AbsoluteSize.X-18)/card.Size.X.Offset))
        local y=opt.position
        local height=hud.AbsoluteSize.Y
        if height>0 then
            local topMin=all.DynamicIsland.opt.enabled and 100*fit()/height or .04
            y=math.min(math.max(y,topMin),math.max(.04,1-(card.Size.Y.Offset*us.Scale+8)/height))
            card.Position=UDim2.fromScale(.5,y)
        end
        if preview<=0 then pollTarget() end
        local native=target
        local h,c
        if not native or opt.source=="View" then h,c=resolve() end
        if h and opt.source=="View" then native=nil end
        monogram.Text=""
        if preview>0 then
            title.Text="Тренировка";goal=preview>3.8 and 1 or preview>2 and .7 or .35
            hp.Text=math.round(goal*20).." / 20 HP    3.2 бл."
            card.Visible=true;avatar.Image="";prev=nil;monogram.Text="✦";monogram.TextColor3=accent()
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
        if card.Visible then
            local hue=goal<=.25 and C(255,127,138) or accent()
            percent.Text=math.round(goal*100).."%";percent.TextColor3=hue
            hp.TextColor3=muted
            rim.Color=hue
            if avatar.Image=="" and monogram.Text=="" then monogram.Text="◆";monogram.TextColor3=hue end
        end
    end
    if card.Visible and (fraction~=goal or id~=goal) then
        fraction+=(goal-fraction)*math.min(dt*5,1)
        if math.abs(fraction-goal)<.001 then fraction=goal end
        trail.Size=UDim2.fromScale(math.max(fraction,goal),1)
        fill.Size=UDim2.fromScale(math.min(goal,fraction),1)
        fill.BackgroundColor3=C(255,111,131):Lerp(accent(),math.clamp(fraction*1.5,0,1))
        id=goal
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("DynamicIsland","Dynamic Island","Нажми на ватермарк для раскрытия",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Форма",{"Capsule","Glass","Minimal"},"Capsule",{"Капсула","Стекло","Минимал"})
option("metric","Данные",{"Both","FPS","Ping"},"Both",{"FPS + пинг","FPS","Пинг"})
option("clock","Часы",{true,false},true,{"Да","Нет"})
local island=button(hud,"",UDim2.new(.5,0,0,12),U(328,38));island.AnchorPoint=Vector2.new(.5,0)
island:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
local border=make("UIStroke",island,{Thickness=1,Transparency=.82,Color=accent(),ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
plate(island,"hud",border,100)
local divider=make("Frame",island,{Position=U(78,12),Size=U(1,14),BorderSizePixel=0,BackgroundColor3=muted,BackgroundTransparency=.63})
island.AutoButtonColor=false
local scale=make("UIScale",island,{Scale=fit()})
local beacon=make("Frame",island,{Position=U(14,16),Size=U(7,7),BackgroundColor3=accent(),BorderSizePixel=0});round(beacon,7)
local brand=label(island,"LUCID",13,U(25,0),U(48,38))
local rank="dev"
local badgeColors={user=C(194,210,231),media=C(192,146,255),dev=C(255,73,83)}
local tint=badgeColors[rank]
local icon=make("Frame",island,{Position=U(87,10),Size=U(18,18),BackgroundColor3=tint,BackgroundTransparency=.83,BorderSizePixel=0})
round(icon,10)
for _,shape in ipairs({{6,3,6,6},{3,10,12,5}}) do
    local f=make("Frame",icon,{Position=U(shape[1],shape[2]),Size=U(shape[3],shape[4]),BackgroundColor3=tint,BorderSizePixel=0})
    round(f,5)
end
local rankLabel=label(island,rank,13,U(109,0),U(41,38))
rankLabel.TextXAlignment=Enum.TextXAlignment.Left;rankLabel.TextColor3=tint;rankLabel.Font=Enum.Font.GothamBold
local split=divider:Clone();split.Position=U(151,12);split.Parent=island
local inner=label(island,"",12,U(158,0),UDim2.new(1,-170,0,38))
local identity=label(island,player.DisplayName,12,U(10,33),UDim2.new(1,-20,0,19))
identity.Visible=false
local chart=make("Frame",island,{Position=U(0,56),Size=UDim2.new(1,0,0,18),BackgroundTransparency=1,Visible=false})
local history,columns={},{}
for i=1,20 do
    columns[i]=make("Frame",chart,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.fromScale(.12+(i-1)*.04,1),Size=U(4,2),BorderSizePixel=0,BackgroundTransparency=.25})
    round(columns[i],2)
end
local w,h,goalWidth=328,38,328
local expanding=false;local elapsed,frames,fps=0,0,0
connect(island.Activated,function()expanding=not expanding end)
onChange=function()
    table.clear(history);expanding=false;chart.Visible=false;identity.Visible=false;elapsed=0;frames=0
    tune(island,opt.style=="Glass" and accent():Lerp(ink,.85) or ink,
        opt.style=="Minimal" and .33 or .055,opt.style=="Minimal" and .11 or opt.style=="Glass" and .06 or 0)
end
onTick=function(dt,rawDt)
    local goal=expanding and 86 or 38
    if chart.Visible~=(h>76)then chart.Visible=h>76 end
    if identity.Visible~=(h>52)then identity.Visible=h>52 end
    local width=expanding and math.max(238,goalWidth) or goalWidth
    if math.abs(h-goal)>.1 or math.abs(width-w)>.1 then
        local alpha=1-math.exp(-14*dt)
        w+=(width-w)*alpha;h+=(goal-h)*alpha;island.Size=U(w,h)
    end
    frames+=1;elapsed+=rawDt or dt
    if elapsed>=.5 then
        fps=math.round(frames/elapsed);frames=0;elapsed=0
        local ping=0;local ok,p=pcall(function()return player:GetNetworkPing()*2000 end);if ok then ping=math.round(p) end
        local values={}
        if opt.metric~="Ping" then values[#values+1]=fps.." FPS" end
        if opt.metric~="FPS" then values[#values+1]=ok and ping.." ms" or "— ms"end
        if opt.clock then values[#values+1]=os.date("%H:%M")end
        inner.Text=table.concat(values,"  ·  ")
        scale.Scale=math.min(fit(),math.max(.56,(hud.AbsoluteSize.X-18)/math.max(238,goalWidth)))
        brand.TextColor3=white;beacon.BackgroundColor3=accent()
        inner.TextColor3=white;inner.TextWrapped=false;identity.TextColor3=muted
        local sample=opt.metric=="Ping" and (ok and ping or 0) or fps
        table.insert(history,sample);if #history>20 then table.remove(history,1)end
        local ceiling=opt.metric=="Ping" and 120 or 60
        for _,v in ipairs(history)do ceiling=math.max(ceiling,v) end
        if expanding then
            identity.Text=player.DisplayName.."   /   "..(opt.metric=="Ping" and "ms" or "FPS")
            for i,b in ipairs(columns) do
                local value=history[i+#history-20]
                b.Size=U(5,value and math.max(2,18*value/ceiling) or 2)
                b.BackgroundColor3=accent();b.BackgroundTransparency=value and (1-i/20)*.6 or .84
            end
        end
        goalWidth=math.min(388,math.max(240,184+#inner.Text*6.4));if not glass.enabled then border.Color=accent()end
    end
end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)

install("GUIStyles","GUI Styles","Внешний вид меню и HUD",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Тема",{"Liquid","Obsidian","Aurora","Paper","Mist","Retro"},"Liquid",{"Liquid Glass","Обсидиан","Аврора","Светлая","Дымка","Ретро"})
option("sync","Один цвет",{false,true},false,{"Нет","Да"})
option("density","Масштаб HUD",{.8,.9,1,1.15},1)
option("opacity","Прозрачность",{0,.12,.25,.35,.46,.58,.67},.46,{"0%","12%","25%","35%","46%","58%","67%"})
option("scope","Область",{"Lucid","Tagged"},"Lucid",{"LUCID","Мои GUI"})
local themes={
    Liquid={C(18,30,51),C(54,73,102),white},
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
connect(pg.ChildAdded,function(o)if opt.enabled and opt.scope=="Tagged" and o:IsA("ScreenGui") then dirty=true end end)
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
local dirty=false;local elapsed=0
connect(pg.ChildAdded,function(o)if opt.enabled and opt.scope=="Tagged" and o:IsA("ScreenGui") then dirty=true end end)
action("Применить заново",apply)
onChange=apply;onStop=restore
onTick=function(dt)if dirty then elapsed+=dt;if elapsed>.5 then dirty=false;elapsed=0;apply()end end end

m.change,m.stop,m.tick=onChange,onStop,onTick
end)
-- Streamer Mode changes rendered labels only. Never rewrite input or outgoing chat.
install("Streamer","Streamer Mode","Локальные псевдонимы · F8 / касание тремя пальцами",function(m,opt,hud,accent,option,action)
    opt.enabled=false
    option("others","Другие игроки",{true,false},true,{"Player 01…","Оригинал"})
    option("friends","Друзья",{"alias","show","friend"},"alias",{"Как все","Оригинал","Друг 01…"})
    option("chat","Чат Roblox",{true,false},true,{"Скрыть","Оставить"})
    option("list","Таб Roblox",{true,false},true,{"Скрыть","Оставить"})
    option("key","Скрыть FX",{"F8","F7","F6","Home","End"},"F8")
    local row=action("Мой ник",function()end)
    row.TextXAlignment=Enum.TextXAlignment.Left;row.Text="   Мой ник"
    local box=make("TextBox",row,{Position=UDim2.fromScale(.39,.1),Size=UDim2.fromScale(.59,.8),
        BackgroundColor3=C(26,35,49),TextColor3=white,ClearTextOnFocus=false,Text="Donka",
        Font=Enum.Font.GothamMedium,TextSize=13,PlaceholderText="Donka",TextTruncate=Enum.TextTruncate.AtEnd})
    round(box,7)
    local selfName="Donka"
    local tracked,events,original={}, {}, {}
    local ids,friend,aliases,phrases,history={}, {}, {}, {}, {}
    local serial,hidden,active,updateNames=0,false,false,false
    local starter=game:GetService("StarterGui")
    local function listen(signal,fn) table.insert(events,signal:Connect(fn)) end
    local function setHidden(v)
        if hidden==v then return end
        hidden=v;screen.Enabled=not v;sight.Enabled=not v
    end
    local function core(which,hide)
        pcall(function()
            if hide then
                if original[which]==nil then original[which]=starter:GetCoreGuiEnabled(which) end
                starter:SetCoreGuiEnabled(which,false)
            elseif original[which]~=nil then
                starter:SetCoreGuiEnabled(which,original[which]);original[which]=nil
            end
        end)
    end
    local function assign(p)
        if p~=player and not ids[p.UserId] then serial=serial+1;ids[p.UserId]=serial end
        if p~=player and friend[p.UserId]==nil and opt.friends~="alias" then
            friend[p.UserId]=false
            task.spawn(function()
                local ok,v=pcall(function()return player:IsFriendsWith(p.UserId)end)
                if ok then friend[p.UserId]=v;updateNames=true end
            end)
        end
        updateNames=true
    end
    local function rebuild()
        aliases={};phrases={}
        local function put(name,value)
            if name and #name>0 then aliases[name:lower()]=value end
        end
        for _,p in ipairs(Players:GetPlayers())do
            assign(p)
            history[p.UserId]={Name=p.Name,DisplayName=p.DisplayName,UserId=p.UserId,nick=p:GetAttribute("nametagName")}
        end
        for _,p in pairs(history)do
            local number=ids[p.UserId] or 0
            local replacement=opt.others and string.format("Player %02d",number) or nil
            if friend[p.UserId] then
                if opt.friends=="friend" then replacement=string.format("Друг %02d",number)
                elseif opt.friends=="show" then replacement=nil end
            end
            if p.UserId==player.UserId then replacement=selfName end
            if replacement then
                put(p.Name,replacement);put(p.DisplayName,replacement)
                local nick=p.nick
                if type(nick)=="string" then put(nick,replacement) end
            end
        end
        put(player.Name,selfName);put(player.DisplayName,selfName)
        for name,value in pairs(aliases) do
            if name:find("%s") then phrases[#phrases+1]={name,value} end
        end
        table.sort(phrases,function(a,b)return #a[1]>#b[1]end)
        updateNames=false
    end
    local function maskText(s,rich)
        if s=="" then return s end
        local function word(t)return aliases[t:lower()] or t end
        local function plain(t)
            if #phrases==0 then return (t:gsub("[%w_\128-\255]+",word)) end
            local lower=t:lower()
            local at,last,alias
            for _,pair in ipairs(phrases)do
                local i,j=lower:find(pair[1],1,true)
                if i and (not at or i<at) then at,last,alias=i,j,pair[2] end
            end
            if at then
                return t:sub(1,at-1):gsub("[%w_\128-\255]+",word)..alias..plain(t:sub(last+1))
            end
            return (t:gsub("[%w_\128-\255]+",word))
        end
        if not rich or not s:find("<",1,true) then return plain(s) end
        local out,i={},1
        for a,b in s:gmatch("()<[^>]*>()")do
            out[#out+1]=plain(s:sub(i,a-1));out[#out+1]=s:sub(a,b-1);i=b
        end
        out[#out+1]=plain(s:sub(i))
        return table.concat(out)
    end
    m.alias=function(p) return aliases[p.Name:lower()] or p.DisplayName end
    local function apply(o,r)
        local value=o[r.key]
        if value~=r.written then r.raw=value end
        local nextValue=r.raw
        if r.key=="Text" then nextValue=maskText(r.raw,o.RichText)
        elseif r.raw:find("rbxthumb://",1,true) and r.raw:find("Avatar",1,true) then nextValue="" end
        r.written=nextValue
        if value~=nextValue then o[r.key]=nextValue end
    end
    local function forget(o)
        local r=tracked[o]
        if not r then return end
        tracked[o]=nil;r.change:Disconnect();r.remove:Disconnect()
        if o[r.key]==r.written and r.raw~=r.written then o[r.key]=r.raw end
    end
    local function track(o)
        if not active or tracked[o] or o:IsDescendantOf(panel) then return end
        local key
        if o:IsA("TextLabel") or o:IsA("TextButton") then key="Text"
        elseif o:IsA("ImageLabel") or o:IsA("ImageButton") then key="Image" else return end
        local r={key=key,raw=o[key]}
        tracked[o]=r
        r.change=o:GetPropertyChangedSignal(key):Connect(function()
            if tracked[o]==r and o[key]~=r.written then apply(o,r) end
        end)
        r.remove=o.AncestryChanged:Connect(function()
            if not o:IsDescendantOf(pg) and not o:IsDescendantOf(workspace) then forget(o) end
        end)
        apply(o,r)
    end
    local function candidate(o)
        if o:IsA("GuiObject") and o:FindFirstAncestorWhichIsA("BillboardGui") then track(o) end
    end
    local function refresh()
        rebuild()
        for o,r in pairs(tracked)do apply(o,r) end
        core(Enum.CoreGuiType.Chat,opt.chat);core(Enum.CoreGuiType.PlayerList,opt.list)
        m.note="Скрыть FX · "..opt.key.." / три пальца"
    end
    local function stop()
        active=false;setHidden(false)
        for _,c in ipairs(events)do c:Disconnect()end
        table.clear(events)
        for o in pairs(tracked)do forget(o)end
        core(Enum.CoreGuiType.Chat,false);core(Enum.CoreGuiType.PlayerList,false)
    end
    connect(box.FocusLost,function()
        local value=box.Text:gsub("[%c<>]",""):match("^%s*(.-)%s*$")
        if value=="" or #value>64 then value="Donka" end
        selfName=value;box.Text=value;updateNames=true
    end)
    m.change=function()
        if not opt.enabled then stop();return end
        refresh()
        if active then return end
        active=true
        listen(Players.PlayerAdded,function(p)assign(p);refresh()end)
        listen(pg.DescendantAdded,track)
        listen(workspace.DescendantAdded,candidate)
        listen(Input.InputBegan,function(i)
            if not Input:GetFocusedTextBox() and i.KeyCode==Enum.KeyCode[opt.key] then setHidden(not hidden) end
        end)
        listen(Input.TouchTap,function(points)if #points==3 then setHidden(not hidden)end end)
        for _,o in ipairs(pg:GetDescendants())do track(o)end
        for _,o in ipairs(workspace:GetDescendants())do candidate(o)end
    end
    m.tick=function()if updateNames then refresh() end end
    m.stop=stop
end)
-- Local visual overlays. The game retains ownership of every rig and armor part.
do
local cf,rot=CFrame.new,CFrame.Angles
local mobile,black=Input.TouchEnabled,C(12,16,35)
local pi,sin,cos=math.pi,math.sin,math.cos
local slots={"armorHead","armorChest","armorLegs","armorFeet"}
local function partSlot(name)
    local s=name:lower()
    if s:find("head") or s:find("helmet") then return 1 end
    if s:find("boot") or s:find("foot") or s:find("feet") then return 4 end
    if s:find("leg") or s:find("pants") then return 3 end
    if s:find("torso") or s:find("chest") or s:find("arm$") or s:find("body") then return 2 end
end
local function modelOf(o)
    if type(o)=="table" then o=o.model or o.body or o.rig end
    if typeof(o)=="Instance" and o.Parent then
        if o:IsA("BasePart") then o=o.Parent end
        if o==workspace or o==workspace:FindFirstChild("Bodies") then return end
        if o:IsA("Model") or o:IsA("Folder") then return o end
    end
end
local function bodyOf(p,e)
    local body=p and modelOf(read("body","getBody",p))
    if body then return body end
    if e then
        local h=e.highlight
        local a=(typeof(h)=="Instance" and h:IsA("Highlight") or type(h)=="table") and h.Adornee
        body=modelOf(a) or modelOf(e.visualModel) or modelOf(e.rig) or modelOf(e.character) or modelOf(e.model)
    end
    return body or (p and p.Character)
end
local function ownerOf(e)
    if not e then return end
    local p=read("entity","getEntityPlayer",e.id) or e.player
    if type(p)=="number" then p=Players:GetPlayerByUserId(p)
    elseif type(p)=="string" then p=Players:FindFirstChild(p) end
    if typeof(p)=="Instance" and p:IsA("Player") then return p end
end
local function center(body)
    return body and (body:FindFirstChild("Torso") or body:FindFirstChild("UpperTorso") or body:FindFirstChild("HumanoidRootPart") or body:FindFirstChild("Head"))
end
local function visibleBody(body)
    local p=center(body)
    local camera=workspace.CurrentCamera
    if not camera or not p or not p:IsA("BasePart") or not p:IsDescendantOf(workspace) then return false end
    local _,shown=camera:WorldToViewportPoint(p.Position)
    return shown and (camera.CFrame.Position-p.Position).Magnitude<block()*28
end
install("FriendLooks","Friend Cosmetics","Крылья и шапки друзей · обмен кодом",function(m,opt,hud,accent,option,action)
    local wings={"Angel","Moth","Dragon","Ribbon","Crystal","Solar"}
    local hats={"Cone","Lotus","Eclipse","Pagoda","Halo","Crown"}
    local sizes,radii,flaps,turns={.75,1,1.35,1.65},{1.65,2.1,2.6,3.1},{.5,1,1.8},{0,.5,1,2}
    local function field(title,readOnly)
        local r=action(title,function()end)
        r.Text="   "..title;r.TextXAlignment=Enum.TextXAlignment.Left
        local box=make("TextBox",r,{Position=UDim2.fromScale(.37,.08),Size=UDim2.fromScale(.61,.84),
            Font=Enum.Font.Code,TextSize=14,ClearTextOnFocus=false,Text="",TextEditable=not readOnly,
            TextColor3=white,BackgroundColor3=C(23,33,51),PlaceholderText="LFX6-…"})
        round(box,7);return box
    end
    local output=field("Мой код",false)
    local function export()
        local w,h=all.Wings.opt,all.ChinaHat.opt
        local function color(id)return table.find(colors,paint(id)) or 1 end
        return string.format("LFX6-%d%d%d%d-%d%d%d%d",w.enabled and table.find(wings,w.style) or 0,
            color("Wings"),table.find(sizes,w.size),table.find(flaps,w.speed),
            h.enabled and table.find(hats,h.style) or 0,color("ChinaHat"),table.find(radii,h.radius),table.find(turns,h.speed))
    end
    local function parse(s)
        if type(s)~="string" or #s>40 then return end
        local t={s:upper():match("^%s*LFX6%-([0-6])([1-8])([1-4])([1-3])%-([0-6])([1-8])([1-4])([1-4])%s*$")}
        if #t~=8 then return end
        for i,k in ipairs(t)do t[i]=tonumber(k)end
        return {Wings={style=wings[t[1]],color=t[2],size=sizes[t[3]],speed=flaps[t[4]]},
            ChinaHat={style=hats[t[5]],color=t[6],radius=radii[t[7]],speed=turns[t[8]]}}
    end
    output.Text=export()
    connect(output.FocusLost,function()output.Text=export()end)
    local friends,roblox,cache,active={},{},{},{}
    local markers,nextSearch=nil,0
    local function allowed(p)
        if friends[p.UserId]~=nil then return friends[p.UserId] end
        if roblox[p.UserId] then return true end
        if (not markers or not markers.Parent) and time()>=nextSearch then
            markers=pg:FindFirstChild("LucidFriendMarkers",true);nextSearch=time()+2
        end
        return markers~=nil and markers.Parent~=nil and markers:FindFirstChild("Friend_"..tostring(p.UserId))~=nil
    end
    local selected
    local function nextPlayer()
        local list=Players:GetPlayers()
        local at=table.find(list,selected) or 0
        selected=nil
        for i=1,#list do
            local p=list[(at+i-1)%#list+1]
            if p~=player then selected=p;break end
        end
    end
    local pick=action("Следующий игрок  ›",function()nextPlayer()end)
    local link=action("Добавить в друзья FX",function()
        if selected then friends[selected.UserId]=not allowed(selected) end
    end)
    local input=field("Код друга",false)
    local apply
    local function record(p,code)
        if not allowed(p) then return false end
        local parsed=parse(code)
        if not parsed then return false end
        local old=cache[p.UserId]
        if not old or old.code~=code then parsed.code=code;cache[p.UserId]=parsed end
        return true
    end
    apply=action("Применить код друга",function()
        if not selected or not allowed(selected) then apply.Text="Сначала добавь друга";return end
        if not record(selected,input.Text) then apply.Text="Проверь код LFX6";return end
        apply.Text="Образ сохранён";input.Text=""
    end)
    connect(input.Focused,function()apply.Text="Применить код друга"end)
    action("Сбросить образ друга",function()if selected then cache[selected.UserId]=nil end end)
    if pick.Activated then connect(pick.Activated,function()input.Text="";apply.Text="Применить код друга"end) end
    local function check(p)
        if p==player then return end
        task.spawn(function()
            local ok,yes=pcall(function()return player:IsFriendsWith(p.UserId)end)
            if ok and not dead then roblox[p.UserId]=yes end
        end)
    end
    for _,p in ipairs(Players:GetPlayers())do check(p)end
    connect(Players.PlayerAdded,check)
    -- Only read explicitly shared appearance codes. No messages are sent by the script.
    pcall(function()
        connect(game:GetService("TextChatService").MessageReceived,function(message)
            if not opt.enabled or not message.TextSource then return end
            local p=Players:GetPlayerByUserId(message.TextSource.UserId)
            if p and p~=player and allowed(p) then record(p,message.Text) end
        end)
    end)
    local function drop(p)
        local a=active[p];if not a then return end
        for _,fx in ipairs(a.effects)do fx.stop()end
        active[p]=nil
    end
    local function stop()for p in pairs(active)do drop(p)end end
    local function dress(p,style,head,torso)
        local a=active[p]
        if a and a.style~=style then drop(p);a=nil end
        if not a then
            a={style=style,effects={}};active[p]=a
            for _,key in ipairs({"Wings","ChinaHat"}) do
                local data=style[key]
                if data.style then
                    local fx={}
                    looks[key](fx,data,nil,function()return colors[data.color]end,function()end,nil,a)
                    a.effects[#a.effects+1]=fx
                end
            end
        end
        a.head=head;a.torso=torso;a.keep=true
    end
    local elapsed=1
    m.tick=function(dt)
        elapsed=elapsed+dt
        if elapsed>.23 then
            elapsed=0
            if not output:IsFocused() and output.Text~=export() then output.Text=export() end
            if not selected or not selected.Parent then nextPlayer() end
            local labelText="Нет других игроков"
            if selected then
                local sm=all.Streamer
                labelText=sm.opt.enabled and sm.alias and sm.alias(selected) or selected.Name
            end
            pick.Text="‹   "..labelText.."   ›"
            link.Text=selected and allowed(selected) and "Убрать из друзей FX" or "Добавить в друзья FX"
            m.note=selected and cache[selected.UserId] and allowed(selected) and "Образ получен · действует в этой сессии" or "Вставь код друга или получи его в чате"
            for _,a in pairs(active)do a.keep=false end
            local candidates={}
            for _,p in ipairs(Players:GetPlayers())do
                local style=cache[p.UserId]
                if p~=player and style and allowed(p) then
                    local b=bodyOf(p)
                    local h=b and b:FindFirstChild("Head")
                    local torso=b and (b:FindFirstChild("Torso") or b:FindFirstChild("UpperTorso"))
                    if h and torso and visibleBody(b) and torso.Transparency<.99 then
                        candidates[#candidates+1]={p,style,h,torso,(workspace.CurrentCamera.CFrame.Position-h.Position).Magnitude}
                    end
                end
            end
            table.sort(candidates,function(a,b)return a[5]<b[5]end)
            for i=1,math.min(#candidates,mobile and 2 or 4)do
                local c=candidates[i];dress(c[1],c[2],c[3],c[4])
            end
            for p,a in pairs(active)do if not a.keep then drop(p)end end
        end
        for p,a in pairs(active)do
            if not a.head.Parent or not a.torso.Parent then drop(p)
            else for _,fx in ipairs(a.effects)do fx.tick(dt)end end
        end
    end
    m.stop=stop;m.change=stop
end)

install("NameTags","Name Tags","Имена, здоровье и дистанция",function(m,opt,hud,accent,option)
    option("through","Сквозь стены",{true,false},true,{"Да","Нет"})
    option("style","Форма",{"Glass","Compact","Line"},"Glass",{"Стекло","Компакт","Полоса"})
    option("distance","Дальность",{12,24,48,80,120},48)
    option("size","Масштаб",{.75,1,1.25,1.5},1)
    option("hp","Здоровье",{true,false},true,{"Да","Нет"})
    local wanted,records={},{}
    local function register(o)
        if o:IsA("BillboardGui") and o.Name:lower()=="nametag" and o.Parent and o.Parent.Name~="OwnNametagAnchor" then
            wanted[o]=true
        end
    end
    local function dispose(key)
        local r=records[key]
        if not r then return end
        records[key]=nil
        if r.guard then r.guard:Disconnect() end
        if r.template and r.template.Parent then r.template.Visible=r.was end
        r.board:Destroy()
    end
    local function clear()
        for key in pairs(records) do dispose(key) end
    end
    connect(workspace.DescendantAdded,register)
    connect(workspace.DescendantRemoving,function(o)if wanted[o] then wanted[o]=nil;dispose(o)end end)
    for _,o in ipairs(workspace:GetDescendants())do register(o)end
    local function build(key,point,frame)
        local board=make("BillboardGui",pg,{Name="FXName",Adornee=point,AlwaysOnTop=opt.through,
            MaxDistance=opt.distance*block(),Size=U(204*opt.size,38*opt.size),LightInfluence=0,ClipsDescendants=false})
        local f=make("Frame",board,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=U(194,30),
            BackgroundColor3=C(9,15,28),BackgroundTransparency=opt.style=="Line" and .47 or .12,BorderSizePixel=0})
        round(f,opt.style=="Glass" and 12 or 5)
        make("UIScale",f,{Scale=opt.size})
        local rim=make("UIStroke",f,{Color=accent(),Thickness=1,Transparency=.48})
        local title=label(f,"",13,U(9,0),U(105,28));title.TextXAlignment=Enum.TextXAlignment.Left
        local hp=label(f,"",12,U(113,0),U(39,28))
        local distance=label(f,"",11,U(152,0),U(38,28));distance.TextColor3=muted
        local bar=make("Frame",f,{Position=U(10,26),Size=U(174,2),BackgroundColor3=accent(),BorderSizePixel=0})
        round(bar,2)
        if opt.style=="Compact" then
            f.Size=U(150,24);distance.Visible=false;title.Size=U(102,23);hp.Size=U(36,23);hp.Position=U(109,0)
        end
        local r={board=board,title=title,health=hp,dist=distance,bar=bar,template=frame,rim=rim}
        records[key]=r
        if frame then
            r.was=frame.Visible;frame.Visible=false
            r.guard=frame:GetPropertyChangedSignal("Visible"):Connect(function()
                if records[key]==r and frame.Visible then frame.Visible=false end
            end)
        end
        return r
    end
    local function place(key,point,frame,display,hp,maxHp,offset)
        local cam=workspace.CurrentCamera
        if not cam or not point or not point:IsA("BasePart") or not point:IsDescendantOf(workspace) then dispose(key);return end
        local d=(cam.CFrame.Position-point.Position).Magnitude/block()
        local r=records[key]
        if r and r.template~=frame then dispose(key);r=nil end
        r=r or build(key,point,frame)
        r.keep=true;r.board.Adornee=point;r.board.StudsOffsetWorldSpace=offset
        r.board.Enabled=screen.Enabled and d<=opt.distance and d>.7 and (not hp or hp>0)
        if r.title.Text~=display then r.title.Text=display end;r.dist.Text=string.format("%.0f б.",d)
        r.health.Text=opt.hp and hp and string.format("%g♥",math.floor(hp+.5)) or ""
        r.bar.Visible=opt.hp and hp~=nil and opt.style~="Compact"
        local ratio=math.clamp((hp or 0)/math.max(1,maxHp or 20),0,1)
        r.health.TextColor3=ratio<.31 and C(255,97,105) or accent()
        r.bar.Size=U(174*ratio,2);r.bar.BackgroundColor3=r.health.TextColor3
    end
    local elapsed=1
    m.tick=function(dt)
        elapsed=elapsed+dt;if elapsed<.105 then return end;elapsed=0
        for _,r in pairs(records)do r.keep=false end
        local byName,used={},{}
        local stream=all.Streamer
        for _,p in ipairs(Players:GetPlayers())do
            byName[p.Name]=p;byName[p.DisplayName]=p
            local nick=p:GetAttribute("nametagName")
            if type(nick)=="string" then byName[nick]=p end
            if stream.opt.enabled and stream.alias then byName[stream.alias(p)]=p end
        end
        local function name(p)
            if stream.opt.enabled and stream.alias then return stream.alias(p) end
            return p.DisplayName
        end
        for gui in pairs(wanted)do
            local frame=gui:FindFirstChild("NametagTemplate")
            local main=frame and frame:FindFirstChild("main")
            local hp=frame and frame:FindFirstChild("hp")
            local point=gui.Adornee or gui.Parent
            if point and point:IsA("Attachment") then point=point.Parent end
            if point and point:IsA("Model") then point=point:FindFirstChild("Head") or center(point) end
            if main and main:IsA("TextLabel") and point and point:IsA("BasePart") and point.Name~="OwnNametagAnchor" then
                local text=main.Text:gsub("<[^>]+>",""):match("^%s*(.-)%s*$")
                local p=byName[text]
                if not p then
                    local owner=point:FindFirstAncestorOfClass("Model")
                    if owner then p=Players:GetPlayerFromCharacter(owner) or read("body","getBodyPlayer",owner) end
                    if typeof(p)~="Instance" or not p:IsA("Player") then p=nil end
                end
                if p and p~=player then used[p]=true end
                if p~=player and text~="" then
                    local value=hp and hp:IsA("TextLabel") and tonumber((hp.Text:gsub("<[^>]+>","")):match("%d+%.?%d*") or "")
                    local offset=gui.StudsOffsetWorldSpace+gui.StudsOffset
                    if offset.Y<.2 then offset=V(0,point.Name=="Head" and 1.65 or block()*1.14,0) end
                    place(gui,point,frame,p and name(p) or text,value,20,offset)
                end
            end
        end
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=player and not used[p] then
                local b=bodyOf(p)
                local head=b and b:FindFirstChild("Head")
                local id=read("entity","getPlayerEntityId",p)
                local e=id and read("entity","getEntityView",id)
                if type(e)~="table" then e={} end
                if head and not e.isHidden and not e.isInvisible and not e.isVanished then
                    local h=humanoid(b)
                    place(p,head,nil,name(p),tonumber(e.health) or (h and h.Health),tonumber(e.maxHealth) or (h and h.MaxHealth),V(0,1.6,0))
                end
            end
        end
        for key,r in pairs(records)do if not r.keep then dispose(key) end end
    end
    m.stop=clear;m.change=clear
end)

do
    local sample,id,hp,untilTime,elapsed=nil,nil,nil,0,0
    local hit=all.HitParticles
    local render=hit.tick
    hit.tick=function(dt,raw)
        render(dt,raw)
        elapsed=elapsed+dt
        if elapsed<.047 then return end
        elapsed=0
        local now=time()
        local e=read("combat","getTargetedEntity_5",6)
        if type(e)=="table" and e.id and not e.isHidden and not e.isInvisible and not e.isVanished then
            if e.id~=id then hp=nil end
            sample=e;id=e.id;untilTime=now+.34
        elseif now<untilTime and id then
            sample=read("entity","getEntityView",id) or sample
        else
            sample=nil;id=nil;hp=nil
        end
        if sample then
            local current=tonumber(sample.health)
            if hp and current and current<hp and not sample.isHidden and not sample.isInvisible and not sample.isVanished then
                local p=ownerOf(sample)
                local b=bodyOf(p,sample)
                local torso=center(b)
                if p~=player and torso and visibleBody(b) then
                    hit.burst(torso.Position+V(0,torso.Size.Y*.17,0))
                end
            end
            hp=current
        end
    end
    local clear=hit.stop
    hit.stop=function()sample=nil;id=nil;hp=nil;clear()end
    hit.change=hit.stop
end

local function segments(body,p,cover,slot,preview)
    local pieces,limbs,plates={},{},{}
    local function add(part,size,offset,index)
        pieces[#pieces+1]={part=part,size=size,offset=offset or cf(),index=index}
    end
    if preview then
        for _,t in ipairs({{1,0,1.52,1.05,1.05,1.05},{2,0,.24,1.13,1.46,.65},{2,-.89,.24,.55,1.46,.6},
            {2,.89,.24,.55,1.46,.6},{3,-.31,-1.03,.59,1.02,.62},{3,.31,-1.03,.59,1.02,.62},
            {4,-.31,-1.78,.6,.44,.67},{4,.31,-1.78,.6,.44,.67}}) do
            if (not slot or t[1]==slot) and (cover~="Armor" or t[1]~=3) then
                add(nil,V(t[4],t[5],t[6]),cf(t[2],t[3],0),t[1])
            end
        end
        return pieces
    end
    if not body then return pieces end
    for _,v in ipairs(body:GetChildren())do
        if v:IsA("BasePart") and partSlot(v.Name) and v.Transparency<.99 and v.LocalTransparencyModifier<.99 then
            limbs[#limbs+1]=v
        end
    end
    local eq=p and read("equipment","findEquipmentModel",p)
    local armor=typeof(eq)=="Instance" and eq:FindFirstChild("Armor",true) or body:FindFirstChild("Armor",true)
    if armor and cover~="Body" and not slot then
        for _,v in ipairs(armor:GetDescendants()) do
            if v:IsA("BasePart") and v.Transparency<.99 and v.Size.Magnitude<block()*2.2 then
                local nearest,dist=nil,math.huge
                for _,q in ipairs(limbs) do
                    local d=(q.Position-v.Position).Magnitude
                    if d<dist then nearest,dist=q,d end
                end
                if nearest and dist<block()*.58 and v.Size.Magnitude>.25 then
                    plates[nearest]=plates[nearest] or {}
                    table.insert(plates[nearest],v)
                end
            end
        end
    end
    for _,v in ipairs(limbs) do
        local k=partSlot(v.Name)
        local size=v.Size
        local group=plates[v]
        if slot then
            if k==slot or (k==3 and slot==4) then
                if k==3 and slot==4 then add(v,V(size.X,size.Y*.32,size.Z),cf(0,-size.Y*.34,0),slot)
                else add(v,size,nil,k) end
            end
        elseif group and cover=="Armor" then
            for _,a in ipairs(group)do add(a,a.Size,nil,k)end
        elseif cover~="Armor" then
            -- Enclose each limb including any offset armor pieces.
            local lo,hi=-size*.5,size*.5
            for _,a in ipairs(group or {}) do
                local f=v.CFrame:ToObjectSpace(a.CFrame)
                local r=a.Size*.5
                local extent=f.RightVector:Abs()*r.X+f.UpVector:Abs()*r.Y+f.LookVector:Abs()*r.Z
                lo=lo:Min(f.Position-extent);hi=hi:Max(f.Position+extent)
            end
            add(v,hi-lo,cf((lo+hi)*.5),k)
        elseif p and p:GetAttribute(slots[k]) then
            add(v,size*1.1,nil,k)
        end
    end
    if #pieces==0 and cover=="Armor" then return segments(body,p,"Body",nil,false) end
    return pieces
end
local function controller(m,opt,accent,breaking)
    local live={}
    local function remove(i)
        local a=table.remove(live,i)
        a.folder:Destroy()
    end
    local function stop()
        while #live>0 do remove(#live) end
    end
    local function emit(body,p,slot,preview)
        if not opt.enabled or not workspace.CurrentCamera then return end
        if not preview and not visibleBody(body) then return end
        local list=segments(body,p,opt.cover,slot,preview)
        if #list==0 then return end
        while #live>=(mobile and 1 or 2) do remove(1) end
        local a={folder=make("Folder",workspace,{Name="Lucid"..m.id}),age=0,cells={},parts={},poses={},preview=preview}
        table.insert(live,a)
        local tone=opt.palette=="Custom" and opt.custom or paint("GUIStyles")
        if opt.palette=="Material" then tone=accent() end
        local limit=breaking and (mobile and 36 or 68) or (mobile and 160 or slowFrames and 230 or 420)
        local step=opt.pixel
        local count
        repeat
            count=0
            for _,g in ipairs(list)do
                local s=g.size
                g.x=math.clamp(math.floor(s.X/step+.5),1,16)
                g.y=math.clamp(math.floor(s.Y/step+.5),1,16)
                g.z=math.clamp(math.floor(s.Z/step+.5),1,16)
                count=count+g.x*g.y*g.z-math.max(0,g.x-2)*math.max(0,g.y-2)*math.max(0,g.z-2)
            end
            step=step*1.12
        until count<=limit or step>5
        local rand=Random.new()
        local cam=workspace.CurrentCamera.CFrame
        for _,g in ipairs(list)do
            local s=g.size+V(.1,.1,.1)
            local dx,dy,dz=s.X/g.x,s.Y/g.y,s.Z/g.z
            local initial=(g.part and g.part.CFrame or cam*cf(0,0,-6))*g.offset
            for x=1,g.x do for y=1,g.y do for z=1,g.z do
                if #a.cells<limit and (x==1 or y==1 or z==1 or x==g.x or y==g.y or z==g.z) then
                    local pos=V((x-.5)*dx-s.X*.5,(y-.5)*dy-s.Y*.5,(z-.5)*dz-s.Z*.5)
                    local seed=rand:NextNumber()
                    local col=tone
                    if opt.palette=="Gradient" then col=tone:Lerp(opt.custom,math.clamp((4-g.index+y/g.y)/4,0,1)) end
                    local part=localPart(a.folder,V(dx,dy,dz)*(breaking and .77 or .994),col,Enum.Material.Neon)
                    part.Transparency=1
                    local vel=initial:VectorToWorldSpace(pos)*2.5+V(rand:NextNumber(-2,2),rand:NextNumber(1,4),rand:NextNumber(-2,2))
                    local i=#a.cells+1
                    a.cells[i]={group=g,offset=cf(pos),base=initial*cf(pos),seed=seed,velocity=vel,
                        phase=seed*pi*2,level=(4-g.index+y/g.y)/4,spin=rand:NextNumber(-7,7)}
                    a.parts[i]=part
                    part.Color=col:Lerp(seed<.32 and black or white,.08+seed*.24)
                end
            end end end
        end
    end
    local function tick(dt,elapsed)
        for i=#live,1,-1 do
            local a=live[i]
            a.age=a.age+(elapsed or dt)
            local t=a.age/opt.duration
            if t>=1 or not workspace.CurrentCamera then remove(i)
            else
                local anchor=workspace.CurrentCamera.CFrame*cf(0,0,-6)
                for k,c in ipairs(a.cells)do
                    local part=a.parts[k]
                    local g=c.group
                    local free=breaking and .07 or .63
                    local f=math.max(0,(t-free)/(1-free))
                    if f==0 then
                        if a.preview then c.base=anchor*g.offset*c.offset
                        elseif g.part and g.part.Parent then c.base=g.part.CFrame*g.offset*c.offset end
                    end
                    local pose=c.base
                    if f>0 then
                        local seconds=f*(breaking and .64 or .48)
                        local offset=c.velocity*seconds+V(0,-10*seconds*seconds,0)
                        if opt.exit=="Rise" then offset=V(0,f*(1+c.seed*1.5),0)
                        elseif opt.exit=="Burst" then offset=c.velocity*seconds*1.8 end
                        pose=(pose+offset)*rot(c.spin*seconds,c.phase*seconds,seconds*3)
                    end
                    a.poses[k]=pose
                    local phase=opt.blink=="Wave" and c.level*7 or opt.blink=="Pulse" and 0 or c.phase
                    local pulse=.5+.5*sin(a.age*16+phase)
                    local alpha=breaking and .08 or .045+.43*pulse*pulse
                    local appear=breaking and 1 or math.clamp((t-.085*c.seed)*24,0,1)
                    part.Transparency=1-(1-alpha)*appear*(1-f*f)
                end
                workspace:BulkMoveTo(a.parts,a.poses,Enum.BulkMoveMode.FireCFrameChanged)
            end
        end
    end
    m.emit=emit;m.stop=stop;m.change=stop;m.tick=tick
end
local function configure(m,opt,accent,option,action,breaking)
    if not breaking then
        option("cover","Покрытие",{"Full","Armor","Body"},"Full",{"Полностью","Броня","Тело"})
        option("scope","Показывать",{"Recent","Visible"},"Recent",{"Моя цель","Все в кадре"})
        option("blink","Мерцание",{"Random","Wave","Pulse"},"Random",{"Искры","Волна","Пульс"})
    else
        option("confirm","Поломка",{"Check","Sound","Slot"},"Check",{"Звук / урон","Только звук","Любое снятие"})
        option("demoSlot","Образец",{1,2,3,4},2,{"Шлем","Нагрудник","Поножи","Ботинки"})
    end
    option("pixel","Кубики",{.18,.26,.38},.26,{"Мелкие","Средние","Крупные"})
    option("duration","Секунды",{.5,.8,1,1.3,1.6,2,2.5,3},breaking and .8 or 1.3)
    option("exit","Финал",{"Fall","Rise","Burst"},"Fall",{"Осыпание","Вверх","Взрыв"})
    option("palette","Палитра",{"Theme","Gradient","Custom","Material"},"Theme",{"Тема","Градиент","Свой HEX","Цвет модуля"})
    opt.custom=C(211,142,255)
    local row=action("HEX",function()end)
    row.Text="   Свой HEX";row.TextXAlignment=Enum.TextXAlignment.Left
    local input=make("TextBox",row,{Position=UDim2.fromScale(.39,.1),Size=UDim2.fromScale(.59,.8),
        BackgroundColor3=C(26,35,49),TextColor3=opt.custom,Text="#D38EFF",TextSize=14,Font=Enum.Font.Code,ClearTextOnFocus=false})
    round(input,6)
    connect(input.FocusLost,function()
        local value=input.Text:match("^#?(%x%x%x%x%x%x)$")
        if value then opt.custom=Color3.fromHex(value) end
        input.Text="#"..opt.custom:ToHex();input.TextColor3=opt.custom
    end)
    controller(m,opt,accent,breaking)
    action("Предпросмотр",function()
        if not opt.enabled then return end
        panel.Visible=false;launch.Visible=true
        m.emit(nil,nil,breaking and opt.demoSlot or nil,true)
    end)
end
install("TotemCubes","Totem Cubes","Мерцание при срабатывании тотема",function(m,opt,hud,accent,option,action)
    configure(m,opt,accent,option,action,false)
end)
install("ArmorBreak","Armor Break FX","Осколки при потере части брони",function(m,opt,hud,accent,option,action)
    configure(m,opt,accent,option,action,true)
end)
local cubes,shards=all.TotemCubes,all.ArmorBreak
local recent,seenAt,previous,signals={},{},{},{}
local lastPop=setmetatable({},{__mode="k"})
local function safeEmit(m,...)
    local ok,err=pcall(m.emit,...)
    if not ok then m.stop();warn("[LUCID FX] "..m.id,err)end
end
local function pop(p,e)
    if dead or not cubes.opt.enabled or p==player or (e and (e.isLocal or e.isHidden or e.isInvisible or e.isVanished)) then return end
    local body=bodyOf(p,e)
    if not body or not visibleBody(body) or (p and p.Character==player.Character and player.Character) then return end
    local now=time()
    if cubes.opt.scope=="Recent" then
        local id=e and e.id or (p and read("entity","getPlayerEntityId",p))
        if now-math.max(recent[p] or -10,recent[id] or -10,recent[body] or -10)>.95 then return end
    end
    if now-(lastPop[body] or -1)<.38 then return end
    lastPop[body]=now
    safeEmit(cubes,body,p,nil,false)
end
local function fromId(id)
    if dead or not cubes.opt.enabled then return end
    if type(id)=="table" then id=id.entityId or id.id end
    if type(id)~="number" or id==read("entity","getLocalEntityId") then return end
    local e=read("entity","getEntityView",id)
    if type(e)~="table" then e={id=id} end
    pop(ownerOf(e),e)
end
-- Listen only for already-rendered game feedback. No client requests or changes to game handlers.
local subscription,attempted
local callback={fn=fromId}
local function subscribe()
    if attempted or not M.notice or type(M.notice.Connect)~="function" then return end
    attempted=true
    local box=callback
    local ok,connection=pcall(M.notice.Connect,"server_totem_used",function(id)
        if box.fn then pcall(box.fn,id) end
    end)
    if ok then subscription=connection end
end
local function soundMatch(value,id,depth)
    if not value or not id or depth>3 then return false end
    if type(value)=="table" then
        for _,v in pairs(value)do if soundMatch(v,id,depth+1) then return true end end
        return false
    end
    return tostring(value):match("%d+") == id
end
local function feedback(o)
    if dead or not o.Parent then return end
    local key=(o.Name.." "..tostring(o:GetAttribute("soundName") or "")):lower():gsub("[^%w]","")
    local id=o:IsA("Sound") and o.SoundId:match("%d+")
    local ids=M.sounds or {}
    local totem=cubes.opt.enabled and (key:find("totemuse",1,true) or key:find("totempop",1,true) or key:find("totemburst",1,true) or key=="totem" or soundMatch(ids.totemUse,id,0))
    local broken=shards.opt.enabled and (key:find("itembreak",1,true) or key:find("armorbreak",1,true) or soundMatch(ids.itemBreak,id,0))
    if not totem and not broken then return end
    local a=o.Parent
    while a and a~=workspace and not (a:IsA("Attachment") or a:IsA("BasePart")) do a=a.Parent end
    if not a or a==workspace then return end
    local pos=a:IsA("Attachment") and a.WorldPosition or a.Position
    local best,d,second=nil,math.huge,math.huge
    for _,p in ipairs(Players:GetPlayers())do
        local q=center(bodyOf(p))
        if q and q:IsA("BasePart") then
            local dist=(q.Position-pos).Magnitude
            if dist<d then best,second,d=p,d,dist elseif dist<second then second=dist end
        end
    end
    if not best or best==player or d>block()*1.35 or second-d<.18 then return end
    if totem then pop(best,nil) else seenAt[best]=time() end
end
local function watchSound(o)
    if signals[o] then return end
    if o:IsA("Sound") then
        signals[o]=o.Played:Connect(function()feedback(o)end)
        if o.IsPlaying then task.defer(feedback,o)end
    elseif o:IsA("ParticleEmitter") and o.Name:lower():find("totem",1,true) then
        signals[o]=o:GetPropertyChangedSignal("Enabled"):Connect(function()if o.Enabled then feedback(o)end end)
        task.defer(feedback,o)
    end
end
local function unwatch(o)
    if signals[o] then signals[o]:Disconnect();signals[o]=nil end
end
connect(workspace.DescendantAdded,watchSound)
connect(workspace.DescendantRemoving,unwatch)
local emitters=workspace:FindFirstChild("SoundEmitters")
if emitters then for _,o in ipairs(emitters:GetDescendants())do watchSound(o)end end
connect(Players.PlayerRemoving,function(p) previous[p]=nil;seenAt[p]=nil;recent[p]=nil end)
local function monitor(p,now)
    local body=bodyOf(p)
    if not body or not visibleBody(body) then previous[p]=nil;return end
    local state=previous[p]
    if not state or state.body~=body then
        state={body=body,missing={},hurt=-10}
        previous[p]=state
    end
    local id=read("entity","getPlayerEntityId",p)
    local e=id and read("entity","getEntityView",id)
    local h=humanoid(body)
    local hp=type(e)=="table" and tonumber(e.health) or (h and h.Health)
    if hp and hp<=0 or type(e)=="table" and (e.isDead or e.isHidden or e.isInvisible or e.isVanished) then previous[p]=nil;return end
    if hp and state.hp and hp<state.hp then state.hurt=now end
    state.hp=hp
    local pending=0
    for k,key in ipairs(slots)do
        local v=p:GetAttribute(key)
        local on=type(v)=="string" and v~="" and v~="air" and v~="none"
        if on then state.missing[k]=nil
        elseif state[k] then state.missing[k]=now end
        state[k]=on
        if state.missing[k] then pending=pending+1 end
    end
    if pending>1 then table.clear(state.missing);return end
    for k,t in pairs(state.missing) do
        local mode=shards.opt.confirm
        if now-t>.48 then state.missing[k]=nil
        elseif now-t>=.1 and (mode=="Slot" or math.abs((seenAt[p] or -10)-t)<.38 or (mode=="Check" and math.abs(state.hurt-t)<.32)) then
            state.missing[k]=nil
            safeEmit(shards,body,p,k,false)
        end
    end
end
local last=0
connect(Run.Heartbeat,function()
    local now=time()
    if now-last<.08 then return end
    last=now
    if cubes.opt.enabled then
        subscribe()
        local e=read("combat","getTargetedEntity_5",6)
        cubes.note=M.combat and "Мерцание при срабатывании тотема" or "Без цели игры выбери «Все в кадре»"
        if type(e)=="table" and e.id and not e.isHidden and not e.isInvisible then
            recent[e.id]=now
            local p=ownerOf(e)
            if p then recent[p]=now end
            local b=bodyOf(p,e)
            if b then recent[b]=now end
        end
        for key,t in pairs(recent) do if now-t>1 then recent[key]=nil end end
    end
    if shards.opt.enabled then
        for _,p in ipairs(Players:GetPlayers())do if p~=player then monitor(p,now) end end
    else table.clear(previous) end
end)
local clean=cubes.stop
cubes.stop=function()
    if dead then
        callback.fn=nil
        if subscription then pcall(function()subscription:Disconnect()end) end
        for o in pairs(signals)do unwatch(o)end
    end
    clean()
end
end
connect(demo.Activated,function()
    panel.Visible=false;launch.Visible=true
    for _,id in ipairs({"TargetHUD","PotionHUD"})do
        local item=all[id]
        if item.opt.enabled and item.demo then item.demo() end
    end
end)
local function unload(external)
    if dead then return end
    dead=true
    for _,c in ipairs(wires) do c:Disconnect() end
    for i=#order,1,-1 do local m=order[i];if m.stop then pcall(m.stop)end end
    for key in pairs(suppressed) do hideNative(key,false) end
    sight:Destroy()
    if not external then screen:Destroy() end
end
connect(exit.Activated,function()unload(false)end)
connect(signal.Event,function()unload(false)end)
connect(screen.Destroying,function()unload(true)end)
local frameTime=1/60
local age,check=0,5
local hints={TargetHUD="combat",PotionHUD="fx",Wings="body",ChinaHat="body",EnchantGlint="view"}
local function report()
    if current then
        local k=current.id
        local note=current.note
        if current.error then note="Ошибка · см. Output"
        elseif not current.opt.enabled then note="Выключено"
        elseif hints[k] and not M[hints[k]] then note="Ожидание · "..hints[k].." / стандартный режим"
        elseif (k=="Wings" or k=="ChinaHat") and read("cam","isFirstPerson") then note="Переключись на вид от третьего лица" end
        info.Text=note
    else
        local count=0
        for _ in pairs(M) do count+=1 end
        local active=0;for _,f in ipairs(order)do if f.opt.enabled then active+=1 end end
        info.Text=active.."/"..#order.." включено    /    "..(count>0 and ("Модули игры · "..count.."/16") or "Стандартный Roblox")
    end
end
style();show(nil)
connect(Run.RenderStepped,function(dt)
    if not screen.Parent then unload(true);return end
    frameTime+=(math.min(.1,dt)-frameTime)*math.min(dt*3,1)
    if frameTime>1/34 then slowFrames=true elseif frameTime<1/46 then slowFrames=false end
    reflect(dt);animateMenu(dt)
    age+=dt;check+=dt
    if check>=4 then check=0;discover() end
    if age>.25 then
        age=0
        if all.Crosshair.opt.enabled then hideNative("Crosshair",true) end
        if panel.Visible then report() end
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
