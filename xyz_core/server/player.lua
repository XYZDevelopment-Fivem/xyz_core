if not Runtime.Ready then return end

local Profiles, Unloaded = {}, {}

local function Same(A, B)
    return A == B or (A and B and A.name == B.name and A.grade == B.grade)
end

local function Clear(Source, Dropped)
    if not Source then return end
    Unloaded[Source] = not Dropped or nil
    if not Profiles[Source] then return end
    Profiles[Source] = nil
    TriggerEvent('xyz:s:playerUnloaded', Source)
    if not Dropped then TriggerClientEvent('xyz:c:profile', Source, false) end
end

local function Refresh(Source, Force)
    Source = tonumber(Source)
    if not Source or Source <= 0 or Unloaded[Source] then return end
    local Ok, Data = pcall(Runtime.Profile, Source)
    if not Ok then
        XYZ.Warn('Failed to read player data. Check the framework bridge.')
        Data = nil
    end
    local Old = Profiles[Source]
    if not Data then
        if Old then
            Clear(Source, false)
            Unloaded[Source] = nil
        end
        return
    end
    local Changed = not Old or not Same(Old.job, Data.job) or not Same(Old.job2, Data.job2) or not Same(Old.gang, Data.gang)
    if Changed or Force then
        Profiles[Source] = Data
        TriggerClientEvent('xyz:c:profile', Source, Data)
        if Changed then TriggerEvent(Old and 'xyz:s:gangUpdated' or 'xyz:s:playerLoaded', Source) end
    end
    return Data
end

function XYZ.GetPlayer(Source)
    Source = tonumber(Source)
    if not Source or Source <= 0 or Source % 1 ~= 0 then return end
    local Data = Profiles[Source] or Refresh(Source)
    if not Data then return end
    local Copy = { source = Source }
    for _, Key in ipairs({ 'job', 'job2', 'gang' }) do
        local Value = Data[Key]
        if Value then Copy[Key] = { name = Value.name, grade = Value.grade } end
    end
    return Copy
end

function XYZ.RefreshPlayer(Source)
    Source = tonumber(Source)
    if Source then
        Unloaded[Source] = nil
        Refresh(Source, true)
    end
end

exports('GetPlayer', XYZ.GetPlayer)
exports('RefreshPlayer', XYZ.RefreshPlayer)

local function Loaded(Id)
    if type(Id) == 'table' then Id = Id.PlayerData and Id.PlayerData.source end
    XYZ.RefreshPlayer(Id)
end

local function Changed(Id)
    Id = tonumber(Id)
    if Id then SetTimeout(0, function() Refresh(Id) end) end
end

if XYZ.GetSystem('Framework') == 'esx' then
    AddEventHandler('esx:playerLoaded', Loaded)
    AddEventHandler('esx:setJob', Changed)
    AddEventHandler('esx:setJob2', Changed)
    AddEventHandler('esx:playerLogout', function(Id) Clear(tonumber(Id), false) end)
elseif XYZ.GetSystem('Framework') == 'qbcore' or XYZ.GetSystem('Framework') == 'qbox' then
    AddEventHandler('QBCore:Server:PlayerLoaded', Loaded)
    AddEventHandler('QBCore:Server:OnJobUpdate', Changed)
    AddEventHandler('QBCore:Server:OnGangUpdate', Changed)
    AddEventHandler('QBCore:Server:OnPlayerUnload', function(Id) Clear(tonumber(Id), false) end)
end

AddEventHandler('playerDropped', function() Clear(tonumber(source), true) end)

CreateThread(function()
    while Runtime.Ready do
        local Players = GetPlayers()
        local Delay = math.max(1, math.floor(Config.SyncSeconds * 1000 / math.max(1, #Players)))
        for _, Id in ipairs(Players) do
            Refresh(Id)
            Wait(Delay)
        end
        if #Players == 0 then Wait(1500) end
    end
end)
