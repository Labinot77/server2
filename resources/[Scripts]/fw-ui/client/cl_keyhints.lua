-- Key hint bar, bottom right (web/src/apps/KeyHints). Usable from any script:
-- exports['fw-ui']:ShowKeyHints({ { 'E', 'Place' }, { { 'SHIFT', '+', 'LMB' }, 'Half' }, { { 'PGUP', 'PGDN' }, 'Height' }, { '', 'Info only' } })
-- exports['fw-ui']:HideKeyHints()
-- Icons: SCROLL, BACKSPACE, UP, DOWN, LEFT, RIGHT. Other keys show as text.
-- Safe to call every frame: only sends when the hints change. Every resource has its own hints and the newest one is
-- shown, so hiding yours brings back the one below. Hints of a stopped resource are removed.
local Stack, Shown = {}, nil -- Stack = { { Resource, Hints, Encoded } }

local function Send(Force)
    local Top = Stack[#Stack]
    local Encoded = Top and Top.Encoded
    if Encoded == Shown and not Force then return end
    Shown = Encoded
    SendUIMessage("KeyHints", Top and "Show" or "Hide", Top and Top.Hints)
end

local function Remove(Resource)
    for i = #Stack, 1, -1 do
        if Stack[i].Resource == Resource then return table.remove(Stack, i) end
    end
end

exports("ShowKeyHints", function(Hints)
    local Resource, Encoded = GetInvokingResource() or GetCurrentResourceName(), json.encode(Hints)
    local Top = Stack[#Stack]
    if Top and Top.Resource == Resource and Top.Encoded == Encoded then return end
    Remove(Resource)
    Stack[#Stack + 1] = { Resource = Resource, Hints = Hints, Encoded = Encoded }
    Send()
end)

exports("HideKeyHints", function()
    if Remove(GetInvokingResource() or GetCurrentResourceName()) then Send() end
end)

-- The UI (re)loaded: it lost its state.
AddEventHandler("fw-ui:Ready", function() Send(true) end)
AddEventHandler("fw-ui:appRestart", function(App)
    if App == "KeyHints" then Send(true) end
end)

AddEventHandler("onClientResourceStop", function(Resource)
    if Remove(Resource) then Send() end
end)
