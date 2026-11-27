--[[
    Dalington Script
    Discord: https://discord.com/users/930243127812431873
    Please keep this credit in place.
]]

Config = {}

-- ═════════════════════════════ GENERAL ═════════════════════════════════════
Config.Framework    = 'auto'    -- 'auto' | 'esx' | 'qb' | 'qbox' | 'standalone'
Config.Notify       = 'auto'    -- 'auto' = your framework's notification, 'native' = GTA feed
Config.MoneyAccount = 'cash'    -- 'cash' | 'bank'  (where payouts go)
Config.Debug        = false

-- Standalone servers: payouts go into a built-in wallet AND fire the server event
-- "dalington_jobs:payout" (src, amount, reason) so you can hook your own economy.

-- If true, clocking in also sets the framework job (set job.frameworkJob = { name = 'trucker', grade = 0 }
-- on each job below, and make sure that job exists in your framework).
Config.SetFrameworkJob = false

Config.OpenKey          = 38        -- E, used at job centers and to hand over packages
Config.MenuCommand      = 'jobmenu' -- re-open the job menu while on shift (pick a new route, clock out…)
Config.MenuKey          = 'F7'      -- default key for the command above (players can rebind it)
Config.ClockOutCommand  = 'clockout'
Config.MarkerDistance   = 12.0
Config.InteractDistance = 1.8
Config.ClockOutOnDeath  = true

-- Server-side validation (anti-cheat). The server re-checks that the player is really at the
-- objective and that they could physically have travelled there in the time that passed.
Config.ServerDistanceCheck = true
Config.ServerTolerance     = 20.0   -- extra metres allowed on top of each objective's radius
Config.MaxTravelSpeed      = 90.0   -- m/s, used for the "teleport" check (≈ 324 km/h)

-- ═══════════════════════════ XP & LEVELS ═══════════════════════════════════
-- XP needed for level L = floor(Base * (L-1) ^ Growth).  Each level above 1 adds PayBonusPerLevel to every payout.
Config.Levels = { Max = 25, Base = 120, Growth = 1.55, PayBonusPerLevel = 0.04 }

-- ═══════════════════ CLOCK-IN / CLOCK-OUT LOCATIONS ═══════════════════════
-- coords : where the player walks up to the marker (press E)
-- spawns : OPTIONAL exact vehicle spawn points, vec4(x, y, z, heading). Leave it out and the vehicle is
--          placed on the nearest road to the marker. Use /jobcoords in-game to print your position.
-- jobs   : which jobs can be started here (keys of Config.Jobs)
-- NOTE: the default coordinates are sensible starting points - walk there and adjust them to taste.
Config.Locations = {
    {
        id = 'downtown', label = 'Downtown Job Center',
        coords = vec3(195.2, -934.2, 30.7),
        -- spawns = { vec4(213.4, -935.6, 30.7, 70.0) },
        jobs = { 'trucker', 'delivery', 'taxi' },
        blip = { sprite = 477, color = 5, scale = 0.8 },
    },
    {
        id = 'docks', label = 'Elysian Island Freight Yard',
        coords = vec3(1196.3, -3253.7, 7.1),
        jobs = { 'trucker' },
        blip = { sprite = 477, color = 47, scale = 0.8 },
    },
    {
        id = 'cabco', label = 'Downtown Cab Co.',
        coords = vec3(903.4, -163.8, 74.1),
        jobs = { 'taxi' },
        blip = { sprite = 198, color = 5, scale = 0.8 },
    },
}

-- ═════════════════════════════════ JOBS ════════════════════════════════════
-- kind = 'route'  -> fixed routes made of steps (trucker, delivery, garbage, ...)
-- kind = 'taxi'   -> endless random passenger fares
--
-- Step types for route jobs:
--   load / unload : stop your vehicle in the marker, a progress bar runs, then the server confirms
--   deliver       : get within radius and press E to hand over a package
-- A step may define  pay = {min,max} | number   and   xp = number.
-- A route may define pay (paid on completion), payPerStop (paid on every 'deliver' step), xp (on completion).
Config.Jobs = {
    trucker = {
        kind = 'route', label = 'Trucker', icon = '🚚', color = '#f59e0b', plate = 'TRK',
        description = 'Haul freight between depots. Longer hauls and bigger rigs unlock as you level up.',
        -- frameworkJob = { name = 'trucker', grade = 0 },
        vehicles = {
            { model = 'mule',    label = 'Mule box truck',      minLevel = 1 },
            { model = 'phantom', label = 'Phantom + trailer',   minLevel = 4, trailer = 'trailers' },
            { model = 'hauler',  label = 'Hauler + trailer',    minLevel = 8, trailer = 'trailers2' },
        },
        routes = {
            {
                label = 'Freight yard to LSIA cargo', minLevel = 1, xp = 45, pay = { 500, 700 },
                steps = {
                    { type = 'load',   label = 'Load cargo at the freight yard', coords = vec3(1196.3, -3253.7, 7.1),  radius = 9.0, time = 6000 },
                    { type = 'unload', label = 'Unload at the airport cargo bay', coords = vec3(-1037.0, -2737.0, 13.8), radius = 9.0, time = 6000 },
                },
            },
            {
                label = 'Freight yard to Sandy Shores', minLevel = 2, xp = 70, pay = { 900, 1200 },
                steps = {
                    { type = 'load',   label = 'Load cargo at the freight yard',  coords = vec3(1196.3, -3253.7, 7.1), radius = 9.0, time = 6000 },
                    { type = 'unload', label = 'Unload at the Sandy Shores depot', coords = vec3(1745.0, 3294.0, 41.1),  radius = 9.0, time = 6000 },
                },
            },
            {
                label = 'Freight yard to Paleto Bay', minLevel = 5, xp = 120, pay = { 1700, 2200 },
                steps = {
                    { type = 'load',   label = 'Load cargo at the freight yard', coords = vec3(1196.3, -3253.7, 7.1), radius = 9.0, time = 6000 },
                    { type = 'unload', label = 'Unload in Paleto Bay',            coords = vec3(-104.6, 6470.4, 31.6),  radius = 9.0, time = 7000 },
                },
            },
        },
    },

    delivery = {
        kind = 'route', label = 'Courier', icon = '📦', color = '#38bdf8', plate = 'DLV',
        description = 'Drive a van round a set of drop-off points and hand over each parcel.',
        vehicles = {
            { model = 'speedo', label = 'Speedo van',  minLevel = 1 },
            { model = 'boxville2', label = 'Boxville', minLevel = 3 },
        },
        routes = {
            {
                label = 'City centre drops', minLevel = 1, xp = 40, pay = 150, payPerStop = { 90, 130 },
                steps = {
                    { type = 'deliver', label = 'Deliver parcel: Legion Square', coords = vec3(195.2, -934.2, 30.7), radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Mission Row',   coords = vec3(428.0, -984.0, 30.7), radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Pillbox Hill',  coords = vec3(298.0, -584.0, 43.3), radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Strawberry',    coords = vec3(-48.0, -1757.0, 29.4), radius = 6.0, time = 2500 },
                },
            },
            {
                label = 'Beach & pier run', minLevel = 3, xp = 70, pay = 250, payPerStop = { 120, 170 },
                steps = {
                    { type = 'deliver', label = 'Deliver parcel: Del Perro Pier',  coords = vec3(-1850.0, -1235.0, 13.0), radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Vespucci Police', coords = vec3(-1105.0, -826.0, 19.0),  radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Grove Street',    coords = vec3(115.0, -1948.0, 20.8),   radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Casino',          coords = vec3(925.0, 45.0, 81.1),      radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Pillbox Hill',    coords = vec3(298.0, -584.0, 43.3),    radius = 6.0, time = 2500 },
                },
            },
            {
                label = 'Countryside express', minLevel = 6, xp = 130, pay = 600, payPerStop = { 260, 340 },
                steps = {
                    { type = 'deliver', label = 'Deliver parcel: Sandy Shores Sheriff', coords = vec3(1853.0, 3686.0, 34.3),  radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Grapeseed',            coords = vec3(1696.0, 4785.0, 42.0),  radius = 6.0, time = 2500 },
                    { type = 'deliver', label = 'Deliver parcel: Paleto Sheriff',       coords = vec3(-448.0, 6013.0, 31.7),  radius = 6.0, time = 2500 },
                },
            },
        },
    },

    taxi = {
        kind = 'taxi', label = 'Taxi Driver', icon = '🚕', color = '#facc15', plate = 'TAXI',
        description = 'Pick up random passengers and drive them across the city. Fares are paid by distance, plus tips.',
        vehicles = {
            { model = 'taxi',     label = 'Downtown Cab',  minLevel = 1 },
            { model = 'schafter2', label = 'Executive car', minLevel = 5 },
        },
        fare = { base = 60, perKm = 140, tipChance = 0.35, tipMax = 60, minDistance = 600.0, maxDistance = 4500.0 },
        xpPerFare = 25,
        autoNext = true,          -- dispatch the next passenger automatically
        nextFareDelay = 6000,     -- ms between fares
        passengers = { 'a_f_y_business_01', 'a_m_y_business_02', 'a_f_m_bevhills_01', 'a_m_y_skater_01', 'a_f_y_hipster_01', 'a_m_y_vinewood_01' },
        points = { -- pick-up and drop-off spots (a passenger is picked up at one and dropped at another)
            vec3(195.2, -934.2, 30.7),   -- Legion Square
            vec3(298.0, -584.0, 43.3),   -- Pillbox hospital
            vec3(428.0, -984.0, 30.7),   -- Mission Row PD
            vec3(925.0, 45.0, 81.1),     -- Casino
            vec3(-1037.0, -2737.0, 20.2),-- LSIA
            vec3(-1850.0, -1235.0, 13.0),-- Del Perro Pier
            vec3(115.0, -1948.0, 20.8),  -- Grove Street
            vec3(-1105.0, -826.0, 19.0), -- Vespucci PD
            vec3(1853.0, 3686.0, 34.3),  -- Sandy Shores
            vec3(-448.0, 6013.0, 31.7),  -- Paleto Bay
        },
    },
}

-- Optional: run your own code whenever a job vehicle is spawned (give keys, set fuel...). Client side.
-- Config.OnVehicleSpawned = function(vehicle, plate) end
