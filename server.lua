local Framework = Config.Framework
local QB, ESX

local function started(name) return GetResourceState(name) == 'started' end

if Framework == 'auto' then
    if started('qbx_core') then Framework = 'qbox'
    elseif started('qb-core') then Framework = 'qb'
    elseif started('es_extended') then Framework = 'esx'
    else Framework = 'standalone' end
end

if Framework == 'qb' then QB = exports['qb-core']:GetCoreObject() end
if Framework == 'esx' then ESX = exports['es_extended']:getSharedObject() end

print(('[universal_dealership] framework: %s'):format(Framework))

local function identifier(src)
    return GetPlayerIdentifierByType(src, 'license') or GetPlayerIdentifierByType(src, 'steam') or ('src:' .. src)
end

local function isAdmin(src)
    if IsPlayerAceAllowed(src, Config.AdminAce) or IsPlayerAceAllowed(src, 'command.' .. Config.AdminCommand) then
        return true
    end
    local ids = Config.AdminIdentifiers or {}
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        for _, allowed in ipairs(ids) do
            if id == allowed then return true end
        end
    end
    -- framework admin groups
    local ok, res = pcall(function()
        if Framework == 'qb' then
            return QB.Functions.HasPermission(src, 'admin') or QB.Functions.HasPermission(src, 'god')
        elseif Framework == 'esx' then
            local g = ESX.GetPlayerFromId(src).getGroup()
            return g == 'admin' or g == 'superadmin'
        elseif Framework == 'qbox' then
            return IsPlayerAceAllowed(src, 'group.admin')
        end
    end)
    return ok and res == true
end

-- Catalog (persisted in data/vehicles.json) ----------------------------------

-- Stored in MySQL (via oxmysql) when Config.Database.enabled and oxmysql is running,
-- otherwise in data/vehicles.json.
local DATA_FILE = 'data/vehicles.json'
local DBCfg = Config.Database or { enabled = true, table = 'udealer_vehicles' }
local TABLE = DBCfg.table or 'udealer_vehicles'
local Catalog = {} -- ordered list
local useDB = false

local function saveJson()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(Catalog, { indent = true }), -1)
end

local function dbUpsert(v, originalModel)
    if not useDB then return end
    exports.oxmysql:query_async(
        ('INSERT INTO `%s` (model, label, category, price) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE label = VALUES(label), category = VALUES(category), price = VALUES(price)'):format(TABLE),
        { v.model, v.label, v.category, v.price })
    if originalModel and originalModel ~= v.model then
        exports.oxmysql:query_async(('DELETE FROM `%s` WHERE model = ?'):format(TABLE), { originalModel })
    end
end

local function dbDelete(model)
    if not useDB then return end
    exports.oxmysql:query_async(('DELETE FROM `%s` WHERE model = ?'):format(TABLE), { model })
end

local function loadJson()
    local raw = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local ok, data = pcall(json.decode, raw or '')
    if ok and type(data) == 'table' and #data > 0 then return data end
    local seed = {}
    for _, v in ipairs(Config.Vehicles) do seed[#seed + 1] = v end
    return seed
end

CreateThread(function()
    if DBCfg.enabled and GetResourceState('oxmysql') ~= 'missing' then
        local waited = 0
        while GetResourceState('oxmysql') ~= 'started' and waited < 30000 do Wait(500) waited = waited + 500 end
        local ok, err = pcall(function()
            exports.oxmysql:query_async(([[CREATE TABLE IF NOT EXISTS `%s` (
                id INT AUTO_INCREMENT PRIMARY KEY,
                model VARCHAR(60) NOT NULL UNIQUE,
                label VARCHAR(60) NOT NULL,
                category VARCHAR(32) NOT NULL,
                price INT NOT NULL
            )]]):format(TABLE))
            useDB = true
            local rows = exports.oxmysql:query_async(('SELECT model, label, category, price FROM `%s` ORDER BY id'):format(TABLE))
            if #rows == 0 then
                -- first run: import data/vehicles.json (or the config starter list)
                rows = loadJson()
                for _, v in ipairs(rows) do dbUpsert(v) end
            end
            Catalog = rows
        end)
        if ok then
            print(('[universal_dealership] catalog loaded from MySQL (%d vehicles)'):format(#Catalog))
            return
        end
        useDB = false
        print('[universal_dealership] MySQL unavailable, falling back to data/vehicles.json: ' .. tostring(err))
    end
    Catalog = loadJson()
    saveJson()
    print(('[universal_dealership] catalog loaded from JSON (%d vehicles)'):format(#Catalog))
end)

local function findVehicle(model)
    for i, v in ipairs(Catalog) do
        if v.model == model then return v, i end
    end
end

local function broadcastCatalog()
    TriggerClientEvent('udealer:catalog', -1, Catalog)
end

-- Bridge --------------------------------------------------------------------

local Bridge = {}

function Bridge.getMoney(src)
    if Framework == 'qb' then
        local p = QB.Functions.GetPlayer(src)
        return p and p.PlayerData.money[Config.Account] or 0
    elseif Framework == 'qbox' then
        local p = exports.qbx_core:GetPlayer(src)
        return p and p.PlayerData.money[Config.Account] or 0
    elseif Framework == 'esx' then
        local p = ESX.GetPlayerFromId(src)
        if not p then return 0 end
        return p.getAccount(Config.Account == 'bank' and 'bank' or 'money').money
    end
    local id = identifier(src)
    if GetResourceKvpString('init:' .. id) == nil then
        SetResourceKvp('init:' .. id, '1')
        SetResourceKvpInt('bal:' .. id, Config.StandaloneStartingBalance)
        return Config.StandaloneStartingBalance
    end
    return GetResourceKvpInt('bal:' .. id)
end

function Bridge.removeMoney(src, amount, reason)
    if Bridge.getMoney(src) < amount then return false end
    if Framework == 'qb' then
        return QB.Functions.GetPlayer(src).Functions.RemoveMoney(Config.Account, amount, reason)
    elseif Framework == 'qbox' then
        return exports.qbx_core:GetPlayer(src).Functions.RemoveMoney(Config.Account, amount, reason)
    elseif Framework == 'esx' then
        ESX.GetPlayerFromId(src).removeAccountMoney(Config.Account == 'bank' and 'bank' or 'money', amount, reason)
        return true
    end
    SetResourceKvpInt('bal:' .. identifier(src), Bridge.getMoney(src) - amount)
    return true
end

function Bridge.refund(src, amount)
    if Framework == 'qb' then
        QB.Functions.GetPlayer(src).Functions.AddMoney(Config.Account, amount, 'dealership-refund')
    elseif Framework == 'qbox' then
        exports.qbx_core:GetPlayer(src).Functions.AddMoney(Config.Account, amount, 'dealership-refund')
    elseif Framework == 'esx' then
        ESX.GetPlayerFromId(src).addAccountMoney(Config.Account == 'bank' and 'bank' or 'money', amount)
    else
        SetResourceKvpInt('bal:' .. identifier(src), Bridge.getMoney(src) + amount)
    end
end

local function plateExists(plate)
    if Framework == 'qb' or Framework == 'qbox' then
        return exports.oxmysql:scalar_async('SELECT 1 FROM player_vehicles WHERE plate = ?', { plate }) ~= nil
    elseif Framework == 'esx' then
        return exports.oxmysql:scalar_async('SELECT 1 FROM owned_vehicles WHERE plate = ?', { plate }) ~= nil
    end
    return GetResourceKvpString('plate:' .. plate) ~= nil
end

local function generatePlate()
    local chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
    for _ = 1, 50 do
        local plate = ''
        for _ = 1, 8 do
            local i = math.random(#chars)
            plate = plate .. chars:sub(i, i)
        end
        if not plateExists(plate) then return plate end
    end
end

function Bridge.saveVehicle(src, model, plate)
    local hash = joaat(model)
    if Framework == 'qb' or Framework == 'qbox' then
        local p = Framework == 'qb' and QB.Functions.GetPlayer(src) or exports.qbx_core:GetPlayer(src)
        exports.oxmysql:insert_async(
            'INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { p.PlayerData.license, p.PlayerData.citizenid, model, tostring(hash), '{}', plate, 'pillboxgarage', 0 })
    elseif Framework == 'esx' then
        local p = ESX.GetPlayerFromId(src)
        exports.oxmysql:insert_async('INSERT INTO owned_vehicles (owner, plate, vehicle, stored) VALUES (?, ?, ?, ?)',
            { p.identifier, plate, json.encode({ model = hash, plate = plate }), 0 })
    else
        SetResourceKvp('plate:' .. plate, identifier(src))
        local key = 'owned:' .. identifier(src)
        local list = json.decode(GetResourceKvpString(key) or '[]')
        list[#list + 1] = { model = model, plate = plate }
        SetResourceKvp(key, json.encode(list))
    end
end

-- Shopping ------------------------------------------------------------------

local busy = {}

RegisterNetEvent('udealer:requestData', function(adminMode)
    local src = source
    TriggerClientEvent('udealer:open', src, {
        vehicles = Catalog,
        money = Bridge.getMoney(src),
        label = (Config.Branding or {}).name or 'Dealership',
        branding = Config.Branding or {},
        testDrive = Config.TestDrive.enabled,
        isAdmin = isAdmin(src),
        startInAdmin = adminMode and isAdmin(src) or false,
    })
end)

RegisterNetEvent('udealer:buy', function(model)
    local src = source
    local veh = findVehicle(model) -- never trust client-supplied prices
    if not veh or busy[src] then return end
    busy[src] = true

    if not Bridge.removeMoney(src, veh.price, 'vehicle-purchase') then
        busy[src] = nil
        return TriggerClientEvent('udealer:result', src, false, 'Not enough money.')
    end

    local plate = generatePlate()
    local saved, err = false, nil
    if plate then saved, err = pcall(Bridge.saveVehicle, src, veh.model, plate) end
    if not saved then
        Bridge.refund(src, veh.price)
        busy[src] = nil
        print(('[universal_dealership] purchase failed for %s: %s'):format(src, tostring(err)))
        return TriggerClientEvent('udealer:result', src, false, 'Purchase failed, you were refunded.')
    end

    busy[src] = nil
    TriggerClientEvent('udealer:result', src, true, ('Purchased %s for $%d.'):format(veh.label, veh.price))
    TriggerClientEvent('udealer:spawnPurchased', src, veh.model, plate)
end)

-- Admin: manage vehicles in-game --------------------------------------------

RegisterNetEvent('udealer:admin:save', function(data)
    local src = source
    if not isAdmin(src) or type(data) ~= 'table' then return end

    local model = tostring(data.model or ''):lower():gsub('%s', '')
    local label = tostring(data.label or ''):sub(1, 40)
    local category = tostring(data.category or 'Other'):sub(1, 24)
    local price = math.floor(tonumber(data.price) or -1)
    if model == '' or label == '' or price < 0 then
        return TriggerClientEvent('udealer:result', src, false, 'Invalid vehicle data.')
    end

    local entry, idx = findVehicle(data.originalModel or model)
    if not entry then entry, idx = findVehicle(model) end
    local newEntry = { model = model, label = label, category = category, price = price }
    local originalModel
    if entry then
        -- renaming onto another existing model would create a duplicate
        local other = findVehicle(model)
        if other and other ~= entry then
            return TriggerClientEvent('udealer:result', src, false, 'That model already exists.')
        end
        originalModel = entry.model
        Catalog[idx] = newEntry
    else
        Catalog[#Catalog + 1] = newEntry
    end

    dbUpsert(newEntry, originalModel)
    saveJson()
    broadcastCatalog()
    TriggerClientEvent('udealer:adminDone', src, 'Saved ' .. label)
end)

RegisterNetEvent('udealer:admin:remove', function(model)
    local src = source
    if not isAdmin(src) then return end
    local _, idx = findVehicle(model)
    if not idx then return end
    table.remove(Catalog, idx)
    dbDelete(model)
    saveJson()
    broadcastCatalog()
    TriggerClientEvent('udealer:adminDone', src, 'Removed ' .. tostring(model))
end)

RegisterCommand(Config.AdminCommand, function(src)
    if src == 0 then return print('Run this in-game.') end
    print(('[universal_dealership] /%s used by %s (%s)'):format(Config.AdminCommand, GetPlayerName(src), src))
    if not isAdmin(src) then
        print(('[universal_dealership] %s (%s) tried /%s without the "%s" ace'):format(
            GetPlayerName(src), src, Config.AdminCommand, Config.AdminAce))
        return TriggerClientEvent('udealer:notify', src,
            ('No permission. Server needs: add_ace identifier.%s %s allow'):format(
                GetPlayerIdentifierByType(src, 'license') or 'license:xxxx', Config.AdminAce))
    end
    TriggerClientEvent('udealer:openAdmin', src)
end, false)

-- Console-friendly helpers: exports['universal_dealership']:AddVehicle(...)
exports('AddVehicle', function(model, label, category, price)
    local _, idx = findVehicle(model)
    local entry = { model = model, label = label, category = category or 'Other', price = price }
    if idx then Catalog[idx] = entry else Catalog[#Catalog + 1] = entry end
    dbUpsert(entry)
    saveJson()
    broadcastCatalog()
end)

exports('GetOwnedVehicles', function(src)
    return json.decode(GetResourceKvpString('owned:' .. identifier(src)) or '[]')
end)

AddEventHandler('playerDropped', function() busy[source] = nil end)
