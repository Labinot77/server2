-- Groups app: front-end for fw-jobmanager groups (the same groups jobs use).
local function GetGroupState(Group)
    local MyJob = exports['fw-jobmanager']:GetMyJob()
    if Group == nil then Group = MyJob.CurrentGroup end

    local Job = MyJob.CurrentJob and FW.SendCallback("fw-jobmanager:Server:GetJobById", MyJob.CurrentJob)
    return { JobId = MyJob.CurrentJob, JobName = Job and Job.JobName or false, Group = Group or false }
end

-- Calls a jobmanager callback as (JobId, BuildArgs(GroupId)...).
local function GroupCallback(Action, Callback, BuildArgs)
    RegisterNUICallback("Groups/" .. Action, function(Data, Cb)
        local MyJob = exports['fw-jobmanager']:GetMyJob()
        if not MyJob.CurrentJob then return Cb({ Success = false, Msg = "Sign in to a job first." }) end

        local GroupId = MyJob.CurrentGroup and MyJob.CurrentGroup.Id
        Cb(FW.SendCallback("fw-jobmanager:Server:" .. Callback, MyJob.CurrentJob, BuildArgs(GroupId, Data)) or { Success = false })
    end)
end

local function WithGroupId(GroupId) return GroupId end

GroupCallback("Create", "CreateGroup", function() end)
GroupCallback("Leave", "LeaveGroup", WithGroupId)
GroupCallback("Disband", "DisbandGroup", WithGroupId)
GroupCallback("Ready", "Ready", WithGroupId)
GroupCallback("Kick", "RemoveFromGroup", function(GroupId, Data) return { GroupId = GroupId, Member = Data.Member } end)
GroupCallback("Invite", "InviteToGroup", function(GroupId, Data) return GroupId, Data.Cid end)

RegisterNUICallback("Groups/Get", function(Data, Cb) Cb(GetGroupState()) end)

AddEventHandler("fw-jobmanager:Client:SetGroupData", function(Group)
    if LaptopVisible then SendUIMessage("Groups/SetState", GetGroupState(Group)) end
end)
