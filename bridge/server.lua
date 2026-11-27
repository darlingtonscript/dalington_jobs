--[[
    Dalington Script
    Discord: https://discord.com/users/930243127812431873
    Please keep this credit in place.
]]

-- ============================================================================
--  Framework bridge (server)
--  Auto-detects ESX, QBCore, Qbox or runs standalone. Everything in here is
--  wrapped in pcall so a framework update can never crash the resource.
-- ============================================================================
Bridge = {}

local RES  = GetCurrentResourceName()
local boot = GetGameTimer()
local fw, core

local function started(name) return GetResourceState(name) == 'started' end

local function safe(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    if Config.Debug then print(('[%s] bridge error: %s'):format(RES, tostring(res))) end
    return nil
end

local function resolve()
    if fw then return fw end
    local want = Config.Framework or 'auto'
    local found = want

    if want == 'auto' then
        if started('qbx_core') then found = 'qbox'
        elseif started('qb-core') then found = 'qb'
        elseif started('es_extended') then found = 'esx'
        else found = 'standalone' end
    end

    if found == 'esx' then
        core = safe(function() return exports['es_extended']:getSharedObject() end)
        if not core then TriggerEvent('esx:getSharedObject', function(obj) core = obj end) end
        if not core then found = 'standalone' end
    elseif found == 'qb' then
        core = safe(function() return exports['qb-core']:GetCoreObject() end)
        if not core then found = 'standalone' end
    elseif found == 'qbox' then
        if not started('qbx_core') then found = 'standalone' end
    else
        found = 'standalone'
    end

    -- The framework may simply not have started yet: answer "standalone" for now
    -- but do not cache it until the server has been up for a while.
    if found == 'standalone' and want ~= 'standalone' and (GetGameTimer() - boot) < 20000 then
        return 'standalone'
    end

    fw = found
    print(('[%s] framework: %s'):format(RES, fw))
    return fw
end

local function esxPlayer(src)
    return core and core.GetPlayerFromId(src) or nil
end

local function qbPlayer(src)
    if fw == 'qbox' then return exports.qbx_core:GetPlayer(src) end
    return core and core.Functions.GetPlayer(src) or nil
end

function Bridge.Framework() return resolve() end

-- Raw license identifier (always available, even before a character is loaded)
function Bridge.GetLicense(src)
    local id = GetPlayerIdentifierByType and GetPlayerIdentifierByType(src, 'license') or nil
    if id then return id end
    for _, v in ipairs(GetPlayerIdentifiers(src)) do
        if v:sub(1, 8) == 'license:' then return v end
    end
    return nil
end

-- Persistent key for the player's CHARACTER (nil while they are still choosing one)
function Bridge.GetIdentifier(src)
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        return p and p.identifier or nil
    elseif f == 'qb' or f == 'qbox' then
        local p = safe(qbPlayer, src)
        return p and p.PlayerData and p.PlayerData.citizenid or nil
    end
    return Bridge.GetLicense(src)
end

function Bridge.GetName(src)
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        local n = p and safe(function() return p.getName() end)
        if n then return n end
    elseif f == 'qb' or f == 'qbox' then
        local p = safe(qbPlayer, src)
        local ci = p and p.PlayerData and p.PlayerData.charinfo
        if ci and ci.firstname then return ('%s %s'):format(ci.firstname, ci.lastname or '') end
    end
    return GetPlayerName(src) or ('ID ' .. tostring(src))
end

-- Permission group reported by the framework (nil on standalone)
function Bridge.GetGroup(src)
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        return p and safe(function() return p.getGroup() end) or nil
    elseif f == 'qb' then
        for _, g in ipairs({ 'god', 'admin', 'mod' }) do
            if safe(function() return core.Functions.HasPermission(src, g) end) then return g end
        end
    elseif f == 'qbox' then
        for _, g in ipairs({ 'god', 'admin', 'mod' }) do
            if safe(function() return exports.qbx_core:HasPermission(src, g) end) then return g end
        end
    end
    return nil
end

-- ---------------------------------------------------------------- money ----
local function account() return Config.MoneyAccount == 'bank' and 'bank' or 'cash' end
local function walletKey(src) return ('%s:wallet:%s'):format(RES, tostring(Bridge.GetLicense(src))) end

function Bridge.GetMoney(src)
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        if not p then return 0 end
        if account() == 'bank' then return p.getAccount('bank').money end
        return p.getMoney()
    elseif f == 'qb' or f == 'qbox' then
        local p = safe(qbPlayer, src)
        return p and p.PlayerData.money[account()] or 0
    end
    return tonumber(GetResourceKvpString(walletKey(src))) or 0
end

function Bridge.AddMoney(src, amount, reason)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return false end
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        if not p then return false end
        if account() == 'bank' then p.addAccountMoney('bank', amount, reason) else p.addMoney(amount, reason) end
        return true
    elseif f == 'qb' then
        local p = safe(qbPlayer, src)
        return p and p.Functions.AddMoney(account(), amount, reason) ~= false or false
    elseif f == 'qbox' then
        return pcall(function() exports.qbx_core:AddMoney(src, account(), amount, reason) end)
    end
    -- Standalone: keep a simple wallet and fire an event other resources can use
    SetResourceKvp(walletKey(src), tostring(Bridge.GetMoney(src) + amount))
    TriggerEvent(RES .. ':payout', src, amount, reason)
    return true
end

function Bridge.RemoveMoney(src, amount, reason)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 or Bridge.GetMoney(src) < amount then return false end
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        if not p then return false end
        if account() == 'bank' then p.removeAccountMoney('bank', amount, reason) else p.removeMoney(amount, reason) end
        return true
    elseif f == 'qb' then
        local p = safe(qbPlayer, src)
        return p and p.Functions.RemoveMoney(account(), amount, reason) ~= false or false
    elseif f == 'qbox' then
        return pcall(function() exports.qbx_core:RemoveMoney(src, account(), amount, reason) end)
    end
    SetResourceKvp(walletKey(src), tostring(Bridge.GetMoney(src) - amount))
    return true
end

function Bridge.SetJob(src, name, grade)
    local f = resolve()
    if f == 'esx' then
        local p = safe(esxPlayer, src)
        if p then safe(function() p.setJob(name, grade or 0) end) end
    elseif f == 'qb' then
        local p = safe(qbPlayer, src)
        if p then safe(function() p.Functions.SetJob(name, grade or 0) end) end
    elseif f == 'qbox' then
        safe(function() exports.qbx_core:SetJob(src, name, grade or 0) end)
    end
end

-- Add hunger / thirst (percent points) on frameworks that track them
function Bridge.AddStatus(src, status)
    local f = resolve()
    if f == 'esx' then
        for k, v in pairs(status) do TriggerClientEvent('esx_status:add', src, k, v * 10000) end
    elseif f == 'qb' or f == 'qbox' then
        local p = safe(qbPlayer, src)
        if not p then return end
        local md = p.PlayerData.metadata or {}
        for k, v in pairs(status) do
            if k == 'hunger' or k == 'thirst' or k == 'stress' then
                local val = math.max(0, math.min(100, (md[k] or 0) + v))
                if f == 'qbox' then safe(function() exports.qbx_core:SetMetadata(src, k, val) end)
                else safe(function() p.Functions.SetMetaData(k, val) end) end
            end
        end
        local p2 = safe(qbPlayer, src)
        local m2 = p2 and p2.PlayerData.metadata or {}
        TriggerClientEvent('hud:client:UpdateNeeds', src, m2.hunger or 100, m2.thirst or 100)
    end
end

function Bridge.Notify(src, msg, kind)
    TriggerClientEvent(RES .. ':bridge:notify', src, msg, kind or 'inform')
end
