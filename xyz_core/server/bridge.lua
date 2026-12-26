if not Runtime.Ready then return end

local Framework = XYZ.GetSystem('Framework')
local ESX, QB
if Framework == 'esx' then ESX = exports.es_extended:getSharedObject() end
if Framework == 'qbcore' then QB = exports['qb-core']:GetCoreObject() end

function Runtime.NativePlayer(Source)
    if ESX then return ESX.GetPlayerFromId(Source) end
    if QB then return QB.Functions.GetPlayer(Source) end
    if Framework == 'qbox' then return exports.qbx_core:GetPlayer(Source) end
end

local function Role(Value)
    if type(Value) == 'string' then Value = { name = Value } end
    if type(Value) ~= 'table' or type(Value.name) ~= 'string' or Value.name == '' then return end
    local Grade = Value.grade
    if type(Grade) == 'table' then Grade = Grade.level end
    return { name = Value.name, grade = tonumber(Grade) or 0 }
end

local function Standalone(Source)
    for _, Identifier in ipairs(GetPlayerIdentifiers(Source)) do
        if Private.Standalone[Identifier] then return Private.Standalone[Identifier] end
    end
    return {}
end

function Runtime.Profile(Source)
    if not GetPlayerName(Source) then return end
    local Data
    if Framework == 'standalone' then
        Data = Standalone(Source)
    elseif Framework == 'custom' then
        Data = Private.GetCustomPlayer(Source)
    else
        local Player = Runtime.NativePlayer(Source)
        if not Player then return end
        if ESX then
            Data = {
                job = Player.getJob(),
                job2 = Player.getJob2 and Player.getJob2() or Player.job2 or (Player.get and Player.get('job2')),
                gang = Player.gang or (Player.get and Player.get('gang'))
            }
        else
            Data = Player.PlayerData
        end
    end
    if not Data then return end
    return { source = Source, job = Role(Data.job), job2 = Role(Data.job2), gang = Role(Data.gang) }
end

function XYZ.IsAdmin(Source)
    if Source == 0 then return true end
    if type(Source) ~= 'number' or not GetPlayerName(Source) then return false end
    for _, Identifier in ipairs(GetPlayerIdentifiers(Source)) do
        for _, Admin in ipairs(Private.Admins) do
            if Identifier == Admin then return true end
        end
    end
    if ESX then
        local Player = ESX.GetPlayerFromId(Source)
        local Group = Player and Player.getGroup()
        for _, Allowed in ipairs(Config.AdminGroups) do
            if Group == Allowed then return true end
        end
    end
    return false
end

exports('IsAdmin', XYZ.IsAdmin)
