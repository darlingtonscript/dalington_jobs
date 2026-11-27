--[[
    Dalington Script
    Discord: https://discord.com/users/930243127812431873
    Please keep this credit in place.
]]

local RES = GetCurrentResourceName()

local S = {
    menuOpen = false, menuLoc = nil, pendingLoc = nil,
    onShift = false, ending = false, job = nil, jobCfg = nil, loc = nil,
    vehicle = 0, trailer = 0, passenger = 0, passengerBoarded = false,
    assignment = nil, blip = 0, busy = false, busyUntil = 0, retryAt = 0,
    earned = 0, profile = {}, pendingRoute = 0, nextHud = 0,
}

-- ───────────────────────────── small helpers ───────────────────────────────
local function nui(action, data) SendNUIMessage({ action = action, data = data or {} }) end
local function notify(msg, kind) Bridge.Notify(msg, kind) end

local function helpText(msg)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function locById(id)
    for _, l in ipairs(Config.Locations) do if l.id == id then return l end end
end

local function rangeOf(v)
    if type(v) == 'table' then return v[1], v[2] end
    return v or 0, v or 0
end

local function loadModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local t = GetGameTimer()
    while not HasModelLoaded(hash) do
        Wait(0)
        if GetGameTimer() - t > 10000 then return nil end
    end
    return hash
end

local function removeEntity(ent)
    if ent and ent ~= 0 and DoesEntityExist(ent) then
        SetEntityAsMissionEntity(ent, true, true)
        if IsEntityAVehicle(ent) then DeleteVehicle(ent) else DeleteEntity(ent) end
    end
end

-- ───────────────────────────── blips ───────────────────────────────────────
CreateThread(function()
    for _, loc in ipairs(Config.Locations) do
        local b = AddBlipForCoord(loc.coords.x, loc.coords.y, loc.coords.z)
        local cfg = loc.blip or {}
        SetBlipSprite(b, cfg.sprite or 477)
        SetBlipColour(b, cfg.color or 5)
        SetBlipScale(b, cfg.scale or 0.8)
        SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(loc.label)
        EndTextCommandSetBlipName(b)
    end
end)

local function clearBlip()
    if S.blip ~= 0 and DoesBlipExist(S.blip) then RemoveBlip(S.blip) end
    S.blip = 0
end

local function setBlip(step)
    clearBlip()
    if not step then return end
    local b = AddBlipForCoord(step.coords.x, step.coords.y, step.coords.z)
    SetBlipSprite(b, 1)
    SetBlipColour(b, 5)
    SetBlipScale(b, 0.9)
    SetBlipRoute(b, true)
    SetBlipRouteColour(b, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(step.label)
    EndTextCommandSetBlipName(b)
    S.blip = b
end

-- ───────────────────────────── menu / NUI ──────────────────────────────────
local function buildUi(loc)
    local jobs = {}
    for _, id in ipairs(loc.jobs) do
        local j = Config.Jobs[id]
        if j then
            local vehicles, routes = {}, {}
            for i, v in ipairs(j.vehicles) do
                vehicles[#vehicles + 1] = { index = i, label = v.label, minLevel = v.minLevel or 1 }
            end
            for i, r in ipairs(j.routes or {}) do
                local lo, hi = rangeOf(r.pay)
                if r.payPerStop then
                    local a, b = rangeOf(r.payPerStop)
                    lo, hi = lo + a * #r.steps, hi + b * #r.steps
                end
                routes[#routes + 1] = { index = i, label = r.label, minLevel = r.minLevel or 1, stops = #r.steps, payMin = lo, payMax = hi }
            end
            local fare = j.fare
            jobs[#jobs + 1] = {
                id = id, label = j.label, icon = j.icon, color = j.color, kind = j.kind,
                description = j.description, vehicles = vehicles, routes = routes,
                fareBase = fare and fare.base or nil, farePerKm = fare and fare.perKm or nil,
            }
        end
    end
    return jobs
end

local function closeMenu()
    if not S.menuOpen then return end
    S.menuOpen = false
    SetNuiFocus(false, false)
    nui('close')
end

local function openMenu(loc)
    if S.menuOpen or S.pendingLoc then return end
    S.pendingLoc = loc
    TriggerServerEvent(RES .. ':server:requestData')
    SetTimeout(4000, function() S.pendingLoc = nil end) -- give up if the server never answers
end

RegisterNetEvent(RES .. ':client:data', function(payload)
    S.profile = payload.profile or S.profile
    if S.pendingLoc then
        local loc = S.pendingLoc
        S.pendingLoc, S.menuLoc, S.menuOpen = nil, loc, true
        SetNuiFocus(true, true)
        nui('open', { jobs = buildUi(loc), profile = S.profile, session = payload.session, place = loc.label })
    elseif S.menuOpen then
        nui('profile', { profile = S.profile, session = payload.session })
    end
end)

RegisterNUICallback('close', function(_, cb) closeMenu(); cb({}) end)

RegisterNUICallback('startShift', function(d, cb)
    if not S.onShift and S.menuLoc then
        S.pendingRoute = tonumber(d.route) or 0
        TriggerServerEvent(RES .. ':server:clockIn', S.menuLoc.id, d.job, tonumber(d.vehicle))
    end
    cb({})
end)

RegisterNUICallback('startRoute', function(d, cb)
    TriggerServerEvent(RES .. ':server:startAssignment', tonumber(d.route) or 0)
    closeMenu()
    cb({})
end)

RegisterNUICallback('cancelTask', function(_, cb)
    TriggerServerEvent(RES .. ':server:cancelAssignment')
    closeMenu()
    cb({})
end)

RegisterNUICallback('clockOut', function(_, cb)
    TriggerServerEvent(RES .. ':server:clockOut')
    closeMenu()
    cb({})
end)

-- clock-in marker loop
CreateThread(function()
    while true do
        local sleep = 1000
        if not S.menuOpen then
            local pc = GetEntityCoords(PlayerPedId())
            for _, loc in ipairs(Config.Locations) do
                local d = #(pc - loc.coords)
                if d < Config.MarkerDistance then
                    sleep = 0
                    DrawMarker(1, loc.coords.x, loc.coords.y, loc.coords.z - 0.95, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        1.2, 1.2, 0.6, 245, 158, 11, 150, false, false, 2, false, nil, nil, false)
                    if d < Config.InteractDistance then
                        helpText(S.onShift and 'Press ~INPUT_CONTEXT~ to manage your shift' or 'Press ~INPUT_CONTEXT~ to open the job center')
                        if IsControlJustReleased(0, Config.OpenKey) then openMenu(loc) end
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

RegisterCommand(Config.MenuCommand, function()
    if not S.onShift then return notify('Visit a job center to clock in first.', 'error') end
    openMenu(S.loc or Config.Locations[1])
end, false)
RegisterKeyMapping(Config.MenuCommand, 'Open the job menu (while on shift)', 'keyboard', Config.MenuKey)

RegisterCommand(Config.ClockOutCommand, function()
    if S.onShift then TriggerServerEvent(RES .. ':server:clockOut') end
end, false)

-- helper for setting up your own coordinates
RegisterCommand('jobcoords', function()
    local ped = PlayerPedId()
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local txt = ('vec4(%.1f, %.1f, %.1f, %.1f)'):format(c.x, c.y, c.z, h)
    print(txt)
    notify(txt .. '  (also printed to F8)', 'inform')
end, false)

-- ───────────────────────────── vehicle spawning ────────────────────────────
local function findSpawn(loc)
    for _, sp in ipairs(loc.spawns or {}) do
        if not IsAnyVehicleNearPoint(sp.x, sp.y, sp.z, 3.5) then return sp.x, sp.y, sp.z, sp.w end
    end
    if loc.spawns and loc.spawns[1] then
        local sp = loc.spawns[1]
        return sp.x, sp.y, sp.z, sp.w
    end
    -- no exact spawn configured: use the closest road
    local c = loc.coords
    local ok, pos, heading = GetClosestVehicleNodeWithHeading(c.x, c.y, c.z, 1, 3.0, 0)
    if ok then
        -- shuffle forward along the road if something is parked there
        local rad = math.rad(heading)
        for i = 0, 4 do
            local x, y = pos.x - math.sin(rad) * 9.0 * i, pos.y + math.cos(rad) * 9.0 * i
            if not IsAnyVehicleNearPoint(x, y, pos.z, 4.0) then return x, y, pos.z, heading end
        end
        return pos.x, pos.y, pos.z, heading
    end
    return c.x + 3.0, c.y, c.z, 0.0
end

local function spawnJobVehicle()
    local job = S.jobCfg
    local def = job.vehicles[S.vehIdx]
    local hash = loadModel(def.model)
    if not hash then
        notify('Vehicle model could not be loaded. Check the config.', 'error')
        TriggerServerEvent(RES .. ':server:clockOut')
        return
    end

    local x, y, z, h = findSpawn(S.loc)
    local veh = CreateVehicle(hash, x, y, z, h, true, false)
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleOnGroundProperly(veh)
    local plate = ('%s%04d'):format(job.plate or 'JOB', math.random(0, 9999))
    SetVehicleNumberPlateText(veh, plate)
    SetVehicleEngineOn(veh, true, true, false)
    SetPedIntoVehicle(PlayerPedId(), veh, -1)
    SetModelAsNoLongerNeeded(hash)
    S.vehicle = veh

    if def.trailer then
        local th = loadModel(def.trailer)
        if th then
            local pos = GetOffsetFromEntityInWorldCoords(veh, 0.0, -9.5, 0.0)
            local tr = CreateVehicle(th, pos.x, pos.y, pos.z, GetEntityHeading(veh), true, false)
            SetEntityAsMissionEntity(tr, true, true)
            SetVehicleOnGroundProperly(tr)
            Wait(150)
            AttachVehicleToTrailer(veh, tr, 1.1)
            SetModelAsNoLongerNeeded(th)
            S.trailer = tr
        end
    end

    Bridge.OnVehicleSpawned(veh, plate)
end

-- ───────────────────────────── progress / passenger helpers ────────────────
local function progress(label, ms, freezeEnt)
    nui('progress', { label = label, duration = ms })
    if freezeEnt and freezeEnt ~= 0 then FreezeEntityPosition(freezeEnt, true) end
    local startAt, ok = GetGameTimer(), true
    while GetGameTimer() - startAt < ms do
        Wait(0)
        DisableControlAction(0, 75, true) -- leave vehicle
        if IsEntityDead(PlayerPedId()) then ok = false break end
    end
    if freezeEnt and freezeEnt ~= 0 then FreezeEntityPosition(freezeEnt, false) end
    nui('progressEnd')
    return ok
end

local function freeSeat(veh)
    local seats = GetVehicleModelNumberOfSeats(GetEntityModel(veh))
    for s = 2, 0, -1 do
        if s < seats - 1 and IsVehicleSeatFree(veh, s) then return s end
    end
    for s = 0, seats - 2 do
        if IsVehicleSeatFree(veh, s) then return s end
    end
    return 0
end

local function ensurePassenger(step)
    if S.passenger ~= 0 and DoesEntityExist(S.passenger) then return end
    local hash = loadModel(S.assignment.passenger)
    if not hash then return end
    local found, gz = GetGroundZFor_3dCoord(step.coords.x, step.coords.y, step.coords.z + 2.0, false)
    local ped = CreatePed(4, hash, step.coords.x, step.coords.y, found and gz or step.coords.z, math.random(0, 359) + 0.0, true, true)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedKeepTask(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
    SetModelAsNoLongerNeeded(hash)
    S.passenger = ped
    S.passengerBoarded = false
end

local function boardPassenger()
    local ped, veh = S.passenger, S.vehicle
    if ped == 0 or not DoesEntityExist(ped) then return false end
    ClearPedTasks(ped)
    local seat = freeSeat(veh)
    TaskEnterVehicle(ped, veh, 15000, seat, 1.0, 1, 0)
    local t = GetGameTimer()
    while not IsPedInVehicle(ped, veh, false) and GetGameTimer() - t < 15000 do Wait(100) end
    if not IsPedInVehicle(ped, veh, false) then SetPedIntoVehicle(ped, veh, seat) end
    S.passengerBoarded = true
    return true
end

local function alightPassenger()
    local ped, veh = S.passenger, S.vehicle
    if ped == 0 or not DoesEntityExist(ped) then return end
    TaskLeaveVehicle(ped, veh, 0)
    local t = GetGameTimer()
    while IsPedInVehicle(ped, veh, false) and GetGameTimer() - t < 8000 do Wait(100) end
    TaskWanderStandard(ped, 10.0, 10)
    SetPedAsNoLongerNeeded(ped)
    S.passenger, S.passengerBoarded = 0, false
end

local function dropPassengerNow()
    if S.passenger ~= 0 then removeEntity(S.passenger) end
    S.passenger, S.passengerBoarded = 0, false
end

-- ───────────────────────────── step handling ───────────────────────────────
local function drawStepMarker(step)
    local r = step.radius
    DrawMarker(1, step.coords.x, step.coords.y, step.coords.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        r * 2.0, r * 2.0, 1.4, 245, 158, 11, 80, false, false, 2, false, nil, nil, false)
end

local function submitStep(a)
    S.busy = true
    S.busyUntil = GetGameTimer() + 6000
    TriggerServerEvent(RES .. ':server:stepComplete', a.index)
end

local function handleStep(a, step, ped, d)
    local veh = S.vehicle
    local inVeh = veh ~= 0 and GetVehiclePedIsIn(ped, false) == veh
    local t = step.type

    if t == 'load' or t == 'unload' then
        if d > step.radius then return end
        if not inVeh then return helpText('Get back into your truck.') end
        if GetEntitySpeed(veh) > 2.0 then return helpText('Stop the vehicle inside the marker.') end
        S.busy = true
        local ok = progress(t == 'load' and 'Loading cargo…' or 'Unloading cargo…', step.time, veh)
        if ok then submitStep(a) else S.busy = false end

    elseif t == 'deliver' then
        if d > step.radius then return end
        if veh == 0 or #(GetEntityCoords(veh) - GetEntityCoords(ped)) > 35.0 then
            return helpText('Your vehicle is too far away.')
        end
        helpText('Press ~INPUT_CONTEXT~ to hand over the parcel')
        if IsControlJustReleased(0, Config.OpenKey) then
            S.busy = true
            if not IsPedInAnyVehicle(ped, false) then
                RequestAnimDict('mp_common')
                while not HasAnimDictLoaded('mp_common') do Wait(0) end
                TaskPlayAnim(ped, 'mp_common', 'givetake1_a', 8.0, -8.0, step.time, 48, 0, false, false, false)
            end
            local ok = progress('Handing over parcel…', step.time)
            if ok then submitStep(a) else S.busy = false end
        end

    elseif t == 'fare_pickup' then
        if d < 150.0 then ensurePassenger(step) end
        if d > step.radius then return end
        if not inVeh then return helpText('Get back into your taxi.') end
        if GetEntitySpeed(veh) > 3.0 then return helpText('Stop next to your passenger.') end
        S.busy = true
        nui('progress', { label = 'Passenger is getting in…', duration = 4000 })
        local ok = S.passengerBoarded or boardPassenger()
        nui('progressEnd')
        if ok then submitStep(a) else S.busy = false end

    elseif t == 'fare_dropoff' then
        if d > step.radius then return end
        if not inVeh then return helpText('Get back into your taxi.') end
        if GetEntitySpeed(veh) > 3.0 then return helpText('Stop to let your passenger out.') end
        S.busy = true
        alightPassenger()
        submitStep(a)
    end
end

local function finishAssignment()
    clearBlip()
    local job = S.jobCfg
    S.assignment = nil
    if job and job.kind == 'taxi' and job.autoNext then
        notify('Fare complete. Next passenger incoming…', 'inform')
        SetTimeout(job.nextFareDelay or 6000, function()
            if S.onShift and not S.assignment then TriggerServerEvent(RES .. ':server:startAssignment', 0) end
        end)
    else
        notify(('Route complete! Press %s to start another one.'):format(Config.MenuKey), 'success')
    end
end

RegisterNetEvent(RES .. ':client:assignment', function(a)
    for _, st in ipairs(a.steps) do st.coords = vector3(st.x, st.y, st.z) end
    dropPassengerNow()
    S.assignment, S.busy, S.retryAt = a, false, 0
    setBlip(a.steps[a.index])
    notify(a.kind == 'taxi' and 'New fare! Head to the pick-up point.' or ('Route started: %s'):format(a.label), 'success')
end)

RegisterNetEvent(RES .. ':client:assignmentCancelled', function()
    clearBlip()
    dropPassengerNow()
    S.assignment, S.busy = nil, false
    notify('Task cancelled.', 'inform')
end)

RegisterNetEvent(RES .. ':client:stepRejected', function()
    S.busy = false
    S.retryAt = GetGameTimer() + 4000 -- do not hammer the server if a check keeps failing
end)

RegisterNetEvent(RES .. ':client:stepResult', function(r)
    local a = S.assignment
    if not a then return end
    S.earned = S.earned + (r.payout or 0)
    if S.job then S.profile[S.job] = r.profile end
    if (r.payout or 0) > 0 then notify(('+$%d   +%d XP'):format(r.payout, r.xp), 'success') end
    if r.leveledUp then notify(('Level up! You are now %s level %d.'):format(S.jobCfg.label, r.level), 'success') end
    S.busy = false
    if r.finished then
        finishAssignment()
    else
        a.index = a.index + 1
        setBlip(a.steps[a.index])
    end
end)

-- ───────────────────────────── shift lifecycle ─────────────────────────────
local function pushHud(step, d)
    local prof = S.job and S.profile[S.job] or nil
    nui('hud', {
        visible = true, job = S.jobCfg.label, icon = S.jobCfg.icon,
        task = step and step.label or ('No active task. Press ' .. Config.MenuKey .. ' to pick one.'),
        dist = d and math.floor(d) or nil, earned = S.earned,
        level = prof and prof.level or 1, cur = prof and prof.curXp or 0, need = prof and prof.needXp or 1,
        maxed = prof and prof.maxed or false,
    })
end

local function shiftLoop()
    CreateThread(function()
        while S.onShift do
            local sleep = 500
            local ped = PlayerPedId()

            if not S.ending then
                if Config.ClockOutOnDeath and IsEntityDead(ped) then
                    S.ending = true
                    notify('You died. Your shift has ended.', 'error')
                    TriggerServerEvent(RES .. ':server:clockOut')
                elseif S.vehicle ~= 0 and (not DoesEntityExist(S.vehicle) or IsEntityDead(S.vehicle)) then
                    S.ending = true
                    notify('Your work vehicle was destroyed. Shift ended.', 'error')
                    TriggerServerEvent(RES .. ':server:clockOut')
                end
            end

            if S.busy and GetGameTimer() > S.busyUntil and S.busyUntil ~= 0 then S.busy = false end

            local a = S.assignment
            local step, d
            if a and not S.ending then
                step = a.steps[a.index]
                if step then
                    d = #(GetEntityCoords(ped) - step.coords)
                    if d < 150.0 then sleep = 250 end
                    if d < 70.0 then
                        sleep = 0
                        if not S.busy then drawStepMarker(step) end
                    end
                    if not S.busy and GetGameTimer() >= S.retryAt then handleStep(a, step, ped, d) end
                end
            end

            if GetGameTimer() >= S.nextHud then
                S.nextHud = GetGameTimer() + 400
                pushHud(step, d)
            end
            Wait(sleep)
        end
    end)
end

RegisterNetEvent(RES .. ':client:clockedIn', function(info)
    S.onShift, S.ending = true, false
    S.job, S.jobCfg, S.vehIdx = info.job, Config.Jobs[info.job], info.veh
    S.loc = locById(info.loc)
    S.earned, S.assignment, S.busy = 0, nil, false
    S.profile[info.job] = info.profile
    closeMenu()
    spawnJobVehicle()
    notify(('Clocked in as %s.'):format(S.jobCfg.label), 'success')
    shiftLoop()
    if S.pendingRoute ~= nil then
        TriggerServerEvent(RES .. ':server:startAssignment', S.pendingRoute)
    end
end)

local function cleanup()
    clearBlip()
    dropPassengerNow()
    removeEntity(S.trailer)
    removeEntity(S.vehicle)
    S.vehicle, S.trailer, S.assignment, S.busy = 0, 0, nil, false
    nui('hud', { visible = false })
    nui('progressEnd')
end

RegisterNetEvent(RES .. ':client:clockedOut', function(info)
    S.onShift, S.ending = false, false
    cleanup()
    S.job, S.jobCfg = nil, nil
    if info and info.reason == 'manual' then
        notify(('Clocked out. Shift total: $%d from %d completed task(s).'):format(info.earned or 0, info.done or 0), 'inform')
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return end
    SetNuiFocus(false, false)
    cleanup()
end)
