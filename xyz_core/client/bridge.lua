if not Runtime.Ready then return end

local Profile
local Framework = XYZ.GetSystem('Framework')
local ESX = Framework == 'esx' and exports.es_extended:getSharedObject()

function XYZ.GetPlayer()
    return Profile
end

RegisterNetEvent('xyz:c:profile', function(Data)
    if source ~= 65535 then return end
    local Previous = Profile
    Profile = Data or nil
    if not Profile then
        TriggerEvent('xyz:c:playerUnloaded')
    else
        TriggerEvent(Previous and 'xyz:c:gangUpdated' or 'xyz:c:playerLoaded', Profile)
    end
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(300) end
    TriggerServerEvent('xyz:s:sync')
end)

function XYZ.Notify(Text, Kind)
    Kind = Kind or 'inform'
    if XYZ.GetSystem('Notify') == 'framework' then
        if ESX then return ESX.ShowNotification(Text) end
        if Framework == 'qbox' then return exports.qbx_core:Notify(Text, Kind) end
        if Framework == 'qbcore' then return exports['qb-core']:GetCoreObject().Functions.Notify(Text, Kind == 'inform' and 'primary' or Kind) end
    end
    lib.notify({ description = Text, type = Kind })
end

RegisterNetEvent('xyz:c:notify', function(Text, Kind)
    if source == 65535 then XYZ.Notify(Text, Kind) end
end)

function XYZ.TextUI(Text)
    if XYZ.GetSystem('TextUI') == 'framework' then
        if Text then ESX.TextUI(Text) else ESX.HideUI() end
    elseif Text then lib.showTextUI(Text)
    else lib.hideTextUI() end
end

function XYZ.Progress(Label, Duration)
    if XYZ.GetSystem('Progress') == 'ox_lib' then
        return lib.progressBar({ duration = Duration, label = Label, canCancel = true })
    end
    local Done = promise.new()
    exports.progressbar:Progress({ name = 'xyz_action', label = Label, duration = Duration, canCancel = true },
        function(Cancelled) Done:resolve(not Cancelled) end)
    return Citizen.Await(Done)
end

function XYZ.AddTarget(Entity, Id, Label, Icon, Action, Distance)
    local Target = XYZ.GetSystem('Target')
    if Target == 'ox_target' then
        exports.ox_target:addLocalEntity(Entity, {
            { name = Id, label = Label, icon = Icon, distance = Distance or 2.0, onSelect = Action }
        })
    elseif Target == 'qb-target' then
        exports['qb-target']:AddTargetEntity(Entity, {
            options = { { label = Label, icon = Icon, action = Action } }, distance = Distance or 2.0
        })
    else return false end
    return true
end

function XYZ.RemoveTarget(Entity, Id, Label)
    if XYZ.GetSystem('Target') == 'ox_target' then exports.ox_target:removeLocalEntity(Entity, Id)
    elseif XYZ.GetSystem('Target') == 'qb-target' then exports['qb-target']:RemoveTargetEntity(Entity, Label) end
end

local Animation
function XYZ.PlayAnim(Dict, Clip, Duration, Flag)
    lib.requestAnimDict(Dict)
    TaskPlayAnim(cache.ped, Dict, Clip, 4.0, -4.0, Duration or -1, Flag or 0, 0.0, false, false, false)
    Animation = { Ped = cache.ped, Dict = Dict, Clip = Clip }
    RemoveAnimDict(Dict)
end

local Objects = {}
function XYZ.CreateProp(Model, Position)
    local Hash = type(Model) == 'string' and joaat(Model) or Model
    lib.requestModel(Hash)
    local Entity = CreateObjectNoOffset(Hash, Position.x, Position.y, Position.z, false, false, false)
    SetModelAsNoLongerNeeded(Hash)
    if Entity ~= 0 then Objects[Entity] = Hash end
    return Entity
end

function XYZ.DeleteProp(Entity)
    if Objects[Entity] and DoesEntityExist(Entity) and GetEntityModel(Entity) == Objects[Entity] then DeleteEntity(Entity) end
    Objects[Entity] = nil
end

AddEventHandler('onClientResourceStop', function(Name)
    if Name == Runtime.Name then
        if Animation and DoesEntityExist(Animation.Ped) and IsEntityPlayingAnim(Animation.Ped, Animation.Dict, Animation.Clip, 3) then
            StopAnimTask(Animation.Ped, Animation.Dict, Animation.Clip, 2.0)
        end
        for Entity in pairs(Objects) do XYZ.DeleteProp(Entity) end
    end
end)
