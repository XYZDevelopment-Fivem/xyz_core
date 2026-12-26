if not Runtime.Ready then return end

local Latest, Checked = {}, {}
local function IsXYZ(Name)
    return type(Name) == 'string' and Name:match('^xyz_[%w_%-]+$') ~= nil
end

local function Version(Name)
    return GetResourceMetadata(Name, 'version', 0) or 'unknown'
end

local function Check(Name)
    if Config.CheckUpdates == false or Checked[Name] or not IsXYZ(Name) then return end
    Checked[Name] = true
    Latest[Name] = 'pending'
    local url = 'https://raw.githubusercontent.com/XYZDevelopment-Fivem/xyz_core_versions/main/version.json'
    SetTimeout(12000, function()
        if Latest[Name] == 'pending' then Latest[Name] = 'unavailable' end
    end)
    PerformHttpRequest(Url, function(Status, Body)
        local Remote = Status == 200 and type(Body) == 'string' and #Body <= 40 and Body:match('^%s*(%d+%.%d+%.%d+)%s*$')
        Latest[Name] = Remote or 'unavailable'
        if Remote and GetResourceState(Name) == 'started' and Runtime.Compare(Remote, Version(Name)) == 1 then
            XYZ.Warn(('%s %s available'):format(Name, Remote))
        end
    end, 'GET', '', {}, { followLocation = false })
end

local function Resources()
    local Rows = {}
    for Index = 0, GetNumResources() - 1 do
        local Name = GetResourceByFindIndex(Index)
        if IsXYZ(Name) then
            local Minimum = GetResourceMetadata(Name, 'xyz_min_core', 0)
            Rows[#Rows + 1] = {
                name = Name, version = Version(Name), state = GetResourceState(Name),
                latest = Config.CheckUpdates == false and 'disabled' or Latest[Name] or 'unchecked', required = Minimum,
                compatible = not Minimum or XYZ.IsCompatible(Minimum)
            }
        end
    end
    table.sort(Rows, function(A, B) return A.name < B.name end)
    return Rows
end

local function Systems()
    local Rows = {}
    for _, Key in ipairs({ 'Framework', 'Inventory', 'Target', 'Notify', 'Progress', 'TextUI', 'Database' }) do
        local Provider = Key == 'Database' and 'oxmysql' or XYZ.GetSystem(Key)
        local Resource = Provider
        if Provider == 'none' then
            Resource = nil
        elseif Key == 'Framework' or Provider == 'framework' or Provider == 'esx' then
            Resource = Runtime.FrameworkResource
        end
        Rows[#Rows + 1] = {
            name = Key, provider = Provider, resource = Resource,
            state = Provider == 'none' and 'disabled' or Resource and GetResourceState(Resource) or 'local',
            version = Provider == 'none' and 'disabled' or Resource and Version(Resource) or Runtime.Version,
            mode = Key == 'Database' and 'required' or Config[Key]
        }
    end
    return Rows
end

local function Snapshot()
    local Console = type(Config.Console) == 'table' and Config.Console or {}
    return {
        resources = Resources(), systems = Systems(),
        players = #GetPlayers(), maxPlayers = GetConvarInt('sv_maxclients', 48),
        version = Runtime.Version, debug = Config.Debug,
        defaults = {
            tab = Console.OpenOn, interval = Console.RefreshSeconds,
            scale = Console.Scale, dim = Console.Dim, stopped = Console.ShowStopped
        }
    }
end

local function Open(Id, Token)
    if not XYZ.Allow(Id, 'console', 4, 5000) then return end
    if not XYZ.IsAdmin(Id) then
        XYZ.Audit(Id, 'Console access denied')
        TriggerClientEvent('xyz:c:denied', Id)
        return
    end
    TriggerClientEvent('xyz:c:console', Id, Snapshot(), Token)
end

local function Line(Format, ...)
    local Text = Format:format(...):gsub('%c', ' '):gsub('%^', '')
    print('^4[XYZ]^7 ' .. Text)
end

local function Switch(Value)
    return Value and 'on' or 'off'
end

local function Status(Data)
    local Running, Incompatible = 0, 0
    for _, Row in ipairs(Data.resources) do
        if Row.state == 'started' then Running = Running + 1 end
        if not Row.compatible then Incompatible = Incompatible + 1 end
    end
    local Webhook = Config.Logs and (Runtime.HasWebhook() and 'configured' or 'invalid or missing') or 'off'
    Line('XYZ Development | xyz_core v%s | %s | %d/%d players', Data.version, XYZ.GetSystem('Framework'), Data.players, Data.maxPlayers)
    Line('Resources %d/%d running | %d incompatible | Role sync %gs', Running, #Data.resources, Incompatible, Config.SyncSeconds)
    Line('Debug %s | Update checks %s | Audit webhook %s', Switch(Data.debug), Switch(Config.CheckUpdates ~= false), Webhook)
end

local function ListSystems(Rows)
    Line('%-10s %-18s %-11s | %-8s | %s', 'System', 'Resource', 'State', 'Mode', 'Version')
    for _, Row in ipairs(Rows) do
        if Row.resource then
            Line('%-10s %-18s %-11s | %-8s | %s', Row.name, Row.resource, Row.state, Row.mode, Row.version)
        else
            Line('%-10s %-18s %-11s | %s', Row.name, Row.provider, Row.state, Row.mode)
        end
    end
end

local function ListResources(Rows)
    for _, Row in ipairs(Rows) do
        local CheckCore = ''
        if Row.required then
            CheckCore = (' | core %s required (%s)'):format(Row.required, Row.compatible and 'compatible' or 'incompatible')
        end
        Line('%s %s | %s%s | latest %s', Row.name, Row.version, Row.state, CheckCore, Row.latest)
    end
end

local function Report(Section)
    if Section == 'systems' then return ListSystems(Systems()) end
    if Section == 'resources' then return ListResources(Resources()) end
    if Section == 'status' or Section == '' then
        local Data = Snapshot()
        Status(Data)
        if Section == 'status' then return end
        ListSystems(Data.systems)
        ListResources(Data.resources)
        Line('Run xyz help for commands.')
        return
    end
    Line('xyz            Full report')
    Line('xyz status     Core version, player count, sync and logging')
    Line('xyz systems    Providers, states, selection modes and versions')
    Line('xyz resources  XYZ versions, states and compatibility')
end

RegisterCommand('xyz', function(Id, Args)
    if Id == 0 then
        Report(Args and Args[1] and Args[1]:lower() or '')
    else
        Open(Id)
    end
end, false)

RegisterNetEvent('xyz:s:console', function(Token)
    if type(Token) ~= 'number' or Token < 1 or Token % 1 ~= 0 then return end
    Open(tonumber(source), Token)
end)

AddEventHandler('onResourceStarting', function(Name)
    if not IsXYZ(Name) or Name == Runtime.Name then return end
    local Minimum = GetResourceMetadata(Name, 'xyz_min_core', 0)
    if Minimum and not XYZ.IsCompatible(Minimum) then
        CancelEvent()
        XYZ.Error(('%s requires compatible xyz_core %s'):format(Name, Minimum))
    end
end)

local Booted = false
local Watched = { ox_lib = true, oxmysql = true }
for _, Row in ipairs(Systems()) do
    if Row.resource then Watched[Row.resource] = true end
end

AddEventHandler('onResourceStart', function(Name)
    if IsXYZ(Name) then Check(Name) end
    if Booted and (IsXYZ(Name) or Watched[Name]) then
        Line('Started %s | %s', Name, Version(Name))
    end
end)

AddEventHandler('onResourceStop', function(Name)
    if Booted and Name ~= Runtime.Name and (IsXYZ(Name) or Watched[Name]) then
        Line('Stopped %s', Name)
    end
end)

CreateThread(function()
    Wait(1200)
    if not Runtime.Ready then return end
    for _, Row in ipairs(Resources()) do
        if Row.state == 'started' then Check(Row.name) end
    end
    Booted = true
    if Config.StartupReport ~= false then Report('') end
    if XYZ.GetSystem('Framework') == 'standalone' and Config.Framework == 'auto' then
        XYZ.Warn('No framework detected. Check the start order if you use a framework.')
    end
    if Config.Logs and not Runtime.HasWebhook() then
        XYZ.Warn('Audit forwarding is enabled. Check the server-only xyz_log_webhook setting.')
    end
end)
