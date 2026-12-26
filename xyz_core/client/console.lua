if not Runtime.Ready then return end

local Visible, Pending = false, false
local Request = 0

local function Close()
    if Visible then SetNuiFocus(false, false) end
    Request = Request + 1
    Visible, Pending = false, false
    SendNUIMessage({ action = 'close' })
end

RegisterNetEvent('xyz:c:denied', function()
    if source ~= 65535 then return end
    Close()
    XYZ.Notify('Access denied.', 'error')
end)

RegisterNetEvent('xyz:c:console', function(Data, Token)
    if source ~= 65535 then return end
    if Token and (not Visible or Request ~= Token) then return end
    Visible, Pending = true, false
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = Data })
end)

RegisterNUICallback('refresh', function(_, Reply)
    local Accepted = Visible and not Pending
    if Accepted then
        Pending = true
        Request = Request + 1
        local Token = Request
        TriggerServerEvent('xyz:s:console', Token)
        SetTimeout(4500, function()
            if Request == Token then Pending = false end
        end)
    end
    Reply({ ok = Accepted })
end)

RegisterNUICallback('close', function(_, Reply)
    Close()
    Reply({ ok = true })
end)

AddEventHandler('xyz:c:playerUnloaded', Close)
AddEventHandler('onClientResourceStop', function(Name)
    if Name == Runtime.Name then Close() end
end)
