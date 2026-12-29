local dealer = Config.Dealership
local isOpen = false
local testVeh, testing = nil, false

CreateThread(function()
    local b = AddBlipForCoord(dealer.coords.x, dealer.coords.y, dealer.coords.z)
    SetBlipSprite(b, dealer.blip.sprite)
    SetBlipColour(b, dealer.blip.color)
    SetBlipScale(b, dealer.blip.scale)
    SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName((Config.Branding or {}).name or 'Dealership')
    EndTextCommandSetBlipName(b)
end)

local function help(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

CreateThread(function()
    while true do
        local wait = 1000
        if not isOpen and not testing then
            local dist = #(GetEntityCoords(PlayerPedId()) - dealer.coords)
            if dist < 15.0 then
                wait = 0
                DrawMarker(36, dealer.coords.x, dealer.coords.y, dealer.coords.z, 0, 0, 0, 0, 0, 0,
                    1.0, 1.0, 1.0, 50, 150, 255, 150, false, true, 2, false)
                if dist < 2.0 then
                    help('Press ~INPUT_CONTEXT~ to browse vehicles')
                    if IsControlJustReleased(0, 38) then
                        TriggerServerEvent('udealer:requestData')
                    end
                end
            end
        end
        Wait(wait)
    end
end)

local function loadModel(model)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then return nil end
    RequestModel(hash)
    local t = GetGameTimer()
    while not HasModelLoaded(hash) do
        if GetGameTimer() - t > 5000 then return nil end
        Wait(0)
    end
    return hash
end

local function notify(msg)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false, true)
end

local function close()
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNetEvent('udealer:notify', function(msg) notify(msg) end)

RegisterNetEvent('udealer:open', function(payload)
    print('[universal_dealership] opening UI')
    isOpen = true
    SetNuiFocus(true, true)
    payload.action = 'open'
    SendNUIMessage(payload)
end)

RegisterNetEvent('udealer:openAdmin', function()
    TriggerServerEvent('udealer:requestData', true)
end)

RegisterNetEvent('udealer:catalog', function(vehicles)
    SendNUIMessage({ action = 'catalog', vehicles = vehicles })
end)

RegisterNetEvent('udealer:adminDone', function(msg)
    notify(msg)
    SendNUIMessage({ action = 'adminDone', message = msg })
end)

RegisterNetEvent('udealer:result', function(ok, msg)
    notify(msg)
    SendNUIMessage({ action = 'result', ok = ok, message = msg })
    if ok then close() end
end)

RegisterNetEvent('udealer:spawnPurchased', function(model, plate)
    local hash = loadModel(model)
    if not hash then return notify('Could not load vehicle model.') end
    local s = dealer.spawn
    local veh = CreateVehicle(hash, s.x, s.y, s.z, s.w, true, false)
    SetVehicleNumberPlateText(veh, plate)
    SetPedIntoVehicle(PlayerPedId(), veh, -1)
    SetVehicleHasBeenOwnedByPlayer(veh, true)
    SetModelAsNoLongerNeeded(hash)
    -- Hook for key/garage scripts: AddEventHandler('udealer:purchased', function(veh, plate, model) ... end)
    TriggerEvent('udealer:purchased', veh, plate, model)
end)

RegisterNUICallback('close', function(_, cb) close() cb('ok') end)

RegisterNUICallback('buy', function(data, cb)
    TriggerServerEvent('udealer:buy', data.model)
    cb('ok')
end)

-- Admin UI: validate the spawn name exists in the game before sending to server
RegisterNUICallback('adminSave', function(data, cb)
    local hash = joaat(tostring(data.model or ''):lower())
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        cb({ ok = false, message = ('"%s" is not a valid vehicle model.'):format(tostring(data.model)) })
        return
    end
    TriggerServerEvent('udealer:admin:save', data)
    cb({ ok = true })
end)

RegisterNUICallback('adminRemove', function(data, cb)
    TriggerServerEvent('udealer:admin:remove', data.model)
    cb('ok')
end)

-- Fill the form from the vehicle the admin is currently sitting in
RegisterNUICallback('adminCurrentVehicle', function(_, cb)
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh == 0 then return cb({ ok = false }) end
    local name = GetDisplayNameFromVehicleModel(GetEntityModel(veh))
    local label = GetLabelText(name)
    if label == 'NULL' then label = name end
    cb({ ok = true, model = name:lower(), label = label })
end)

RegisterNUICallback('testDrive', function(data, cb)
    cb('ok')
    if testing then return end
    close()
    local hash = loadModel(data.model)
    if not hash then return notify('Could not load vehicle model.') end

    local ped = PlayerPedId()
    local returnCoords = GetEntityCoords(ped)
    local s = Config.TestDrive.spawn
    testing = true
    testVeh = CreateVehicle(hash, s.x, s.y, s.z, s.w, true, false)
    SetVehicleNumberPlateText(testVeh, 'TESTDRV')
    SetPedIntoVehicle(ped, testVeh, -1)
    SetModelAsNoLongerNeeded(hash)

    local endAt = GetGameTimer() + Config.TestDrive.seconds * 1000
    while testing and GetGameTimer() < endAt do
        if not DoesEntityExist(testVeh) or IsEntityDead(ped) then break end
        local left = math.ceil((endAt - GetGameTimer()) / 1000)
        SetTextFont(4) SetTextScale(0.0, 0.5) SetTextColour(255, 255, 255, 220) SetTextOutline()
        BeginTextCommandDisplayText('STRING')
        AddTextComponentSubstringPlayerName(('Test drive: %ds left'):format(left))
        EndTextCommandDisplayText(0.5, 0.92)
        Wait(0)
    end

    testing = false
    if DoesEntityExist(testVeh) then
        TaskLeaveVehicle(ped, testVeh, 16)
        Wait(500)
        DeleteEntity(testVeh)
    end
    testVeh = nil
    SetEntityCoords(ped, returnCoords.x, returnCoords.y, returnCoords.z, false, false, false, false)
    notify('Test drive ended.')
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    if testVeh and DoesEntityExist(testVeh) then DeleteEntity(testVeh) end
end)
