XYZ = {}
Runtime = { Name = GetCurrentResourceName(), Ready = false, Systems = {} }
local Name = Runtime.Name
local Last = {}

local function Log(Level, Message)
    local Now = GetGameTimer()
    local Key = Level .. tostring(Message)
    if Last[Key] and Now - Last[Key] < 10000 and Now >= Last[Key] then return end
    Last[Key] = Now
    print(('%s[%s]^7 %s'):format(Level, Name, Message))
end

function XYZ.Warn(Message) Log('^3', Message) end
function XYZ.Error(Message) Log('^1', Message) end
function XYZ.Debug(Message)
    if Config.Debug then Log('^5', Message) end
end

function XYZ.IsReady()
    return Runtime.Ready
end

function XYZ.GetSystem(Key)
    return Runtime.Systems[Key]
end

local function Parts(Version)
    if type(Version) ~= 'string' then return end
    local Major, Minor, Patch = Version:match('^(%d+)%.(%d+)%.(%d+)$')
    if Major then return { tonumber(Major), tonumber(Minor), tonumber(Patch) } end
end

function Runtime.Compare(A, B)
    local Left, Right = Parts(A), Parts(B)
    if not Left or not Right then return nil end
    for Index = 1, 3 do
        if Left[Index] ~= Right[Index] then
            return Left[Index] > Right[Index] and 1 or -1
        end
    end
    return 0
end

Runtime.Version = GetResourceMetadata(Name, 'version', 0)

function XYZ.IsCompatible(Minimum)
    local Order = Runtime.Compare(Runtime.Version, Minimum)
    return Order ~= nil and Order >= 0 and Parts(Runtime.Version)[1] == Parts(Minimum)[1]
end

local Frameworks = { qbox = 'qbx_core', esx = 'es_extended', qbcore = 'qb-core' }
local function Started(Resource)
    return GetResourceState(Resource) == 'started'
end

function Runtime.Detect()
    assert(Name == 'xyz_core', 'Restore the resource name xyz_core')
    assert(XYZ.IsCompatible('1.0.0'), 'Invalid core version')
    assert(Config.StartupReport == nil or type(Config.StartupReport) == 'boolean', 'Invalid Config.StartupReport')
    assert(type(Config.SyncSeconds) == 'number' and Config.SyncSeconds >= 5 and Config.SyncSeconds <= 300, 'Config.SyncSeconds must be 5..300')
    assert(type(Config.AdminGroups) == 'table', 'Invalid Config.AdminGroups')
    assert(type(Config.GitHub) == 'string' and Config.GitHub:match('^[%w%-]+$'), 'Invalid Config.GitHub')
    assert(type(Config.Branch) == 'string' and Config.Branch:match('^[%w_%-]+$'), 'Invalid Config.Branch')
    for _, Key in ipairs({ 'Debug', 'Logs', 'DropOnConfirmedAbuse' }) do
        assert(type(Config[Key]) == 'boolean', 'Invalid Config.' .. Key)
    end
    local Framework = Config.Framework
    if Framework == 'auto' then
        Framework = 'standalone'
        for _, Key in ipairs({ 'qbox', 'esx', 'qbcore' }) do
            if Started(Frameworks[Key]) then Framework = Key break end
        end
    end
    assert(Framework == 'custom' or Framework == 'standalone' or
        (Frameworks[Framework] and Started(Frameworks[Framework])), 'Config.Framework missing or not started')
    Runtime.Systems.Framework = Framework
    Runtime.FrameworkResource = Frameworks[Framework]

    local function Select(Key, Options, Default)
        local Choice = Config[Key]
        for _, Resource in ipairs(Options) do
            if (Choice == 'auto' or Choice == Resource) and Started(Resource) then
                Runtime.Systems[Key] = Resource
                return
            end
        end
        assert(Choice == 'auto' or Choice == Default or
            (Choice == 'none' and (Key == 'Inventory' or Key == 'Target')), 'Invalid or missing Config.' .. Key)
        Runtime.Systems[Key] = Choice == 'auto' and Default or Choice
    end
    Select('Inventory', { 'ox_inventory', 'qb-inventory', 'qs-inventory', 'codem-inventory' }, Framework == 'esx' and 'esx' or 'none')
    Select('Target', { 'ox_target', 'qb-target' }, 'none')
    Select('Progress', { 'ox_lib', 'progressbar' }, 'ox_lib')
    Select('Notify', { 'ox_lib' }, Frameworks[Framework] and 'framework' or 'ox_lib')
    Select('TextUI', { 'ox_lib' }, Framework == 'esx' and 'framework' or 'ox_lib')
    Runtime.Ready = true
end

function Runtime.Fail(Reason)
    Runtime.Ready = false
    XYZ.Error(Reason)
    if IsDuplicityVersion() then
        SetTimeout(0, function() StopResource(Name) end)
    end
end

local Ok, Err = pcall(Runtime.Detect)
if not Ok then Runtime.Fail(Err) return end

exports('GetCore', function() return XYZ end)
exports('IsCompatible', XYZ.IsCompatible)

AddEventHandler(IsDuplicityVersion() and 'onResourceStop' or 'onClientResourceStop', function(Resource)
    if Resource == 'ox_lib' or Resource == 'oxmysql' or Resource == Runtime.FrameworkResource then
        Runtime.Fail('Dependency stopped: ' .. Resource)
    end
end)

CreateThread(function()
    while Runtime.Ready do
        Wait(60000)
        Last = {}
    end
end)
