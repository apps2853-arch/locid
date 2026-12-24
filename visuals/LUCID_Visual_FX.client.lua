-- LUCID / FX Boxer. LocalScript, StarterPlayerScripts.
-- Local visuals only. Public client modules are optional, no client requests.
-- Optional Roblox audio asset ID, or put a Sound named BoxerHit in ReplicatedStorage.
local BOXER_HIT_ID = 0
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
    elseif p.kind=="hud" then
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
    if glass.elapsed<.065 then return end
    glass.phase+=glass.elapsed;glass.elapsed=0
    local t=glass.phase
    local angle=42+18*math.sin(t*.56)
    local roll=90+3*math.sin(t*.42)
    for f,p in pairs(glass.panes)do
        if not f.Parent then glass.panes[f]=nil
        elseif f.Visible then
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
local dirs={Client={body="PlayerBodies",cam="CameraController",move="MovementController_5",view="ViewmodelController",
    fx="ActiveEffects",entity="EntityRenderer",combat="CombatController_5",inv="InventoryController_5",glint="GlintRenderer"},
    Shared={audio="SoundIds",images="ImageIds",net="Network",items="ItemLookup",cfg="Config",pot="PotionEffects",prop="PropertyValues"}}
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
local launch=button(screen,"  LUCID   FX",U(12,68),U(108,37))
local jewel=make("Frame",launch,{Size=U(8,8),Position=U(11,14),Rotation=45,BorderSizePixel=0});round(jewel,2)
local launchRim=make("UIStroke",launch,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Transparency=.56})
local groupOf={Snow=3,Hotbar=2,Hearts=2,Scoreboard=2,Boxer=3,HitParticles=3,CustomArmor=3,Crosshair=2,Keystrokes=2,DynamicIsland=2,TargetHUD=2,PotionHUD=2,
    ChinaHat=3,Wings=3,EnchantGlint=3,
    GUIStyles=4,CustomFont=4}
local initials={Snow="SN",Hotbar="HB",Hearts="HP",Scoreboard="SB",Boxer="BX",HitParticles="FX",CustomArmor="AR",Crosshair="CH",Keystrokes="KS",DynamicIsland="DI",TargetHUD="TG",PotionHUD="FX",
    ChinaHat="HT",Wings="WG",EnchantGlint="GL",
    GUIStyles="UI",CustomFont="Aa"}
local defaultColors={Snow=5,Boxer=8,Hearts=3,CustomArmor=6,HitParticles=4,ChinaHat=2,Wings=6,EnchantGlint=2}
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
    info.Text=m and m.note or "17 функций   •   Настройки"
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
local runtime={events={},bound={},covered={}}
function runtime.listen()
    if not M.net or type(M.net.Connect)~="function" then return end
    for name,callback in pairs(runtime.events)do
        if not runtime.bound[name] then
            local function safe(...)
                if dead then return end
                local ok,msg=pcall(callback,...)
                if not ok then warn("[LUCID FX]",name,msg)end
            end
            local ok,result=pcall(M.net.Connect,name,safe)
            if ok and result~=false then runtime.bound[name]=safe end
        end
    end
end
function runtime.disconnect()
    for name,listener in pairs(runtime.bound)do pcall(M.net.Disconnect,name,listener)end
    table.clear(runtime.bound)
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
    if id~="CustomFont" then option("color","Цвет",{1,2,3,4,5,6,7,8},opt.color,hues) end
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
    local r=root();local v=read("move","getVelocity");local speed=v and v.Magnitude*30 or r and r.AssemblyLinearVelocity.Magnitude or 0
    local next=spread+(math.min(speed*.25,9)-spread)*math.min(dt*12,1)
    if math.abs(next-spread)>.04 then spread=next;draw() end
end

onStop=function()hideNative("Crosshair",false)end
m.change,m.stop,m.tick=onChange,onStop,onTick
end)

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

install("ChinaHat","China Hat","Видно от третьего лица",function(m,opt,hud,accent,option,action)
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
    local head=bodyPart("Head")
    local camera=workspace.CurrentCamera
    if not head or not camera or read("cam","isFirstPerson") or (camera.CFrame.Position-head.Position).Magnitude<2 then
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
end)

install("Wings","Wings","Видно от третьего лица",function(m,opt,hud,accent,option,action)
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
    local torso=bodyPart("Torso")
    local cam=workspace.CurrentCamera
    if not torso or not cam or read("cam","isFirstPerson") or (cam.CFrame.Position-torso.Position).Magnitude<2 then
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
end)

install("Snow","Interactive Snow","Снег на открытой земле · следы тают",function(m,opt,hud,accent,option)
    option("depth","Слой",{.04,.085,.14},.085,{"Иней","Снег","Сугроб"})
    option("radius","Радиус",{3,5,7},mobile and 3 or 5)
    option("regrow","Засыпание",{3,7,14},7)
    local folder,tiles,offsets={}, {},{}
    folder=nil
    local cursor,elapsed,clock=1,0,0
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.RespectCanCollide=true
    local function reset()
        if folder then folder:Destroy();folder=nil end
        table.clear(tiles);table.clear(offsets);cursor=1
        for i=-opt.radius,opt.radius do for j=-opt.radius,opt.radius do
            local d=i*i+j*j
            if d<=opt.radius^2 then table.insert(offsets,{x=i,z=j,d=d})end
        end end
        table.sort(offsets,function(a,b)return a.d<b.d end)
    end
    m.stop=reset;m.change=reset
    local function brush(pos,s)
        local tile=tiles[math.floor(pos.X/s).."/"..math.floor(pos.Z/s)]
        if tile and math.abs(pos.Y-tile.y)<s*1.35 then tile.touch=clock end
    end
    m.tick=function(dt)
        elapsed+=dt;clock+=dt
        if elapsed<.067 then return end
        local step=elapsed;elapsed=0
        local pos,_,custom=motion()
        if not pos then if folder then reset()end;return end
        local s=block()
        local x,z=math.floor(pos.X/s),math.floor(pos.Z/s)
        if not folder then folder=make("Folder",workspace,{Name="LucidSnow"})end
        local exclude={folder}
        local body=char();if body then table.insert(exclude,body)end
        if workspace.CurrentCamera then table.insert(exclude,workspace.CurrentCamera)end
        params.FilterDescendantsInstances=exclude
        for n=1,(mobile and 3 or 6)do
            local off=offsets[cursor];cursor=cursor%#offsets+1
            local ix,iz=x+off.x,z+off.z
            local key=ix.."/"..iz
            local p=V((ix+.5)*s,pos.Y+2*s,(iz+.5)*s)
            local hit=workspace:Raycast(p,V(0,-6*s,0),params)
            local t=tiles[key]
            if hit and hit.Normal.Y>.96 and hit.Material~=Enum.Material.Water and
                (not hit.Instance:IsA("BasePart") or hit.Instance.Anchored) and
                not workspace:Raycast(hit.Position+V(0,.1,0),V(0,42*s,0),params) then
                if not t then
                    local shade=white:Lerp(accent(),.31):Lerp(C(148,185,235),.08+.08*math.sin(ix*8+iz*3))
                    t={x=ix,z=iz,amount=.03,p=localPart(folder,V(s,.01,s),shade,Enum.Material.Snow)}
                    tiles[key]=t
                end
                t.y=hit.Position.Y
            elseif t then t.p:Destroy();tiles[key]=nil end
        end
        if not custom or read("move","isOnGround")~=false then brush(pos,s)end
        local entities=read("entity","getEntityViewList_5")
        if type(entities)=="table" then
            local n=0
            for _,e in pairs(entities)do
                if type(e)=="table" and e.player and typeof(e.position)=="Vector3" and not e.isHidden and not e.isInvisible and not e.isVanished then brush(e.position*s,s)end
                n+=1;if n>=32 then break end
            end
        end
        for key,t in pairs(tiles)do
            local d=(t.x-x)^2+(t.z-z)^2
            if d>opt.radius^2 or math.abs(pos.Y-t.y)>s*5 then t.p:Destroy();tiles[key]=nil
            else
                if t.touch and clock-t.touch<.28 then t.amount=.05 else t.amount=math.min(1,t.amount+step/(t.touch and opt.regrow or 1.4))end
                local height=math.max(.012,s*opt.depth*t.amount)
                t.p.Size=V(s+.004,height,s+.004)
                t.p.CFrame=cf((t.x+.5)*s,t.y+height*.5,(t.z+.5)*s)
                t.p.Transparency=1-t.amount*.95*math.clamp(opt.radius+.25-math.sqrt(d),0,1)
            end
        end
    end
end)

local function partsOf(o)
    if not o then return {} end
    if o:IsA("BasePart") then return {o}end
    local out={}
    for _,v in ipairs(o:GetDescendants())do if v:IsA("BasePart")then out[#out+1]=v end end
    return out
end
install("CustomArmor","Custom Armor","Только своя надетая броня",function(m,opt,hud,accent,option)
    option("style","Облик",{"Knight","Ronin","Void"},"Ronin",{"Рыцарь","Ронин","Обсидиан"})
    option("glow","Подсветка",{.25,.55,1},.55)
    local shell,original,anchors,scan,body,time=nil,nil,{},1,nil,0
    local set,own,restore=changes()
    local function clear()
        if shell then shell.folder:Destroy();shell=nil end
        restore();table.clear(runtime.covered);table.clear(anchors)
        scan=1;original=nil;body=nil
    end
    m.stop=clear;m.change=clear
    local function build(c,armor)
        clear();scan=0;original=armor;body=c
        local native=partsOf(armor)
        if #native==0 then return end
        shell=rig("LucidCustomArmor")
        local hue=accent();local deep=black:Lerp(hue,.16)
        local silver=C(187,203,219):Lerp(hue,.32)
        for i,p in ipairs(native)do
            if i>48 then break end
            if p.Transparency<.98 and (p.LocalTransparencyModifier or 0)<.98 then
                local sz=p.Size
                local x,y,z=sz.X,sz.Y,sz.Z
                local mat=opt.style=="Knight" and silver or deep
                -- Reuse the game's fitted mesh when possible, without duplicating any scripts or joints.
                local copy
                if p:IsA("MeshPart") and p.Archivable then
                    local ok,v=pcall(function()
                        local clone=p:Clone()
                        clone:ClearAllChildren();clone.TextureID=""
                        clone.Anchored=true;clone.CanCollide=false;clone.CanQuery=false;clone.CanTouch=false
                        clone.CastShadow=false;clone.LocalTransparencyModifier=0
                        clone.Color=mat;clone.Material=Enum.Material.Metal;clone.Parent=shell.folder
                        return clone
                    end)
                    if ok then copy=v end
                end
                if not copy then
                    shell.box(i,cf(),sz*1.012,mat,.02,Enum.Material.Metal)
                end
                anchors[i]={source=p,copy=copy}
                set(p,"LocalTransparencyModifier",1);runtime.covered[p]=true
                if i<=16 and x>.22 and y>.24 and z>.12 then
                    local function trim(y0,w,h,ang,col)
                        shell.box(i,cf(0,y0,-z*.519)*rot(0,0,ang),V(w,h,.046),col,1-opt.glow)
                    end
                    local head=p.Name:lower():find("head") or p.Name:lower():find("helmet")
                    if opt.style=="Ronin" then
                        for j=-1,1 do
                            shell.box(i,cf(0,y*.235*j,0),V(x*1.043,y*.138,z*1.04),deep:Lerp(hue,.23+j*.06),.02,Enum.Material.Metal)
                            trim(y*.235*j-y*.052,x*1.04,.034,0,hue)
                        end
                    elseif opt.style=="Void" then
                        for _,sign in ipairs({-1,1})do
                            shell.box(i,cf(sign*x*.18,0,-z*.53)*rot(0,0,sign*.55),V(x*.09,y*.52,.06),hue,.13)
                        end
                        local gem=shell.box(i,cf(0,y*.14,-z*.55)*rot(.36,.43,.75),V(1,1,1)*math.min(x,y)*.21,hue,.07)
                        sparkles(socket(gem,cf()),hue,1,.1,.14,.4)
                    else
                        for _,sign in ipairs({-1,1})do
                            shell.box(i,cf(0,sign*y*.4,0),V(x*1.06,.062,z*1.06),deep,.03,Enum.Material.Metal)
                        end
                        trim(0,x*.095,y*.78,0,hue);trim(y*.18,x*.69,.046,0,hue)
                    end
                    if head then trim(.07*y,.8*x,.077,0,white)end
                end
            end
        end
        if not next(anchors)then clear()end
    end
    m.tick=function(dt)
        scan+=dt;time+=dt
        local cam=workspace.CurrentCamera
        if not cam or read("cam","isFirstPerson")then if shell then clear()end;return end
        if scan>=.28 then
            local c=char()
            local armor=c and c:FindFirstChild("Armor",true)
            if armor and (armor~=original or body~=c) then build(c,armor)
            elseif not armor and shell then clear()end
            scan=0
        end
        if not shell then return end
        local hasParts=false
        for i,a in pairs(anchors)do
            if not a.source.Parent then clear();return end
            shell.bases[i]=a.source.CFrame
            if a.copy then a.copy.CFrame=a.source.CFrame else hasParts=true end
        end
        if hasParts or next(anchors) then shell.flush()end
    end
end)

install("Boxer","Boxer","Меч → перчатка · вид от первого лица",function(m,opt,hud,accent,option,action)
    option("style","Модель",{"Classic","Midnight","Gold"},"Classic",{"Ринг","Ночь","Чемпион"})
    option("size","Размер",{.8,1,1.22},1)
    option("sound","Звук",{true,false},true,{"Да","Нет"})
    option("volume","Громкость",{.25,.5,.75,1},.75)
    local set,own,restore=changes()
    local glove,anchor,scan,phase,strike=nil,nil,1,0,1
    local function clear()
        restore()
        if glove then glove.folder:Destroy();glove=nil end
        runtime.sword=nil;anchor=nil;scan=1
    end
    m.change=clear;m.stop=clear
    local function sword()
        local cam=workspace.CurrentCamera
        if not cam then return end
        local vm=cam:FindFirstChild("Viewmodel") or cam:FindFirstChild("ViewModel")
        local item=read("view","getShownItemModel")
        if typeof(item)=="table" then item=item.model or item.itemModel end
        if typeof(item)~="Instance" or item==vm or not item.Parent then item=nil end
        local stack=read("inv","getSelectedStack") or read("inv","getHandStack_5","main")
        local key=type(stack)=="table" and stack.itemId or read("inv","getSelectedItemId")
        local id=tostring(key or ""):lower():gsub("@.*","")
        local info=M.items and M.items[id]
        if id~="" and not id:find("sword") and not (info and info.kind=="sword")then return end
        if not item and vm then
            for _,p in ipairs(vm:GetChildren())do
                if p.Name:lower():find("sword") and (p:IsA("Model") or p:IsA("BasePart"))then item=p;break end
            end
        end
        local c=char()
        item=item or (c and c:FindFirstChildOfClass("Tool"))
        if not item or (id=="" and not item.Name:lower():find("sword")) then return end
        if not item:IsA("Tool") and (not vm or not item:IsDescendantOf(vm))then return end
        if read("cam","isFirstPerson")==false then return end
        if item:IsA("Tool") and not vm then
            local head=c and c:FindFirstChild("Head")
            if head and (head.Position-cam.CFrame.Position).Magnitude>2 then return end
        end
        return item
    end
    local function fitGlove(item)
        clear()
        local pieces=partsOf(item)
        if #pieces==0 then return end
        runtime.sword=item;anchor=pieces[1]
        for _,p in ipairs(pieces)do set(p,"LocalTransparencyModifier",1)end
        glove=rig("LucidBoxer")
        local leather=opt.style=="Gold" and C(220,154,54) or opt.style=="Midnight" and C(29,32,46) or accent()
        local piping=opt.style=="Classic" and white or accent()
        local function cushion(x,y,z,w,h,d,color,angle)
            local p=glove.box(1,cf(x,y,z)*rot(0,0,angle or 0),V(1,1,1),color,0,Enum.Material.SmoothPlastic)
            make("SpecialMesh",p,{MeshType=Enum.MeshType.Sphere,Scale=V(w,h,d)})
        end
        cushion(0,.1,-.17,.92,.94,1.02,leather)
        cushion(0,.28,-.45,.97,.72,.72,leather:Lerp(white,.07))
        cushion(-.346,-.08,-.09,.438,.68,.51,leather:Lerp(black,.17),.52)
        cushion(-.025,-.18,.13,.83,.68,.73,leather:Lerp(black,.16))
        glove.box(1,cf(0,-.42,.27),V(.7,.43,.57),black,0,Enum.Material.SmoothPlastic)
        for _,y in ipairs({-.61,-.23})do glove.box(1,cf(0,y,.27),V(.72,.046,.591),piping,.04)end
        glove.box(1,cf(0,-.42,.566)*rot(0,0,pi/4),V(.194,.194,.022),piping,.03)
        glove.box(1,cf(0,-.42,.583)*rot(0,0,pi/4),V(.098,.098,.025),black,0)
    end
    runtime.punch=function()strike=0 end
    action("Проверить звук",function()if runtime.play then runtime.play(true)end end)
    m.tick=function(dt)
        scan+=dt;phase+=dt;strike+=dt
        if scan>.075 or (anchor and not anchor.Parent)then
            local found=sword()
            if found~=runtime.sword or (anchor and not anchor.Parent)then
                if found then fitGlove(found)else clear()end
            end
            scan=0
        end
        if not glove then return end
        local camera=workspace.CurrentCamera
        if not camera then clear();return end
        local native=tonumber((read("view","getSwing"))) or 0
        local punch=math.max(sin(pi*math.clamp(strike/.275,0,1)),sin(pi*math.clamp(native,0,1)))
        local dz=1.95/opt.size
        local aspect=camera.ViewportSize.X/math.max(1,camera.ViewportSize.Y)
        local x=math.min(1.09,.53*aspect)
        local zoom=math.tan(math.rad(camera.FieldOfView or 70)*.5)
        glove.bases[1]=camera.CFrame*cf((x-.48*punch)*dz/1.95,(-.64+.41*punch+.036*sin(phase*3))*dz/1.95,-(dz+.77*punch)*.7/math.max(.38,zoom))*rot(-.35-.57*punch,.28,-.24+.4*punch)
        glove.flush()
    end
end)

do
    local audioService=game:GetService("SoundService")
    local last,muting,untilTime=nil,nil,0
    local soundNames,known={},setmetatable({},{__mode="k"})
    local function prepare()
        if not M.audio or next(soundNames)then return end
        for _,k in ipairs({"attackStrong","attackWeak","attackSweep","attackKnockback","criticalHit"})do
            local row=M.audio[k]
            if row then for _,id in ipairs(row.idList or {})do soundNames[id]=k end end
        end
    end
    local function close(o)
        local parent=o.Parent
        if not parent or not parent:IsA("Attachment")then return true end
        local pos=read("move","getRenderPosition")
        return not pos or (parent.WorldPosition-pos*block()).Magnitude<block()*2.2
    end
    local function silence(o)
        if not muting or os.clock()>untilTime or not o.Parent or not runtime.sword then return end
        if soundNames[o.SoundId]==muting and close(o)then o:Stop();muting=nil end
    end
    local function monitor(o)
        if not o:IsA("Sound") or o.Name=="LucidPunch" or known[o]then return end
        known[o]=o.Played and o.Played:Connect(function()silence(o)end) or true
        if o.IsPlaying then silence(o)end
    end
    for _,root in ipairs({workspace.Terrain,audioService})do
        for _,o in ipairs(root:GetDescendants())do monitor(o)end
        connect(root.DescendantAdded,monitor)
    end
    connect(workspace.DescendantAdded,monitor)
    local disconnect=runtime.disconnect
    runtime.disconnect=function()
        for o,c in pairs(known)do if c~=true then c:Disconnect()end end
        table.clear(known)
        disconnect()
    end
    local punch=make("Sound",screen,{Name="LucidPunch"})
    local bass=make("EqualizerSoundEffect",punch,{LowGain=4,MidGain=0,HighGain=-3})
    local function selectSource()
        local preset=RS:FindFirstChild("BoxerHit")
        local id=tonumber(script and script:GetAttribute("BoxerHitId")) or BOXER_HIT_ID
        local source=preset and preset:IsA("Sound") and preset.SoundId or ""
        if id>0 then source="rbxassetid://"..id end
        local fallback=source==""
        if fallback then
            local info=M.audio and M.audio.attackStrong
            source=info and info.idList and info.idList[1]
        end
        return source,fallback
    end
    local initial=selectSource()
    if initial and initial~="" then punch.SoundId=initial end
    runtime.play=function(preview)
        local boxer=all.Boxer
        if not preview and (not boxer.opt.enabled or not boxer.opt.sound or not runtime.sword)then return false end
        local source,fallback=selectSource()
        if not source or source==""then return false end
        if punch.SoundId~=source then punch.SoundId=source end
        punch.Volume=boxer.opt.volume;punch.PlaybackSpeed=fallback and .78 or 1
        bass.Enabled=fallback
        punch.TimePosition=0;punch:Play()
        last=os.clock()
        return punch.IsLoaded or fallback
    end
    runtime.events.server_attack_sound=function(id,name)
        if typeof(id)=="string" and type(name)=="number" then id,name=name,id end
        if not runtime.sword or not id or id~=read("entity","getLocalEntityId")then return end
        if name~="attackStrong" and name~="attackWeak" and name~="attackKnockback" and name~="attackSweep" and name~="criticalHit" then return end
        runtime.punch()
        if not all.Boxer.opt.sound then return end
        prepare()
        if (last and os.clock()-last<.09) or runtime.play(false) then
            muting=name;untilTime=os.clock()+.075
            for s in pairs(known)do if s.IsPlaying then silence(s)end end
        end
    end
end

install("HitParticles","Custom Hit Particles","Частицы на месте попадания",function(m,opt,hud,accent,option,action)
    option("style","Форма",{"Nova","Pixel","Petal"},"Nova",{"Искры","Пиксели","Лепестки"})
    option("count","Количество",{6,10,16,24},mobile and 6 or 10)
    option("life","Время",{.32,.56,.82},.56)
    local saved,bursts={},{}
    local function native(o)
        if not o:IsA("ParticleEmitter") or not o.Parent then return false end
        local name=(o.Parent.Name or ""):lower()
        if name=="criticalparticles" or name=="enchantedhitparticles" or name=="damageindicatorparticles" then return true end
        if M.images and o.Texture and o.Texture~="" then
            return o.Texture==M.images.particleCritical or o.Texture==M.images.particleDamageIndicator or o.Texture==M.images.particleEnchantedHit
        end
        return false
    end
    local hidden=NumberSequence.new(1)
    local function filter(o)
        if opt.enabled and native(o) and not saved[o]then
            saved[o]=o.Transparency;o.Transparency=hidden;o:Clear()
        end
    end
    local function clean()
        for o,old in pairs(saved)do if o.Transparency==hidden then o.Transparency=old end end
        table.clear(saved)
        for _,f in ipairs(bursts)do f.r.folder:Destroy()end
        table.clear(bursts)
    end
    local function scan()
        for _,o in ipairs(workspace.Terrain:GetDescendants())do filter(o)end
    end
    connect(workspace.Terrain.DescendantAdded,filter)
    m.stop=clean
    m.change=function()clean();if opt.enabled then scan()end end
    local function hit(pos)
        if not opt.enabled or not workspace.CurrentCamera or (workspace.CurrentCamera.CFrame.Position-pos).Magnitude>100 then return end
        if #bursts>=(mobile and 3 or 6)then table.remove(bursts,1).r.folder:Destroy()end
        local r=rig("LucidHit")
        local f={r=r,age=0,parts={},pos=pos}
        bursts[#bursts+1]=f
        for i=1,opt.count do
            local a=i*2*pi/opt.count+os.clock()
            local dir=V(cos(a),.25+sin(i*4.12)*.88,sin(a))
            local size=opt.style=="Nova" and V(.045,.045,.36) or opt.style=="Pixel" and V(.147,.147,.147) or V(.14,.059,.245)
            local p=r.box(i,cf(),size,accent():Lerp(white,i%4*.19),.04)
            if opt.style=="Petal"then
                p.Size=V(1,1,1);make("SpecialMesh",p,{MeshType=Enum.MeshType.Sphere,Scale=size})
            elseif opt.style=="Nova" and i%2==0 then ribbon(p,.071,accent(),.12,.24)end
            p.CFrame=cf(pos)
            f.parts[i]={p=p,dir=dir*(1.17+(i%4)*.26)}
        end
    end
    action("Предпросмотр",function()
        local cam=workspace.CurrentCamera
        if cam then hit(cam.CFrame.Position+cam.CFrame.LookVector*7)end
    end)
    runtime.events.server_hit_particles=function(id)
        if not opt.enabled or id==nil then return end
        if type(id)=="table" then id=id.id end
        local e=read("entity","getEntityView",id)
        if not e or e.isHidden or e.isInvisible or e.isVanished then return end
        local center=read("entity","getEntityDrawPosition",id) or e.position
        if typeof(center)=="Vector3"then hit((center+V(0,.98*(e.scale or 1),0))*block())end
    end
    local checked=false
    m.tick=function(dt)
        if not checked and M.images then checked=true;scan()end
        for o in pairs(saved)do
            if not o.Parent then saved[o]=nil
            elseif not native(o)then
                if o.Transparency==hidden then o.Transparency=saved[o]end;saved[o]=nil
            elseif o.Transparency~=hidden then saved[o]=o.Transparency;o.Transparency=hidden end
        end
        for i=#bursts,1,-1 do
            local f=bursts[i];f.age+=dt
            local u=f.age/opt.life
            if u>=1 then f.r.folder:Destroy();table.remove(bursts,i)
            else
                for j,v in ipairs(f.parts)do
                    local p=f.pos+v.dir*(1-(1-u)^3)+V(0,-1.13*u*u,0)
                    v.p.Transparency=u*u
                    f.r.bases[j]=opt.style=="Nova" and CFrame.lookAt(p,p+v.dir) or cf(p)*rot(u*4,j+u*7,u*3)
                end
                f.r.flush()
            end
        end
    end
end)

install("EnchantGlint","Enchant Glint","Оружие и броня · свечение по контуру",function(m,opt,hud,accent,option,action)
local onChange,onStop,onTick
option("style","Материал",{"Liquid","Nebula","Glow","Frost","Rune","Prism","Pulse"},"Liquid",{"Поток","Туманность","Сияние","Иней","Руны","Призма","Пульс"})
option("strength","Яркость",{.25,.5,.8,1},.8)
option("speed","Скорость",{.5,1,1.5,2},1)
option("scale","Узор",{.5,1,1.75},1,{"Мелкий","Средний","Крупный"})
option("scope","Предметы",{"Marked","Tools"},"Tools",{"Зачарованные","Всё"})
local patterns={Liquid=true,Nebula=true,Glow=true,Frost=true}
local N=mobile and 32 or 64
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
-- Geometry-independent sample coordinates. Retain the 64x64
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
local function bind(map,opt)
    local budget=mobile and 14 or 26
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
    local nextFrame=floor(now*(mobile and 15 or 24)/opt.speed)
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
    local limit=weapon and (mobile and 48 or 96) or 1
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
    local modelL,modelR=modelKey(left),modelKey(right)
    local function use(o,side)
        if runtime.sword and (o==runtime.sword or o:IsDescendantOf(runtime.sword)) then return end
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
    if shown and shown~=vm and shown~=runtime.sword then use(shown,1)end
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

local function rescan()
    local desired,count={},0
    local function want(o,weapon,side)
        if not o or desired[o] or (o:IsA("BasePart") and not visible(o)) or count>=(mobile and 10 or 14) then return end
        count+=1;desired[o]=true
        local rec=map[o]
        if rec and rec.empty then
            local sample=o:IsA("BasePart") and o or o:FindFirstChildWhichIsA("BasePart",true)
            if sample and visible(sample) then rec.invalid=true end
        end
        if rec and (rec.invalid or rec.outline.Parent~=o or (rec.pixels[1] and (not rec.pixels[1].part.Parent or not visible(rec.pixels[1].part))))then
            remove(rec);map[o]=nil
        end
        if not map[o] then enroll(o,weapon)end
        local active=map[o]
        active.side=side or (weapon and 3 or 4)
        active.rank=count
        active.offset=weapon and 0 or count*.074
    end
    local c=char()
    local every=opt.scope=="Tools"
    hands(want,every)
    if c then
        for _,o in ipairs(c:GetChildren())do
            if o:IsA("Tool") or o:IsA("Accessory") then
                if o~=runtime.sword and (marked(o) or every and o:IsA("Tool")) then want(o:FindFirstChild("Handle"),true)end
            elseif (o:IsA("BasePart") or o:IsA("Model")) and marked(o) then want(o,false)end
        end
        local armor=c:FindFirstChild("Armor",true)
        if armor then
            for _,p in ipairs(armor:GetDescendants())do
                if p:IsA("BasePart") and not runtime.covered[p] and (every or marked(p) or marked(armor))then want(p,false) end
                if count>=(mobile and 10 or 14) then break end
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
    if scan>=.09 then scan=0;rescan()end
    if refresh<(mobile and 1/24 or 1/36)then return end
    refresh=0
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
            h.FillColor=tint;h.OutlineColor=high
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
            if o~=current then
                clear();current=o
                if o then view=build(o,set,own)end
            end
            elapsed=0
        end
        if current and view and update then update(view,dt,set)end
    end
end
install("Hotbar","Custom Hotbar","Штатные слоты и управление",function(m,opt,hud,accent,option)
    option("style","Материал",{"Glass","Dark","Line"},"Glass",{"Стекло","Графит","Линия"})
    option("speed","Анимация",{9,17,32},17)
    local function build(c,set,own)
        if c:IsA("ImageLabel") then set(c,"ImageTransparency",1)end
        set(c,"BackgroundColor3",ink)
        set(c,"BackgroundTransparency",opt.style=="Dark" and .08 or opt.style=="Glass" and .33 or .6)
        rounded(c,9,own,set)
        own(make("UIStroke",c,{Thickness=1,Color=white,Transparency=.69}))
        if not c:FindFirstChildOfClass("UIGradient")then
            own(make("UIGradient",c,{Color=ColorSequence.new(white,C(140,179,214)),Rotation=86,Transparency=transparency({0,.17,.22,0,1,.04})}))
        end
        local sel=c:FindFirstChild("Selector")
        local mark=own(make("Frame",c,{Name="LucidSelection",Active=false,BorderSizePixel=0,BackgroundColor3=accent(),BackgroundTransparency=.82,Size=UDim2.fromScale(1/9,.98),ZIndex=(c.ZIndex or 1)+1}))
        round(mark,7)
        if opt.style~="Line" then make("UIStroke",mark,{Color=accent(),Thickness=1.6}) end
        local stripe=make("Frame",mark,{Position=UDim2.fromScale(.21,.89),Size=UDim2.fromScale(.58,.062),BackgroundColor3=accent(),BorderSizePixel=0});round(stripe,5)
        for i=1,8 do
            own(make("Frame",c,{Name="LucidDivider",Size=UDim2.new(0,1,.46,0),Position=UDim2.fromScale((1+20*i)/182,.27),BackgroundColor3=white,BackgroundTransparency=.81,BorderSizePixel=0}))
        end
        if sel then
            local function hide(o)
                if o:IsA("GuiObject") then set(o,"BackgroundTransparency",1)end
                if o:IsA("ImageLabel")then set(o,"ImageTransparency",1)end
                if o:IsA("UIStroke")then set(o,"Enabled",false)end
            end
            hide(sel);for _,o in ipairs(sel:GetDescendants())do hide(o)end
        end
        return {selector=sel,mark=mark}
    end
    nativeSkin(m,opt,function()return container("Hotbar")end,build,function(v,dt)
        local sel=v.selector
        local goal
        if sel and sel.Parent then
            goal=sel.Position;v.mark.Size=sel.Size;v.mark.AnchorPoint=sel.AnchorPoint
            v.mark.Visible=sel.Visible
        else
            local slot=tonumber((read("inv","getSelectedSlot_5"))) or 1
            goal=UDim2.fromScale((1+20*math.clamp(slot-1,0,8))/182,0)
        end
        if not v.pos then v.pos=goal else v.pos=v.pos:Lerp(goal,1-math.exp(-dt*opt.speed))end
        v.mark.Position=v.pos
    end)
end)
install("Hearts","Custom Hearts","Основные, дополнительные и золотые сердца",function(m,opt,hud,accent,option)
    option("style","Форма",{"Heart","Gem","Bar"},"Heart",{"Сердце","Кристалл","Сегмент"})
    option("pulse","Пульс",{true,false},true,{"Да","Нет"})
    -- Read each displayed sprite, including half hearts, instead of assuming 20 HP.
    local state={["81886245946805"]=1,["121436422637206"]=.5,["104154562105998"]=0,["124569087499235"]=1,["97258280960974"]=.5}
    local function find()
        local c=container("Hotbar")
        return c and (c:FindFirstChild("StatusHeath") or c:FindFirstChild("StatusHealth"))
    end
    local function build(c,set,own)
        local rows={}
        for _,name in ipairs({"HP","ExtraHP","AbsorptionHP"})do
            local row=c:FindFirstChild(name)
            if row then for _,icon in ipairs(row:GetChildren())do
                if icon:IsA("ImageLabel") and icon.Name:lower():match("^heart%d+$")then
                    local base=own(make("Frame",icon,{Name="LucidHeart",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=(icon.ZIndex or 1)+1}))
                    local clip=make("Frame",base,{ClipsDescendants=true,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=base.ZIndex+1})
                    local function glyph(parent,color,z)
                        local t=label(parent,opt.style=="Heart" and "♥" or opt.style=="Gem" and "◆" or "▰",14,U(0,0),UDim2.fromScale(1,1))
                        t.ZIndex=z;t.TextScaled=true;t.TextColor3=color;t.Font=Enum.Font.GothamBold
                        t.TextStrokeTransparency=.24;t.TextTruncate=Enum.TextTruncate.None
                        return t
                    end
                    local back=glyph(base,C(39,44,55),base.ZIndex)
                    local tint=name=="AbsorptionHP" and C(255,209,71) or accent()
                    local front=glyph(clip,tint,base.ZIndex+2)
                    make("UIGradient",front,{Color=ColorSequence.new(white,C(181,166,200)),Rotation=90})
                    table.insert(rows,{icon=icon,shift=icon:FindFirstChild("Shifted"),base=base,clip=clip,front=front,tint=tint,normal=icon.ImageTransparency})
                end
            end end
        end
        return rows
    end
    local elapsed=1
    nativeSkin(m,opt,find,build,function(rows,dt,set)
        elapsed+=dt;if elapsed<.046 then return end;elapsed=0
        for _,v in ipairs(rows)do
            local key=tostring(v.icon.Image):match("(%d+)$")
            local value=state[key]
            if value~=nil then
                set(v.icon,"ImageTransparency",1)
                if v.shift then set(v.shift,"ImageTransparency",1)end
                v.base.Visible=true
                if value~=v.value then
                    v.value=value;v.age=0;v.clip.Visible=value>0
                    v.clip.Size=UDim2.fromScale(value,1)
                    v.front.Size=UDim2.fromScale(value==.5 and 2 or 1,1)
                end
                v.age+=.05
                local bump=opt.pulse and math.max(0,1-v.age*3.5) or 0
                v.front.TextColor3=v.tint:Lerp(white,bump)
                v.base.Position=UDim2.fromScale(0,-bump*.19)
            elseif v.base.Visible then
                v.base.Visible=false;set(v.icon,"ImageTransparency",v.normal)
            end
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
        round(panel,15);plate(panel,"hud",nil,15)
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
            row.line.Visible=row.row.Visible and row.source.Visible and text~="" and (opt.style~="Compact" or row.key~="Group" and row.key~="Progress" and row.key~="Playtime")
            if row.line.Visible then
                row.line.Text=text;row.line.Position=U(12,y);y+=19
            end
        end
        v.panel.Size=U(196,y+9)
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
    for _,v in pairs(keys)do v.view.Visible=not compact;v.alpha=0 end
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
        local a=v.alpha+((pressed and 1 or 0)-v.alpha)*blend
        v.alpha=a<.01 and 0 or a>.99 and 1 or a
        v.view.BackgroundColor3=accent()
        v.view.BackgroundTransparency=1-v.alpha
        v.view.TextColor3=white:Lerp(ink,v.alpha)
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
local island=button(hud,"",UDim2.new(.5,0,0,12),U(246,38));island.AnchorPoint=Vector2.new(.5,0)
island:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
local border=make("UIStroke",island,{Thickness=1,Transparency=.82,Color=accent(),ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
plate(island,"hud",border,100)
local divider=make("Frame",island,{Position=U(78,12),Size=U(1,14),BorderSizePixel=0,BackgroundColor3=muted,BackgroundTransparency=.63})
island.AutoButtonColor=false
local scale=make("UIScale",island,{Scale=fit()})
local beacon=make("Frame",island,{Position=U(14,16),Size=U(7,7),BackgroundColor3=accent(),BorderSizePixel=0});round(beacon,7)
local brand=label(island,"LUCID",13,U(25,0),U(48,38))
local inner=label(island,"",12,U(83,0),UDim2.new(1,-97,0,38))
local identity=label(island,player.DisplayName,12,U(10,33),UDim2.new(1,-20,0,19))
identity.Visible=false
local chart=make("Frame",island,{Position=U(0,56),Size=UDim2.new(1,0,0,18),BackgroundTransparency=1,Visible=false})
local history,columns={},{}
for i=1,20 do
    columns[i]=make("Frame",chart,{AnchorPoint=Vector2.new(.5,1),Position=UDim2.fromScale(.12+(i-1)*.04,1),Size=U(4,2),BorderSizePixel=0,BackgroundTransparency=.25})
    round(columns[i],2)
end
local w,h,goalWidth=246,38,246
local expanding=false;local elapsed,frames,fps=0,0,0
connect(island.Activated,function()expanding=not expanding end)
onChange=function()
    table.clear(history);expanding=false;chart.Visible=false;identity.Visible=false;elapsed=0;frames=0
    tune(island,opt.style=="Glass" and accent():Lerp(ink,.85) or ink,
        opt.style=="Minimal" and .33 or .055,opt.style=="Minimal" and .11 or opt.style=="Glass" and .06 or 0)
end
onTick=function(dt,rawDt)
    local goal=expanding and 86 or 38
    chart.Visible=h>76
    identity.Visible=h>52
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
        goalWidth=math.min(300,math.max(173,112+#inner.Text*6.25));if not glass.enabled then border.Color=accent()end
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
    runtime.disconnect()
    for _,c in ipairs(wires) do c:Disconnect() end
    for i=#order,1,-1 do local m=order[i];if m.stop then pcall(m.stop)end end
    for key in pairs(suppressed) do hideNative(key,false) end
    sight:Destroy()
    if not external then screen:Destroy() end
end
connect(exit.Activated,function()unload(false)end)
connect(signal.Event,function()unload(false)end)
connect(screen.Destroying,function()unload(true)end)
local age,poll,check=0,0,5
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
        info.Text=active.."/17 включено    /    "..(count>0 and ("Модули игры · "..count.."/15") or "Стандартный Roblox")
    end
end
style();show(nil)
connect(Run.RenderStepped,function(dt)
    if not screen.Parent then unload(true);return end
    reflect(dt);animateMenu(dt)
    age+=dt;check+=dt;poll+=dt
    if check>=4 then check=0;discover() end
    if age>.25 then
        age=0;runtime.listen();
        if all.Crosshair.opt.enabled then hideNative("Crosshair",true) end
        if panel.Visible then report() end
    end
    if poll>=.05 then
        poll=0
        if all.TargetHUD.opt.enabled then pollTarget() else target=nil end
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
