-- shkalik dlc 1.9.9 PC + Mobile | T: HUD | Right Shift: menu | R toggles Aim + Trigger. Space to jump.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
if RunService:IsServer() then return end
if game.PlaceId~=112778548846400 and game.GameId~=10777010181 then
    warn("[LUCID VARO] Wrong place");return
end
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("DummyTriggerPanel")
if old then
    local unload = old:FindFirstChild("LucidUnload")
    if unload and unload:IsA("BindableFunction") then
        local success, err = pcall(function() unload:Invoke() end)
        if not success then warn("[LUCID Previous Unload]", err) end
    end
    if old.Parent then old:Destroy() end
end

local me=Players.LocalPlayer
local UIS=game:GetService("UserInputService")
local guiService=game:GetService("GuiService")
local S={aimRange=4,cone=55,speed=45,delay=0,sprint=true,mace=false,maceSlot=2,pearlSlot=8,pearl=false,noFire=false,dot=false,pearlBind="MouseButton3",spear=false,spearSlot=9,spearBind="G",noSlow=false,aim=true,trigger=true}
local modelCache,bodyPartCache={},setmetatable({},{__mode="k"})
local lastTarget=nil
local function score(eye,look,point,dist,range,cone,locked)
    local delta=point-eye
    if delta.Magnitude<.0001 then return nil end
    local dot=math.clamp(look:Dot(delta.Unit),-1,1)
    if dot<math.cos(math.rad(cone)) then return nil end
    -- LUCID 9.32 pickAimTarget: prioritize the view angle and preserve the current target.
    return math.acos(dot)*2.2+dist/math.max(range,.001)*.45-(locked and .20 or 0)
end
local function blendStep(yaw,pitch,cy,cp,dt,feel)
    local delta=(yaw-cy+math.pi)%(2*math.pi)-math.pi
    local dp=pitch-cp
    local err=math.sqrt(delta*delta+dp*dp)
    local pace=5+S.speed*.23
    local alpha=1-math.exp(-pace*math.clamp(dt or 1/60,0,.065))
    if err<math.rad(.30) then alpha=1 end
    local maxStep=math.rad(120+S.speed*6)*math.clamp(dt or 1/60,0,.065)
    if err>.00001 then alpha=math.min(alpha,maxStep/err) end
    return cy+delta*alpha,cp+dp*alpha
end
local function pointerLocked()
    return UIS.MouseEnabled and UIS.MouseBehavior==Enum.MouseBehavior.LockCenter
end
local velocity=Vector2.zero
local residue=Vector2.zero
local prevAim
local function inputAim(point,dt)
    local cam=workspace.CurrentCamera
    if not cam then return false end
    if type(mousemoverel)=="function" then
        local screen,onscreen=cam:WorldToViewportPoint(point)
        if not onscreen or screen.Z<=0 then return false end
        local delta=Vector2.new(screen.X,screen.Y)-cam.ViewportSize*.5
        local pace=5+S.speed*.23
        local gain=1-math.exp(-pace*math.clamp(dt,0,.05))
        if prevAim~=lastTarget then prevAim=lastTarget residue=Vector2.zero velocity=Vector2.zero end
        if delta.Magnitude<1.6 then residue=Vector2.zero velocity=Vector2.zero return true end
        local limit=math.clamp(dt*(350+S.speed*17),3,36)
        local move=delta*math.min(gain,.34)*math.clamp((delta.Magnitude+10)/36,.48,1)
        if move.Magnitude>limit then move=move.Unit*limit end
        local elapsed=math.clamp(dt,.001,.05)
        -- Smooth speed only. Never carry lateral movement past a turn.
        local speed=math.max(0,velocity:Dot(delta.Unit))
        speed+=(move.Magnitude/elapsed-speed)*(1-math.exp(-65*elapsed))
        velocity=delta.Unit*speed
        move=delta.Unit*math.min(speed*elapsed,limit,delta.Magnitude*.36)
        local function axis(diff,step,carry)
            if math.abs(diff)<1 then return 0,0 end
            if carry*diff<0 then carry=0 end
            local raw=step+carry
            local n=math.round(raw)
            return n,raw-n
        end
        local dx,rx=axis(delta.X,move.X,residue.X)
        local dy,ry=axis(delta.Y,move.Y,residue.Y)
        residue=Vector2.new(rx,ry)
        if dx==0 and dy==0 then return true end
        local ok=pcall(mousemoverel,dx,dy)
        if ok then return true end
    end
    return false
end
-- Keep angular progress when the camera controller restores the same view every frame.
local lockedPart
local REACH=9
local tracking={}
local function resetAim()
    lastTarget=nil
    prevAim=nil
    lockedPart=nil
    table.clear(tracking)
end
local function angles(d)
    return math.atan2(-d.X,-d.Z),math.atan2(d.Y,math.sqrt(d.X*d.X+d.Z*d.Z))
end
local function steer(delta,look,dt)
    local cam=workspace.CurrentCamera
    local yaw,pitch=angles(delta)
    local now=time()
    local continued=tracking.at and tracking.id==lastTarget and tracking.camera==cam and now-tracking.at<.15
    local cy,cp=angles(look)
    if not cam then return nil end
    local current=cam.CFrame
    local start=current.LookVector
    if pointerLocked() and inputAim(current.Position+delta,dt) then
        table.clear(tracking)
        return "Мышь"
    end
    if continued and start:Dot(tracking.start)>.99995 then
        cy,cp=tracking.yaw,tracking.pitch
    else
        cy,cp=angles(start)
    end
    local y,p=blendStep(yaw,pitch,cy,cp,dt,S.speed)
    local horizontal=math.cos(p)
    local dir=Vector3.new(-math.sin(y)*horizontal,math.sin(p),-math.cos(y)*horizontal)
    local up=Vector3.new(math.sin(y)*math.sin(p),horizontal,math.cos(y)*math.sin(p))
    cam.CFrame=CFrame.lookAt(current.Position,current.Position+dir,up)
    tracking.id,tracking.camera,tracking.at=lastTarget,cam,now
    tracking.yaw,tracking.pitch,tracking.start=y,p,start
    return "Камера"
end
local function findBody(char)
    if not char or not char.Parent then return nil end
    local h=char:FindFirstChildWhichIsA("Humanoid",true)
    if h and h.Health<=0 then return nil end
    local hp=char:GetAttribute("Health")
    if type(hp)=="number" and hp<=0 then return nil end
    local root=char:FindFirstChild("HumanoidRootPart",true) or char:FindFirstChild("RootPart",true) or char:FindFirstChild("Root",true)
    local body=char:FindFirstChild("UpperTorso",true) or char:FindFirstChild("Torso",true) or char:FindFirstChild("Body",true)
    local head=char:FindFirstChild("Head",true)
    local part=body or head or root
    if part and part:IsA("BasePart") and (h or (body and head) or (root and head)) then return part end
    -- Only called on a model with a verified player identity or a matching
    -- world-space name tag. Custom renderers need not use Roblox rig names.
    if not char:IsA("Model") then return nil end
    local ok,size=pcall(char.GetExtentsSize,char)
    if not ok or size.Magnitude>24 or size.Y<.5 then return nil end
    local primary=char.PrimaryPart
    if primary and primary:IsA("BasePart") then return primary end
    if part and part:IsA("BasePart") then return part end
    local best,volume=nil,0
    for _,obj in ipairs(char:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency<.99 then
            local v=obj.Size.X*obj.Size.Y*obj.Size.Z
            if v>volume then best,volume=obj,v end
        end
    end
    return best
end
-- A world-space name tag is useful even if the character is not using a
-- Roblox Humanoid and its model has a generated name.
local function cleanName(value)
    if type(value)~="string" then return nil end
    local t=value:gsub("<[^>]+>",""):gsub("^%s*%b[]%s*",""):gsub("^%s+",""):gsub("%s+$","")
    return t:lower()
end
local trainingBots={}
local index={models={},tags={}}
function index.add(o)
    if o:IsA("Model") then index.models[o]=true
    elseif o:IsA("BillboardGui") or o:IsA("SurfaceGui") then index.tags[o]=true end
end
function index.remove(o)
    index.models[o]=nil
    index.tags[o]=nil
end
local function scanModels()
    local bots={}
    local byName,byId,result={},{},{}
    local displays={}
    for _,p in ipairs(Players:GetPlayers()) do
        byName[p.Name:lower()]=p;byId[tostring(p.UserId)]=p
        local d=p.DisplayName:lower()
        if displays[d]~=nil then displays[d]=false else displays[d]=p end
        if p.Character and p.Character:IsDescendantOf(workspace) and findBody(p.Character) then result[p]=p.Character end
    end
    for obj in pairs(index.models) do
        if obj.Parent then
            local p=byName[obj.Name:lower()] or byId[obj.Name]
            if not p then
                for _,attribute in ipairs({"UserId","PlayerUserId","PlayerId","Username","PlayerName"}) do
                    local v=obj:GetAttribute(attribute)
                    if type(v)=="number" or type(v)=="string" then p=byName[tostring(v):lower()] or byId[tostring(v)] end
                    if p then break end
                end
            end
            if p and not result[p] and findBody(obj) then result[p]=obj end
            if not p and obj~=me.Character and (obj.Name:lower():match("^varobot%d*$") or obj:GetAttribute("IsTrainingBot")==true)
                and findBody(obj) then bots[obj]=true end
        end
    end
    local function inspectTag(gui)
        if not gui:IsA("BillboardGui") and not gui:IsA("SurfaceGui") then return end
        local p,botTag
        for _,child in ipairs(gui:GetDescendants()) do
            if child:IsA("TextLabel") or child:IsA("TextButton") then
                local n=cleanName(child.Text)
                if n then p=byName[n] or displays[n] if n:match("^varobot%d*$") then botTag=true end end
                if p then break end
            end
        end
        if not p and not botTag then return end
        if result[p] then return end
        local anchor=gui.Adornee or gui.Parent
        if not anchor or not anchor:IsDescendantOf(workspace) then return end
        local model=anchor:IsA("Model") and anchor or anchor:FindFirstAncestorOfClass("Model")
        -- Stop at the smallest plausible model rather than attaching the tag
        -- to an entire arena or arbitrary nearby objects.
        if model and findBody(model) then
            if p then result[p]=model elseif model~=me.Character then bots[model]=true end
        end
    end
    for obj in pairs(index.tags) do if obj.Parent then inspectTag(obj) end end

    for _,obj in pairs(result) do bots[obj]=nil end
    trainingBots=bots
    modelCache=result
end
local function charInfo(p)
    if not p or p==me or (not me.Neutral and not p.Neutral and p.Team and p.Team==me.Team) then return nil end
    local char=p.Character
    if not char or not char:IsDescendantOf(workspace) or not findBody(char) then char=modelCache[p] end
    if not char or not char:IsDescendantOf(workspace) then return nil end
    local part=findBody(char)
    if not part then return nil end
    return char,part
end
local function filter()
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    local exclude={}
    if me.Character then exclude[#exclude+1]=me.Character end
    if modelCache[me] and modelCache[me]~=me.Character then exclude[#exclude+1]=modelCache[me] end
    if workspace.CurrentCamera then exclude[#exclude+1]=workspace.CurrentCamera end
    params.FilterDescendantsInstances=exclude
    params.IgnoreWater=true
    return params
end
-- VARO's rendered player meshes can have CanQuery=false. Intersect the
-- exact existing oriented body boxes instead of requiring a Roblox ray hit.
-- No hitbox is resized and no server damage is requested by this check.
local function rayBoxLocal(origin,dir,size,limit)
    local near,far=0,limit
    for _,axis in ipairs({"X","Y","Z"}) do
        local o,d,half=origin[axis],dir[axis],size[axis]*.5
        if math.abs(d)<1e-7 then
            if o < -half or o > half then return nil end
        else
            local a,b=(-half-o)/d,(half-o)/d
            if a>b then a,b=b,a end
            near,far=math.max(near,a),math.min(far,b)
            if near>far then return nil end
        end
    end
    return near
end
local function partRay(part,origin,dir,limit)
    if not part or not part.Parent then return nil end
    local cf=part.CFrame
    return rayBoxLocal(cf:PointToObjectSpace(origin),cf:VectorToObjectSpace(dir),part.Size,limit)
end
local function playerParts(model,primary)
    local now=time()
    local cached=bodyPartCache[model]
    if cached and now-cached.at<.18 then return cached.parts end
    local parts={}
    for _,obj in ipairs(model:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency<.99 and obj.Size.Magnitude<=18
            and not obj:FindFirstAncestorOfClass("Tool") and not obj:FindFirstAncestorOfClass("Accessory") then
            local n=obj.Name:lower()
            if not (n:find("weapon",1,true) or n:find("sword",1,true) or n:find("shield",1,true)
                or n:find("mace",1,true) or n:find("item",1,true) or n:find("name",1,true)) then
                parts[#parts+1]=obj
            end
        end
    end
    if #parts==0 and primary and primary.Size.Magnitude<=18 then parts[1]=primary end
    bodyPartCache[model]={at=now,parts=parts}
    return parts
end
local function geometryTarget(origin,dir,limit,rayHit)
    local best,bestModel,bestDistance=nil,nil,limit
    for _,p in ipairs(Players:GetPlayers()) do
        local model,primary=charInfo(p)
        if model and primary then
            for _,part in ipairs(playerParts(model,primary)) do
                local distance=partRay(part,origin,dir,bestDistance)
                if distance and distance>=0 and distance<=bestDistance and part.Transparency<.99 then
                    -- Existing queryable obstacles still win. The game's own
                    -- normal attack remains responsible for map/reach rules.
                    local blocked=rayHit and not rayHit.Instance:IsDescendantOf(model)
                        and rayHit.Distance<distance-.035
                    if not blocked then best,bestModel,bestDistance=p,model,distance end
                end
            end
        end
    end
    return best,bestModel,bestDistance
end

local function renderedBelly(char,primary)
    local parts=playerParts(char,primary)
    local lo,hi=math.huge,-math.huge
    local midX,midZ,total=0,0,0
    for _,obj in ipairs(parts) do
        if obj.Parent and obj.Transparency<.99 then
            local cf,size,pos=obj.CFrame,obj.Size,obj.Position
            local half=(math.abs(cf.RightVector.Y)*size.X+math.abs(cf.UpVector.Y)*size.Y+math.abs(cf.LookVector.Y)*size.Z)*.5
            lo=math.min(lo,pos.Y-half);hi=math.max(hi,pos.Y+half)
            local w=size.X*size.Y*size.Z
            midX+=pos.X*w;midZ+=pos.Z*w;total+=w
        end
    end
    local height=hi-lo
    if total<=0 or height<1 or height>16 then return nil end
    local goal=Vector3.new(midX/total,lo+height*.53,midZ/total)
    local best,chosen,rank=nil,nil,math.huge
    for _,obj in ipairs(parts) do
        if obj.Parent and obj.Transparency<.99 then
            local n=obj.Name:lower()
            if n:find("head") or n:find("arm") or n:find("leg") or n:find("hand") or n:find("wing") or n:find("foot") then continue end
            local cf,half=obj.CFrame,obj.Size*.43
            local d=cf:PointToObjectSpace(goal)
            local q=cf:PointToWorldSpace(Vector3.new(math.clamp(d.X,-half.X,half.X),
                math.clamp(d.Y,-half.Y,half.Y),math.clamp(d.Z,-half.Z,half.Z)))
            local cost=(q-goal).Magnitude+(obj.Position-goal).Magnitude*.12
            if math.abs(q.Y-goal.Y)<=height*.13 and cost<rank then best,chosen,rank=q,obj,cost end
        end
    end
    return best,chosen
end
local function abdomen(char,primary)
    -- Always transform from the current part frame, even when the player turns.
    for _,spec in ipairs({{"LowerTorso",.16},{"Torso",-.14},{"UpperTorso",-.32},{"Body",-.14}}) do
        local p=char:FindFirstChild(spec[1],true)
        if p and p:IsA("BasePart") and p.Transparency<.99 and p.Size.Magnitude<=18
            and not p:FindFirstAncestorOfClass("Tool") and not p:FindFirstAncestorOfClass("Accessory") then
            return p.CFrame:PointToWorldSpace(Vector3.new(0,p.Size.Y*spec[2],0)),p
        end
    end
    local center,mesh=renderedBelly(char,primary)
    if not mesh then return nil end
    local d=mesh.CFrame:PointToObjectSpace(center)
    local half=mesh.Size*.32
    return mesh.CFrame:PointToWorldSpace(Vector3.new(math.clamp(d.X,-half.X,half.X),
        math.clamp(d.Y,-half.Y,half.Y),math.clamp(d.Z,-half.Z,half.Z))),mesh
end
local aimWhy="idle"
local function conventionalAim(dt)
    aimWhy="no-model"
    local cam=workspace.CurrentCamera

    if not cam then resetAim() return end
    local eye,look=cam.CFrame.Position,cam.CFrame.LookVector
    local maxRange=S.aimRange*3
    local best,bestPoint,bestPart,bestScore=nil,nil,nil,math.huge
    local rayParams=filter()
    
    local now=time()
    local locked=lastTarget
    local function consider(p)
        if not p then return end
        local char,root=charInfo(p)
        if char and (not root.Position or (root.Position-eye).Magnitude<=maxRange+12) then
            aimWhy="range/body"
            local point,part=abdomen(char,root)
            local offset=point and point-eye
            if offset and offset.Magnitude>.01 and offset.Magnitude<=maxRange then
                local entry=partRay(part,eye,offset.Unit,offset.Magnitude)
                if not entry or (S.trigger and entry>REACH) then aimWhy="out-of-reach" return end
                local hit=workspace:Raycast(eye,offset,rayParams)
                aimWhy="occluded"
                local clear=hit and hit.Instance:IsDescendantOf(char)
                if not clear and not hit then
                    clear=partRay(part,eye,offset.Unit,offset.Magnitude)~=nil
                end
                if clear then
                    aimWhy="cone"
                    local v=score(eye,look,point,offset.Magnitude,maxRange,lastTarget==p.UserId and 76 or S.cone,lastTarget==p.UserId)
                    if v and v<bestScore then best,bestPoint,bestPart,bestScore=p,point,part,v end
                end
            end
        end
    end
    if locked then consider(Players:GetPlayerByUserId(locked)) end
    if not best then
        for _,p in ipairs(Players:GetPlayers()) do consider(p) end
    end

    if not best then resetAim() return end
    if lockedPart~=bestPart or lastTarget~=best.UserId then resetAim() end
    lockedPart=bestPart
    aimWhy="locked"
    lastTarget=best.UserId
    if not steer(bestPoint-eye,look,dt) then resetAim() end
end

-- Only a fresh ascent after a jump request can open a strike window.
local function step(j,t,y,ground,intent)
    if not j.y or t-j.t>.18 or math.abs(y-j.y)>6 then
        table.clear(j)
        j.y,j.t,j.base,j.phase=y,t,y,"idle"
        return false
    end
    local dt=math.max(t-j.t,.001)
    local dy=y-j.y
    j.y,j.t=y,t
    if ground==true then
        j.phase,j.base,j.flat="idle",y,nil
        return false
    end
    if ground==nil and j.phase=="spent" and dy>.025 and intent and t-j.start>.4 and j.low and j.low<=j.base+.3 then
        j.phase,j.base="idle",j.low
    end
    if j.phase=="idle" then
        if intent and dy>.001 then
            j.phase,j.start,j.peak,j.low="up",t,y,nil
        else
            j.base=y
        end
        return false
    end
    if ground==nil and math.abs(dy)<.003 then
        j.flat=j.flat or t
    else
        j.flat=nil
    end
    if ground==nil and (y<=j.base+.035 and dy<=0 or j.flat and t-j.flat>.16) then
        j.phase,j.base,j.flat="idle",y,nil
        return false
    end
    if t-j.start>1.1 then j.phase="spent" end
    if j.phase=="up" then
        j.peak=math.max(y,j.peak)
        if j.peak-y>.055 and dy<0 then
            j.fallingSince=nil
            j.downAt=t
            j.phase=j.peak-j.base>=.48 and "down" or "spent"
        end
    end
    if j.phase=="down" or j.phase=="spent" then
        j.low=math.min(j.low or y,y)
        if y-j.low>.32 then j.phase="spent" end
    end
    if j.phase~="down" then return false end
    -- Reject a single visual bob and leave time for input before landing.
    local speed=-dy/dt
    if speed<.6 or j.peak-y<.10 then j.fallingSince=nil return false end
    j.fallingSince=j.fallingSince or t-dt
    if t-j.fallingSince<.021 then return false end
    if ground==nil and y-j.base<math.max(.15,speed*.038) then return false end
    return true
end
local function consume(j,window,aligned,ready)
    if window and aligned and ready and j.phase=="down" then
        j.phase="spent"
        return true
    end
    return false
end

local editing=false
local active,focused,live=false,true,true
local jump,links={},{}
local requested,previous=-math.huge,-math.huge
local source,pending
local function release()
    if pending then pending=nil pcall(mouse1release) end
end
local autoPaused=false
local sentCtrl=false
local sprintError=false
local function endSprint()
    if sentCtrl then
        sentCtrl=false
        pcall(keyrelease,0xA2)
    end
end
local function sprint()
    if autoPaused or not S.sprint or not UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.S) then
        endSprint()
        return
    end
    if sentCtrl or UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl) then return end
    if type(keypress)~="function" or type(keyrelease)~="function" then sprintError=true return end
    sentCtrl=pcall(keypress,0xA2)
    sprintError=not sentCtrl
end
-- No Slow is independent of the combat hotkey. Use only a measured walking speed.
local slow={status="off",nextScan=0}
local function clearSlow(status)
    local h=slow.h
    if slow.applied and h and h.Parent and h.WalkSpeed==slow.applied then
        h.WalkSpeed=slow.before
    end
    slow={status=status or "off",nextScan=0}
end
local function webName(s)
    if type(s)~="string" then return false end
    local n=s:lower():gsub("[^a-z]","")
    return n=="web" or n=="cobweb" or n=="spiderweb" or n=="minecraftcobweb"
        or n=="webblock" or n=="cobwebblock" or n=="blockcobweb"
end
local function webPart(p)
    for i=1,3 do
        if not p or p==workspace then break end
        if webName(p.Name) or p:GetAttribute("IsCobweb")==true or p:GetAttribute("IsWeb")==true
            or webName(p:GetAttribute("BlockId")) or webName(p:GetAttribute("BlockType"))
            or webName(p:GetAttribute("BlockName")) then return true end
        p=p.Parent
    end
    return false
end
local function isWeb(char,h,root,now)
    if char:GetAttribute("InWeb")==true or char:GetAttribute("InCobweb")==true or h:GetAttribute("InWeb")==true then return true end
    if now>=slow.nextScan then
        slow.nextScan=now+.035
        slow.touch=false
        if not slow.params then
            local params=OverlapParams.new()
            params.FilterType=Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances={char,workspace.CurrentCamera}
            slow.params=params
        end
        local leg=char:FindFirstChild("Left Leg")
        local below=root.Size.Y*.5+h.HipHeight+(leg and leg:IsA("BasePart") and leg.Size.Y or 0)
        local above=root.Size.Y*.5+1
        local center=root.CFrame+Vector3.new(0,(above-below-.12)*.5,0)
        local size=Vector3.new(root.Size.X*.96,above+below+.12,math.max(root.Size.Z*.98,root.Size.X*.75))
        for _,p in ipairs(workspace:GetPartBoundsInBox(center,size,slow.params)) do
            if webPart(p) then slow.touch=true break end
        end
    end
    return slow.touch
end
local function isEating(char,h)
    if char:GetAttribute("Eating")==true or char:GetAttribute("IsEating")==true
        or h:GetAttribute("Eating")==true or me:GetAttribute("IsEating")==true then return true end
    local item=char:FindFirstChildOfClass("Tool")
    if not item then return false end
    if item:GetAttribute("Eating")==true or item:GetAttribute("IsEating")==true then return true end
    local action=item:GetAttribute("UseAction")
    local food=action=="eat" or action=="Eat" or (action==nil and (item:GetAttribute("IsFood")==true or item:GetAttribute("Edible")==true))
    return food and (item:GetAttribute("Using")==true or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
end
local function walkTick()
    if not S.noSlow then
        if slow.h or slow.status~="off" then clearSlow() end
        return
    end
    local char=me.Character
    local h=char and char:FindFirstChildOfClass("Humanoid")
    local root=h and h.RootPart
    if not root or root.Anchored then
        if slow.status~="no-walk-controller" then clearSlow("no-walk-controller") end
        return
    end
    if h.Health<=0 or h.Sit or h.PlatformStand or not focused then
        clearSlow("paused")
        return
    end
    if slow.h~=h then clearSlow("learning") slow.h=h end
    local state=h:GetState()
    if state==Enum.HumanoidStateType.Swimming or state==Enum.HumanoidStateType.Climbing then
        clearSlow("paused") return
    end
    local now=time()
    local inWeb=isWeb(char,h,root,now)
    local eating=isEating(char,h)
    local current=h.WalkSpeed
    if slow.applied and current~=slow.applied then slow.applied=nil end
    if not inWeb and not eating then
        slow.applied=nil
        slow.status=slow.base and "ready" or "learning"
        local running=sentCtrl or UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
        if current>0 and h.FloorMaterial~=Enum.Material.Air then
            if slow.sample~=current then slow.sample=current slow.since=now end
            if now-slow.since>=.16 then
                if running then slow.runBase=current else slow.base=current end
            end
        else
            slow.sample=nil
        end
        return
    end
    slow.sample=nil
    local cause=inWeb and (eating and "web+food" or "web") or "food"
    local running=sentCtrl or UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
    local normal=slow.base or (running and slow.runBase)
    if not normal then slow.status=cause.." / no baseline" return end
    if current<=0 then slow.status=cause.." / stopped" return end
    if current<normal then
        slow.before=current
        slow.applied=normal
        h.WalkSpeed=normal
    end
    local dir=h.MoveDirection
    local assisted=false
    if inWeb and dir and dir.Magnitude>.01 and dir.Magnitude<.97 and UIS.KeyboardEnabled
        and not editing and not UIS:GetFocusedTextBox() and not guiService.MenuIsOpen
        and (UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.A) or UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.D)) then
        h:Move(dir.Unit,false)
        assisted=true
    end
    slow.status=string.format("%s %g/%g %s",cause,current,normal,assisted and "walk" or slow.applied and "speed" or "unchanged")
end
local mace={status="idle",fall={}}
local hand={touch=UIS.TouchEnabled==true,slot=nil,source="unknown",blocked=0,pearlAt=-10,pearlState="idle",fires={},wires={}}
function hand.clear()
    if hand.key then pcall(keyrelease,hand.key) hand.key=nil end
    if hand.pressed then pcall(hand.up) hand.pressed=false end
    hand.waitMouse=nil
    if hand.phase then hand.blocked=time()+.09 end
    hand.phase=nil
end
function hand.select(slot)
    hand.slot=slot
    hand.blocked=time()+.09
    if mace.phase then mace.cancel("item changed") end
    release()
    resetAim()
    table.clear(jump)
end
function hand.kind()
    local char=me.Character
    local tool=char and char:FindFirstChildOfClass("Tool")
    local name=tool and (tool:GetAttribute("ItemId") or tool.Name)
    if type(name)~="string" then name=nil end
    if not name and char then
        local v=char:GetAttribute("HeldItem") or char:GetAttribute("SelectedItem")
        if type(v)=="string" then name=v end
    end
    if name and #name>0 then
        hand.source="item"
        local n=name:lower():gsub("[ _:%-]","")
        if n=="mace" or n=="minecraftmace" or n=="булава" or n=="Булава" then return "mace" end
        if n:find("spear",1,true) or n:find("копь",1,true) or n:find("Копь",1,true) then return "spear" end
        if n:find("windcharge",1,true) then return "wind" end
        if n:find("enderpearl",1,true) or n=="pearl" then return "utility" end
        return "other"
    end
    local selected=char and char:GetAttribute("SelectedHotbarSlot")
    if type(selected)~="number" or selected<1 or selected>9 then selected=nil end
    local n=selected or hand.slot
    hand.source=selected and "hotbar" or (n and "key" or "unknown")
    if not n then return "unknown" end
    if S.spear and n==S.spearSlot then return "spear" end
    if n==S.maceSlot then return "mace" end
    if n==S.pearlSlot and S.pearl then return "utility" end
    return "other"
end
-- Only one action may own the slot and mouse at a time.
hand.bindNames={MouseButton1="ЛКМ",MouseButton2="ПКМ",MouseButton3="СКМ",None="Нет"}
hand.reserved={Unknown=true,End=true,RightShift=true,F8=true,R=true,T=true,Escape=true,Backspace=true,
    One=true,Two=true,Three=true,Four=true,Five=true,Six=true,Seven=true,Eight=true,Nine=true}
hand.binds={}
hand.lastAction=-10
function hand.name(input)
    local u=input.UserInputType
    local typ=type(u)=="string" and u or u and u.Name
    if typ and typ:match("^MouseButton%d+$") then return typ end
    if typ and typ~="Keyboard" then return nil end
    local k=input.KeyCode
    return type(k)=="string" and k or k and k.Name
end
function hand.valid(name)
    if type(name)~="string" or #name>28 or hand.reserved[name] then return false end
    if name=="None" or name:match("^MouseButton[1-9]%d?$") then return true end
    if not name:match("^[%a][%w]*$") then return false end
    local ok,k=pcall(function() return Enum.KeyCode[name] end)
    return ok and k~=nil and (type(k)=="string" or typeof(k)=="EnumItem")
end
function hand.original()
    local char=me.Character
    local slot=char and char:GetAttribute("SelectedHotbarSlot")
    if type(slot)~="number" then
        local tool=char and char:FindFirstChildOfClass("Tool")
        slot=tool and tool:GetAttribute("HotbarSlot")
    end
    if type(slot)=="number" and slot%1==0 and slot>=1 and slot<=9 then return slot end
    return hand.slot
end
function hand.keyDown(slot,now)
    hand.expected=slot
    hand.expectedUntil=now+.10
    hand.key=48+slot
    hand.keyAt=now
    local ok,res=pcall(keypress,hand.key)
    if not ok or res==false then hand.clear() return false end
    hand.slot=slot
    return true
end
function hand.finish(now)
    hand.pearlState=hand.action.." / "..hand.result
    if hand.action=="spear" and hand.origin~=hand.dest then
        hand.phase="back"
        if not hand.keyDown(hand.origin,now) then hand.pearlState="return failed" end
    else
        hand.clear()
    end
end
function hand.begin(action)
    local now=time()
    if not S[action] or hand.phase or not mace.ready() or now-hand.lastAction<.32 then return end
    if action=="pearl" and now-hand.pearlAt<.8 then return end
    local orig=hand.original()
    local dest=S[action.."Slot"]
    if action=="spear" and not orig then
        hand.pearlState="press current slot 1-9 first"
        hand.notice("Сначала выбери текущий слот цифрой 1–9")
        return
    end
    if (S.mace and S.maceSlot==dest) or (S.pearl and S.spear and S.pearlSlot==S.spearSlot) then
        hand.notice("Выбери разные слоты для предметов")
        return
    end
    if type(keypress)~="function" or type(keyrelease)~="function" then hand.notice("Нет управления слотами") return end
    local left=action=="spear"
    local click,press,up=mouse2click,mouse2press,mouse2release
    if left then click,press,up=mouse1click,mouse1press,mouse1release end
    if type(click)~="function" and (type(press)~="function" or type(up)~="function") then
        hand.notice("Нет управления кнопкой мыши")
        return
    end
    endSprint()
    hand.select(orig)
    hand.phase="switch"
    hand.origin,hand.dest,hand.action=orig,dest,action
    hand.lastAction=now
    hand.click,hand.press,hand.up=click,press,up
    hand.pearlState=action.." / select"
    if action=="pearl" then hand.pearlAt=now end
    if orig~=dest and not hand.keyDown(dest,now) then hand.notice("Не удалось выбрать слот") end
end
function hand.advance(now)
    if not hand.phase then return end
    if not mace.ready() then hand.clear() return end
    if hand.key and now-hand.keyAt>=.033 then pcall(keyrelease,hand.key) hand.key=nil end
    if hand.phase=="back" then
        if not hand.key then hand.clear() end
        return
    end
    local elapsed=now-hand.lastAction
    if hand.phase=="switch" then
        if hand.key or elapsed<(hand.action=="pearl" and .115 or .065) then return end
        local kind=hand.kind()
        local ready=hand.action=="pearl" and kind=="utility" or hand.action=="spear" and kind=="spear"
        if not ready and hand.source~="item" then ready=hand.original()==hand.dest end
        if not ready and elapsed<.24 then return end
        if not ready or elapsed>.45 then
            hand.result="slot mismatch"
            hand.notice("Проверь слот предмета")
            hand.finish(now)
            return
        end
        hand.phase="release"
        hand.clickAt=now
        hand.ignoreUntil=now+.14
        local ok,result
        if type(hand.click)=="function" then ok,result=pcall(hand.click)
        else hand.pressed=true ok,result=pcall(hand.press) end
        hand.result=ok and result~=false and "click sent" or "click failed"
    elseif hand.phase=="release" then
        if hand.pressed and now-hand.clickAt>=.038 then pcall(hand.up) hand.pressed=false end
        if now-hand.clickAt>=.072 then hand.finish(now) end
    end
end
local function reset()
    hand.clear()
    if mace.phase then mace.cancel("reset") end
    table.clear(mace.fall)
    endSprint()
    release()
    resetAim()
    table.clear(jump)
    autoPaused=false
    source,requested=nil,-math.huge
end
local events={}
local diag={clicks=0,ctrlClicks=0,autoClicks=0,last="",why="ready",src="-",route="-",error="-"}
local function ctrl()
    return autoPaused and "auto-pause" or sentCtrl and "auto" or UIS:IsKeyDown(Enum.KeyCode.LeftControl) and "left" or UIS:IsKeyDown(Enum.KeyCode.RightControl) and "right" or "off"
end
local function note(reason)
    local code=table.concat({ctrl(),diag.src,jump.phase or "-",lastTarget and "aim+" or S.aim and aimWhy or "aim-off",reason}," ")
    diag.why=reason
    if code~=diag.last then
        diag.last=code
        table.insert(events,string.format("%6.2f %s",time(),code))
        if #events>14 then table.remove(events,1) end
    end
end
local function report()
    return string.format("[shkalik dlc 1.9.9 PC + Mobile]  speed=%d delay=%d ms\nAim=%s Trigger=%s Sprint=%s | ctrl/source/phase/aim/result\nInput=%s attempts=%d manualCtrl=%d autoCycle=%d | damage unknown\nNo Slow=%s | Mace=%s | Error=%s\n",S.speed,S.delay,tostring(S.aim),tostring(S.trigger),tostring(S.sprint),diag.route,diag.clicks,diag.ctrlClicks,diag.autoClicks,slow.status,mace.status.." / "..hand.source.." / "..hand.pearlState,diag.error)..table.concat(events,"\n")
end
local function pulse()
    if hand.touch and not pointerLocked() then
        local char=me.Character
        local tool=char and char:FindFirstChildOfClass("Tool")
        if tool and tool.Enabled then
            diag.route="touch-tool"
            local ok=pcall(function() tool:Activate() end)
            if ok then
                task.delay(.065,function()
                    if tool.Parent==char then pcall(function() tool:Deactivate() end) end
                end)
                return true
            end
        end
    end
    hand.ignoreUntil=time()+.095
    if type(mouse1press)=="function" and type(mouse1release)=="function" then
        diag.route="press65"
        local token={}
        pending=token
        task.delay(.065,function() if pending==token then release() end end)
        return mouse1press()~=false
    elseif type(mouse1click)=="function" then
        diag.route="click"
        return mouse1click()~=false
    end
    if hand.touch and hand.notice and time()>=(hand.missingInputAt or 0) then
        hand.missingInputAt=time()+5
        hand.notice("Нет доступного ввода для удара")
    end
    diag.route="unavailable"
    return false
end
-- The mace and regular trigger share a cooldown and never click on the same frame.
function mace.cancel(reason)
    mace.phase=nil
    mace.target=nil
    if reason then mace.status=reason end
    resetAim()
end
function mace.ready()
    local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
    return live and focused and not editing and workspace.CurrentCamera and pointerLocked()
        and not UIS:GetFocusedTextBox() and not guiService.MenuIsOpen and (not h or (h.Health>0 and not h.Sit))
end
function mace.point(p,eye,params)
    local model,primary
    if type(p)=="table" and p.bot then
        model=p.bot
        if not trainingBots[model] or not model:IsDescendantOf(workspace) then return end
        primary=findBody(model)
        if not primary then return end
    else
        model,primary=charInfo(p)
    end
    if not model or (primary.Position-eye).Magnitude>REACH+10 then return end
    local point,part=abdomen(model,primary)
    if not point then return end
    local d=point-eye
    if d.Magnitude<.05 or d.Magnitude>REACH+4 then return end
    local entry=partRay(part,eye,d.Unit,REACH)
    if not entry then return end
    local hit=workspace:Raycast(eye,d,params)
    if hit and not hit.Instance:IsDescendantOf(model) and hit.Distance<entry then return end
    return d,part,model
end
function mace.turn(cam,d,dt)
    local look=cam.CFrame.LookVector
    local yaw,pitch=angles(d)
    local cy,cp=angles(look)
    local dx=(cy-yaw+math.pi)%(2*math.pi)-math.pi
    local dy=cp-pitch
    local limit=math.clamp(dt*7000,22,220)
    if type(mousemoverel)=="function" then
        local scale=cam.ViewportSize.Y/(2*math.tan(math.rad(cam.FieldOfView)*.5))
        local x=math.round(math.clamp(dx*scale*.43,-limit,limit))
        local y=math.round(math.clamp(dy*scale*.43,-limit,limit))
        local ok,result=pcall(mousemoverel,x,y)
        if ok and result~=false then return end
    end
    cam.CFrame=CFrame.lookAt(cam.CFrame.Position,cam.CFrame.Position+d)
end
-- Only acquire a target within actual local reach. Recheck the ray on every swing.
function mace.motion(now)
    local f=mace.fall
    local cam=workspace.CurrentCamera
    local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
    local root=h and h.RootPart
    local y,ref=cam.CFrame.Position.Y,cam
    local state,vy,ground
    if root and not root.Anchored and root:IsDescendantOf(workspace) then
        state=h:GetState()
        if state==Enum.HumanoidStateType.Swimming or state==Enum.HumanoidStateType.Climbing then
            table.clear(f) return "pause"
        end
        ref,y=root,root.Position.Y
        vy=root.AssemblyLinearVelocity.Y
        ground=h.FloorMaterial~=Enum.Material.Air and state~=Enum.HumanoidStateType.Jumping and state~=Enum.HumanoidStateType.Freefall
    end
    if f.ref~=ref or now-f.t>.2 or math.abs(y-f.y)>14 then
        table.clear(f)
        f.ref,f.t,f.y,f.peak,f.low,f.still=ref,now,y,y,y,now
        return "wait"
    end
    local dt=math.max(now-f.t,.001)
    local speed=(y-f.y)/dt
    f.y,f.t=y,now
    f.low=math.min(f.low,y)
    if ground then
        f.peak,f.low,f.used,f.since=y,y,false,nil
        return "ground"
    end
    if speed>1.3 or (vy and vy>.5) then
        if y-f.low>.25 then f.used=false end
        f.peak=math.max(f.peak,y)
        f.since,f.still=nil,nil
        return "up"
    end
    if speed<-.8 and (not vy or vy<-.5) then
        f.still=nil
        f.since=f.since or now-dt
        if now-f.since>=.024 and f.peak-y>=(vy and .08 or .23) then return "down" end
        return "wait"
    end
    f.still=f.still or now
    if not vy and now-f.still>.16 then
        f.used,f.since,f.peak,f.low=false,nil,y,y
        return "ground"
    end
    return "wait"
end
function mace.auto(dt,now,mode)
    if not mace.ready() or mode=="pause" then mace.cancel("paused") return end
    if mode=="up" or mode=="wait" or (mode=="down" and mace.fall.used) then
        mace.status=mode=="down" and "spent" or mode
        return
    end
    if pending or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
    local cam=workspace.CurrentCamera
    local eye,dir=cam.CFrame.Position,cam.CFrame.LookVector
    local params=filter()
    local d,part,model
    if mace.target then d,part,model=mace.point(mace.target,eye,params) end
    if not d then
        mace.target=nil
        if now<(mace.nextSearch or 0) then return end
        mace.nextSearch=now+.04
        local dist=math.huge
        local function consider(p)
            local offset,body,char=mace.point(p,eye,params)
            if offset and offset.Magnitude<dist then
                dist=offset.Magnitude
                d,part,model,mace.target=offset,body,char,p
            end
        end
        for _,p in ipairs(Players:GetPlayers()) do consider(p) end
        for bot in pairs(trainingBots) do consider({bot=bot}) end
        if not d then mace.status=mode.." / no target" return end
    end
    local entry=partRay(part,eye,dir,REACH)
    if not entry or dir:Dot(d.Unit)<.998 then
        mace.status=mode.." / turning"
        mace.turn(cam,d,dt)
        return
    end
    if now-previous<.12 then return end
    local hit=workspace:Raycast(eye,dir*REACH,params)
    if hit and hit.Distance<entry and not hit.Instance:IsDescendantOf(model) then mace.status="blocked" return end
    local first=geometryTarget(eye,dir,REACH,hit)
    if first and first~=mace.target then mace.target=nil return end
    previous=now
    local ok,result=pcall(pulse)
    if ok and result then
        if mode=="down" then mace.fall.used=true end
        diag.clicks+=1
        mace.status=mode.." / click"
    else mace.status="input failed" end
end
local function playable()
    return active and not editing and focused and workspace.CurrentCamera and (pointerLocked() or hand.touch)
        and not UIS:GetFocusedTextBox() and not guiService.MenuIsOpen
end
local function aimFrame(dt)
    if hand.waitMouse or hand.phase or time()<hand.blocked or mace.phase then return end
    if not playable() then return end
    local held=hand.kind()
    if (S.mace and held=="mace") or held=="wind" or held=="utility" or (S.spear and held=="spear") then return end
    if S.aim then conventionalAim(dt) else resetAim() end
end
local function frame(dt)
    local stamp=time()
    if hand.toastUntil and stamp>=hand.toastUntil then hand.toast.Visible=false hand.toastUntil=nil end
    if hand.waitMouse then
        if not mace.ready() or stamp-hand.waitMouse.at>2 then hand.waitMouse=nil end
        return
    end
    if hand.phase then hand.advance(stamp) return end
    if not S.mace and not active and not mace.phase then return end
    local held=hand.kind()
    if S.mace and held=="mace" and mace.ready() then
        local mode=mace.motion(stamp)
        if not mace.phase then
            endSprint()
            release()
            resetAim()
            table.clear(jump)
            mace.phase="held"
        end
        if stamp<hand.blocked or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
        mace.auto(dt,stamp,mode)
        return
    elseif mace.phase then
        release()
        mace.cancel("not held")
        table.clear(mace.fall)
    end
    if S.mace then mace.status="waiting for mace" end
    if stamp<hand.blocked or held=="wind" or held=="utility" or (S.spear and held=="spear") then
        endSprint()
        resetAim()
        table.clear(jump)
        return
    end
    if not active or editing then return end
    if not playable() then
        note(pointerLocked() and "paused" or "mouse-free")
        reset()
        return
    end
    local cam=workspace.CurrentCamera
    local char=me.Character
    local h=char and char:FindFirstChildOfClass("Humanoid")
    local root=h and h.RootPart
    if h and (h.Health<=0 or h.Sit) then reset() note("dead/seat") return end
    local now=time()
    local y,ground,ref=cam.CFrame.Position.Y,nil,cam
    if root and not root.Anchored and root:IsDescendantOf(workspace) then
        local state=h:GetState()
        if state==Enum.HumanoidStateType.Jumping then requested=now end
        if state==Enum.HumanoidStateType.Swimming or state==Enum.HumanoidStateType.Climbing then
            reset() note("swim/climb") return
        end
        ref,y=root,root.Position.Y
        ground=h.FloorMaterial~=Enum.Material.Air and state~=Enum.HumanoidStateType.Jumping and state~=Enum.HumanoidStateType.Freefall
    end
    if ref~=source then table.clear(jump) source=ref end
    diag.src=ref==cam and "cam" or "rig"
    local intent=now-requested<.32 or UIS:IsKeyDown(Enum.KeyCode.Space) or (hand.touch and ref==cam)
    local window=step(jump,now,y,ground,intent)
    if jump.phase=="idle" or jump.phase=="up" or not S.trigger then autoPaused=false end
    if S.trigger and jump.phase=="down" and not autoPaused and sentCtrl then
        autoPaused=true
        note("release-auto")
        endSprint()
    end
    if not hand.touch or pointerLocked() then sprint() else endSprint() end
    if not S.trigger then note("disabled") return end
    if not window then note(jump.phase=="spent" and "spent" or intent and "wait-fall" or "wait-jump") return end
    if ref~=cam and (root.AssemblyLinearVelocity.Y>=-.6 or h.FloorMaterial~=Enum.Material.Air) then note("not-falling") return end
    if now-jump.downAt<S.delay/1000 then note("delay") return end
    if pending or (not hand.touch and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)) then note("LMB-held") return end
    local eye,dir=cam.CFrame.Position,cam.CFrame.LookVector
    local hit=workspace:Raycast(eye,dir*REACH,filter())
    local target=geometryTarget(eye,dir,REACH,hit)
    if not target and S.aim and lastTarget and lockedPart and lockedPart.Parent and lockedPart.Transparency<.99 then
        local p=Players:GetPlayerByUserId(lastTarget)
        local model=p and charInfo(p)
        if model and lockedPart:IsDescendantOf(model) then
            local d=partRay(lockedPart,eye,dir,REACH)
            if d and (not hit or hit.Instance:IsDescendantOf(model) or hit.Distance>=d) then target=p end
        end
    end
    if not target and hit and hit.Instance and hit.Distance<=REACH then
        for _,p in ipairs(Players:GetPlayers()) do
            local model,primary=charInfo(p)
            if model and hit.Instance:IsDescendantOf(model) and hit.Instance.Transparency<.99
                and not hit.Instance:FindFirstAncestorOfClass("Tool") and not hit.Instance:FindFirstAncestorOfClass("Accessory") then
                bodyPartCache[model]=nil
                if table.find(playerParts(model,primary),hit.Instance) then target=p end
                break
            end
        end
    end
    if not target then
        note(hit and "blocked" or lastTarget and "ray-miss" or "no-target")
        return
    end
    if S.aim and lastTarget and target.UserId~=lastTarget then note("other-player") return end
    if now-previous<.45 then note("cooldown") return end
    if consume(jump,window,true,true) then
        if S.mace then mace.fall.used=true end
        previous=now
        local input=ctrl()
        local ok,result=pcall(pulse)
        if not ok or not result then
            diag.error=ok and "no click input" or tostring(result):sub(1,90)
            note("input-failed")
            return
        end
        diag.clicks+=1
        if input=="auto" or autoPaused then diag.autoClicks+=1
        elseif input=="left" or input=="right" then diag.ctrlClicks+=1 end
        note("click-sent")
    end
end
local aimKey,hitKey="Shkalik18Aim","Shkalik18Trigger"
local holder=Instance.new("ScreenGui")
holder.ResetOnSpawn=false
holder.DisplayOrder=90
holder.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
holder.Name="DummyTriggerPanel"
local unload=Instance.new("BindableFunction")
unload.Name="LucidUnload"
unload.Parent=holder
local scanner
function hand.unfire()
    for _,wire in ipairs(hand.wires) do wire:Disconnect() end
    table.clear(hand.wires)
    for o,key in pairs(hand.fires) do
        if o.Parent then o[key]=true end
    end
    table.clear(hand.fires)
end
function hand.fire()
    hand.unfire()
    if not S.noFire or not live then return end
    local names={fireoverlay=true,burningoverlay=true,firevignette=true,screenfire=true,
        onfire=true,firegui=true,fireeffect=true,flameoverlay=true,burninggui=true,fire=true,flames=true}
    local function watch(signal,fn) table.insert(hand.wires,signal:Connect(fn)) end
    local function scan(scope)
        if not scope then return end
        local function inspect(o)
            if not o.Parent or o:IsDescendantOf(holder) then return end
            local n=o.Name:lower():gsub("[^a-z]","")
            if not names[n] then return end
            local key,small
            if scope==playerGui then
                if o:FindFirstAncestorWhichIsA("BillboardGui") or o:FindFirstAncestorWhichIsA("SurfaceGui") then return end
                if o:IsA("ScreenGui") and n~="fire" then key="Enabled"
                elseif o:IsA("GuiObject") and not o:IsA("GuiButton") then
                    key="Visible"
                    small=n=="fire" or n=="flames" or n=="onfire"
                end
            elseif o:IsA("Fire") or o:IsA("ParticleEmitter") or o:IsA("PostEffect") then key="Enabled" end
            if not key then return end
            local function hide()
                if not live or not S.noFire or not o.Parent then return end
                if small and (holder.AbsoluteSize.X<1 or o.AbsoluteSize.X<holder.AbsoluteSize.X*.28) then
                    if hand.fires[o] then hand.fires[o]=nil o[key]=true end
                    return
                end
                if o[key] then hand.fires[o]=key o[key]=false end
            end
            watch(o:GetPropertyChangedSignal(key),hide)
            if small then watch(o:GetPropertyChangedSignal("AbsoluteSize"),hide) end
            hide()
        end
        watch(scope.DescendantAdded,inspect)
        for _,o in ipairs(scope:GetDescendants()) do inspect(o) end
    end
    scan(playerGui)
    scan(workspace.CurrentCamera)
    watch(workspace:GetPropertyChangedSignal("CurrentCamera"),hand.fire)
end
local function stop()
    hand.unfire()
    if not live then return end
    RunService:UnbindFromRenderStep(aimKey)
    RunService:UnbindFromRenderStep(hitKey)
    live,active=false,false
    clearSlow()
    if scanner then pcall(task.cancel,scanner) end
    reset()
    for _,link in ipairs(links) do link:Disconnect() end
end
unload.OnInvoke=stop
holder.Parent=playerGui
local function bind(signal,fn) table.insert(links,signal:Connect(fn)) end
bind(holder.Destroying,stop)
function index.attach(scope)
    if not scope.DescendantAdded then return end
    bind(scope.DescendantAdded,index.add)
    bind(scope.DescendantRemoving,index.remove)
    for _,o in ipairs(scope:GetDescendants()) do index.add(o) end
end
index.attach(workspace)
index.attach(playerGui)
bind(me.CharacterAdded,function() hand.slot=nil reset() end)
bind(me.CharacterRemoving,reset)
bind(UIS.WindowFocusReleased,function() focused=false reset() end)
bind(UIS.WindowFocused,function() focused=true end)
bind(UIS.JumpRequest,function() if active then requested=time() end end)
-- Desktop overlay
local themeObjects,swatches,activeColor={},{},nil
local function new(kind,parent,props)
    local o=Instance.new(kind)
    for k,v in pairs(props) do o[k]=v end
    o.Parent=parent
    themeObjects[o]=kind
    return o
end
local px=UDim2.fromOffset
local function color(hex) return Color3.fromHex(hex) end
local ink,muted,base,tile=color("F5F6FF"),color("ADB1C7"),color("11121A"),color("202230")
local function box(parent,x,y,w,h,bg,r)
    local f=new("Frame",parent,{Position=px(x,y),Size=px(w,h),BackgroundColor3=bg,BorderSizePixel=0})
    new("UICorner",f,{CornerRadius=UDim.new(0,r or 10)})
    return f
end
local function label(parent,x,y,w,h,str,size,c,kind)
    local o=new(kind or "TextLabel",parent,{Position=px(x,y),Size=px(w,h),BackgroundTransparency=1,
        Text=str,TextSize=size,Font=Enum.Font.GothamMedium,TextColor3=c or ink,BorderSizePixel=0})
    if not kind then o.TextXAlignment=Enum.TextXAlignment.Left end
    return o
end
local function button(parent,x,y,w,h,str,fn)
    local b=label(parent,x,y,w,h,str,14,ink,"TextButton")
    b.BackgroundTransparency=0
    b.BackgroundColor3=tile
    new("UICorner",b,{CornerRadius=UDim.new(0,7)})
    bind(b.Activated,fn)
    return b
end
local panel=box(holder,0,0,570,581,base,16)
panel.Visible=false
panel.ZIndex=3
panel.Active=true
panel.AnchorPoint=Vector2.new(.5,.5)
panel.Position=UDim2.fromScale(.5,.5)
local mark=box(holder,16,14,260,36,base)
local hud=box(holder,16,60,220,82,base)
local panes={panel,hud,mark}
local scales,values={}, {100,100,100}
local sizes={}
for i,p in ipairs(panes) do
    scales[i]=new("UIScale",p,{})
    new("UIStroke",p,{Thickness=1,Color=color("38394B")})
end
local function layout()
    local screen=holder.AbsoluteSize
    if screen.X<1 or screen.Y<1 then return end
    for i,p in ipairs(panes) do
        local w,h=p.Size.X.Offset,p.Size.Y.Offset
        local scale=math.min(values[i]/100,(screen.X-8)/w,(screen.Y-8)/h)
        scales[i].Scale=math.max(.1,scale)
        if sizes[i] then sizes[i].Text=math.round(scale*100).."%" end
        local x=p.Position.X.Scale*screen.X+p.Position.X.Offset
        local y=p.Position.Y.Scale*screen.Y+p.Position.Y.Offset
        local ax,ay=p.AnchorPoint.X*w*scale,p.AnchorPoint.Y*h*scale
        p.Position=px(math.clamp(x,ax,math.max(ax,screen.X-w*scale+ax)),math.clamp(y,ay,math.max(ay,screen.Y-h*scale+ay)))
    end
end
local draggingSlider
local drag,origin,initial
local function draggable(p,handle)
    handle.Active=true
    bind(handle.InputBegan,function(input)
        if editing and input.UserInputType==Enum.UserInputType.MouseButton1 then
            drag,origin,initial=p,input.Position,p.Position
        end
    end)
end
bind(UIS.InputChanged,function(input)
    if editing and draggingSlider and input.UserInputType==Enum.UserInputType.MouseMovement then draggingSlider(input.Position.X) end
    if drag and input.UserInputType==Enum.UserInputType.MouseMovement then
        local d=input.Position-origin
        drag.Position=initial+px(d.X,d.Y)
        layout()
    end
end)
bind(UIS.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 then drag=nil draggingSlider=nil end
end)
local logo=label(panel,20,7,480,38,"shkalik dlc",22)
logo.Font=Enum.Font.GothamBold
draggable(panel,logo)
local stripe=box(panel,20,49,530,2,ink,1)
local tag=label(mark,14,0,113,36,"shkalik dlc",16)
tag.Font=Enum.Font.GothamBold
local stats=label(mark,125,0,133,36,"PC   /   — FPS",13)
local title=label(hud,12,2,190,26,"МОДУЛИ   /   R",12)
local aimState=label(hud,12,27,205,23,"",14)
local triggerState=label(hud,12,51,205,23,"",14)
draggable(mark,mark)
draggable(hud,hud)
local function updateHud()
    aimState.Text="Aim     "..(active and S.aim and "вкл" or "выкл")
    triggerState.Text="Trigger   "..(active and S.trigger and "вкл" or "выкл")
    if hand.switches then
        for key,b in pairs(hand.switches) do
            local on=active and S[key]
            b.Text=(key=="aim" and "Aim" or "Trigger").."\n"..(on and "ВКЛ" or "ВЫКЛ")
            b.BackgroundColor3=on and color("146047") or color("282B3D")
            b.TextColor3=on and color("ABFFDE") or color("D1D4E7")
        end
    end
end
updateHud()
local hudOnly=false
local hudDone=button(holder,0,0,216,32,"Перемести HUD   •   Готово",function() end)
hudDone.AnchorPoint=Vector2.new(.5,1)
hudDone.Position=UDim2.new(.5,0,1,-14)
hudDone.Modal=true
hudDone.Visible=false
local function edit(on,only)
    hand.capture=nil
    if hand.refreshBinds then hand.refreshBinds() end
    hudOnly=on and only==true
    hudDone.Visible=hudOnly
    editing=on
    draggingSlider=nil
    panel.Visible=on and not hudOnly
    drag=nil
    reset()
    if on then layout() end
end
bind(hudDone.Activated,function() edit(false) end)
local close=button(panel,518,11,32,28,"×",function() edit(false) end)
close.Modal=true
local function toggle()
    active=not active
    updateHud()
    reset()
end
local gear=label(panel,409,12,99,26,"F8  /  1.9.9",13,muted)
local design=box(panel,154,0,416,420,base)
design.BackgroundTransparency=1
local combat=box(panel,154,0,416,420,base)
combat.BackgroundTransparency=1
local marker=box(panel,12,75,3,22,ink)
local config=box(panel,154,0,416,420,base)
config.BackgroundTransparency=1
local refreshUI={}
local function page(first)
    config.Visible=false
    combat.Visible=first
    design.Visible=not first
    marker.Position=px(12,first and 75 or 121)
end
button(panel,21,67,133,38,"Combat",function() page(true) end)
button(panel,21,113,133,38,"GUI",function() page(false) end)
button(panel,21,159,133,38,"CFG",function()
    combat.Visible=false
    design.Visible=false
    config.Visible=true
    marker.Position=px(12,167)
end)
local master=button(panel,20,363,136,35,"R  /  Выкл",toggle)
label(panel,22,311,130,20,"T  /  RShift",13,muted)
label(panel,22,333,130,19,"Редактор",12,muted)
page(true)
local function module(key,name,y,h,parent)
    local card=box(parent or combat,18,y,378,h,color("191B27"))
    label(card,14,4,262,25,name,16)
    local b
    local function refresh()
        b.Text=S[key] and "ВКЛ" or "ВЫКЛ"
        b.BackgroundColor3=S[key] and (activeColor or color("50416F")) or tile
    end
    b=button(card,290,4,74,26,"",function()
        S[key]=not S[key]
        if key=="noFire" then hand.fire() end
        if key=="dot" then hand.dot.Visible=S.dot end
        if key=="noSlow" then clearSlow(S.noSlow and "learning" or "off") refresh() return end
        updateHud()
        refresh()
        reset()
    end)
    refreshUI[key]=refresh
    refresh()
    return card
end
local a=module("aim","Aim Assist",56,96)
local t=module("trigger","Trigger Bot",157,96)
-- Two touch switches share the HUD footprint. Only the handle starts a drag.
if hand.touch then
    hud.Size=px(202,96)
    title.Size=px(178,32)
    title.Text="≡    ПЕРЕМЕСТИТЬ"
    title.TextXAlignment=Enum.TextXAlignment.Center
    title.Active=true
    aimState.Visible=false
    triggerState.Visible=false
    hud.Visible=true
    hand.switches={}
    for i,k in ipairs({"aim","trigger"}) do
        local b=button(hud,7+(i-1)*96,36,92,53,"",function() end)
        b.TextSize=15
        b.Font=Enum.Font.GothamBold
        b.AutoButtonColor=true
        hand.switches[k]=b
        bind(b.Activated,function()
            if not live or editing or not focused or UIS:GetFocusedTextBox() or guiService.MenuIsOpen then return end
            if not active then
                S.aim=false
                S.trigger=false
            end
            S[k]=not S[k]
            active=S.aim or S.trigger
            reset()
            refreshUI.aim()
            refreshUI.trigger()
            updateHud()
        end)
    end
    bind(title.InputBegan,function(input)
        if editing or hand.finger or input.UserInputType~=Enum.UserInputType.Touch then return end
        hand.finger=input
        hand.startTouch=input.Position
        hand.startPanel=hud.Position
    end)
    bind(UIS.InputChanged,function(input)
        if not hand.finger or input~=hand.finger or editing then return end
        local d=input.Position-hand.startTouch
        hud.Position=hand.startPanel+px(d.X,d.Y)
        layout()
    end)
    bind(UIS.InputEnded,function(input)
        if input==hand.finger then hand.finger=nil end
    end)
    bind(UIS.WindowFocusReleased,function() hand.finger=nil end)
    layout()
    updateHud()
end
local run=module("sprint","Auto Sprint",339,35)
local webCard=module("noSlow","No Slow  ·  Паутина и еда",379,35)
local maceCard=module("mace","Mace 360°  ·  В руке",258,76)
local pearlCard=module("pearl","Click Pearl",419,74)
local spearCard=module("spear","Spear Mace  ·  Рывок",498,74)
local fireCard=module("noFire","No Render  ·  Огонь",410,36,design)
local dotCard=module("dot","Точка прицела",451,36,design)
hand.dot=box(holder,0,0,5,5,ink,3)
hand.dot.AnchorPoint=Vector2.new(.5,.5)
function hand.centerDot()
    local cam=workspace.CurrentCamera
    local offset=holder.AbsolutePosition
    if cam and offset and cam.ViewportSize then
        hand.dot.Position=px(cam.ViewportSize.X*.5-offset.X,cam.ViewportSize.Y*.5-offset.Y)
    else hand.dot.Position=UDim2.fromScale(.5,.5) end
end
hand.centerDot()
bind(holder:GetPropertyChangedSignal("AbsoluteSize"),hand.centerDot)
hand.dot.Visible=false
label(maceCard,196,40,170,28,"Земля  /  Спуск",13)
hand.toast=label(holder,0,0,350,34,"",14,ink)
hand.toast.AnchorPoint=Vector2.new(.5,1)
hand.toast.Position=UDim2.new(.5,0,1,-72)
hand.toast.BackgroundColor3=base
hand.toast.BackgroundTransparency=.05
hand.toast.TextXAlignment=Enum.TextXAlignment.Center
hand.toast.Visible=false
function hand.notice(text)
    hand.toast.Text="  "..text
    hand.toast.Visible=true
    hand.toast.ZIndex=15
    hand.toastUntil=time()+2.3
end
function hand.refreshBinds()
    for k,b in pairs(hand.binds) do
        local name=S[k]
        b.Text=hand.capture==k and "Нажми кнопку…" or "Кнопка   "..(hand.bindNames[name] or name)
    end
end
function hand.captureInput(input)
    local name=hand.name(input)
    if not name then return end
    if name=="Backspace" then name="None" end
    local swapped=false
    if name~="Escape" then
        if not hand.valid(name) then hand.notice("Занято. Нажми другую кнопку или Esc") return end
        local other=hand.capture=="pearlBind" and "spearBind" or "pearlBind"
        if name~="None" and name==S[other] then S[other]=S[hand.capture] swapped=true end
        S[hand.capture]=name
    end
    hand.capture=nil
    hand.refreshBinds()
    hand.captureBlock=time()+.22
    hand.toast.Visible=false
    if swapped then hand.notice("Кнопки перла и рывка поменялись местами") end
end
for k,card in pairs({pearlBind=pearlCard,spearBind=spearCard}) do
    hand.binds[k]=button(card,196,40,170,28,"",function()
        if time()<(hand.captureBlock or 0) then return end
        hand.capture=k
        hand.refreshBinds()
        hand.notice("Клавиша или мышь · Esc отмена · ⌫ сброс")
    end)
end
hand.refreshBinds()

local function slotPicker(key,text,x)
    local b
    refreshUI[key]=function() b.Text=text.."    "..S[key] end
    b=button(key=="pearlSlot" and pearlCard or key=="spearSlot" and spearCard or maceCard,x,40,170,28,"",function()
        S[key]=S[key]%9+1
        refreshUI[key]()
    end)
    refreshUI[key]()
end
slotPicker("maceSlot","Булава",14)
slotPicker("pearlSlot","Перл",14)
slotPicker("spearSlot","Копьё",14)
bind(RunService.Heartbeat,function()
    local ok,err=pcall(walkTick)
    if not ok then
        S.noSlow=false
        refreshUI.noSlow()
        clearSlow()
        diag.error="No Slow "..tostring(err):sub(1,72)
    end
end)
local function slider(card,key,name,min,max,unit)
    label(card,14,30,230,20,name,12,muted)
    local value=label(card,291,33,75,19,"",13)
    local track=box(card,14,54,348,5,tile,3)
    local fill=box(track,0,0,1,5,ink,3)
    local knob=box(fill,0,-4,13,13,ink,7)
    knob.AnchorPoint=Vector2.new(.5,0)
    knob.Position=UDim2.new(1,0,0,-4)
    local function set(n)
        S[key]=math.clamp(math.round(n),min,max)
        value.Text=S[key]..unit
        fill.Size=px(math.max(1,348*(S[key]-min)/(max-min)),5)
    end
    local area=box(card,9,48,360,17,tile)
    area.BackgroundTransparency=1
    area.Active=true
    bind(area.InputBegan,function(input)
        if input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
        draggingSlider=function(x)
            set(min+(max-min)*(x-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X))
        end
        draggingSlider(input.Position.X)
    end)
    for i,text in ipairs({"Медленно","Обычно","Быстро"}) do
        local n=(key=="speed" and {15,45,85} or {110,50,0})[i]
        local preset=button(card,14+118*(i-1),66,111,24,text,function() set(n) end)
        preset.TextSize=12
    end
    refreshUI[key]=set
    set(S[key])
    return value,fill
end
local aimValue,aimBar=slider(a,"speed","Скорость наведения",1,100,"%")
local delayValue,delayBar=slider(t,"delay","Задержка на спуске",0,160," мс")
label(design,20,109,270,20,"МАСШТАБ",12,muted)
for i,name in ipairs({"Меню GUI","Панель HUD","Ватермарк"}) do
    local y=133+(i-1)*35
    label(design,20,y,141,29,name,14)
    local function change(n)
        values[i]=math.clamp(values[i]+n,60,180)
        layout()
    end
    button(design,253,y,32,28,"−",function() change(-5) end)
    sizes[i]=label(design,298,y,63,29,"100%",14)
    button(design,364,y,32,28,"+",function() change(5) end)
    if i>1 then
        local vis
        vis=button(design,158,y,77,28,"Виден",function()
            if hand.touch and i==2 then return end
            panes[i].Visible=not panes[i].Visible
            vis.Text=panes[i].Visible and "Виден" or "Скрыт"
        end)
        refreshUI[i]=function() vis.Text=panes[i].Visible and "Виден" or "Скрыт" end
    end
end
label(design,20,240,225,20,"ПАЛИТРА",12,muted)
local hex=label(design,20,336,123,32,"",15,ink,"TextBox")
hex.ClearTextOnFocus=false
hex.BackgroundColor3=tile
hex.BackgroundTransparency=0
new("UICorner",hex,{CornerRadius=UDim.new(0,7)})
local hint=label(design,156,336,240,32,"Свой HEX  /  Enter",13,muted)
local theme={"AD91FF","11121A","191B27","202230","F5F6FF","11121A"}
local group=0
local groupLabels={"Вся тема","Акцент","Фон","Карточки","Кнопки","Текст","HUD"}
local selector={}
local function readable(fg,bg)
    local function l(c) return c.R*.299+c.G*.587+c.B*.114 end
    if math.abs(l(fg)-l(bg))>=.34 then return fg end
    return l(bg)>.5 and color("070911") or color("FAFAFF")
end
local function paint()
    local c,bg,card,btn,txt,hbg=color(theme[1]),color(theme[2]),color(theme[3]),color(theme[4]),color(theme[5]),color(theme[6])
    base,tile,ink=bg,btn,txt
    activeColor=btn:Lerp(c,.43)
    for o,k in pairs(themeObjects) do
        if k=="TextButton" and not swatches[o] or k=="TextBox" then o.BackgroundColor3=btn end
        if k=="UIStroke" then o.Color=c end
    end
    hand.toast.BackgroundColor3=bg
    panel.BackgroundColor3=bg
    hud.BackgroundColor3=hbg
    mark.BackgroundColor3=hbg
    for _,obj in ipairs({a,t,run,webCard,maceCard,pearlCard,fireCard,dotCard,spearCard}) do obj.BackgroundColor3=card end
    for _,obj in ipairs({stripe,aimBar,delayBar,marker,hand.dot}) do obj.BackgroundColor3=c end
    for _,key in ipairs({"aim","trigger","sprint","noSlow","mace","pearl","noFire","spear","dot"}) do refreshUI[key]() end
    for i,b in pairs(selector) do b.BackgroundColor3=i==group and activeColor or btn end
    for o,k in pairs(themeObjects) do
        if k=="TextButton" or k=="TextLabel" or k=="TextBox" then
            -- ScreenGui is a container without a background color.
            local back=bg
            if o.BackgroundTransparency<1 then
                back=o.BackgroundColor3
            elseif themeObjects[o.Parent]=="Frame" then
                back=o.Parent.BackgroundColor3
            end
            if o.Parent==design or o.Parent==config or o.Parent==combat then
                if k=="TextLabel" then back=bg end
            end
            o.TextColor3=readable(txt,back or bg)
            if k=="TextBox" then o.PlaceholderColor3=o.TextColor3:Lerp(btn,.25) end
        end
    end
    for _,o in ipairs({logo,title,tag,gear,aimValue,delayValue}) do
        local background=themeObjects[o.Parent]=="Frame" and o.Parent.BackgroundColor3 or bg
        o.TextColor3=readable(c,background)
    end
    hex.Text="#"..theme[math.max(1,group)]
    hint.Text=groupLabels[group+1].."  /  HEX + Enter"
end
local function accent(value)
    if not value:match("^#?%x%x%x%x%x%x$") then hint.Text="Формат #AABBCC" return end
    local v=value:gsub("#",""):upper()
    if group==0 then
        local c=color(v)
        local function tint(ratio) return color("06070C"):Lerp(c,ratio):ToHex():upper() end
        theme={v,tint(.18),tint(.28),tint(.38),c:Lerp(color("FFFFFF"),.88):ToHex():upper(),tint(.22)}
    else
        theme[group]=v
    end
    hand.repaint()
end
for i,name in ipairs(groupLabels) do
    local index=i-1
    local b=button(design,20+(index%4)*95,57+math.floor(index/4)*26,90,23,name,function()
        group=index
        hand.repaint()
    end)
    b.TextSize=12
    selector[index]=b
end
button(design,305,83,90,23,"Сброс",function()
    theme={"AD91FF","11121A","191B27","202230","F5F6FF","11121A"}
    group=0
    hand.repaint()
end).TextSize=12
bind(hex.FocusLost,function(enter) if enter or hex.Text~="#"..theme[math.max(1,group)] then accent(hex.Text) end end)
for i,v in ipairs({"AD91FF","8770FF","638CFF","46B7FF","45E4EE","3BDEB6","60DB83","B7E954","F6ED73","FFBB50",
    "FF894A","FF5266","FF7C98","FF78D4","DB72FF","CDAA86","B4C7E9","818698","FFFFFF","060609"}) do
    local sw=button(design,20+(i-1)%10*38,266+math.floor((i-1)/10)*33,32,26,"",function() accent(v) end)
    swatches[sw]=true
    sw.BackgroundColor3=color(v)
end

label(design,20,380,388,23,"T  •  Двигать HUD        Правый Shift  •  Меню",13,muted)
bind(holder:GetPropertyChangedSignal("AbsoluteSize"),layout)
task.defer(layout)
-- Portable settings only. No account data, source code or credentials in a preset.
local function encode()
    local list={"SD24",tostring(S.speed),tostring(S.delay),theme[1]}
    for _,v in ipairs({S.aim,S.trigger,S.sprint,hud.Visible,mark.Visible}) do
        table.insert(list,v and "1" or "0")
    end
    for i,p in ipairs(panes) do
        local pos=p.Position
        local function coord(u,n)
            return tostring(math.clamp(math.round(10000*(u.Scale+u.Offset/math.max(n,1))),0,10000))
        end
        table.insert(list,tostring(values[i]))
        table.insert(list,coord(pos.X,holder.AbsoluteSize.X))
        table.insert(list,coord(pos.Y,holder.AbsoluteSize.Y))
    end
    for i=2,6 do table.insert(list,theme[i]) end
    table.insert(list,S.noSlow and "1" or "0")
    table.insert(list,S.mace and "1" or "0")
    table.insert(list,tostring(S.maceSlot))
    table.insert(list,tostring(S.pearlSlot))
    for _,v in ipairs({S.pearl,S.noFire,S.dot,S.spear}) do table.insert(list,v and "1" or "0") end
    table.insert(list,tostring(S.spearSlot))
    table.insert(list,S.pearlBind)
    table.insert(list,S.spearBind)
    return table.concat(list,".")
end
local function restore(data)
    if type(data)~="string" or #data>250 then return false end
    local f=string.split(data,".")
    if f[1]=="SD24" then
        if #f~=34 or not hand.valid(f[33]) or not hand.valid(f[34]) or (f[33]~="None" and f[33]==f[34]) then return false end
        for _,n in ipairs({26,27,32}) do if not f[n]:match("^[1-9]$") then return false end end
        for _,n in ipairs({24,25,28,29,30,31}) do if not f[n]:match("^[01]$") then return false end end
    elseif f[1]=="SD23" then
        if #f~=31 or not f[26]:match("^[1-9]$") or not f[27]:match("^[1-9]$") then return false end
        for _,n in ipairs({24,25,28,29,30,31}) do if not f[n]:match("^[01]$") then return false end end
    elseif f[1]=="SD22" then
        if #f~=27 or not f[25]:match("^[01]$") or not f[26]:match("^[1-9]$") or not f[27]:match("^[1-9]$") or not f[24]:match("^[01]$") then return false end
    elseif not ((#f==18 and f[1]=="SD19") or (#f==23 and f[1]=="SD20") or (#f==24 and f[1]=="SD21" and (f[24]=="1" or f[24]=="0"))) then return false end
    if not f[4]:match("^%x%x%x%x%x%x$") then return false end
    for i=19,math.min(#f,23) do if not f[i]:match("^%x%x%x%x%x%x$") then return false end end
    local function valid(i,min,max)
        if not f[i]:match("^%d+$") then return false end
        f[i]=tonumber(f[i])
        return f[i]>=min and f[i]<=max
    end
    if not valid(2,1,100) or not valid(3,0,160) then return false end
    for i=5,9 do if not valid(i,0,1) then return false end end
    for i=10,16,3 do
        if not valid(i,60,180) or not valid(i+1,0,10000) or not valid(i+2,0,10000) then return false end
    end
    reset()
    clearSlow()
    S.noSlow=f[24]=="1"
    S.mace,S.maceSlot=f[25]=="1",tonumber(f[26]) or 2
    S.pearlSlot=(f[1]=="SD23" or f[1]=="SD24") and tonumber(f[27]) or 8
    S.pearl,S.noFire,S.dot,S.spear=f[28]=="1",f[29]=="1",f[30]=="1",f[1]=="SD24" and f[31]=="1"
    S.spearSlot=tonumber(f[32]) or 9
    S.pearlBind=f[33] or "MouseButton3"
    S.spearBind=f[34] or "G"
    refreshUI.spearSlot()
    hand.refreshBinds()
    hand.dot.Visible=S.dot
    hand.fire()
    refreshUI.maceSlot()
    refreshUI.pearlSlot()
    S.aim,S.trigger,S.sprint=f[5]==1,f[6]==1,f[7]==1
    hud.Visible,mark.Visible=hand.touch or f[8]==1,f[9]==1
    for i,p in ipairs(panes) do
        local j=7+i*3
        values[i]=f[j]
        p.Position=UDim2.fromScale(f[j+1]/10000,f[j+2]/10000)
    end
    refreshUI.speed(f[2])
    refreshUI.delay(f[3])
    for _,key in ipairs({"aim","trigger","sprint","noSlow",2,3}) do refreshUI[key]() end
    theme={f[4],"11121A","191B27","202230","F5F6FF","11121A"}
    for i=19,math.min(#f,23) do theme[i-17]=f[i] end
    hand.repaint()
    updateHud()
    layout()
    return true
end
local function field(y,hint)
    local f=label(config,18,y,378,29,"",13,ink,"TextBox")
    f.ClearTextOnFocus=false
    f.PlaceholderText=hint
    f.BackgroundTransparency=0
    f.BackgroundColor3=tile
    f.ClipsDescendants=true
    new("UICorner",f,{CornerRadius=UDim.new(0,7)})
    return f
end
label(config,18,59,378,22,"ОБМЕН КОДОМ",12,muted)
local codeBox=field(126,"Вставь код друга сюда • Ctrl+V")
codeBox.Size=px(378,54)
codeBox.TextWrapped=true
codeBox.MultiLine=true
codeBox.Font=Enum.Font.Code
local msg=label(config,18,219,378,37,"Скопируй свой код или вставь код друга.",13,muted)
msg.TextWrapped=true
label(config,18,260,378,21,"НА ЭТОМ ПК",12,muted)
local nameBox=field(284,"Название для сохранения • A–Z, 0–9, _")
local cache={}
local function alias()
    local n=nameBox.Text:lower()
    if #n<1 or #n>24 or not n:match("^[a-z0-9_]+$") then
        msg.Text="Имя от 1 до 24 символов • a–z, 0–9, _"
        return
    end
    return n
end
local function save()
    local n=alias()
    if not n then return end
    local data=encode()
    cache[n]=data
    local ok,res=pcall(writefile,"shkalik19_"..n..".txt",data)
    msg.Text=ok and res~=false and "Сохранено • "..n or "Сохранено до выгрузки. Скопируй код для переноса."
end
local function loadCfg()
    local n=alias()
    if not n then return end
    local ok,data=pcall(readfile,"shkalik19_"..n..".txt")
    msg.Text=restore(cache[n] or (ok and data)) and "Загружено • "..n or "CFG не найден или повреждён"
end
button(config,18,319,184,30,"Сохранить на ПК",save)
button(config,212,319,184,30,"Открыть с ПК",loadCfg)
button(config,18,85,378,32,"Копировать код",function()
    local data=encode()
    local ok,res=pcall(setclipboard,data)
    if ok and res~=false then msg.Text="Код скопирован. Отправь его другу." return end
    codeBox.Text=data
    codeBox:CaptureFocus()
    codeBox.CursorPosition=#data+1
    codeBox.SelectionStart=1
    msg.Text="Скопируй выделенный код через Ctrl+C."
end)
button(config,18,186,250,30,"Загрузить",function()
    local data=codeBox.Text
    if #data>512 then msg.Text="Слишком длинный код." return end
    data=data:gsub("%s+","")
    if data=="" then msg.Text="Сначала вставь код из сообщения." return end
    if not restore(data) then
        msg.Text="Проверь код CFG. Настройки не изменены."
        return
    end
    codeBox.Text=""
    msg.Text="Конфиг загружен. Чтобы сохранить, дай ему имя ниже."
end)
button(config,276,186,120,30,"Очистить",function()
    codeBox.Text=""
    msg.Text="Поле очищено."
end)
local exitButton
exitButton=button(config,18,365,378,33,"Выгрузить shkalik dlc   /   End",function()
    stop()
    holder:Destroy()
end)

local elapsed,frames=0,0
bind(RunService.RenderStepped,function(dt)
    elapsed+=dt
    frames+=1
    if elapsed<.2 then return end
    stats.Text="1.9.9  /  "..math.round(frames/elapsed).." FPS"
    frames,elapsed=0,0
    master.Text=active and "R   /   Включено" or "R   /   Выключено"
    updateHud()
end)

local logBox=box(holder,0,0,546,404,base,14)
logBox.AnchorPoint=Vector2.new(.5,.5)
logBox.Position=UDim2.fromScale(.5,.5)
logBox.Visible=false
logBox.ZIndex=10
logBox.Active=true
local logScale=new("UIScale",logBox,{})
label(logBox,16,6,352,32,"shkalik dlc   /   Диагностика   F8",16)
local output=label(logBox,16,43,514,319,"",12,ink,"TextBox")
output.Font=Enum.Font.Code
output.TextXAlignment=Enum.TextXAlignment.Left
output.TextYAlignment=Enum.TextYAlignment.Top
output.MultiLine=true
output.ClearTextOnFocus=false
output.TextEditable=false
output.TextWrapped=true
local copy
local function showLog(on)
    if logBox.Visible then output:ReleaseFocus() end
    logBox.Visible=on
    edit(on)
    panel.Visible=false
    if on then
        logScale.Scale=math.min(1,(holder.AbsoluteSize.X-10)/546,(holder.AbsoluteSize.Y-10)/404)
        output.Text=report()
        copy.Text="Копировать"
    end
end
copy=button(logBox,16,364,214,29,"Копировать",function()
    local snapshot=report()
    output.Text=snapshot
    if type(setclipboard)=="function" then
        local ok,result=pcall(setclipboard,snapshot)
        if ok and result~=false then copy.Text="Скопировано" return end
    end
    output:CaptureFocus()
    output.CursorPosition=#snapshot+1
    output.SelectionStart=1
    copy.Text="Нажми Ctrl+C"
end)
button(logBox,394,364,136,29,"Закрыть",function() showLog(false) end).Modal=true
button(panel,20,255,133,33,"Лог   /   F8",function() showLog(true) end)
hand.slots={}
for i,name in ipairs({"One","Two","Three","Four","Five","Six","Seven","Eight","Nine"}) do hand.slots[Enum.KeyCode[name]]=i end
bind(UIS.InputChanged,function(input)
    if input.UserInputType==Enum.UserInputType.MouseWheel and not editing and not UIS:GetFocusedTextBox() then
        local slot=hand.slot
        hand.clear()
        if slot and input.Position and input.Position.Z~=0 then
            hand.select((slot-1+(input.Position.Z>0 and -1 or 1))%9+1)
        else hand.select(nil) end
    end
end)
bind(UIS.InputEnded,function(input)
    local wait=hand.waitMouse
    if wait and hand.name(input)==wait.name then
        hand.waitMouse=nil
        if not editing and focused then hand.begin(wait.action) end
    end
end)
bind(UIS.InputBegan,function(input,processed)
    if not focused then return end
    if hand.capture then hand.captureInput(input) return end
    local key=input.KeyCode
    if key==Enum.KeyCode.End and not UIS:GetFocusedTextBox() then stop() holder:Destroy() return end
    if key==Enum.KeyCode.F8 then showLog(not logBox.Visible) return end
    if logBox.Visible then
        if key==Enum.KeyCode.RightShift then showLog(false) end
        return
    end
    if key==Enum.KeyCode.RightShift then
        if UIS:GetFocusedTextBox() then return end
        edit(not panel.Visible)
        return
    end
    if UIS:GetFocusedTextBox() then return end
    if key==Enum.KeyCode.T and not panel.Visible then edit(not hudOnly,true) return end
    if editing then return end
    local slot=hand.slots[key]
    if slot then
        if hand.phase and hand.expected==slot and time()<=hand.expectedUntil then return end
        if hand.phase or hand.waitMouse then hand.clear() end
        hand.select(slot)
        return
    end
    local name=hand.name(input)
    if name and name~="None" and not hand.phase and not hand.waitMouse and (name~="MouseButton1" or time()>=(hand.ignoreUntil or 0)) then
        local action=S.pearl and name==S.pearlBind and "pearl" or S.spear and name==S.spearBind and "spear"
        if action and mace.ready() then
            if name=="MouseButton1" or name=="MouseButton2" then
                if pending then return end
                hand.waitMouse={action=action,name=name,at=time()}
            else hand.begin(action) end
            return
        end
    end
    if input.UserInputType==Enum.UserInputType.MouseButton2 and mace.phase then release() end
    if key==Enum.KeyCode.Space and active then requested=time() return end
    if processed then return end
    if key==Enum.KeyCode.R then toggle() end
end)
local function guarded(fn)
    return function(dt)
        local ok,err=pcall(fn,dt)
        if not ok then
            diag.error=tostring(err):sub(1,90)
            hand.notice("Ошибка 1.9.9 • "..(hand.touch and "Нажми на версию" or "Открой F8"))
            note("runtime-error")
            active=false
            S.mace=false
            refreshUI.mace()
            reset()
        end
    end
end
RunService:BindToRenderStep(aimKey,Enum.RenderPriority.Camera.Value+(hand.touch and 1 or -1),guarded(aimFrame))
RunService:BindToRenderStep(hitKey,Enum.RenderPriority.Camera.Value+3,guarded(frame))
if hand.touch then
    hand.logTap=button(mark,116,0,144,36,"",function() showLog(true) end)
    hand.logTap.BackgroundTransparency=1
    hand.logTap.ZIndex=4
end
-- Cosmetic failures must not block input or scanning.
function hand.repaint()
    local ok,err=pcall(paint)
    if not ok then
        diag.error="theme "..tostring(err):sub(1,85)
        warn("[shkalik dlc]",diag.error)
    end
    updateHud()
end
hand.repaint()
hand.notice(hand.touch and "1.9.9  •  Aim и Trigger на плашке" or "1.9.9  •  R  /  Правый Shift")
scanner=task.spawn(function()
    while live do
        if (active or S.mace) and not editing then
            local ok,err=pcall(scanModels)
            if not ok then modelCache={} diag.error=tostring(err):sub(1,90) warn("[shkalik dlc]",err) end
        end
        task.wait((active or S.mace) and .9 or .25)
    end
end)
