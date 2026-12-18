<script>
    import { onMount } from "svelte";
    import AppContainer from "../components/AppContainer.svelte";
    import { PlayerData } from "../../../../stores";
    import { Notify, OnEvent, SendEvent } from "../../../../utils/Utils";

    let State = { JobId: false, JobName: false, Group: false };
    let InviteCid = '';

    const Action = (Event, Data = {}) => SendEvent(`Groups/${Event}`, Data, (Ok, Res) => {
        if (!Ok || !Res) return Notify("Groups", "Something went wrong.");
        if (Res.Msg) Notify("Groups", Res.Msg, Res.Success);
    });

    const Invite = () => {
        if (!InviteCid) return;
        Action("Invite", { Cid: InviteCid.trim() });
        InviteCid = '';
    };

    onMount(() => SendEvent("Groups/Get", {}, (Ok, Res) => Ok && (State = Res)));
    OnEvent("Groups/SetState", Data => State = Data);

    $: Members = State.Group ? State.Group.Members : [];
    $: IsLeader = Members[0]?.Cid == $PlayerData.Cid;
    $: IsFull = State.Group && Members.length >= State.Group.MaxSize;
    $: IsBusy = State.Group?.State == 'Busy';
</script>

<AppContainer class="t-app" AppId="Groups" App="Groups">
    <div class="groups">
        {#if !State.JobId || !State.Group}
            <div class="empty">
                <i class="fas fa-{State.JobId ? 'users' : 'briefcase'}"></i>
                <p class="t-title">{State.JobName || "No active job"}</p>
                <p class="t-muted">
                    {State.JobId ? "You're not in a group yet. Create one and invite people by CID." : "Sign in at a job to start a group, or accept an invite from a group leader."}
                </p>
                {#if State.JobId}<button class="t-btn" on:click={() => Action("Create")}>Create Group</button>{/if}
            </div>
        {:else}
            <div class="head">
                <div>
                    <p class="t-title">{State.JobName}</p>
                    <p class="t-muted">{Members.length}/{State.Group.MaxSize} members</p>
                </div>
                <span class="t-badge" class:idle={!IsBusy}>{IsBusy ? "Looking for work" : "Idle"}</span>
            </div>
            <div class="t-splitter"></div>

            <div class="columns">
                <div class="members t-scroll">
                    {#each Members as Member, Index (Member.Cid)}
                        <div class="member t-card">
                            <div class="avatar">{Member.Name.charAt(0)}</div>
                            <div class="info">
                                <p class="t-text">{Member.Name}</p>
                                <p class="t-muted">{Index == 0 ? "Leader" : "Member"}</p>
                            </div>
                            {#if Index == 0}<i class="fas fa-crown crown"></i>{/if}
                            {#if IsLeader && Index > 0}
                                <button class="t-btn ghost" on:click={() => Action("Kick", { Member: Index + 1 })}>Kick</button>
                            {/if}
                        </div>
                    {/each}
                </div>

                <div class="side">
                    {#if IsLeader}
                        <div class="invite t-card">
                            <p class="t-text">Invite a member</p>
                            <p class="t-muted">Enter the CID of the person you want in your group.</p>
                            <input class="t-input" placeholder="CID" bind:value={InviteCid} on:keyup={e => e.key == 'Enter' && Invite()}/>
                            <button class="t-btn" disabled={!InviteCid || IsFull} on:click={Invite}>{IsFull ? "Group is full" : "Send Invite"}</button>
                        </div>
                        <button class="t-btn ghost" on:click={() => Action("Ready")}>{IsBusy ? "Stop looking for work" : "Ready for work"}</button>
                        <button class="t-btn danger" on:click={() => Action("Disband")}>Disband Group</button>
                    {:else}
                        <p class="t-muted">Only the leader can invite members and take jobs.</p>
                        <button class="t-btn danger" on:click={() => Action("Leave")}>Leave Group</button>
                    {/if}
                </div>
            </div>
        {/if}
    </div>
</AppContainer>

<style>
    .groups { height: calc(100% - 3vh); box-sizing: border-box; padding: 2.5vh 3vh; display: flex; flex-direction: column; }

    .empty { margin: auto; max-width: 40vh; display: flex; flex-direction: column; align-items: center; gap: 1.2vh; text-align: center; }
    .empty > i { font-size: 5vh; margin-bottom: 1vh; background: var(--gradient); -webkit-background-clip: text; -webkit-text-fill-color: transparent; }

    .head { display: flex; align-items: center; justify-content: space-between; }
    .t-badge.idle { background: rgba(255, 255, 255, .16); color: #fff; }

    .columns { flex: 1; min-height: 0; display: flex; gap: 2.5vh; }

    .members { flex: 1; display: flex; flex-direction: column; gap: .93vh; padding-right: .5vh; }

    .member { display: flex; align-items: center; gap: 1.2vh; padding: 1.1vh 1.4vh; }
    .member .info { flex: 1; }

    .avatar {
        width: 3.7vh;
        height: 3.7vh;
        display: flex;
        align-items: center;
        justify-content: center;
        border-radius: 50%;
        font-family: var(--font);
        font-weight: 700;
        font-size: 1.6vh;
        color: rgba(0, 0, 0, .6);
        background: var(--gradient);
    }

    .crown { color: #f5c542; font-size: 1.4vh; }

    .side { width: 32vh; display: flex; flex-direction: column; gap: 1.2vh; }
    .invite { display: flex; flex-direction: column; gap: .93vh; padding: 1.6vh; }
</style>
