-- LUCID V8.9 | Roblox client. Requires the project's original modules.
-- A client chunk may not have a parent LocalScript. Unload also follows the GUI.
-- Dump_112832411017399, client snapshot, revision unknown (archive SHA-256
-- ccd6b86c5d51148f3f84584aa4ca3ee3f1e2b6982ee8e662787806c5a8423461).
-- CameraController 466-496,584: look is the pick ray, yaw/pitch drive the view.
-- InputController 522-568,619-770,1789-1821,1964-1987: synchronous attack vs queued press.
-- HitPrediction 73-145 and AttackOutcome 24-94: smash and crit are independent.
-- Classic charge rule from LUCID_KillAura.client(3).lua, update().
-- DamageCalculation 360, ClientState 14-36,408-413,471-490, FireOverlay 487-493.
-- MovementController 3766-3776,3815-3821. HP and fire affect sampling only.
-- KeyBindings 22-28,299-304,370-421; MovementController 1655-1729,2329-2367.
-- ClientState 471-490 runs MCTick at Input+1 before the camera update.
-- Client selection and swing only. The server decides whether damage applies.
local LOW_HEALTH_FRACTION = 0.25 -- UI and scan policy, not a game threshold
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local me = Players.LocalPlayer
if not me then error("[LUCID] Client LocalPlayer required", 0) end
local gui = me:WaitForChild("PlayerGui", 15)
if not gui then warn("[LUCID] PlayerGui unavailable") return end
local id = "LUCID_KillAura"
if gui:FindFirstChild(id) then
    warn("[LUCID V8.9] Уже запущена другая копия. Сначала нажми Unload в её меню.")
    return
end

local screen = Instance.new("ScreenGui")
screen.Name, screen.ResetOnSpawn = id, false
screen.Parent = gui
local menuOpen, sprintAssist, ui = false, true, nil
-- Classic waits for full charge. Crit-only remains an explicit menu choice.
local critOnly = false
local ready, active, focused, closed = false, false, true, false
local bound, loading = false, false
local swap={enabled=false,bound=false,key=Enum.KeyCode.G,count=1,down=false}
local combo={key=Enum.KeyCode.X,down=false}
local wind={key=Enum.KeyCode.V,down=false}
local auto={pot=false,totem=false,busy=false,pending={},potionCache={},nextPotion=0,retryTotem=0}
local visual={style=1,power=2,strength=1,x=3,y=3,z=3,tilt=3,retry=0}
-- Local options from the reference. Speeds are degrees per 1/20 s, lead in ms.
-- KillAura covers all directions. Rotation speeds only affect the local model.
local aim={yawSpeed=48.5,pitchSpeed=44.5,lead=0,range=3.4,point=1,
    priority=3,vertical=false,rotate=true}
local pose={}
-- Cycle remembers only local swings. A replacement character starts fresh.
local swungAt=setmetatable({}, {__mode="k"})
local cycleOwner
local function resetCycle()
    table.clear(swungAt)
    cycleOwner=nil
end
local function restoreAngles()
    local c=pose.camera
    if not c then return end
    pose.camera=nil
    if c.yaw==pose.writtenYaw then c.yaw=pose.oldYaw end
    if c.pitch==pose.writtenPitch then c.pitch=pose.oldPitch end
end
local function clearAim()
    restoreAngles()
    table.clear(pose)
end
local loadTimer
local function cancelTimer()
    if loadTimer then
        pcall(task.cancel,loadTimer)
        loadTimer=nil
    end
end
local connections = {}
local function listen(signal, fn)
    table.insert(connections, signal:Connect(fn))
end
local riskLabel
local keys, blindness
local brakeTarget, brakeChar, brakeTick, resumeTick, pulse, pulseTick, restoreRun
local function releasePulse()
    if pulse then
        keys.setVirtual(pulse,false)
        pulse = nil
    end
end
local function cancelRunChange()
    releasePulse()
    brakeTarget, brakeChar, brakeTick, resumeTick, restoreRun = nil, nil, nil, nil, nil
end
local function display(note)
    if ui and not closed then ui.render(note) end
end
local function unbind()
    resetCycle()
    clearAim()
    cancelRunChange()
    if not bound then return end
    bound = false
    Run:UnbindFromRenderStep(id .. "_Pose")
    Run:UnbindFromRenderStep(id .. "_BeforeMove")
    Run:UnbindFromRenderStep(id .. "_AfterMove")
    Run:UnbindFromRenderStep(id)
end
local function cleanup()
    if closed then return end
    closed, active, loading, ready = true, false, false, false
    cancelTimer()
    for _, c in ipairs(connections) do c:Disconnect() end
    connections={}
    if auto.stop then auto.stop() end
    if visual.stop then visual.stop() end
    if wind.stop then wind.stop() end
    if swap.stop then swap.stop() end
    unbind()
    if ui then ui.dispose() end
end
listen(screen.Destroying, cleanup)
if script and script.Destroying then
    listen(script.Destroying, function()
        if not closed then cleanup() screen:Destroy() end
    end)
end

local state, camera, inputs, inventory, melee, spear, menu, remote, world
local teams, boxes, attributes, blocks, prediction, movement, damage
local dummy
local function loadModules()
    local deadline = os.clock() + 15
    local function get(parent, name)
        local child = parent:FindFirstChild(name) or parent:WaitForChild(name, math.max(0,deadline-os.clock()))
        assert(child, parent.Name .. "." .. name .. " unavailable")
        return child
    end
    local function module(parent, name, ...)
        local source = get(parent, name)
        assert(source:IsA("ModuleScript"), name .. " is not a ModuleScript")
        local api = require(source)
        assert(type(api) == "table", name .. " invalid")
        for _, fn in ipairs({...}) do
            assert(type(api[fn]) == "function", name .. "." .. fn .. " unavailable")
        end
        return api
    end
    local root = get(me,"PlayerScripts")
    local shared = get(RS,"Shared")
    local input = get(root,"input")
    state = module(root,"ClientState","hasEffect")
    keys = module(input,"KeyBindings","isDown","setVirtual","isTouchMode")
    blindness = module(get(shared,"core"),"Enums").StatusEffect.BLINDNESS
    assert(blindness ~= nil, "Enums.StatusEffect.BLINDNESS unavailable")
    camera = module(input,"CameraController")
    inputs = module(input,"InputController","pick")
    prediction = module(input,"HitPrediction","plan")
    movement = module(input,"MovementController","serverFall","serverSprinting","critState","onClimbable","isSprinting")
    damage = module(get(shared,"combat"),"DamageCalculation")
    assert(type(damage.FULL_STRENGTH) == "number" and damage.FULL_STRENGTH >= 0
        and damage.FULL_STRENGTH < 1, "Invalid DamageCalculation.FULL_STRENGTH")
    assert(inputs._swapTest and type(inputs._swapTest.attack) == "function",
        "InputController._swapTest.attack unavailable")
    inventory = module(get(root,"player"),"ClientInventory","attackStrength","held","claimBatchOpen","swapWindow")
    melee = module(input,"AimAssist","meleeInHand")
    spear = module(input,"SpearClient","attackRange","piercingWeapon","canAttack")
    menu = module(input,"NativeMenuGate","open")
    remote = module(get(root,"entities"),"RemotePlayers","forCharacter","position","isDead")
    world = module(get(root,"world"),"ClientWorld")
    teams = module(get(shared,"duel"),"DuelTeam","allied")
    boxes = module(get(shared,"core"),"HitboxRegistry","getPlayerDefFor","playerFeetFromRoot")
    attributes = module(get(shared,"combat"),"AttributeRegistry","entityRangeLocal")
    blocks = module(get(shared,"world"),"BlockClip","clip")
    local ok,reason=pcall(function()
        local ids=module(get(shared,"items"),"SpearWeapons").IDS
        assert(type(ids)=="table" and #ids>0 and type(inventory.get)=="function"
            and type(inventory.select)=="function","Spear Swap API missing")
        swap.ids={}
        for _,idValue in ipairs(ids) do swap.ids[idValue]=true end
    end)
    wind.available=false
    local windOK,windErr=pcall(function()
        assert(type(inventory.get)=="function" and type(inventory.select)=="function"
            and type(movement.isGrounded)=="function" and type(movement.velocity)=="function"
            and type(movement.isInWater)=="function" and type(camera.lookFrom)=="function"
            and type(inputs._swapTest.use)=="function" and type(keys.takeJumpPress)=="function",
            "Wind Jump API missing")
        wind.gui=module(get(root,"ui"),"Gui","cooldownPercent")
    end)
    wind.available=windOK
    if not windOK then warn("[LUCID] Wind Jump: "..tostring(windErr)) end
    -- require() can yield inside pcall. Keep optional modules out of aura startup.
    local function optional(parent,name,...)
        if not parent or not parent:FindFirstChild(name) then return end
        local loaded,api=pcall(module,parent,name,...)
        if loaded then return api end
        warn("[LUCID] "..name.." "..tostring(api))
    end
    -- InputController already requires DummyClient in this dump. Other versions
    -- can still use the player path when the optional bot API is missing.
    dummy=optional(root:FindFirstChild("entities"),"DummyClient","pickables","folderOf","isDead")
    if not dummy then warn("[LUCID] DummyClient недоступен. Цели только из Players.") end
    auto.gui=wind.gui
    auto.load=function(kind)
        if type(inventory.click)~="function" or type(inventory.get)~="function" then return false end
        auto.container=auto.container or optional(shared:FindFirstChild("items"),"ContainerLogic","resolve")
        if not auto.container then return false end
        if kind=="totem" then
            local constants=optional(shared:FindFirstChild("core"),"Constants")
            auto.offhand=constants and constants.OFFHAND_SLOT
            return auto.offhand==40 and type(inventory.offhand)=="function"
        end
        if not windOK then return false end
        auto.potions=auto.potions or optional(shared:FindFirstChild("combat"),"PotionRegistry","get","isBeneficial","isInstant")
        return auto.potions~=nil
    end
    visual.load=function()
        return optional(root:FindFirstChild("firstperson"),"SwingState","of","getAnimation")
    end
    swap.available=ok
    combo.available=ok and type(spear.jabTargets)=="function"
        and type(inventory.tickStartHeld)=="function" and type(movement.velocity)=="function"
    if not ok then warn("[LUCID] Spear Swap: "..tostring(reason)) end
end

local function finite(n)
    return type(n) == "number" and n > -math.huge and n < math.huge
end
local function validPoint(v)
    return v and finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function pauseReason()
    if menuOpen then return "Меню LUCID" end
    if not focused then return "Нет фокуса" end
    if UIS:GetFocusedTextBox() then return "Ввод текста" end
    if not me.Character or not me.Character.Parent or state.dead or not finite(state.health)
        or state.health <= 0 then return "Ожидание персонажа" end
    if state.using then return "Предмет в использовании" end
    if state.frozen then return "Движение заблокировано" end
    if state.uiOpen or state.frontEnd or state.pauseMenuOpen or menu.open() then return "Игровое меню" end
    if state.cursorFree then return "Свободный курсор" end
    if state.gameMode == "Spectator" then return "Наблюдатель" end
end
local function paused()
    return pauseReason() ~= nil
end
-- SpearWeapons 115,160-162: registered spear IDs. ClientInventory 331-338,811-821,
-- 1445-1475: hotbar 0..8. InputController 656-689 and SpearClient 86-111:
-- request a normal jab. HitPrediction 490-511 determines any movement separately.
local function slotValid(index)
    return finite(index) and index>=0 and index<=8 and index%1==0
end
-- Wind Jump, Dump_112832411017399. KeyBindings 299-320 latches jump for
-- MovementController 1667-1714. A rising jump has positive vy (1470-1489).
-- InputController 104-117,1108-1157,1194-1232,1817-1819 uses degrees.
-- CameraController 70-74: positive pitch looks down. Gui 780-793 checks
-- ItemRegistry 269-273 cooldown. No velocity changes or projectile messages.
local function windNote(text)
    if ui and not closed then ui.windNote(text) end
end
local function ordinaryStack(item)
    return type(item)=="table" and type(item.id)=="string"
        and (item.count==nil or (finite(item.count) and item.count>0))
end
local function windStack(stack)
    return ordinaryStack(stack) and stack.id=="wind_charge"
end
local function cancelWind()
    local job=wind.job
    wind.job=nil
    if not job then return end
    if job.bound then Run:UnbindFromRenderStep(id.."_Wind") end
    if job.pending and state.tick==job.tick and not keys.isDown("jump") then
        -- A pulse stays queued until the next movement tick even after release.
        pcall(keys.takeJumpPress)
    end
    if job.origin~=job.slot and inventory.selected==job.slot and me.Character==job.character
        and not state.dead and state.gameMode~="Spectator" then
        local ok,err=pcall(inventory.select,job.origin)
        if not ok then warn("[LUCID] Wind slot: "..tostring(err)) end
    end
end
wind.stop=cancelWind

local function chargeReady()
    local remaining=wind.gui.cooldownPercent("wind_charge",0)
    return finite(remaining) and remaining==0
end
local function useDownward()
    local pitch,look=camera.pitch,camera.look
    local down=camera.lookFrom(camera.yaw,90)
    camera.pitch,camera.look=90,down
    local ok,used=pcall(inputs._swapTest.use)
    if camera.look==down and camera.pitch==90 then
        camera.pitch,camera.look=pitch,look
    end
    if not ok then error(used,0) end
    return used
end
local function windFrame()
    local job=wind.job
    if not job or job.fired then return end
    if closed or not ready or paused() or me.Character~=job.character
        or inventory.selected~=job.slot or not windStack(inventory.held()) then
        cancelWind()
        return
    end
    if os.clock()>job.deadline or not finite(state.tick) or state.tick<job.tick then
        cancelWind()
        windNote("Прыжок не начался")
        return
    end
    if state.tick==job.tick then return end
    job.pending=false
    local _,vy=movement.velocity()
    if movement.isGrounded() or not finite(vy) or vy<=0 then
        cancelWind()
        windNote("Нет подъёма · отмена")
        return
    end
    if inventory.claimBatchOpen() then return end
    if not chargeReady() or not finite(camera.pitch) or not finite(camera.yaw)
        or not validPoint(camera.look) then
        cancelWind()
        windNote("Бросок недоступен")
        return
    end
    job.fired=true
    local ok,used=pcall(useDownward)
    if wind.job~=job then return end
    cancelWind()
    if not ok then error(used,0) end
    if used and wind.gui.cooldownPercent("wind_charge",0)>0 then
        windNote("Заряд · бросок вниз")
    else
        windNote("Бросок не подтверждён")
    end
end
local function windError(err)
    cancelWind()
    windNote("Ошибка Wind Jump")
    warn("[LUCID] Wind Jump: "..tostring(err))
end
local function startWind()
    if closed or wind.job or auto.busy or not ready or paused() then return end
    if not wind.available then windNote("Wind Jump недоступен") return end
    if swap.job or inventory.claimBatchOpen() then windNote("Слот занят") return end
    if not movement.isGrounded() or state.gliding or movement.isInWater() then
        windNote("Нужна опора под ногами")
        return
    end
    if not chargeReady() then windNote("Заряд · перезарядка") return end
    local origin=inventory.selected
    if not slotValid(origin) or not finite(state.tick) then return end
    local slot
    if windStack(inventory.held()) then
        slot=origin
    else
        for i=0,8 do
            if windStack(inventory.get(i)) then slot=i break end
        end
    end
    if slot==nil then windNote("Нет заряда в хотбаре") return end
    cancelRunChange()
    local job={origin=origin,slot=slot,character=me.Character,tick=state.tick,
        deadline=os.clock()+0.45}
    wind.job=job
    if slot~=origin then inventory.select(slot) end
    if wind.job~=job or closed or paused() or inventory.selected~=slot
        or not windStack(inventory.held()) then
        cancelWind()
        return
    end
    Run:BindToRenderStep(id.."_Wind",Enum.RenderPriority.Camera.Value+4,function()
        local ok,err=pcall(windFrame)
        if not ok then windError(err) end
    end)
    job.bound=true
    if not keys.isDown("jump") then
        job.pending=true
        keys.setVirtual("jump",true)
        keys.setVirtual("jump",false)
    end
end
local function triggerWind()
    local ok,err=pcall(startWind)
    if not ok then windError(err) end
end

local function swapNote(msg)
    if ui and not closed then ui.swapNote(msg) end
end
local function clearSwap(restore)
    if swap.bound then
        Run:UnbindFromRenderStep(id.."_Spear")
        swap.bound=false
    end
    local job=swap.job
    swap.job=nil
    if restore and job and job.chosen and job.origin~=job.slot and me.Character==job.character
        and inventory.selected==job.slot and not state.dead and state.gameMode~="Spectator" then
        local ok,err=pcall(inventory.select,job.origin)
        if not ok then warn("[LUCID] Slot: "..tostring(err)) end
        if not job.combo then
            if inventory.selected~=job.origin then
                swapNote("Слот не восстановлен")
            else
                local flushed,why=pcall(inventory.flushSelection)
                if not flushed then warn("[LUCID] Slot: "..tostring(why)) end
            end
        end
    end
end
local function stopSwap()
    swap.enabled=false
    swap.down=false
    clearSwap(true)
    swapNote(nil)
end
swap.stop=stopSwap
local function isSpear(stack)
    return type(stack)=="table" and swap.ids[stack.id]==true and spear.piercingWeapon(stack)
end
-- ClientInventory p43 changes selected locally. Commit the wind slot with
-- p36 before switching to the spear. InputController.attack flushes the spear.
local function selectSwapSlot(job,slot)
    if inventory.selected~=job.slot then clearSwap(false) return false end
    if job.slot~=slot then
        local prior=job.slot
        job.slot=slot
        local ok,err=pcall(inventory.select,slot)
        if swap.job~=job then return false end
        if inventory.selected==prior then job.slot=prior end
        if not ok then error(err) end
    end
    if inventory.selected~=slot or me.Character~=job.character or paused() then
        clearSwap(true)
        swapNote("Выбор слота прерван")
        return false
    end
    return true
end
local function swapFrame()
    local job=swap.job
    if not job or job.combo or closed or not swap.enabled then return end
    if not ready or paused() or not finite(state.tick) then clearSwap(true) return end
    local tick=state.tick
    if me.Character~=job.character or inventory.selected~=job.slot then
        clearSwap(false)
        swapNote("Смена слота · отмена")
        return
    end
    if job.sent==job.count then
        if tick~=job.lastTick or os.clock()>=job.deadline then clearSwap(true) end
        return
    end
    if os.clock()>=job.deadline then clearSwap(true) swapNote("Копьё не готово") return end
    if job.lastTick==tick or inventory.claimBatchOpen() then return end
    local stack=inventory.get(job.spearSlot)
    if not ordinaryStack(stack) or not isSpear(stack) or stack.id~=job.weapon then
        clearSwap(true)
        swapNote("Копьё сменилось")
        return
    end
    if job.windSlot~=nil then
        if not windStack(inventory.get(job.windSlot)) then
            clearSwap(true) swapNote("Заряд ветра исчез") return
        end
        if not selectSwapSlot(job,job.windSlot) then return end
        if not windStack(inventory.held()) then clearSwap(true) swapNote("Нет заряда ветра") return end
        if not job.windSelected then
            inventory.flushSelection()
            if swap.job~=job then return end
            job.windSelected=true
        end
        if paused() or me.Character~=job.character or inventory.selected~=job.windSlot
            or not windStack(inventory.held()) then clearSwap(true) return end
        if inventory.claimBatchOpen() then return end
        local current=inventory.get(job.spearSlot)
        if not ordinaryStack(current) or current.id~=job.weapon or not isSpear(current) then
            clearSwap(true) swapNote("Копьё сменилось") return
        end
        if not selectSwapSlot(job,job.spearSlot) then return end
        job.windSlot=nil
    end
    local weapon=inventory.held()
    if not ordinaryStack(weapon) or not isSpear(weapon) or weapon.id~=job.weapon then
        clearSwap(true) swapNote("Копьё сменилось") return
    end
    if not finite(state.attackTicker) or state.attackTicker<=0
        or not spear.canAttack(weapon) or inventory.claimBatchOpen() then
        if not job.waiting then swapNote("Копьё · перезарядка") job.waiting=true end
        return
    end
    if closed or not swap.enabled or swap.job~=job or paused() or state.tick~=tick
        or inventory.selected~=job.slot or me.Character~=job.character then return end
    job.lastTick=tick
    inputs._swapTest.attack()
    if swap.job~=job then return end
    if state.tick~=tick or state.attackTicker~=0 then
        clearSwap(true) swapNote("Клиент не начал укол") return
    end
    job.sent=job.sent+1
    job.waiting=false
    job.deadline=os.clock()+2
    swapNote("ЛКМ · "..job.sent.." / "..job.count)
end
local safeSwap
local function beginSwap()
    if wind.job or auto.busy then return end
    if closed or not swap.enabled or not ready or swap.job or paused() or not finite(state.tick) then return end
    local origin=inventory.selected
    if not slotValid(origin) then swapNote("Нет активного слота") return end
    if type(inventory.flushSelection)~="function" then swapNote("Выбор слота недоступен") return end
    local windSlot,spearSlot,weapon
    for i=0,8 do
        local item=inventory.get(i)
        if windStack(item) and (windSlot==nil or i==origin) then
            windSlot=i
        elseif ordinaryStack(item) and isSpear(item) and (spearSlot==nil or i==origin) then
            spearSlot,weapon=i,item.id
        end
    end
    if windSlot==nil then swapNote("Нет заряда ветра в хотбаре") return end
    if spearSlot==nil then swapNote("Нет копья в хотбаре") return end
    cancelRunChange()
    swap.job={origin=origin,slot=origin,chosen=true,windSlot=windSlot,spearSlot=spearSlot,
        weapon=weapon,character=me.Character,count=swap.count,sent=0,deadline=os.clock()+2}
    Run:BindToRenderStep(id.."_Spear",Enum.RenderPriority.Camera.Value+3,function()
        if swap.job then safeSwap(swapFrame) end
    end)
    swap.bound=true
    swapFrame()
end
safeSwap=function(fn)
    local ok,err=pcall(fn)
    if not ok then
        stopSwap()
        swapNote("Ошибка Spear Swap")
        if not closed then ui.sync() end
        warn("[LUCID] Spear Swap: "..tostring(err))
    end
end
local function toggleSwap()
    if swap.enabled then stopSwap() return end
    if not ready or not swap.available then swapNote("Модули копья недоступны") return end
    swap.enabled=true
end

-- Dump_112832411017399 (hash above), DummyClient p31-p33, p40, p44.
-- A dummy has a negative Id. pick() returns its Folder, not a Player.
-- Keep both the folder and Id across ticks so a reused Id cannot inherit a jab.
local function pickedObject(p)
    if type(p)=="table" then return p.Character end
    return p
end
local function targetId(p)
    if type(p)=="table" then return p.dummyId end
    return p.UserId
end

local function liveDummy(p)
    local f,idValue=p.Character,p.dummyId
    return dummy~=nil and f and f.Parent and f:GetAttribute("Id")==idValue
        and dummy.folderOf(idValue)==f and not dummy.isDead(idValue)
        and not f:GetAttribute("Dead") and not f:GetAttribute("Ally")
        and f:GetAttribute("Arena")==me:GetAttribute("MCArena")
        and not teams.allied(me,f)
end

-- Read the same world-space bounds as InputController 422-451. The cap
-- is a local guard for a broken iterator, not an assumed server limit.
local function collectDummies()
    local snapshot={}
    local count=0
    for folder,key,x0,y0,z0,x1,y1,z1 in dummy.pickables() do
        count+=1
        if count>512 then error("DummyClient.pickables limit") end
        if finite(key) and key<0 and key%1==0 and typeof(folder)=="Instance" and folder:IsA("Folder")
            and finite(x0) and finite(y0) and finite(z0) and finite(x1) and finite(y1) and finite(z1)
            and x1>x0 and y1>y0 and z1>z0 then
            local target={dummyId=key,Character=folder}
            if liveDummy(target) then
                local x,z=(x0+x1)*0.5,(z0+z1)*0.5
                local w,h=math.min(x1-x0,z1-z0)*0.5,y1-y0
                if finite(x) and finite(z) and finite(w) and finite(h) and w>0 then
                    snapshot[key]={target=target,x=x,z=z,feet=y0,w=w,h=h}
                end
            end
        end
    end
    return snapshot
end
local function dummySnapshot()
    if not dummy then return end
    local ok,result=pcall(collectDummies)
    if ok then return result end
    dummy=nil
    warn("[LUCID] DummyClient отключён до перезапуска: "..tostring(result))
end

local function enemy(p)
    if type(p)=="table" then return liveDummy(p) end
    return p ~= me and p.Parent == Players and p.Character and p.Character.Parent
        and p.Character:GetAttribute("Pose") ~= "dead"
        and p:GetAttribute("MCTabGameMode") ~= "Spectator" and not remote.isDead(p)
        and not teams.allied(me,p)
end

local function playerBounds(p)
    local char = p.Character
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local body, stale = remote.forCharacter(p.UserId,char)
    if not body and stale then return end
    local pos = root.Position
    if body then pos = remote.position(body) end
    if not validPoint(pos) then return end
    local def = boxes.getPlayerDefFor(char:GetAttribute("Pose") or "standing",p)
    if not def or not finite(def.width) or not finite(def.height) or def.width <= 0 or def.height <= 0 then return end
    local feet = boxes.playerFeetFromRoot(pos.Y)
    if not finite(feet) then return end
    local w, h = def.width*0.5, def.height
    return pos.X,pos.Z,feet,w,h,body
end

-- Nearest surface distance, in the same world units as entityRangeLocal.
local function candidate(p, eye, limit, bounds)
    if not enemy(p) then return end
    local px,pz,feet,w,h,body
    if type(p)=="table" then
        if not bounds then
            local current=dummySnapshot()
            bounds=current and current[p.dummyId]
        end
        if not bounds or bounds.target.Character~=p.Character or bounds.target.dummyId~=p.dummyId then return end
        px,pz,feet,w,h=bounds.x,bounds.z,bounds.feet,bounds.w,bounds.h
    else
        px,pz,feet,w,h,body=playerBounds(p)
        if not px then return end
    end
    local dx, dz = px-eye.X, pz-eye.Z
    local dy = feet+h*0.5-eye.Y
    local ax, ay, az = math.max(0,math.abs(dx)-w),math.max(0,math.abs(dy)-h*0.5),math.max(0,math.abs(dz)-w)
    local dist = ax*ax+ay*ay+az*az
    if dist >= limit then return end
    -- HitboxRegistry 215-225,261-263. Points stay inside the current hitbox.
    -- RemotePlayers 430-436 returns world units per second.
    local fraction=0.5
    if aim.point==1 then
        -- Keep the sampled height stable during a short burst.
        local seed=math.floor(state.tick/6)+targetId(p)%65536*131
        fraction=0.35+0.45*(math.sin(seed*12.9898)*43758.5453%1)
    elseif aim.point==3 then
        fraction=0.88
    end
    local x,y,z=dx,dy+(fraction-0.5)*h,dz
    if body and aim.lead>0 and type(remote.velocity)=="function" then
        local v=remote.velocity(body)
        if validPoint(v) then
            local t=aim.lead/1000
            x+=math.clamp(v.X*t,-w*0.9,w*0.9)
            z+=math.clamp(v.Z*t,-w*0.9,w*0.9)
            y=dy+math.clamp(y-dy+v.Y*t,-h*0.45,h*0.45)
        end
    end
    -- First intersection along this ray, even when its endpoint is off-centre.
    local entry=0
    if ax>0 then entry=math.max(entry,ax/math.abs(x)) end
    if ay>0 then entry=math.max(entry,ay/math.abs(y)) end
    if az>0 then entry=math.max(entry,az/math.abs(z)) end
    if (x*x+y*y+z*z)*entry*entry >= limit then
        x=dx-math.clamp(dx,-w,w)
        y=dy-math.clamp(dy,-h*0.5,h*0.5)
        z=dz-math.clamp(dz,-w,w)
        entry=1
    end
    if x*x+y*y+z*z<1e-10 then x,y,z=dx,dy,dz end
    if x*x+y*y+z*z<1e-10 then
        -- The eye coincides with the box centre. A forward ray starts inside.
        local look=camera.look
        if not validPoint(look) then return end
        x,y,z=look.X,look.Y,look.Z
    end
    if blocks.clip(world.world,eye.X,eye.Y,eye.Z,eye.X+x*entry,eye.Y+y*entry,eye.Z+z*entry,blocks.NONE)~=nil then
        -- Partial cover: try two interior points, each with its own
        -- intersection, range and block check. The final pick is mandatory.
        for i=1,2 do
            local altY=dy+(i==1 and 0.38 or -0.3)*h
            local t=0
            if ax>0 then t=math.max(t,ax/math.abs(dx)) end
            if ay>0 then t=math.max(t,ay/math.abs(altY)) end
            if az>0 then t=math.max(t,az/math.abs(dz)) end
            local length2=dx*dx+altY*altY+dz*dz
            if length2>1e-10 and length2*t*t<limit
                and blocks.clip(world.world,eye.X,eye.Y,eye.Z,eye.X+dx*t,eye.Y+altY*t,eye.Z+dz*t,blocks.NONE)==nil then
                return dist,dx,altY,dz
            end
        end
        return
    end
    return dist,x,y,z
end

local lastTick, lastHealth, lastFire, lastHurt
local lastScanTick,lastScanTime
-- Dump_112832411017399, same client as above. ContainerLogic.resolve 87-111,
-- swap 968-1019, ClientInventory.click 1566-1615, Constants.OFFHAND_SLOT 37.
-- ClientInventory.get uses inventory indices, click uses menu indices.
local function bagReady()
    local bag=inventory.state
    return type(bag)=="table" and bag.menu=="inventory" and bag.carried==nil
        and not inventory.claimBatchOpen()
end
local function menuSlot(index)
    -- Only main inventory and hotbar. Never select armour or crafting slots.
    if index<0 or index>35 then return end
    local source=index<9 and index+36 or index
    local section,resolved=auto.container.resolve("inventory",source)
    if section=="inv" and resolved==index then return source end
end
local function equipTotem(now)
    if inventory.offhand()~=nil or now<auto.retryTotem then return false end
    -- Prefer the backpack to keep the hotbar intact.
    for offset=0,35 do
        local index=(9+offset)%36
        local item=inventory.get(index)
        if ordinaryStack(item) and item.id=="totem_of_undying" then
            local source=menuSlot(index)
            if not source or not bagReady() or inventory.offhand()~=nil then return false end
            auto.retryTotem=now+0.25
            inventory.click(source,auto.offhand,"swap")
            if inventory.offhand()~=nil then auto.retryTotem=0 end
            return true
        end
    end
    auto.retryTotem=now+0.2
    return false
end

-- ItemRegistry 642-645, PotionRegistry 109-121,181-200,346-348.
-- Cache only static registry facts. Effect presence is always queried live.
local function potionEffects(item)
    if not ordinaryStack(item) then return end
    local key=item.id
    local cached=auto.potionCache[key]
    if cached~=nil then return cached end
    local name=key:match("^splash_potion_(.+)$")
    if not name then
        auto.potionCache[key]=false
        return
    end
    local def=auto.potions.get(name)
    auto.potionCache[key]=false
    if not def or type(def.effects)~="table" or #def.effects==0 or def.instant then return end
    for _,effect in ipairs(def.effects) do
        local kind=effect.effect
        if type(kind)~="string" or not auto.potions.isBeneficial(kind)
            or auto.potions.isInstant(kind) then return end
    end
    auto.potionCache[key]=def.effects
    return def.effects
end
local function missing(effects)
    if not effects then return false end
    for _,entry in ipairs(effects) do
        if state.hasEffect(entry.effect) or auto.pending[entry.effect] then return false end
    end
    return true
end
local function usePotion(job)
    if job.bag then
        inventory.click(job.bag,job.slot,"swap")
    end
    local item=inventory.get(job.slot)
    if not ordinaryStack(item) or item.id~=job.name or not missing(job.effects)
        or inventory.selected~=job.origin or not bagReady() or paused() then return false end
    if job.slot~=job.origin then inventory.select(job.slot) end
    local held=inventory.held()
    if not ordinaryStack(held) or held.id~=job.name or inventory.selected~=job.slot
        or closed or paused() or not movement.isGrounded() or swap.job or wind.job
        or not missing(job.effects) or not bagReady() then return false end
    return useDownward()
end
local function restorePotion(job)
    if job.character~=me.Character or state.dead or closed then return end
    if inventory.selected==job.slot and job.slot~=job.origin then inventory.select(job.origin) end
    -- Only undo our own temporary swap; never replace a newly moved item.
    if job.bag and bagReady() and inventory.get(job.index)==job.before then
        local item=inventory.get(job.slot)
        if (job.before and item==nil) or (item and item.id==job.name) then
            inventory.click(job.bag,job.slot,"swap")
        end
    end
end
local function checkPotions(now)
    if now<auto.nextPotion or not movement.isGrounded() or state.gliding
        or movement.isInWater() or not finite(camera.pitch) or not finite(camera.yaw)
        or not validPoint(camera.look) then return end
    auto.nextPotion=now+0.1
    local origin=inventory.selected
    if not slotValid(origin) then return end
    local free
    for index=0,35 do
        local item=inventory.get(index)
        if index<9 and not item and free==nil then free=index end
        local effects=potionEffects(item)
        if missing(effects) and auto.gui.cooldownPercent(item.id,0)==0 then
            local slot=index
            local source
            if index>8 then
                source=menuSlot(index)
                if not source then return end
                slot=free or ((origin+1)%9)
            end
            local job={origin=origin,slot=slot,bag=source,index=index,character=me.Character,
                before=inventory.get(slot),name=item.id,effects=effects}
            auto.nextPotion=now+0.55
            auto.busy=true
            local ok,used=pcall(usePotion,job)
            local restored,err=pcall(restorePotion,job)
            auto.busy=false
            if not restored then error(err,0) end
            if not ok then error(used,0) end
            if used then
                for _,entry in ipairs(effects) do auto.pending[entry.effect]=true end
            end
            return
        end
    end
end
local function autoStep()
    if not ready or closed or auto.busy or auto.tick==state.tick then return end
    auto.tick=state.tick
    if not finite(state.tick) or state.tick<=0 then return end
    if auto.character~=me.Character then
        auto.character=me.Character
        auto.pending={}
        auto.nextPotion,auto.retryTotem=0,0
    end
    -- Once a throw was accepted, don't consume another of the same kind
    -- before seeing the effect. A toggle or a new character resets this.
    for kind in pairs(auto.pending) do
        if state.hasEffect(kind) then auto.pending[kind]=nil end
    end
    if paused() or swap.job or not bagReady() then return end
    local now=os.clock()
    if auto.totem and equipTotem(now) then return end
    if auto.pot and not wind.job and lastTick~=state.tick
        and not inventory.swapWindow() then checkPotions(now) end
end
local function stopAuto()
    if auto.bound then Run:UnbindFromRenderStep(id.."_Items") end
    auto.bound,auto.pot,auto.totem,auto.busy=false,false,false,false
    auto.tick,auto.character=nil,nil
    auto.pending={}
end
auto.stop=stopAuto
local function toggleItem(kind)
    if not ready or closed or auto[kind.."Loading"] then return end
    if not auto[kind] and not auto[kind.."Ready"] then
        local loader=auto.load
        auto[kind.."Loading"]=true
        if ui then ui.sync() end
        local ok,result=pcall(loader,kind)
        auto[kind.."Loading"]=false
        if closed or not ready or loader~=auto.load then return end
        auto[kind.."Ready"]=ok and result==true
        if not ok then warn("[LUCID] "..kind.." "..tostring(result)) end
        if not auto[kind.."Ready"] or not menuOpen then return end
    end
    auto[kind]=not auto[kind]
    if kind=="pot" then
        auto.pending={}
        auto.nextPotion=0
    else
        auto.retryTotem=0
    end
    if not auto.pot and not auto.totem then stopAuto() return end
    if auto.bound then return end
    auto.bound=true
    Run:BindToRenderStep(id.."_Items",Enum.RenderPriority.Camera.Value+6,function()
        if auto.tick==state.tick or closed then return end
        local ok,err=pcall(autoStep)
        if not ok then
            stopAuto()
            if ui and not closed then ui.sync() end
            warn("[LUCID] Items: "..tostring(err))
        end
    end)
end

-- ViewModel 3092-3097,3313-3315,3344-3353,3740-3794. Only the private
-- first-person viewport is adjusted. The workspace camera is never moved.
-- SwingState 95-112,197-213 supplies the existing visual animation phase.
local function restoreView()
    local cam=visual.cam
    if cam and cam.Parent and visual.applied and cam.CFrame==visual.applied then
        cam.CFrame=visual.base
    end
    visual.cam,visual.base,visual.applied,visual.phase=nil,nil,nil,nil
end
local function stopView()
    if visual.bound then Run:UnbindFromRenderStep(id.."_View") end
    visual.bound=false
    restoreView()
    visual.viewport=nil
end
visual.stop=stopView
local function drawView()
    if closed or not ready or not focused or state.dead then
        if visual.cam then restoreView() end
        return
    end
    local view=visual.viewport
    if not view or not view.Parent or view.Parent.Parent~=gui then
        if visual.cam then restoreView() end
        if os.clock()<visual.retry then return end
        visual.retry=os.clock()+0.5
        local layer=gui:FindFirstChild("ViewModelGui")
        view=layer and layer:FindFirstChild("ViewModelViewport")
        if not view or not view:IsA("ViewportFrame") then return end
        visual.viewport=view
    end
    local cam=view.CurrentCamera
    if not view.Visible or not view.Parent.Enabled or not cam or cam.Parent~=view then
        if visual.cam then restoreView() end
        return
    end
    if cam~=visual.cam then
        restoreView()
        visual.cam=cam
    end
    local frame=cam.CFrame
    local unchanged=visual.applied==frame
    if not unchanged then visual.base=frame end
    local phase=0
    if visual.style>1 then
        local swing=visual.api.of(me)
        if swing and swing.hand=="main" then
            local value=visual.api.getAnimation(swing,state.partialTick or 0)
            if finite(value) then phase=math.clamp(value,0,1) end
        end
    end
    if unchanged and visual.phase==phase then return end
    visual.phase=phase
    local pose=visual.offset
    if phase>0 and phase<1 then
        local a=math.sin(math.pi*phase)*visual.strength
        local b=math.sin(math.pi*phase*2)*visual.strength
        if visual.style==2 then
            pose=pose*CFrame.new(-0.15*a,0.06*b,0)*CFrame.Angles(0.06*b,0.09*a,-0.30*a)
        elseif visual.style==3 then
            pose=pose*CFrame.new(0,0.13*b,0.03*a)*CFrame.Angles(0.20*b,0,0.07*a)
        else
            pose=pose*CFrame.new(0,0.025*b,-0.18*a)*CFrame.Angles(-0.07*b,0,0.04*b)
        end
    end
    cam.CFrame=visual.base*pose:Inverse()
    visual.applied=cam.CFrame
end
local function syncView()
    visual.phase=nil
    if visual.style==1 and visual.x==3 and visual.y==3 and visual.z==3 and visual.tilt==3 then
        stopView()
        return
    end
    visual.offset=CFrame.new((visual.x-3)*0.07,(visual.y-3)*0.07,(visual.z-3)*0.07)
        *CFrame.Angles(0,0,math.rad((visual.tilt-3)*10))
    if visual.bound then return end
    visual.bound=true
    Run:BindToRenderStep(id.."_View",Enum.RenderPriority.Camera.Value+5,function()
        local ok,err=pcall(drawView)
        if not ok then
            stopView()
            warn("[LUCID] Swing: "..tostring(err))
        end
    end)
end
local function resetView()
    visual.style,visual.power,visual.strength=1,2,1
    visual.x,visual.y,visual.z,visual.tilt=3,3,3,3
    stopView()
end

local function reset()
    resetCycle()
    clearAim()
    cancelRunChange()
    lastScanTick,lastScanTime=nil,nil
    riskLabel=nil
    lastHealth, lastFire, lastHurt = nil, nil, nil
end

local function refreshVitals(tick)
    local hp, maxHP, hurt = state.health, state.maxHealth, state.hurtTick
    local fire = me.Character:GetAttribute("OnFire") == true
    local low = finite(maxHP) and maxHP > 0 and hp <= maxHP * LOW_HEALTH_FRACTION
    local changed = lastHealth ~= hp or lastFire ~= fire or lastHurt ~= hurt
    lastHealth, lastFire, lastHurt = hp, fire, hurt
    riskLabel = nil
    if fire or low then
        riskLabel = (fire and "Горение · " or "") .. (low and "Мало HP · " or "") .. math.ceil(hp) .. " HP"
    elseif hurt == tick then
        riskLabel = "Получен урон"
    end
    return changed
end

-- Cheap movement checks before scanning the players. Only plan() can approve a swing.
local function waitReason()
    local _, grounded, water = movement.critState()
    if water then return "Жду крит · вода" end
    if movement.onClimbable() then return "Жду крит · лестница" end
    if state.hasEffect(blindness) then return "Жду крит · слепота" end
    local fall = movement.serverFall()
    if grounded or not finite(fall) or fall <= 0 then return "Жду крит · нужно падение" end
end

-- Dump_112832411017399, ItemRegistry 207-215, MovementController 3766-3772,
-- 3807-3817. A predicted smash can clear serverFall before landing.
-- Re-arm only on ascent, landing or a new character, never on a slot change.
local maceSpent
local function descending()
    if type(movement.velocity) ~= "function" then return false end
    local _, vy = movement.velocity()
    local _, grounded, water = movement.critState()
    if grounded or (finite(vy) and vy > 0) or maceSpent ~= me.Character then
        maceSpent = nil
    end
    return grounded == false and not water and not state.gliding and finite(vy)
        and vy < 0 and not movement.onClimbable()
end

local function readiness()
    local held = inventory.held()
    if not melee.meleeInHand() or spear.piercingWeapon(held) or spear.attackRange(held) then
        return "Выбери оружие ближнего боя"
    end
    local strength = inventory.attackStrength(0.5)
    if not finite(strength) or strength < 0 or strength > 1 then return "Нет данных о заряде" end
    if inventory.claimBatchOpen() then return "Инвентарь занят" end
    if inventory.swapWindow() then return "Смена слота" end
    if not spear.canAttack(held) then return "Оружие не готово" end
    if ordinaryStack(held) and held.id == "mace" and descending() then
        if maceSpent then return "Мейс · взмах уже был" end
        return nil, "mace"
    end
    if not critOnly then
        if strength < 1 then return "Перезарядка",nil,strength end
        return nil, "classic"
    end
    if strength <= damage.FULL_STRENGTH then return "Перезарядка",nil,strength end
    return waitReason(), "crit"
end

local function movingForward()
    return not keys.isTouchMode() and keys.isDown("forward") and not keys.isDown("back")
        and not keys.isDown("sneak")
end

-- The game latches sprint after a double tap. Releasing Ctrl alone does not
-- clear it. Opposite input cancels forward acceleration during MCTick only.
local function beforeMove()
    restoreAngles()
    releasePulse()
    if not brakeTarget and not resumeTick then return end
    if not active or closed or not critOnly or paused() or not movingForward() then
        cancelRunChange()
        return
    end
    local tick = state.tick
    if resumeTick then
        if resumeTick ~= tick or keys.isDown("sprint") or movement.isSprinting() then
            resumeTick = nil
            return
        end
        pulse = "sprint"
    else
        local reason, mode = readiness()
        if tick ~= brakeTick or lastTick == tick or not movement.isSprinting()
            or not movement.serverSprinting() or reason or mode ~= "crit" or not enemy(brakeTarget)
            or brakeTarget.Character ~= brakeChar or not validPoint(camera.entityEye) or not world.world then
            return
        end
        local reach = attributes.entityRangeLocal(state.gameMode == "Creative")
        if not finite(reach) or reach <= 0 or not candidate(brakeTarget,camera.entityEye,math.min(reach,aim.range)^2) then return end
        restoreRun = not keys.isDown("sprint")
        pulse = "back"
    end
    pulseTick = tick
    keys.setVirtual(pulse,true)
end

local function afterMove()
    local used = pulse
    releasePulse()
    if not used or state.tick == pulseTick then return end
    if used == "back" and restoreRun and not movement.isSprinting() then
        resumeTick = state.tick
    else
        resumeTick = nil
    end
    brakeTarget, brakeChar, brakeTick = nil, nil, nil
end

-- ClientInventory p19 reads state.inv[selected]. Compare a snapshot of the
-- melee stack fields from p4 (id, count, durability), even for a fresh table.
-- Bundles are not melee weapons. Abort on a slot change or invalid stack.
local function handSnapshot()
    local slot,item=inventory.selected,inventory.held()
    if not slotValid(slot) or (item~=nil and not ordinaryStack(item)) then return end
    return {slot=slot,id=item and item.id,count=item and item.count,
        durability=item and item.durability}
end
local function matchesHand(hand,item)
    if inventory.selected~=hand.slot then return false end
    if item==nil then return hand.id==nil end
    return ordinaryStack(item) and item.id==hand.id and item.count==hand.count
        and item.durability==hand.durability
end

local function comboValid(job,tick)
    return swap.job==job and ready and not closed and not paused() and me.Character==job.character
        and state.tick==tick and lastTick~=tick and not auto.busy and not wind.job
        and inventory.selected==job.slot and not inventory.claimBatchOpen()
        and descending() and not maceSpent and os.clock()<job.deadline
end
local function attackAllowed(job,tick)
    if job then
        return comboValid(job,tick) and tick>job.jabTick and not spear.attackRange(inventory.tickStartHeld())
    end
    return active and not closed and not paused() and state.tick==tick and lastTick~=tick
        and me.Character==cycleOwner and not wind.job and not swap.job and not auto.busy
end

local function attackSelected(player, char, tick, mode, hand, job)
    if not attackAllowed(job,tick) or not enemy(player)
        or player.Character ~= char or inventory.claimBatchOpen() or inventory.swapWindow() then
        return "Пауза"
    end
    if mode == "crit" and (movement.serverSprinting() or movement.isSprinting()) then
        if sprintAssist and not resumeTick and movingForward() and movement.isSprinting() and movement.serverSprinting() then
            brakeTarget, brakeChar, brakeTick = player, char, tick
            return "Жду крит · сброс спринта"
        end
        return "Жду крит · спринт"
    end
    local smash = false
    if mode ~= "classic" then
        local plan = prediction.plan()
        local outcome = type(plan) == "table" and plan.outcome
        if type(outcome) ~= "table" then return "Нет прогноза удара" end
        if mode == "mace" then
            if not matchesHand(hand,plan.weapon) or type(outcome.smash) ~= "boolean"
                or not finite(outcome.damage) or outcome.damage <= 0 then return "Нет прогноза мейса" end
            smash = outcome.smash
        elseif outcome.crit ~= true or movement.serverSprinting() or movement.isSprinting() then
            return "Жду крит"
        end
    end
    local reason, currentMode = readiness()
    if reason then return reason end
    if currentMode~=mode or not matchesHand(hand,inventory.held()) then
        lastScanTick=nil
        return currentMode~=mode and "Смена типа удара" or "Смена оружия"
    end
    if not attackAllowed(job,tick) or player.Character ~= char or not enemy(player) then
        return "Пауза"
    end
    if state.health ~= lastHealth or state.hurtTick ~= lastHurt
        or (me.Character:GetAttribute("OnFire") == true) ~= lastFire then
        lastScanTick=nil
        clearAim()
        return "Обновление состояния"
    end
    if inputs.pick() ~= pickedObject(player) then return "Цель сменилась" end
    if not attackAllowed(job,tick) or player.Character~=char or not enemy(player)
        or inventory.claimBatchOpen() or inventory.swapWindow() then return "Пауза" end
    if not matchesHand(hand,inventory.held()) then
        lastScanTick=nil
        return "Смена оружия"
    end
    -- InputController 634-651,764-770: an early return need not swing.
    -- Only a fresh ticker reset can advance Cycle and start a visual turn.
    local before=state.attackTicker
    if not finite(before) or before<0 then return "Нет данных о взмахе" end
    if before==0 then return "Ожидание нового тика" end
    lastTick=tick
    inputs._swapTest.attack()
    if state.attackTicker~=0 then return "Клиент не начал взмах" end
    if closed or state.tick~=tick or player.Character~=char
        or (job and (swap.job~=job or me.Character~=job.character))
        or (not job and (not active or me.Character~=cycleOwner)) then return "Состояние изменилось" end
    if aim.priority==3 then swungAt[char]=tick end
    if mode=="mace" then
        maceSpent=me.Character
        return smash and "Мейс · замах Smash" or "Мейс · взмах в падении",true
    end
    return "Взмах",true
end

local function directed(direction,fn,...)
    local previous=camera.look
    camera.look=direction
    local ok,result,swung=pcall(fn,...)
    if camera.look==direction then camera.look=previous end
    if not ok then error(result,0) end
    return result,swung
end

-- CameraController 70-74. +Y up, yaw zero toward +Z, pitch positive down.
local function angles(d,fallback)
    local flat=math.sqrt(d.X*d.X+d.Z*d.Z)
    local yaw=flat>1e-7 and math.deg(math.atan2(-d.X,d.Z)) or fallback
    return yaw,math.deg(math.atan2(-d.Y,flat))
end
local function turn(item,dt)
    local y,p=angles(camera.look,0)
    local prevY,prevP=pose.yaw or y,pose.pitch or p
    local goalY,goalP=angles(item.direction,prevY)
    local step=math.clamp(finite(dt) and dt or 1/60,0,0.1)*20
    local dy=(goalY-prevY+180)%360-180
    pose.yaw=(prevY+math.clamp(dy,-aim.yawSpeed*step,aim.yawSpeed*step)+180)%360-180
    pose.pitch=prevP+math.clamp(goalP-prevP,-aim.pitchSpeed*step,aim.pitchSpeed*step)
    pose.player,pose.char,pose.owner=item.player,item.char,me.Character
    pose.tick=state.tick
end

-- CharacterRenderer (bytecode p105, pc 474-509; p123 PreRender) samples
-- local yaw/pitch. MCCamera has already built the view at Camera+1.
-- Limit the override to third-person drawing and restore before simulation.
local function drawPose()
    restoreAngles()
    if not active or closed or not aim.rotate or not pose.player then return end
    if camera.mode~="front" and camera.mode~="back" then return end
    if not finite(camera.yaw) or not finite(camera.pitch) or pose.tick~=state.tick then return end
    if paused() or auto.busy or wind.job or swap.job or me.Character~=pose.owner
        or pose.player.Character~=pose.char or not enemy(pose.player) then return end
    pose.oldYaw,pose.oldPitch=camera.yaw,camera.pitch
    pose.writtenYaw,pose.writtenPitch=pose.yaw,aim.vertical and pose.pitch or camera.pitch
    pose.camera=camera
    camera.yaw,camera.pitch=pose.writtenYaw,pose.writtenPitch
end

local function nearer(a,b)
    if aim.priority==3 then
        local ta,tb=swungAt[a.char] or 0,swungAt[b.char] or 0
        if ta~=tb then return ta<tb end
    end
    if aim.priority==1 and a.dot~=b.dot then return a.dot>b.dot end
    if a.distance~=b.distance then return a.distance<b.distance end
    return targetId(a.player)<targetId(b.player)
end

local function sample(p,eye,limit,view,bounds)
    local d,x,y,z=candidate(p,eye,limit,bounds)
    if not d then return end
    local dir=Vector3.new(x,y,z).Unit
    if not validPoint(dir) then return end
    local dot=math.clamp(view.X*dir.X+view.Y*dir.Y+view.Z*dir.Z,-1,1)
    return {player=p,char=p.Character,direction=dir,distance=d,dot=dot}
end

-- Dump_112832411017399, SpearClient 152-187, 415-436, 476-492:
-- jabTargets uses sentLook and the player's movement. Do not reuse the
-- melee ray for the jab. Follow the same character for the mace swing.
local function jabTarget(range)
    local list=spear.jabTargets(range)
    local eye=camera.entityEye
    if type(list)~="table" or not validPoint(eye) then return end
    -- SpearClient 173-178,269-271: dummy hits use id, not player.
    local best,distance
    local bots=dummySnapshot()
    for _,hit in ipairs(list) do
        if type(hit)=="table" then
            local p,pos=hit.player,nil
            if p and enemy(p) then
                local root=p.Character:FindFirstChild("HumanoidRootPart")
                pos=root and root.Position
            elseif not p and bots and finite(hit.id) and bots[hit.id] then
                local box=bots[hit.id]
                p=box.target
                pos=Vector3.new(box.x,box.feet+box.h*0.5,box.z)
            end
            if validPoint(pos) then
                local d=(pos.X-eye.X)^2+(pos.Y-eye.Y)^2+(pos.Z-eye.Z)^2
                if not best or d<distance then best,distance=p,d end
            end
        end
    end
    return best
end

local function finishCombo(note,restore)
    clearSwap(restore)
    if not closed then windNote(note) end
end

local function comboFrame(dt)
    local job=swap.job
    if not job or not job.combo then return end
    local tick=state.tick
    if closed or not ready or paused() or not finite(tick) or tick<job.start
        or me.Character~=job.character or not descending() or maceSpent
        or wind.job or auto.busy or os.clock()>=job.deadline then
        finishCombo("Серия прервана",true)
        return
    end
    if inventory.selected~=job.slot then
        finishCombo("Слот изменён вручную",false)
        return
    end
    local hand=handSnapshot()
    if not hand or hand.id~=job.weapon then
        finishCombo("Оружие сменилось",true)
        return
    end
    if job.target and (job.target.Character~=job.char or not enemy(job.target)) then
        finishCombo("Цель потеряна",true)
        return
    end
    if lastTick==tick or inventory.claimBatchOpen() or not finite(state.attackTicker)
        or state.attackTicker<=0 or not world.world then return end
    if not job.target then
        local mace=inventory.get(job.mace)
        if not ordinaryStack(mace) or mace.id~="mace" then
            finishCombo("Булава недоступна",true)
            return
        end
        local held=inventory.held()
        local range=spear.attackRange(held)
        if not isSpear(held) or not range then finishCombo("Нет копья",true) return end
        if not spear.canAttack(held) or job.scanned==tick then return end
        job.scanned=tick
        local target=jabTarget(range)
        if not target then return end
        local char=target.Character
        if not comboValid(job,tick) or not enemy(target) or target.Character~=char
            or not matchesHand(hand,inventory.held()) or not spear.canAttack(inventory.held())
            or not finite(state.attackTicker) or state.attackTicker<=0 then return end
        lastTick=tick
        inputs._swapTest.attack()
        if swap.job~=job then return end
        if state.attackTicker~=0 or state.tick~=tick then
            finishCombo("Клиент не начал укол",true)
            return
        end
        if paused() or me.Character~=job.character or inventory.selected~=job.slot
            or not descending() or not enemy(target) or target.Character~=char then
            finishCombo("Серия прервана",true)
            return
        end
        local current=inventory.get(job.mace)
        if not ordinaryStack(current) or current.id~="mace" then
            finishCombo("Булава недоступна",true)
            return
        end
        job.target,job.char,job.jabTick=target,char,tick
        local prior=job.slot
        job.slot,job.weapon=job.mace,"mace"
        local ok,err=pcall(inventory.select,job.slot)
        if swap.job~=job then return end
        if inventory.selected==prior then job.slot=prior end
        if not ok then error(err,0) end
        if inventory.selected~=job.mace then finishCombo("Булава не выбрана",true) return end
        windNote("Укол · жду дальность булавы")
        return
    end
    -- InputController 619-632 can use the previous weapon's range.
    -- Wait for the first new tick with a settled, non-spear attack pick.
    if tick<=job.jabTick or inventory.swapWindow() or spear.attackRange(inventory.tickStartHeld()) then return end
    local reason,mode=readiness()
    if reason or mode~="mace" then return end
    local eye,view=camera.entityEye,camera.look
    local reach=attributes.entityRangeLocal(state.gameMode=="Creative")
    if not validPoint(eye) or not validPoint(view) or not finite(reach) or reach<=0 then return end
    local item=sample(job.target,eye,math.min(aim.range,reach)^2,view)
    if not item or item.char~=job.char or not comboValid(job,tick) then return end
    if directed(item.direction,inputs.pick)~=pickedObject(job.target) or camera.look~=view then return end
    refreshVitals(tick)
    local note,swung=directed(item.direction,attackSelected,job.target,job.char,tick,"mace",hand,job)
    if swap.job~=job then return end
    if swung then
        finishCombo("Копьё и булава · два взмаха",false)
        if active and aim.rotate and not paused() then turn(item,dt or 1/60) end
    elseif lastTick==tick then
        finishCombo(note,true)
    end
end

local function guardCombo(fn,...)
    local ok,err=pcall(fn,...)
    if not ok then
        if swap.job and swap.job.combo then clearSwap(true) end
        windNote("Ошибка серии")
        warn("[LUCID] Spear + Mace: "..tostring(err))
    end
end

local function beginCombo()
    if closed or not ready or paused() then return end
    if swap.job and swap.job.combo then finishCombo("Серия отменена",true) return end
    if not combo.available then windNote("Серия недоступна") return end
    if swap.job or wind.job or auto.busy or inventory.claimBatchOpen() then windNote("Слот занят") return end
    if not finite(state.tick) or state.tick<=0 or not descending() then windNote("Нужно падение") return end
    if maceSpent then windNote("Взмах булавой уже был") return end
    local origin=inventory.selected
    if not slotValid(origin) then windNote("Нет активного слота") return end
    local slot,mace
    for i=0,8 do
        local item=inventory.get(i)
        if ordinaryStack(item) then
            if isSpear(item) and (slot==nil or i==origin) then slot=i end
            if item.id=="mace" and (mace==nil or i==origin) then mace=i end
        end
    end
    if slot==nil then windNote("Нет копья в хотбаре") return end
    if mace==nil then windNote("Нет булавы в хотбаре") return end
    local stack=inventory.get(slot)
    if not ordinaryStack(stack) or not isSpear(stack) then return end
    reset()
    -- Two seconds is the local cancellation timeout, not a game cooldown.
    local job={combo=true,character=me.Character,origin=origin,slot=slot,weapon=stack.id,
        mace=mace,start=state.tick,deadline=os.clock()+2,chosen=true}
    swap.job=job
    Run:BindToRenderStep(id.."_Spear",Enum.RenderPriority.Camera.Value+3,function(dt)
        if swap.job==job then guardCombo(comboFrame,dt) end
    end)
    swap.bound=true
    if origin~=slot then inventory.select(slot) end
    if swap.job~=job then return end
    if inventory.selected~=slot then finishCombo("Копьё не выбрано",false) return end
    windNote("Копьё · наведи на цель")
    comboFrame()
end

local function trackPrevious(eye,view,limit,dt)
    local p=pose.player
    if not p then return end
    if not aim.rotate or pose.owner~=me.Character or p.Character~=pose.char then
        clearAim()
        return
    end
    local item=sample(p,eye,limit,view)
    if item then turn(item,dt) else clearAim() end
end

local function update(dt)
    if not active or closed then return end
    if maceSpent then descending() end
    local pause = pauseReason()
    if pause then reset() display(pause) return end
    if wind.job then reset() display("Wind Jump") return end
    if swap.job then
        reset()
        display(swap.job.combo and "Копьё + булава" or "Spear Swap")
        return
    end
    local tick, eye = state.tick, camera.entityEye
    if not world.world or not finite(tick) or tick <= 0 or not validPoint(eye) or not validPoint(camera.look) then
        reset() display("Ожидание мира") return
    end
    if brakeTick and brakeTick ~= tick then brakeTarget, brakeChar, brakeTick = nil, nil, nil end
    local urgent=refreshVitals(tick)
    if cycleOwner~=me.Character then
        resetCycle()
        cycleOwner=me.Character
        lastScanTick=nil
    end
    if pose.owner and pose.owner~=me.Character then clearAim() lastScanTick=nil end
    local view=camera.look
    local reach=attributes.entityRangeLocal(state.gameMode=="Creative")
    if not finite(reach) or reach<=0 then clearAim() display("Нет дальности") return end
    local limit=math.min(aim.range,reach)^2
    if lastTick==tick then
        trackPrevious(eye,view,limit,dt)
        return
    end
    local reason,mode,strength=readiness()
    if reason then
        brakeTarget,brakeChar,brakeTick=nil,nil,nil
        if reason=="Перезарядка" then
            trackPrevious(eye,view,limit,dt)
        else
            clearAim()
        end
        if strength then
            display("Перезарядка · "..math.floor(strength*100).."%")
        else
            display(reason)
        end
        return
    end
    -- Throttle ordinary repeats within a tick, even with no target.
    local now=os.clock()
    if not urgent and lastScanTick==tick and now-lastScanTime<1/30 then
        trackPrevious(eye,view,limit,dt)
        return
    end
    lastScanTick,lastScanTime=tick,now
    brakeTarget,brakeChar,brakeTick=nil,nil,nil
    local hand=handSnapshot()
    if not hand then clearAim() display("Нет данных о слоте") return end
    local candidates={}
    for _,p in ipairs(Players:GetPlayers()) do
        local item=sample(p,eye,limit,view)
        if item then candidates[#candidates+1]=item end
    end
    local bots=dummySnapshot()
    if bots then
        for _,box in pairs(bots) do
            local item=sample(box.target,eye,limit,view,box)
            if item then candidates[#candidates+1]=item end
        end
    end
    if #candidates==0 then
        clearAim()
        display(not bots and "Боты недоступны" or (next(bots) and "Бот вне досягаемости" or "Нет доступной цели"))
        return
    end
    if #candidates>1 then table.sort(candidates,nearer) end
    for _,item in ipairs(candidates) do
        if not active or closed or state.tick~=tick or lastTick==tick then return end
        if item.player.Character==item.char and directed(item.direction,inputs.pick)==pickedObject(item.player) then
            if not active or closed or paused() or state.tick~=tick or camera.look~=view
                or item.player.Character~=item.char or not enemy(item.player) then clearAim() return end
            local note,swung=directed(item.direction,attackSelected,item.player,item.char,tick,mode,hand)
            if not active or closed then return end
            if swung and aim.rotate and not paused() and enemy(item.player)
                and item.player.Character==item.char and camera.look==view then
                turn(item,dt)
            else
                clearAim()
            end
            display(type(item.player)=="table" and ("Бот · "..note) or note)
            return
        end
    end
    clearAim()
    if active and not closed then display("Цель перекрыта") end
end

local function fail(reason)
    stopAuto()
    stopView()
    cancelWind()
    stopSwap()
    active, ready, loading = false, false, false
    unbind()
    local detail = tostring(reason):match("([^\n]+)") or "Ошибка"
    display("R · " .. detail)
    if ui and not closed then ui.sync() end
    warn("[LUCID] " .. tostring(reason))
end
local function guarded(fn)
    return function()
        local ok, err = pcall(fn)
        if not ok then fail(err) end
    end
end
local busy = false
local function frame(dt)
    if busy then return end
    if auto.busy then clearAim() display("Использование зелья") return end
    busy = true
    local ok, err = pcall(update,dt)
    busy = false
    if not ok then fail(err) end
end
local function connect()
    if loading or closed then return end
    loading = true
    display("Загрузка модулей")
    loadTimer=task.delay(15,function()
        loadTimer=nil
        if loading and not closed then display("Модули ещё не готовы") end
    end)
    local ok, err = pcall(loadModules)
    cancelTimer()
    if closed then return end
    if not ok then fail(err) return end
    loading, ready = false, true
    reset()
    display()
end
local function toggle()
    if closed or loading then return end
    if not ready then
        connect()
        if closed or not ready then return end
    end
    active = not active
    reset()
    if active then
        bound = true
        local ok, err = pcall(function()
            Run:BindToRenderStep(id .. "_BeforeMove", Enum.RenderPriority.Input.Value, guarded(beforeMove))
            Run:BindToRenderStep(id .. "_AfterMove", Enum.RenderPriority.Input.Value+2, guarded(afterMove))
            Run:BindToRenderStep(id .. "_Pose",Enum.RenderPriority.Last.Value,guarded(drawPose))
            Run:BindToRenderStep(id, Enum.RenderPriority.Camera.Value+2,frame)
        end)
        if not ok then fail(err) return end
    else
        unbind()
    end
    display()
end
-- Only this module owns the menu, virtual controls and local colour effect.
local function mountMenu()
    local rgb, px = Color3.fromRGB, UDim2.fromOffset
    local white, muted = rgb(244,245,251), rgb(171,176,197)
    local base, tile, inset = rgb(18,20,29), rgb(29,32,45), rgb(21,23,34)
    local accents = {rgb(179,158,255),rgb(95,229,195),rgb(255,172,119)}
    local accent, accentIndex = accents[1], 1
    local showHud, compact, onLeft = true,false,false
    local zoom, tone, light, saturation = 2,1,2,2
    local tab, drag, cursorOwned = 1,nil,false
    local capturing=false
    local sliderDrag
    local offsetX, offsetY, lastNote = 0,0,nil
    local effect, lastText, lastActive, lastRisk, lastReady
    local ui = {}
    local function make(kind,parent,name,props)
        local instance = Instance.new(kind)
        instance.Name = name
        for k,v in pairs(props) do instance[k] = v end
        instance.Parent = parent
        return instance
    end
    local function corners(obj,radius)
        make("UICorner",obj,"Radius",{CornerRadius=UDim.new(0,radius)})
    end
    local function panel(parent,name,x,y,w,h,color,radius,clickable)
        local p = make(clickable and "TextButton" or "Frame",parent,name,{
            Position=px(x,y), Size=px(w,h), BorderSizePixel=0,
            BackgroundColor3=color or base, BackgroundTransparency=color and 0 or 1
        })
        if clickable then
            p.Text = ""
            p.AutoButtonColor = false
        end
        if radius then corners(p,radius) end
        return p
    end
    local function label(parent,name,value,x,y,width,h,size,color,bold,align)
        return make("TextLabel",parent,name,{
            Text=value,TextColor3=color,TextSize=size,BackgroundTransparency=1,
            Font=bold and Enum.Font.GothamBold or Enum.Font.GothamMedium,
            TextXAlignment=align or Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd,
            Position=px(x,y),Size=UDim2.new(1,width,0,h)
        })
    end
    local center = Enum.TextXAlignment.Center
    local function stroke(obj)
        make("UIStroke",obj,"Edge",{Thickness=1,Color=rgb(64,68,88),Transparency=0.25,
            ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
    end
    local function dock(p,x,y)
        p.Position=UDim2.new(1,x,0,y)
    end
    local function click(obj,fn)
        listen(obj.Activated,function()
            if not closed then fn() end
        end)
    end

    screen.DisplayOrder=60
    screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    local root=make("Frame",screen,"Viewport",{BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
    local tray=panel(root,"Toolbar",0,12,292,64)
    local trayScale=make("UIScale",tray,"Zoom",{Scale=1})
    local launcher=panel(tray,"MenuButton",0,0,44,44,base,12,true)
    stroke(launcher)
    local stripes={}
    for i=1,3 do
        stripes[i]=panel(launcher,"Bar"..i,11+(i-1)*7,12,4,20,accent,2)
        stripes[i].Rotation=20
        stripes[i].BackgroundTransparency=(i-1)*0.25
    end
    local hud=panel(tray,"AuraHUD",52,0,240,64,base,12,true)
    stroke(hud)
    local dot=panel(hud,"Indicator",12,16,8,8,muted,4)
    local headline=label(hud,"State","",28,7,-34,24,14,white,true)
    local detail=label(hud,"Detail","",12,31,-22,20,12,muted)
    local warning=label(hud,"Vitals","",12,50,-22,19,12,rgb(255,183,123),true)

    local shade=panel(root,"Backdrop",0,0,0,0,rgb(5,6,13),nil,true)
    shade.Size=UDim2.fromScale(1,1)
    shade.BackgroundTransparency=0.46
    shade.Modal=true
    shade.ZIndex=2
    shade.Visible=false
    local window=panel(root,"Menu",0,0,584,372,base,18)
    window.Active=true
    window.ZIndex=3
    window.Visible=false
    stroke(window)
    local scale=make("UIScale",window,"Zoom",{Scale=1})
    local header=panel(window,"DragHandle",0,0,0,62)
    header.Size=UDim2.new(1,-62,0,62)
    header.Active=true
    local bars={}
    for i=1,3 do
        bars[i]=panel(header,"Mark"..i,23+(i-1)*8,20,5,23,accent,2)
        bars[i].Rotation=20
        bars[i].BackgroundTransparency=(i-1)*0.25
    end
    label(header,"Brand","LUCID",57,14,-58,34,22,white,true)
    local edition=label(header,"Version","V8.9",141,19,-142,24,13,accent,true)
    local close=panel(window,"Close",0,12,40,40,tile,11,true)
    dock(close,-54,12)
    for _,angle in ipairs({45,-45}) do
        local slash=panel(close,"Line",11,19,18,2,white,1)
        slash.Rotation=angle
    end
    local nav=panel(window,"Navigation",14,64,134,0,inset,12)
    nav.Size=UDim2.new(0,134,1,-110)
    local tabs,tabNames,pages={},{},{}
    local body=make("ScrollingFrame",window,"Content",{
        Position=px(160,64),Size=UDim2.new(1,-170,1,-110),BorderSizePixel=0,
        BackgroundTransparency=1,ScrollBarThickness=3,ScrollBarImageColor3=muted,
        ScrollingDirection=Enum.ScrollingDirection.Y,CanvasSize=px(0,250),ClipsDescendants=true
    })
    local unload=panel(nav,"Unload",6,0,122,40,rgb(60,33,45),9,true)
    unload.Position=UDim2.new(0,6,1,-46)
    unload.Size=UDim2.new(1,-12,0,40)
    label(unload,"Title","Unload",0,0,0,40,14,rgb(255,157,170),true,center)
    click(unload,function()
        if closed then return end
        cleanup()
        screen:Destroy()
    end)
    local footer=panel(window,"Footer",18,0,0,40)
    footer.Position=UDim2.new(0,18,1,-40)
    footer.Size=UDim2.new(1,-36,0,40)
    local footerText=label(footer,"Hint","",0,0,-94,32,12,muted)
    local footerState=label(footer,"Mode","",0,0,0,32,12,accent,true,Enum.TextXAlignment.Right)
    local pageHeights={634,852,250,250}
    local paint={}
    local function refresh()
        if closed then return end
        accent=accents[accentIndex]
        for i=1,3 do
            bars[i].BackgroundColor3=accent
            stripes[i].BackgroundColor3=accent
        end
        body.CanvasSize=px(0,pageHeights[tab])
        edition.TextColor3=accent
        for i,v in ipairs(tabs) do
            v.BackgroundTransparency=i==tab and 0 or 1
            v.BackgroundColor3=accent
            tabNames[i].TextColor3=i==tab and base or muted
            pages[i].Visible=i==tab
        end
        for _,fn in ipairs(paint) do fn() end
        hud.Visible=showHud
        tray.Size=px(showHud and 292 or 44,74)
        tray.AnchorPoint=Vector2.new(onLeft and 0 or 1,0)
        tray.Position=UDim2.new(onLeft and 0 or 1,onLeft and 10 or -10,0,12)
        launcher.Position=px((not onLeft and showHud) and 248 or 0,0)
        hud.Position=px(onLeft and 52 or 0,0)
        footerText.Text=UIS.TouchEnabled and "Меню · кнопка LUCID" or "Right Shift  ·  Меню"
        footerState.Text=active and "Пауза" or "Aura OFF"
        footerState.TextColor3=active and accent or muted
        dot.BackgroundColor3=active and accent or muted
        lastText=nil
        if ui.render then ui.render(lastNote) end
    end
    for i,name in ipairs({"Combat","Visuals","Worlds","Settings"}) do
        local index=i
        local item=panel(nav,name,0,4,0,36,accent,9,true)
        item.Position=px(6,6+(i-1)*37)
        item.Size=UDim2.new(1,-12,0,34)
        tabs[i]=item
        tabNames[i]=label(item,"Title",name,0,0,0,34,14,white,true,center)
        pages[i]=panel(body,name,0,0,0,250)
        pages[i].Size=UDim2.new(1,-4,0,pageHeights[i])
        click(item,function()
            capturing=false
            sliderDrag=nil
            tab=index
            body.CanvasPosition=Vector2.new(0,0)
            refresh()
        end)
    end
    local options=panel(pages[1],"AuraOptions",0,116,0,0)
    local optionsHeight=8*86
    options.Size=UDim2.new(1,0,0,optionsHeight)
    options.Visible=false
    local tail=panel(pages[1],"OtherCombat",0,49,0,0)
    tail.Size=UDim2.new(1,0,0,585)
    local expand=panel(pages[1],"AuraSettings",0,67,0,42,inset,10,true)
    expand.Size=UDim2.new(1,0,0,42)
    local caption=label(expand,"Caption","",15,0,-24,42,13,accent,true)
    click(expand,function()
        capturing=false
        sliderDrag=nil
        options.Visible=not options.Visible
        local extra=options.Visible and optionsHeight or 0
        tail.Position=px(0,49+extra)
        pageHeights[1]=634+extra
        pages[1].Size=UDim2.new(1,-4,0,pageHeights[1])
        refresh()
    end)
    table.insert(paint,function()
        caption.TextColor3=accent
        caption.Text=options.Visible and "−   Скрыть настройки KillAura" or "+   Настройки KillAura"
    end)
    local function row(page,index,name,title,desc,reserve,action)
        local short=page==1
        local parent=page==options and options or (short and index>1 and tail or pages[page])
        local box=panel(parent,name,0,(index-1)*(short and 67 or 86),0,78,tile,12,action~=nil)
        box.Size=UDim2.new(1,0,0,short and 60 or 78)
        label(box,"Title",title,15,short and 6 or 12,-reserve-22,23,15,white,true)
        local sub=label(box,"Subtitle",desc,15,short and 26 or 35,-reserve-22,short and 30 or 34,12,muted)
        sub.TextWrapped=true
        sub.TextTruncate=Enum.TextTruncate.None
        if action then click(box,action) end
        return box,sub
    end
    local function switch(page,index,name,title,hint,value,change)
        local box,sub=row(page,index,name,title,hint,64,function()
            change()
            refresh()
        end)
        local track=panel(box,"Switch",0,26,46,26,muted,13)
        dock(track,-61,page==1 and 17 or 26)
        local knob=panel(track,"Handle",4,4,18,18,white,9)
        table.insert(paint,function()
            local yes=value()
            track.BackgroundColor3=yes and accent or rgb(70,75,95)
            knob.Position=px(yes and 24 or 4,4)
            knob.BackgroundColor3=yes and base or white
        end)
        return sub,box
    end
    local function choice(page,index,name,title,hint,options,get,set)
        local box=row(page,index,name,title,hint,112,function()
            set(get()%#options+1)
            refresh()
        end)
        local chip=panel(box,"Value",0,22,100,34,inset,9)
        dock(chip,-112,22)
        local text=label(chip,"Choice","",0,0,0,34,13,accent,true,center)
        table.insert(paint,function()
            text.Text=options[get()].."  ›"
            text.TextColor3=accent
        end)
    end
    -- Mouse and single-touch sliders use absolute coordinates after UIScale.
    local function slider(index,key,title,min,max,step,suffix)
        local box=panel(options,key,0,(index-1)*86,0,78,tile,12)
        box.Size=UDim2.new(1,0,0,78)
        label(box,"Title",title,15,7,-115,24,15,white,true)
        local value=label(box,"Value","",0,7,-16,24,14,accent,true,Enum.TextXAlignment.Right)
        local area=panel(box,"Adjust",15,32,0,40,nil,nil,true)
        area.Size=UDim2.new(1,-30,0,40)
        local line=panel(area,"Line",0,18,0,4,inset,2)
        line.Size=UDim2.new(1,0,0,4)
        local fill=panel(line,"Fill",0,0,0,4,accent,2)
        local knob=panel(line,"Knob",0,0,14,14,accent,7)
        local function paintSlider()
            local ratio=(aim[key]-min)/(max-min)
            fill.Size=UDim2.new(ratio,0,1,0)
            knob.Position=UDim2.new(ratio,-7,0,-5)
            knob.BackgroundColor3=accent
            fill.BackgroundColor3=accent
            value.TextColor3=accent
            value.Text=string.format(step<1 and "%.1f" or "%.0f",aim[key])..suffix
        end
        local function move(x)
            local w=area.AbsoluteSize.X
            if w<=0 then return end
            local k=math.clamp((x-area.AbsolutePosition.X)/w,0,1)
            local nextValue=math.clamp(min+math.floor(k*(max-min)/step+0.5)*step,min,max)
            if aim[key]~=nextValue then
                aim[key]=nextValue
                reset()
                paintSlider()
            end
        end
        listen(area.InputBegan,function(input)
            if closed or not focused or not menuOpen or tab~=1 or not options.Visible then return end
            local mouse=input.UserInputType==Enum.UserInputType.MouseButton1
            if not mouse and input.UserInputType~=Enum.UserInputType.Touch then return end
            drag=nil
            sliderDrag={input=input,mouse=mouse,move=move}
            move(input.Position.X)
        end)
        table.insert(paint,paintSlider)
    end
    local function selectAim(key,i)
        aim[key]=i
        reset()
    end
    slider(1,"range","Радиус · лимит игры",0.5,6,0.1,"")
    choice(options,2,"Priority","Приоритет","Cycle · по очереди, начиная с ближайшего",
        {"Mouse","Distance","Cycle"},function() return aim.priority end,function(i) selectAim("priority",i) end)
    choice(options,3,"AimPosition","Точка удара","Внутри хитбокса",
        {"Random","Body","Head"},function() return aim.point end,function(i) selectAim("point",i) end)
    slider(4,"lead","Упреждение",0,200,5," мс")
    switch(options,5,"Rotate","Поворот модели","При взмахе от третьего лица",
        function() return aim.rotate end,function() selectAim("rotate",not aim.rotate) end)
    switch(options,6,"VerticalAim","Наклон головы","При повороте модели",
        function() return aim.vertical end,function() selectAim("vertical",not aim.vertical) end)
    slider(7,"yawSpeed","Поворот",0.5,180,0.5,"° / тик")
    slider(8,"pitchSpeed","Наклон",0.5,90,0.5,"° / тик")
    local function layout()
        local w,h=root.AbsoluteSize.X,root.AbsoluteSize.Y
        if w<=0 or h<=0 then return end
        trayScale.Scale=math.min(1,math.max(0.1,(w-20)/292))
        local k=math.min(({0.9,1,1.15})[zoom],(w-16)/410,(h-16)/352)
        if k<=0 then return end
        local width=math.min(584,math.floor((w-16)/k))
        local height=math.min(433,math.floor((h-16)/k))
        local side=width<500 and 100 or 134
        nav.Size=UDim2.new(0,side,1,-110)
        body.Position=px(side+26,64)
        body.Size=UDim2.new(1,-side-36,1,-110)
        local dx,dy=(w-width*k)/2,(h-height*k)/2
        offsetX=math.clamp(offsetX,-dx+6,dx-6)
        offsetY=math.clamp(offsetY,-dy+6,dy-6)
        scale.Scale=k
        window.Size=px(width,height)
        window.Position=px(math.floor(dx+offsetX),math.floor(dy+offsetY))
    end
    local function applyWorld()
        if tone==1 and light==2 and saturation==2 then
            if effect then effect:Destroy() effect=nil end
            return
        end
        if not effect then
            effect=make("ColorCorrectionEffect",game:GetService("Lighting"),"LUCID_LocalColor",{})
        end
        effect.TintColor=({rgb(255,255,255),rgb(255,235,214),rgb(218,237,255)})[tone]
        effect.Brightness=({-0.09,0,0.09})[light]
        effect.Saturation=({-0.4,0,0.28})[saturation]
    end
    local auraSub=switch(1,1,"KillAura","KillAura 360°","",function() return active end,toggle)
    switch(1,2,"CritOnly","Только криты","Выкл. — обычные удары при полном заряде",
        function() return critOnly end,function() critOnly=not critOnly reset() end)
    switch(1,3,"Sprint","Сброс спринта","Для критов · W + Ctrl или W дважды",function() return sprintAssist end,
        function() sprintAssist=not sprintAssist cancelRunChange() end)
    local spearHint="Заряд ветра · копьё · ЛКМ · назад"
    local spearSub=switch(1,4,"SpearSwap","Spear Swap",spearHint,
        function() return swap.enabled end,toggleSwap)
    local bindBox=panel(tail,"SpearBind",0,268,0,49,tile,10,true)
    bindBox.Size=UDim2.new(0.55,-4,0,49)
    local bindText=label(bindBox,"Key","",0,0,0,49,13,accent,true,center)
    local countBox=panel(tail,"SpearCount",0,268,0,49,tile,10,true)
    countBox.Position=UDim2.new(0.55,4,0,268)
    countBox.Size=UDim2.new(0.45,-4,0,49)
    local countText=label(countBox,"Value","",0,0,0,49,13,accent,true,center)
    local mobile=panel(tray,"SpearButton",0,52,44,44,base,12,true)
    local mobileText=label(mobile,"Icon","SP",0,0,0,44,14,accent,true,center)
    stroke(mobile)
    local potSub,potBox=switch(1,7,"AutoPot","AutoPot","Зелья под ноги · без повторов",
        function() return auto.pot end,function() toggleItem("pot") end)
    potBox.Position=px(0,458)
    local totemSub,totemBox=switch(1,8,"AutoTotem","AutoTotem","В свободную вторую руку",
        function() return auto.totem end,function() toggleItem("totem") end)
    totemBox.Position=px(0,525)
    local comboBox=panel(tail,"ComboBind",0,324,0,60,tile,12,true)
    comboBox.Size=UDim2.new(1,0,0,60)
    label(comboBox,"Title","Копьё + булава",15,6,-130,23,15,white,true)
    local comboHint=label(comboBox,"Hint","В падении · повтор для отмены",15,29,-130,22,12,muted)
    local comboChip=panel(comboBox,"Chip",0,13,100,34,inset,9)
    dock(comboChip,-112,13)
    local comboText=label(comboChip,"Key","",0,0,0,34,13,accent,true,center)
    local windBox=panel(tail,"WindBind",0,391,0,60,tile,12,true)
    windBox.Size=UDim2.new(1,0,0,60)
    label(windBox,"Title","Wind Jump",15,6,-130,23,15,white,true)
    local windHint=label(windBox,"Hint","Прыжок и бросок вниз",15,29,-130,22,12,muted)
    local windChip=panel(windBox,"Chip",0,13,100,34,inset,9)
    dock(windChip,-112,13)
    local windText=label(windChip,"Key","",0,0,0,34,13,accent,true,center)
    local jumpMobile=panel(tray,"WindButton",0,104,44,44,base,12,true)
    local jumpText=label(jumpMobile,"Icon","WJ",0,0,0,44,14,accent,true,center)
    stroke(jumpMobile)
    click(jumpMobile,triggerWind)
    local function paintBinds()
        if ready then
            potSub.Text=auto.potLoading and "Загрузка зелий…" or
                (auto.potReady==false and "Модуль недоступен" or "Только недостающие эффекты")
            totemSub.Text=auto.totemLoading and "Загрузка тотемов…" or
                (auto.totemReady==false and "Модуль недоступен" or "В свободную вторую руку")
        end
        local keyName=swap.key and swap.key.Name or "—"
        if swap.key==Enum.UserInputType.MouseButton3 then keyName="M3" end
        bindText.Text=capturing==swap and "Нажми клавишу" or ("Бинд   "..keyName)
        local comboKey=combo.key and combo.key.Name or "—"
        if combo.key==Enum.UserInputType.MouseButton3 then comboKey="M3" end
        comboText.Text=capturing==combo and "Клавиша?" or ("Бинд  "..comboKey)
        comboText.TextColor3=accent
        comboHint.Text=ready and not combo.available and "Недоступно" or "В падении · повтор для отмены"
        local windKey=wind.key and wind.key.Name or "—"
        if wind.key==Enum.UserInputType.MouseButton3 then windKey="M3" end
        windText.Text=capturing==wind and "Клавиша?" or ("Бинд  "..windKey)
        windText.TextColor3=accent
        jumpText.TextColor3=accent
        jumpMobile.Visible=UIS.TouchEnabled==true and wind.available==true
        jumpMobile.Position=px((not onLeft and showHud) and 248 or 0,swap.enabled and 104 or 52)
        windHint.Text=(ready and not wind.available) and "Недоступно" or "Прыжок и бросок вниз"
        countText.Text="ЛКМ   ×"..swap.count.."  ›"
        bindText.TextColor3=accent
        countText.TextColor3=accent
        mobileText.TextColor3=accent
        mobile.Visible=UIS.TouchEnabled==true and swap.enabled
        mobile.Position=px((not onLeft and showHud) and 248 or 0,52)
    end
    table.insert(paint,paintBinds)
    click(bindBox,function() capturing=capturing~=swap and swap or false paintBinds() end)
    click(comboBox,function() capturing=capturing~=combo and combo or false paintBinds() end)
    click(windBox,function() capturing=capturing~=wind and wind or false paintBinds() end)
    click(countBox,function() capturing=false swap.count=swap.count%3+1 paintBinds() end)
    click(mobile,function() safeSwap(beginSwap) end)
    local toast=panel(tray,"SpearMessage",0,80,240,32,base,9)
    table.insert(paint,function() toast.Position=px(onLeft and 52 or 0,80) end)
    local toastText=label(toast,"Notice","",0,0,0,32,12,white,true,center)
    toast.Visible=false
    local noticeTimer
    local function notice(msg,isWind)
        if noticeTimer then pcall(task.cancel,noticeTimer) noticeTimer=nil end
        spearSub.Text=(not isWind and msg) or spearHint
        toast.Visible=msg~=nil and not menuOpen and showHud
        if not toast.Visible then return end
        toastText.Text=msg
        noticeTimer=task.delay(1.3,function()
            noticeTimer=nil
            if not closed then toast.Visible=false spearSub.Text=spearHint end
        end)
    end
    ui.swapNote=function(msg) notice(msg,false) end
    ui.windNote=function(msg) notice(msg,true) end
    switch(2,1,"ShowHUD","Панель HUD","Статус и кнопка ауры",function() return showHud end,
        function() showHud=not showHud end)
    switch(2,2,"Compact","Компактный HUD","Одна строка без деталей",function() return compact end,
        function() compact=not compact end)
    choice(2,3,"Accent","Цвет меню","Акцент вкладок и кнопок",{"Сирень","Мята","Персик"},
        function() return accentIndex end,function(i) accentIndex=i end)
    choice(2,4,"Swing","Swing Animation","Стиль взмаха",{"Обычный","Дуга","Сверху","Выпад"},
        function() return visual.style end,function(i)
            if i>1 and not visual.api then
                if not ready or visual.loading then return end
                visual.loading=true
                local api=visual.load()
                visual.loading=false
                if closed or not ready or not menuOpen then return end
                if not api then warn("[LUCID] SwingState unavailable") return end
                visual.api=api
            end
            visual.style=i
            syncView()
        end)
    choice(2,5,"Power","Размах","Амплитуда анимации",{"Малый","Средний","Сильный"},
        function() return visual.power end,function(i)
            visual.power=i
            visual.strength=({0.55,1,1.35})[i]
            syncView()
        end)
    local function offsetRow(index,key,title,desc,options)
        choice(2,index,"View_"..key,title,desc,options or {"−2","−1","0","+1","+2"},
            function() return visual[key] end,function(i) visual[key]=i syncView() end)
    end
    offsetRow(6,"x","Сдвиг X","Влево / вправо")
    offsetRow(7,"y","Высота Y","Вниз / вверх")
    offsetRow(8,"z","Глубина Z","Дальше / ближе")
    offsetRow(9,"tilt","Наклон","Поворот предмета",{"−20°","−10°","0°","+10°","+20°"})
    row(2,10,"ResetView","Сброс взмаха","Вернуть исходное положение рук",0,function()
        resetView()
        refresh()
    end)
    choice(3,1,"Tone","Оттенок","Только на твоём экране",{"Обычный","Тёплый","Холодный"},
        function() return tone end,function(i) tone=i applyWorld() end)
    choice(3,2,"Brightness","Яркость","Светлее или темнее",{"Темнее","Обычная","Светлее"},
        function() return light end,function(i) light=i applyWorld() end)
    choice(3,3,"Saturation","Насыщенность","Интенсивность цветов",{"Мягкая","Обычная","Яркая"},
        function() return saturation end,function(i) saturation=i applyWorld() end)
    choice(4,1,"Size","Размер меню","С учётом экрана",{"90%","100%","115%"},
        function() return zoom end,function(i) zoom=i layout() end)
    choice(4,2,"Side","Позиция HUD","Верхний угол экрана",{"Справа","Слева"},
        function() return onLeft and 2 or 1 end,function(i) onLeft=i==2 end)
    local resetBox=row(4,3,"Reset","Сброс оформления","Вернуть исходный вид меню и мира",48,function()
        offsetX,offsetY,zoom,accentIndex=0,0,2,1
        showHud,compact,onLeft=true,false,false
        tone,light,saturation=1,2,2
        resetView()
        applyWorld()
        layout()
        refresh()
    end)
    local arrow=label(resetBox,"ResetIcon","↺",0,20,-16,38,23,white,false,Enum.TextXAlignment.Right)
    table.insert(paint,function() arrow.TextColor3=accent end)
    local function render(note)
        if lastText and lastNote==note and lastActive==active and lastRisk==riskLabel and lastReady==ready then return end
        lastActive,lastRisk,lastReady=active,riskLabel,ready
        lastNote=note
        local msg=note or (active and "Включено" or "Выключено")
        local risk=(active and riskLabel) or ""
        local title="KillAura 360°   V8.9   "..(active and "ON" or "OFF").."   [R]"
        local text=title.."\n"..msg.."\n"..risk
        if lastText==text then return end
        lastText=text
        headline.Text=title
        detail.Text=msg
        warning.Text=risk
        detail.Visible=not compact
        warning.Visible=not compact and risk~=""
        hud.Size=px(240,compact and 44 or (risk~="" and 74 or 58))
        dot.BackgroundColor3=active and accent or muted
        local mode = critOnly and "Криты + мейс" or "Классика + мейс"
        auraSub.Text=not ready and msg or (mode..(active and " · ON [R]" or " · OFF [R]"))
    end
    ui.render=render
    local function setCursor(want)
        if not camera or not state or type(camera.toggleFreeCursor)~="function" then return end
        if want and not state.cursorFree and not state.uiOpen and not state.dead then
            camera.toggleFreeCursor()
            cursorOwned=state.cursorFree==true
        elseif not want and cursorOwned then
            if state.cursorFree then camera.toggleFreeCursor() end
            cursorOwned=false
        end
    end
    local function openMenu(value)
        if closed then return end
        capturing=false
        sliderDrag=nil
        menuOpen=value
        cancelWind()
        clearSwap(true)
        if value then ui.swapNote(nil) end
        drag=nil
        reset()
        shade.Visible=value
        window.Visible=value
        tray.Visible=not value
        setCursor(value)
        layout()
        refresh()
        if ready then render(value and active and "Пауза" or nil) end
    end
    ui.dispose=function()
        drag=nil
        if noticeTimer then pcall(task.cancel,noticeTimer) noticeTimer=nil end
        setCursor(false)
        if effect then effect:Destroy() effect=nil end
    end
    ui.sync=function()
        refresh()
        if menuOpen then setCursor(true) end
        render(lastNote)
    end
    click(launcher,function() openMenu(true) end)
    click(close,function() openMenu(false) end)
    click(shade,function() openMenu(false) end)
    click(hud,function() toggle() ui.sync() end)
    local inputType=Enum.UserInputType
    listen(header.InputBegan,function(input)
        local kind=input.UserInputType
        if kind==inputType.MouseButton1 or kind==inputType.Touch then
            drag={input=input,pos=input.Position,x=offsetX,y=offsetY}
        end
    end)
    listen(UIS.InputChanged,function(input)
        local s=sliderDrag
        if s and menuOpen and (input==s.input or (s.mouse and input.UserInputType==inputType.MouseMovement)) then
            s.move(input.Position.X)
            return
        end
        if not drag or not menuOpen then return end
        if input==drag.input or (input.UserInputType==inputType.MouseMovement
            and drag.input.UserInputType==inputType.MouseButton1) then
            offsetX=drag.x+input.Position.X-drag.pos.X
            offsetY=drag.y+input.Position.Y-drag.pos.Y
            layout()
        end
    end)
    local function bindingOf(input)
        if input.UserInputType==inputType.MouseButton3 then return inputType.MouseButton3 end
        if input.UserInputType==inputType.Keyboard and input.KeyCode~=Enum.KeyCode.Unknown then return input.KeyCode end
    end
    listen(UIS.InputEnded,function(input)
        local s=sliderDrag
        if s and (input==s.input or (s.mouse and input.UserInputType==inputType.MouseButton1)) then sliderDrag=nil end
        if bindingOf(input)==swap.down then swap.down=false end
        if bindingOf(input)==wind.down then wind.down=false end
        if bindingOf(input)==combo.down then combo.down=false end
        if drag and (input==drag.input or (input.UserInputType==inputType.MouseButton1
            and drag.input.UserInputType==inputType.MouseButton1)) then drag=nil end
    end)
    listen(root:GetPropertyChangedSignal("AbsoluteSize"),layout)
    listen(UIS.InputBegan,function(input,processed)
        if not focused or UIS:GetFocusedTextBox() then return end
        local key=bindingOf(input)
        if capturing and menuOpen and key then
            if key==Enum.KeyCode.Escape then
                capturing=false
            elseif key==Enum.KeyCode.Backspace then
                capturing.key=nil
                capturing=false
            elseif key==Enum.KeyCode.R or key==Enum.KeyCode.RightShift
                or (capturing~=wind and key==wind.key) or (capturing~=swap and key==swap.key)
                or (capturing~=combo and key==combo.key) then
                local busyLabel=capturing==wind and windText or (capturing==combo and comboText or bindText)
                busyLabel.Text="Занято"
                return
            else
                capturing.key=key
                capturing=false
            end
            paintBinds()
            return
        end
        if input.KeyCode==Enum.KeyCode.RightShift then
            openMenu(not menuOpen)
        elseif not processed and input.KeyCode==Enum.KeyCode.R then
            toggle()
            ui.sync()
        elseif not processed and not menuOpen and key and key==combo.key and not combo.down then
            combo.down=key
            guardCombo(beginCombo)
        elseif not processed and not menuOpen and key and key==wind.key and not wind.down then
            wind.down=key
            triggerWind()
        elseif not processed and not menuOpen and key and key==swap.key and swap.enabled and not swap.down then
            swap.down=key
            safeSwap(beginSwap)
        end
    end)
    listen(UIS.WindowFocusReleased,function()
        sliderDrag=nil
        focused=false
        drag=nil
        capturing=false
        swap.down=false
        wind.down=false
        combo.down=false
        cancelWind()
        clearSwap(true)
        reset()
        paintBinds()
    end)
    listen(UIS.WindowFocused,function() focused=true end)
    layout()
    refresh()
    return ui
end

listen(Run.PreSimulation,function()
    restoreAngles()
    -- A standalone combo must also notice a landing while the aura is off.
    if ready and not active and maceSpent then
        if not me.Character or me.Character~=maceSpent or state.dead then
            maceSpent=nil
        else
            local ok,err=pcall(descending)
            if not ok then maceSpent=nil warn("[LUCID] Movement: "..tostring(err)) end
        end
    end
end)
ui=mountMenu()
connect()
if not closed then ui.sync() end
