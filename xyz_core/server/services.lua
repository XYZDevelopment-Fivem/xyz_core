if not Runtime.Ready then return end

local Windows = {}
local Inventory = XYZ.GetSystem('Inventory')
local Framework = XYZ.GetSystem('Framework')

function XYZ.Allow(Source, Key, Limit, Period)
    if type(Source) ~= 'number' or not GetPlayerName(Source) then return false end
    local Now = GetGameTimer()
    Windows[Source] = Windows[Source] or {}
    local Entry = Windows[Source][Key]
    if not Entry or Now < Entry.Start or Now - Entry.Start >= Period then
        Entry = { Start = Now, Count = 0 }
        Windows[Source][Key] = Entry
    end
    if Entry.Count >= Limit then return false end
    Entry.Count = Entry.Count + 1
    return true
end

AddEventHandler('playerDropped', function() Windows[tonumber(source)] = nil end)

function Runtime.HasWebhook()
    return Private.Webhook:match('^https://discord%.com/api/webhooks/%d+/[%w_.%-]+$') ~= nil
end

function XYZ.Audit(Source, Reason, Confirmed)
    if not XYZ.Allow(Source, 'audit', 2, 30000) then return end
    local Line = ('Source %d | %s'):format(Source, tostring(Reason):sub(1, 200))
    XYZ.Warn(Line)
    if Config.Logs and Runtime.HasWebhook() then
        PerformHttpRequest(Private.Webhook, function(Status)
            if Status ~= 204 and Status ~= 200 then XYZ.Warn('Audit webhook unavailable') end
        end, 'POST', json.encode({ content = Line, allowed_mentions = { parse = {} } }),
            { ['Content-Type'] = 'application/json' }, { followLocation = false })
    end
    if Confirmed == true and Config.DropOnConfirmedAbuse then DropPlayer(Source, 'Invalid server request') end
end

function XYZ.IsNear(Source, Position, Radius, Bucket)
    if type(Source) ~= 'number' or type(Position) ~= 'vector3' or type(Radius) ~= 'number' or Radius < 0 then return false end
    if Bucket and GetPlayerRoutingBucket(Source) ~= Bucket then return false end
    local Ped = GetPlayerPed(Source)
    return Ped ~= 0 and DoesEntityExist(Ped) and #(GetEntityCoords(Ped) - Position) <= Radius
end

local function Valid(Source, Key, Amount)
    return type(Source) == 'number' and type(Key) == 'string' and #Key > 0 and #Key <= 100
        and type(Amount) == 'number' and Amount > 0 and Amount <= 2147483647
        and Amount % 1 == 0 and XYZ.GetPlayer(Source) ~= nil
end

function XYZ.HasItem(Source, Item, Amount)
    Amount = Amount or 1
    if not Valid(Source, Item, Amount) then return false end
    if Inventory == 'esx' then
        local Player = Runtime.NativePlayer(Source)
        local Slot = Player and Player.getInventoryItem(Item)
        return Slot ~= nil and Slot.count >= Amount
    end
    if GetResourceState(Inventory) ~= 'started' then return false end
    if Inventory == 'ox_inventory' then return exports.ox_inventory:GetItemCount(Source, Item) >= Amount end
    if Inventory == 'qs-inventory' then return (exports[Inventory]:GetItemTotalAmount(Source, Item) or 0) >= Amount end
    if Inventory == 'qb-inventory' or Inventory == 'codem-inventory' then
        return exports[Inventory]:HasItem(Source, Item, Amount) == true
    end
    return false
end

local function MoveItem(Source, Item, Amount, Add)
    if not Valid(Source, Item, Amount) or Inventory == 'none' then return false end
    if not Add and not XYZ.HasItem(Source, Item, Amount) then return false end
    if Inventory == 'esx' then
        local Player = Runtime.NativePlayer(Source)
        if not Player or (Add and not Player.canCarryItem(Item, Amount)) then return false end
        local Before = Player.getInventoryItem(Item).count
        if Add then Player.addInventoryItem(Item, Amount) else Player.removeInventoryItem(Item, Amount) end
        return Player.getInventoryItem(Item).count == Before + (Add and Amount or -Amount)
    end
    if GetResourceState(Inventory) ~= 'started' then return false end
    if Add and (Inventory == 'ox_inventory' or Inventory == 'qs-inventory') then
        if not exports[Inventory]:CanCarryItem(Source, Item, Amount) then return false end
    end
    local Result
    if Add then Result = exports[Inventory]:AddItem(Source, Item, Amount)
    else Result = exports[Inventory]:RemoveItem(Source, Item, Amount) end
    if Result == nil then return nil, 'unconfirmed' end
    return Result == true
end

function XYZ.AddItem(Source, Item, Amount) return MoveItem(Source, Item, Amount, true) end
function XYZ.RemoveItem(Source, Item, Amount) return MoveItem(Source, Item, Amount, false) end

local function MoveMoney(Source, Account, Amount, Add)
    if Account ~= 'bank' and Account ~= 'cash' then return false end
    if not Valid(Source, Account, Amount) then return false end
    local Player = Runtime.NativePlayer(Source)
    if not Player then return false end
    if Framework == 'esx' then
        if Account == 'cash' then Account = 'money' end
        local Balance = Player.getAccount(Account)
        if not Balance or (not Add and Balance.money < Amount) then return false end
        local Before = Balance.money
        if Add then Player.addAccountMoney(Account, Amount, 'xyz_core')
        else Player.removeAccountMoney(Account, Amount, 'xyz_core') end
        return Player.getAccount(Account).money == Before + (Add and Amount or -Amount)
    end
    if not Add and (Player.PlayerData.money[Account] or 0) < Amount then return false end
    if Framework == 'qbox' then
        if Add then return exports.qbx_core:AddMoney(Source, Account, Amount, 'xyz_core') end
        return exports.qbx_core:RemoveMoney(Source, Account, Amount, 'xyz_core')
    end
    if Add then return Player.Functions.AddMoney(Account, Amount, 'xyz_core') end
    return Player.Functions.RemoveMoney(Account, Amount, 'xyz_core')
end

function XYZ.AddMoney(Source, Account, Amount) return MoveMoney(Source, Account, Amount, true) end
function XYZ.RemoveMoney(Source, Account, Amount) return MoveMoney(Source, Account, Amount, false) end

function XYZ.Notify(Source, Text, Kind)
    if type(Source) == 'number' and Source > 0 and GetPlayerName(Source) then
        TriggerClientEvent('xyz:c:notify', Source, Text, Kind)
    end
end

RegisterNetEvent('xyz:s:sync', function()
    local Id = tonumber(source)
    if not XYZ.Allow(Id, 'sync', 3, 5000) then return end
    TriggerClientEvent('xyz:c:profile', Id, XYZ.GetPlayer(Id) or false)
end)
