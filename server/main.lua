--[[
    Dalington Script
    Discord: https://discord.com/users/930243127812431873
    Please keep this credit in place.
]]

local RES = GetCurrentResourceName()

print(('^5[%s]^7 by Dalington Script | Discord: https://discord.com/users/930243127812431873'):format(RES))
local Sessions = {}   -- [src] = shift data
local Profiles = {}   -- [identifier] = { xp = {}, stats = {} }

math.randomseed(os.time())

local function dbg(...) if Config.Debug then print(('[%s]'):format(RES), ...) end end
local function notify(src, msg, kind) Bridge.Notify(src, msg, kind) end
local function rng(v)
    if type(v) == 'table' then return math.random(v[1], v[2]) end
    return math.floor(v or 0)
end

-- ───────────────────────────── profile storage ─────────────────────────────
local function profileKey(id) return ('%s:profile:%s'):format(RES, id) end

local function loadProfile(id)
    if Profiles[id] then return Profiles[id] end
    local raw = GetResourceKvpString(profileKey(id))
    local p = raw and json.decode(raw) or nil
    if type(p) ~= 'table' then p = {} end
    p.xp = type(p.xp) == 'table' and p.xp or {}
    p.stats = type(p.stats) == 'table' and p.stats or {}
    Profiles[id] = p
    return p
end

local function saveProfile(id)
    local p = Profiles[id]
    if p then SetResourceKvp(profileKey(id), json.encode(p)) end
end

-- ───────────────────────────── levels ──────────────────────────────────────
local function xpForLevel(level)
    if level <= 1 then return 0 end
    return math.floor(Config.Levels.Base * ((level - 1) ^ Config.Levels.Growth))
end

local function levelFromXp(xp)
    local lvl = 1
    while lvl < Config.Levels.Max and xp >= xpForLevel(lvl + 1) do lvl = lvl + 1 end
    return lvl
end

local function summary(p, jobId)
    local xp = p.xp[jobId] or 0
    local lvl = levelFromXp(xp)
    local cur = xpForLevel(lvl)
    local nxt = lvl >= Config.Levels.Max and cur or xpForLevel(lvl + 1)
    local st = p.stats[jobId] or {}
    return {
        xp = xp, level = lvl, curXp = xp - cur, needXp = nxt - cur, maxed = lvl >= Config.Levels.Max,
        shifts = st.shifts or 0, done = st.done or 0, earned = st.earned or 0,
    }
end

local function allSummaries(p)
    local out = {}
    for id in pairs(Config.Jobs) do out[id] = summary(p, id) end
    return out
end

local function payMultiplier(level) return 1.0 + (level - 1) * Config.Levels.PayBonusPerLevel end

-- ───────────────────────────── helpers ─────────────────────────────────────
local function findLocation(id)
    for _, l in ipairs(Config.Locations) do if l.id == id then return l end end
end

local function locationOffers(loc, jobId)
    for _, j in ipairs(loc.jobs) do if j == jobId then return true end end
    return false
end

local function playerCoords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    if c.x == 0.0 and c.y == 0.0 and c.z == 0.0 then return nil end -- OneSync off / not spawned
    return c
end

local function nearCoords(src, coords, radius)
    if not Config.ServerDistanceCheck then return true end
    local pc = playerCoords(src)
    if not pc then return true end
    return #(pc - coords) <= radius
end

local function sessionInfo(s)
    if not s then return nil end
    return { job = s.job, earned = s.earned, done = s.done, hasTask = s.assignment ~= nil }
end

local function publicAssignment(a)
    local steps = {}
    for i, st in ipairs(a.steps) do
        steps[i] = { type = st.type, label = st.label, x = st.coords.x, y = st.coords.y, z = st.coords.z, radius = st.radius, time = st.time }
    end
    return { kind = a.kind, label = a.label, index = a.index, steps = steps, passenger = a.passenger, fare = a.fare, tip = a.tip }
end

local function defaultRadius(t) return t == 'deliver' and 6.0 or 9.0 end

-- ───────────────────────────── assignment builders ─────────────────────────
local function buildRoute(job, route)
    local steps = {}
    for i, st in ipairs(route.steps) do
        steps[i] = {
            type = st.type, coords = st.coords, label = st.label,
            radius = st.radius or defaultRadius(st.type), time = st.time or 4000,
            pay = st.pay, xp = st.xp,
        }
    end
    return {
        kind = 'route', label = route.label, steps = steps, index = 1,
        pay = route.pay, payPerStop = route.payPerStop, xp = route.xp or 40,
    }
end

local function buildFare(job, src)
    local pts, f = job.points, job.fare
    if not pts or #pts < 2 then return nil end

    -- prefer passengers close to the driver so they are not sent across the map for nothing
    local pc = playerCoords(src)
    local pool = {}
    for _, p in ipairs(pts) do pool[#pool + 1] = p end
    if pc then
        table.sort(pool, function(x, y) return #(x - pc) < #(y - pc) end)
    end
    local nearest = pc and math.min(#pool, 5) or #pool

    local a, b, dist
    for _ = 1, 30 do
        a = pool[math.random(nearest)]
        b = pts[math.random(#pts)]
        dist = #(a - b)
        if dist >= f.minDistance and dist <= f.maxDistance then break end
        b = nil
    end
    if not b then -- config too strict: take any two different points
        repeat a = pts[math.random(#pts)]; b = pts[math.random(#pts)] until a ~= b
        dist = #(a - b)
    end

    local fare = math.floor(f.base + (dist / 1000.0) * f.perKm)
    local tip = (math.random() < f.tipChance) and math.random(5, f.tipMax) or 0
    return {
        kind = 'taxi', label = 'Passenger fare', index = 1,
        passenger = job.passengers[math.random(#job.passengers)], fare = fare, tip = tip,
        xp = 0,
        steps = {
            { type = 'fare_pickup',  coords = a, label = 'Pick up your passenger', radius = 8.0, time = 0 },
            { type = 'fare_dropoff', coords = b, label = 'Drop your passenger off', radius = 8.0, time = 0, pay = fare + tip, xp = job.xpPerFare or 25 },
        },
    }
end

-- ───────────────────────────── shift lifecycle ─────────────────────────────
local function endShift(src, reason)
    local s = Sessions[src]
    if not s then return end
    Sessions[src] = nil
    TriggerClientEvent(RES .. ':client:clockedOut', src, { earned = s.earned, done = s.done, reason = reason })
end

RegisterNetEvent(RES .. ':server:requestData', function()
    local src = source
    local id = Bridge.GetIdentifier(src)
    if not id then return notify(src, 'Your character is not loaded yet.', 'error') end
    local p = loadProfile(id)
    TriggerClientEvent(RES .. ':client:data', src, { profile = allSummaries(p), session = sessionInfo(Sessions[src]) })
end)

RegisterNetEvent(RES .. ':server:clockIn', function(locId, jobId, vehIdx)
    local src = source
    if Sessions[src] then return notify(src, 'You are already on shift.', 'error') end
    local id = Bridge.GetIdentifier(src)
    if not id then return notify(src, 'Your character is not loaded yet.', 'error') end

    local loc, job = findLocation(locId), Config.Jobs[jobId]
    vehIdx = tonumber(vehIdx)
    if not loc or not job or not vehIdx or not locationOffers(loc, jobId) then return end
    if not nearCoords(src, loc.coords, Config.InteractDistance + 12.0) then
        return notify(src, 'You are too far from the job center.', 'error')
    end

    local veh = job.vehicles[vehIdx]
    if not veh then return end
    local p = loadProfile(id)
    local lvl = levelFromXp(p.xp[jobId] or 0)
    if lvl < (veh.minLevel or 1) then
        return notify(src, ('That vehicle needs %s level %d.'):format(job.label, veh.minLevel), 'error')
    end

    Sessions[src] = { id = id, job = jobId, loc = locId, veh = vehIdx, earned = 0, done = 0, startedAt = os.time() }
    local st = p.stats[jobId] or {}
    st.shifts = (st.shifts or 0) + 1
    p.stats[jobId] = st
    saveProfile(id)

    if Config.SetFrameworkJob and job.frameworkJob then
        Bridge.SetJob(src, job.frameworkJob.name, job.frameworkJob.grade or 0)
    end

    TriggerClientEvent(RES .. ':client:clockedIn', src, { job = jobId, loc = locId, veh = vehIdx, profile = summary(p, jobId) })
end)

RegisterNetEvent(RES .. ':server:startAssignment', function(routeIdx)
    local src = source
    local s = Sessions[src]
    if not s then return end
    if s.assignment then return notify(src, 'Finish or cancel your current task first.', 'error') end

    local job = Config.Jobs[s.job]
    local p = loadProfile(s.id)
    local lvl = levelFromXp(p.xp[s.job] or 0)
    local a

    if job.kind == 'taxi' then
        a = buildFare(job, src)
        if not a then return notify(src, 'This job has no pick-up points configured.', 'error') end
    else
        routeIdx = tonumber(routeIdx)
        local route = routeIdx and job.routes[routeIdx]
        if not route then return notify(src, 'Pick a route first.', 'error') end
        if lvl < (route.minLevel or 1) then
            return notify(src, ('That route needs %s level %d.'):format(job.label, route.minLevel), 'error')
        end
        a = buildRoute(job, route)
    end

    a.lastAt = GetGameTimer()
    a.prev = playerCoords(src)
    s.assignment = a
    TriggerClientEvent(RES .. ':client:assignment', src, publicAssignment(a))
end)

RegisterNetEvent(RES .. ':server:stepComplete', function(index)
    local src = source
    local s = Sessions[src]
    local a = s and s.assignment
    index = tonumber(index)
    if not a or a.index ~= index then return end

    local step = a.steps[a.index]
    local function reject(msg)
        notify(src, msg, 'error')
        TriggerClientEvent(RES .. ':client:stepRejected', src)
    end

    if not nearCoords(src, step.coords, (step.radius or 9.0) + Config.ServerTolerance) then
        return reject('Server check failed: you are not at the objective.')
    end

    -- anti-teleport: could the player have covered the distance in the time that passed?
    local now = GetGameTimer()
    if a.prev then
        local minMs = (#(a.prev - step.coords) / Config.MaxTravelSpeed) * 1000.0
        if now - a.lastAt + 1500 < minMs then
            return reject('Server check failed: that was too fast.')
        end
    end

    local p = loadProfile(s.id)
    local before = levelFromXp(p.xp[s.job] or 0)
    local last = a.index >= #a.steps

    local base = 0
    if step.pay then base = base + rng(step.pay) end
    if a.payPerStop and step.type == 'deliver' then base = base + rng(a.payPerStop) end
    if last and a.pay then base = base + rng(a.pay) end
    local payout = math.floor(base * payMultiplier(before))

    local xp = (step.xp or 0) + ((last and a.xp) or 0)

    if payout > 0 then Bridge.AddMoney(src, payout, 'job:' .. s.job) end
    p.xp[s.job] = (p.xp[s.job] or 0) + xp
    local st = p.stats[s.job] or {}
    st.earned = (st.earned or 0) + payout
    if last then st.done = (st.done or 0) + 1 end
    p.stats[s.job] = st
    saveProfile(s.id)

    s.earned = s.earned + payout
    if last then
        s.done = s.done + 1
        s.assignment = nil
    else
        a.index = a.index + 1
        a.lastAt = now
        a.prev = step.coords
    end

    local after = levelFromXp(p.xp[s.job])
    TriggerClientEvent(RES .. ':client:stepResult', src, {
        payout = payout, xp = xp, level = after, leveledUp = after > before,
        finished = last, profile = summary(p, s.job),
    })
end)

RegisterNetEvent(RES .. ':server:cancelAssignment', function()
    local s = Sessions[source]
    if s and s.assignment then
        s.assignment = nil
        TriggerClientEvent(RES .. ':client:assignmentCancelled', source)
    end
end)

RegisterNetEvent(RES .. ':server:clockOut', function() endShift(source, 'manual') end)

AddEventHandler('playerDropped', function() Sessions[source] = nil end)

-- ───────────────────────────── exports ─────────────────────────────────────
exports('IsOnShift', function(src) return Sessions[src] ~= nil end)
exports('GetJobLevel', function(src, jobId)
    local id = Bridge.GetIdentifier(src)
    if not id or not Config.Jobs[jobId] then return 0 end
    return levelFromXp(loadProfile(id).xp[jobId] or 0)
end)
exports('AddXP', function(src, jobId, amount)
    local id = Bridge.GetIdentifier(src)
    if not id or not Config.Jobs[jobId] then return false end
    local p = loadProfile(id)
    p.xp[jobId] = math.max(0, (p.xp[jobId] or 0) + math.floor(amount or 0))
    saveProfile(id)
    return true
end)

-- standalone convenience: /balance shows the built-in wallet
RegisterCommand('balance', function(src)
    if src == 0 or Bridge.Framework() ~= 'standalone' then return end
    notify(src, ('Wallet: $%d'):format(Bridge.GetMoney(src)), 'inform')
end, false)
