--[[
    Dalington Script
    Discord: https://discord.com/users/930243127812431873
    Please keep this credit in place.
]]

-- ============================================================================
--  Framework bridge (client)
-- ============================================================================
Bridge = {}

local RES = GetCurrentResourceName()

local function started(name) return GetResourceState(name) == 'started' end

local function native(msg)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false, true)
end

local QB_TYPES = { inform = 'primary', success = 'success', error = 'error', warning = 'warning' }

function Bridge.Notify(msg, kind)
    kind = kind or 'inform'
    if (Config.Notify or 'auto') ~= 'native' then
        if started('qbx_core') then
            if pcall(function() exports.qbx_core:Notify(msg, kind) end) then return end
        elseif started('qb-core') then
            if pcall(function() exports['qb-core']:GetCoreObject().Functions.Notify(msg, QB_TYPES[kind] or 'primary') end) then return end
        elseif started('es_extended') then
            if pcall(function() exports['es_extended']:getSharedObject().ShowNotification(msg) end) then return end
        end
    end
    native(msg)
end

RegisterNetEvent(RES .. ':bridge:notify', function(msg, kind) Bridge.Notify(msg, kind) end)

-- Call after spawning a vehicle so fuel / key systems recognise it.
function Bridge.OnVehicleSpawned(veh, plate)
    pcall(function() Entity(veh).state:set('fuel', 100.0, true) end)
    pcall(function() SetVehicleFuelLevel(veh, 100.0) end)
    if started('LegacyFuel') then pcall(function() exports['LegacyFuel']:SetFuel(veh, 100) end) end
    if started('cdn-fuel') then pcall(function() exports['cdn-fuel']:SetFuel(veh, 100) end) end
    if started('qs-vehiclekeys') then
        pcall(function() exports['qs-vehiclekeys']:GiveKeys(plate, GetDisplayNameFromVehicleModel(GetEntityModel(veh)), true) end)
    end
    if started('wasabi_carlock') then pcall(function() exports.wasabi_carlock:GiveKey(plate) end) end
    TriggerEvent('vehiclekeys:client:SetOwner', plate) -- qb-vehiclekeys / qbx_vehiclekeys
    if Config.OnVehicleSpawned then pcall(Config.OnVehicleSpawned, veh, plate) end
end
