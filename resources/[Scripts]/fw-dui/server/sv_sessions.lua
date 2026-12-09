-- Sessions: which prop is in use by whom. The server is the only one deciding; every client gets the list.
-- Clients that run a page for a session subscribe to it: they get the history (page messages + clicks so far) and
-- then the user's live events. Cursor moves only go to subscribers within Config.CursorSyncDistance (nobody further
-- away can see a cursor), content and clicks go to all of them so every copy of the page stays the same.
-- A session ends on Release, disconnect, or when the user is away from the prop for 10 seconds.

local Sessions = {} -- [Key] = { Key, Type, Coords = { x, y, z }, Owner, Screen, Mirror }
local History = {}  -- [Key] = events so far
local Subs = {}     -- [Key] = { [player] = true }

local function V3(C) return vector3(C.x + 0.0, C.y + 0.0, C.z + 0.0) end
local function Dist(Source, Coords) return #(GetEntityCoords(GetPlayerPed(Source)) - V3(Coords)) end

local function Set(Key, Record)
    Sessions[Key] = Record
    if not Record then History[Key], Subs[Key] = nil, nil end
    TriggerClientEvent('fw-dui:Client:SessionSet', -1, Key, Record)
end

-- Client asks to use the prop of model Type at Coords. Answer: fw-dui:Client:Claimed (Request, Record | false, Reason)
RegisterNetEvent('fw-dui:Server:Claim', function(Request, Type, Coords, Screen, Mirror)
    local Source = source
    local function Answer(Record, Reason) TriggerClientEvent('fw-dui:Client:Claimed', Source, Request, Record, Reason) end
    if type(Type) ~= 'string' or not Config.Models[Type] or type(Coords) ~= 'table' or type(Screen) ~= 'string' then return Answer(false, 'invalid') end
    if Dist(Source, Coords) > 6.0 then return Answer(false, 'too far') end

    local Key = ('%s:%.1f:%.1f:%.1f'):format(Type, Coords.x, Coords.y, Coords.z)
    local Existing = Sessions[Key]
    if Existing then
        if Existing.Owner == Source then return Answer(Existing) end
        return Answer(false, 'busy') -- someone else is using this prop
    end

    local C = V3(Coords)
    local Record = { Key = Key, Type = Type, Coords = { x = C.x, y = C.y, z = C.z }, Owner = Source, Screen = Screen, Mirror = Mirror == true }
    History[Key], Subs[Key] = {}, {}
    Set(Key, Record)
    Answer(Record)
end)

RegisterNetEvent('fw-dui:Server:Release', function(Key)
    local R = Sessions[Key]
    if R and R.Owner == source then Set(Key, nil) end
end)

RegisterNetEvent('fw-dui:Server:Sync', function()
    TriggerClientEvent('fw-dui:Client:SessionSync', source, Sessions)
end)

RegisterNetEvent('fw-dui:Server:Subscribe', function(Key)
    local Source = source
    if not Subs[Key] then return end
    Subs[Key][Source] = true
    if #History[Key] > 0 then TriggerClientEvent('fw-dui:Client:SessionEvents', Source, Key, History[Key]) end
end)

RegisterNetEvent('fw-dui:Server:Unsubscribe', function(Key)
    if Subs[Key] then Subs[Key][source] = nil end
end)

local Kinds = { msg = true, move = true, down = true, up = true, wheel = true }

RegisterNetEvent('fw-dui:Server:SessionEvents', function(Key, Events)
    local Source, R = source, Sessions[Key]
    if not R or R.Owner ~= Source or not R.Mirror or type(Events) ~= 'table' or #Events == 0 or #Events > 60 then return end

    local Log, Far = History[Key], {}
    for _, E in ipairs(Events) do
        if type(E) ~= 'table' or not Kinds[E[1]] then return end
        if E[1] ~= 'move' then
            Far[#Far + 1] = E
            Log[#Log + 1] = E
            if #Log > Config.MaxHistory then table.remove(Log, 2) end -- the first message is the page setup, keep it
        end
    end

    for Player in pairs(Subs[Key]) do
        if GetPlayerPed(Player) == 0 then
            Subs[Key][Player] = nil
        elseif Dist(Player, R.Coords) <= Config.CursorSyncDistance then
            TriggerClientEvent('fw-dui:Client:SessionEvents', Player, Key, Events)
        elseif #Far > 0 then
            TriggerClientEvent('fw-dui:Client:SessionEvents', Player, Key, Far)
        end
    end
end)

AddEventHandler('playerDropped', function()
    local Source = source
    for Key, R in pairs(Sessions) do
        if R.Owner == Source then Set(Key, nil) elseif Subs[Key] then Subs[Key][Source] = nil end
    end
end)

-- Walked away (or crashed without a drop yet): ended after 10 seconds away from the prop.
CreateThread(function()
    local Away = {}
    while true do
        Wait(2000)
        for Key, R in pairs(Sessions) do
            if GetPlayerPed(R.Owner) == 0 or Dist(R.Owner, R.Coords) > Config.LeaveDistance then
                Away[Key] = (Away[Key] or 0) + 2
                if Away[Key] >= 10 then Set(Key, nil) end
            else
                Away[Key] = nil
            end
        end
        for Key in pairs(Away) do
            if not Sessions[Key] then Away[Key] = nil end
        end
    end
end)

exports('GetSessions', function() return Sessions end)
exports('GetPool', function() return Sessions end) -- old name
