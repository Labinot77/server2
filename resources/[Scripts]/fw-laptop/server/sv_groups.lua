-- Laptop groups: separate from the phone/job groups in fw-jobmanager.
-- The leader invites by CID; the invite arrives as a phone notification (works without the laptop open).
local Groups = {}       -- [Id] = { Id, Members = { { Cid, Name } } }, Members[1] is the leader
local PlayerGroup = {}  -- [Cid] = GroupId
local Invites = {}      -- [Cid] = GroupId
local SourceCid = {}    -- [Source] = Cid, the core may drop the player before playerDropped reaches us
local NextId = 1

local function Fail(Msg) return { Success = false, Msg = Msg } end

local function GetCidGroup(Cid)
    return PlayerGroup[Cid] and Groups[PlayerGroup[Cid]]
end

local function Sync(Group, ...)
    for _, Cid in ipairs({ ... }) do
        local Player = FW.Functions.GetPlayerByCitizenId(Cid)
        if Player then TriggerClientEvent("fw-laptop:Client:Groups:SetState", Player.PlayerData.source, false) end
    end

    if not Group then return end
    for _, Member in ipairs(Group.Members) do
        local Player = FW.Functions.GetPlayerByCitizenId(Member.Cid)
        if Player then TriggerClientEvent("fw-laptop:Client:Groups:SetState", Player.PlayerData.source, Group) end
    end
end

local function RemoveMember(Group, Cid)
    for Index, Member in ipairs(Group.Members) do
        if Member.Cid == Cid then table.remove(Group.Members, Index) break end
    end
    PlayerGroup[Cid] = nil
    TriggerEvent("fw-laptop:Server:Groups:Left", Group.Id, Cid) -- laptop jobs (fw-boosting) drop the member

    if #Group.Members == 0 then Groups[Group.Id] = nil return Sync(nil, Cid) end
    Sync(Group, Cid) -- leader left -> next member leads
end

local function GroupCallback(Name, Handler)
    FW.Functions.CreateCallback("fw-laptop:Server:Groups:" .. Name, function(Source, Cb, Data)
        local Player = FW.Functions.GetPlayer(Source)
        if not Player then return Cb(Fail("Invalid player.")) end

        local Cid = Player.PlayerData.citizenid
        local Group = GetCidGroup(Cid)
        SourceCid[Source] = Cid
        Cb(Handler(Player, Cid, Group, Group and Group.Members[1].Cid == Cid, Data or {}) or { Success = true })
    end)
end

GroupCallback("Get", function(Player, Cid, Group)
    return { Success = true, Group = Group or false }
end)

GroupCallback("Create", function(Player, Cid, Group)
    if Group then return Fail("You're already in a group.") end

    local CharInfo = Player.PlayerData.charinfo
    Group = { Id = NextId, MaxSize = Config.GroupSize, Members = { { Cid = Cid, Name = CharInfo.firstname .. ' ' .. CharInfo.lastname } } }
    Groups[NextId], PlayerGroup[Cid], NextId = Group, NextId, NextId + 1
    Sync(Group)
end)

GroupCallback("Invite", function(Player, Cid, Group, IsLeader, Data)
    if not IsLeader then return Fail("Only the group leader can invite.") end
    if #Group.Members >= Config.GroupSize then return Fail("Your group is full.") end

    local Target = FW.Functions.GetPlayerByCitizenId(tostring(Data.Cid or ''))
    if not Target then return Fail("Nobody with that CID is in the city.") end

    local TargetCid = Target.PlayerData.citizenid
    if TargetCid == Cid then return Fail("You can't invite yourself.") end
    if PlayerGroup[TargetCid] then return Fail("That person is already in a group.") end

    Invites[TargetCid] = Group.Id
    TriggerClientEvent('fw-phone:Client:Notification', Target.PlayerData.source, "laptop-group-invite", "fas fa-users", { "white", "rgb(73, 108, 223)" }, "Group Invite", Group.Members[1].Name .. " invited you to their group.", false, true, "fw-laptop:Server:Groups:AcceptInvite", "fw-laptop:Server:Groups:DeclineInvite", { HideOnAction = true })
    return { Success = true, Msg = "Invite sent." }
end)

GroupCallback("Kick", function(Player, Cid, Group, IsLeader, Data)
    if not IsLeader then return Fail("Only the group leader can kick.") end
    if not Data.Cid or Data.Cid == Cid then return Fail("Invalid member.") end
    RemoveMember(Group, Data.Cid)
end)

GroupCallback("Leave", function(Player, Cid, Group)
    if not Group then return Fail("You're not in a group.") end
    RemoveMember(Group, Cid)
end)

GroupCallback("Disband", function(Player, Cid, Group, IsLeader)
    if not IsLeader then return Fail("Only the group leader can disband.") end

    local Cids = {}
    for _, Member in ipairs(Group.Members) do
        Cids[#Cids + 1], PlayerGroup[Member.Cid] = Member.Cid, nil
    end
    Groups[Group.Id] = nil
    Sync(nil, table.unpack(Cids))
    for _, Cid in ipairs(Cids) do TriggerEvent("fw-laptop:Server:Groups:Left", Group.Id, Cid) end
end)

RegisterNetEvent("fw-laptop:Server:Groups:AcceptInvite", function()
    local Player = FW.Functions.GetPlayer(source)
    if not Player then return end

    local Cid = Player.PlayerData.citizenid
    local Group = Groups[Invites[Cid]]
    SourceCid[source] = Cid
    Invites[Cid] = nil

    if not Group then return Player.Functions.Notify("That group doesn't exist anymore.", "error") end
    if PlayerGroup[Cid] then return Player.Functions.Notify("You're already in a group.", "error") end
    if #Group.Members >= Config.GroupSize then return Player.Functions.Notify("That group is full.", "error") end

    local CharInfo = Player.PlayerData.charinfo
    Group.Members[#Group.Members + 1] = { Cid = Cid, Name = CharInfo.firstname .. ' ' .. CharInfo.lastname }
    PlayerGroup[Cid] = Group.Id
    Sync(Group)
end)

RegisterNetEvent("fw-laptop:Server:Groups:DeclineInvite", function()
    local Player = FW.Functions.GetPlayer(source)
    if Player then Invites[Player.PlayerData.citizenid] = nil end
end)

AddEventHandler("playerDropped", function()
    local Cid = SourceCid[source]
    SourceCid[source] = nil
    local Group = Cid and GetCidGroup(Cid)
    if Group then RemoveMember(Group, Cid) end
end)

-- For laptop jobs: the group of a player, and the server ids of everyone online in it.
exports("GetGroup", function(Source)
    local Player = FW.Functions.GetPlayer(Source)
    return Player and GetCidGroup(Player.PlayerData.citizenid) or false
end)

exports("GetGroupMembers", function(Source)
    local Player = FW.Functions.GetPlayer(Source)
    local Group = Player and GetCidGroup(Player.PlayerData.citizenid)
    local Members = {}
    for _, Member in ipairs(Group and Group.Members or {}) do
        local Target = FW.Functions.GetPlayerByCitizenId(Member.Cid)
        if Target then Members[#Members + 1] = Target.PlayerData.source end
    end
    return Members
end)
