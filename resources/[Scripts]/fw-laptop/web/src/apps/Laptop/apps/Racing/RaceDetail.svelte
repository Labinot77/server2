<script>
    import ActionButton from "../components/ActionButton.svelte";
    import Facts from "../components/Facts.svelte";
    import Field from "../components/Field.svelte";
    import Modal from "../components/Modal.svelte";
    import RaceChat from "./RaceChat.svelte";
    import Results from "./Results.svelte";
    import { PlayerData, RacingGov } from "../../../../stores";
    import { Notify } from "../../../../utils/Utils";
    import { Call, Money } from "../components/AppHelpers";
    import { FormatLabel, Km, Phasings, Preview, SetGPS } from "./_racing";

    export let Race;
    export let IsRacer = false;
    export let Reload;
    export let ShowLeaderboard;

    let Dialog = false; // { Type: "Password" | "End", Race }
    let Password = "", Busy = false, Error = "";

    const OpenDialog = Type => {
        Dialog = { Type, Race };
        Password = Error = "";
    };

    const Run = async (Event, Data = {}) => {
        const Result = await Call(`Racing/${Event}`, Data);
        if (!Result) Notify("Racing", "Something went wrong. Try again.");
        else if (Result.Success === false) Notify("Racing", Result.Msg || "This didn't work.");
        await Reload();
    };

    const JoinWithPassword = async () => {
        Busy = true;
        const Result = await Call("Racing/JoinRace", { Id: Dialog.Race.Id, Password });
        Busy = false;
        if (Result?.Success) Dialog = false;
        // "Ok" = the game refused and already told the player why.
        else Error = Result == "Ok" ? "You can't join right now. The message on your screen says why." : Result?.Msg || "Something went wrong. Try again.";
        await Reload();
    };

    const End = async () => {
        Busy = true;
        await Run("EndRace", { Id: Dialog.Race.Id });
        Busy = Dialog = false;
    };

    const GetRules = ({ Countdown, CheckpointPenalty, Phasing, DNFPosition, DNFCountdown, Reverse, ForceFPP, FreezeStart, AllowNitrous, ShowPosition }) => [
        `${Countdown} s countdown`,
        CheckpointPenalty > 0 ? `${CheckpointPenalty} s penalty per hit` : "No penalties",
        !Phasing || Phasing == "None" ? "No phasing" : `Phasing: ${Phasings.find(([Value]) => Value == Phasing)?.[1] || Phasing}`,
        !$RacingGov && `DNF ${DNFCountdown} s after place ${DNFPosition}`,
        !$RacingGov && (AllowNitrous ? "Nitrous on" : "No nitrous"),
        !$RacingGov && ShowPosition && "Position shown",
        Reverse && "Reversed",
        ForceFPP && "First person only",
        FreezeStart && "Frozen start",
    ].filter(Boolean);

    $: IsHost = Race.Creator == $PlayerData.Cid;
    $: Host = Race.Racers.find(Racer => Racer.Cid == Race.Creator)?.Alias;
    $: Rules = GetRules(Race.Settings);
</script>

<div class="detail">
    <div class="head">
        <div class="name">
            <p class="title">{Race.Name}</p>
            <p class="t-muted">{Race.State}{IsHost || Host ? ` · hosted by ${IsHost ? "you" : Host}` : ""}</p>
        </div>

        {#if Race.State == "Pending"}
            <ActionButton class="ghost" Icon="location-arrow" Title="Set GPS to the start" Action={() => SetGPS(Race.TrackId)}/>
            <ActionButton class="ghost" Icon="eye" Title="Show on your map for 15 seconds" Action={() => Preview(Race.TrackId)}/>
        {/if}
        <ActionButton class="ghost" Icon="trophy" Title="Track leaderboard" Action={() => ShowLeaderboard(Race.TrackId)}/>

        {#if Race.State != "Completed"}
            {#if IsHost}
                <button class="t-btn ghost end" on:click={() => OpenDialog("End")}>End race</button>
                {#if Race.State == "Pending"}<ActionButton Icon="play" Label="Start race" Action={() => Run("StartRace")}/>{/if}
            {:else if IsRacer}
                <ActionButton class="ghost" Label="Leave race" Action={() => Run("LeaveRace", { Id: Race.Id })}/>
            {:else if Race.State == "Pending"}
                {#if Race.Settings.Password}
                    <button class="t-btn" on:click={() => OpenDialog("Password")}><i class="fas fa-lock"></i>Join race</button>
                {:else}
                    <ActionButton Label="Join race" Action={() => Run("JoinRace", { Id: Race.Id })}/>
                {/if}
            {/if}
        {/if}
    </div>

    <Facts Columns={$RacingGov ? 3 : 4} Items={[
        ["Format", FormatLabel(Race)],
        ["Distance", Km(Race)],
        ...($RacingGov ? [["Racers", Race.Racers.length]] : [["Vehicle class", Race.Settings.Class || "Open"], ["Buy-in", Money(Race.Settings.Amount)]]),
    ]}/>

    <ul class="rules">{#each Rules as Rule}<li>{Rule}</li>{/each}</ul>

    {#if Race.State == "Completed"}
        <Results {Race}/>
    {:else}
        <div class="columns">
            <section>
                <p class="heading">Racers<span>{Race.Racers.length}</span></p>
                <div class="racers t-scroll">
                    {#each Race.Racers as Racer (Racer.Cid)}
                        <div class="racer">
                            <i class="fas fa-{Racer.Cid == Race.Creator ? 'crown host' : 'user'}"></i>
                            <span class="alias">{Racer.Alias}</span>
                            <span class="t-muted">{Racer.Cid == Race.Creator ? "Host" : ""}{Racer.Cid == $PlayerData.Cid ? (Racer.Cid == Race.Creator ? ", you" : "You") : ""}</span>
                        </div>
                    {/each}
                </div>
            </section>
            <section>
                <p class="heading">Chat</p>
                {#if IsRacer}
                    {#key Race.Id}<RaceChat RaceId={Race.Id}/>{/key}
                {:else}
                    <p class="t-muted closed">{Race.State == "Pending" ? "Join the race to read and send messages." : "Only racers can see this chat."}</p>
                {/if}
            </section>
        </div>
    {/if}
</div>

{#if Dialog.Type == "Password"}
    <Modal Title="Join {Dialog.Race.Name}" Text="The host set a password for this race." Width="38vh" Submit="Join race" Disabled={!Password} {Busy} {Error} on:submit={JoinWithPassword} on:close={() => Dialog = false}>
        <Field Label="Password"><input class="t-input" type="password" bind:value={Password}/></Field>
    </Modal>
{:else if Dialog.Type == "End"}
    <Modal Title="End {Dialog.Race.Name}?" Width="38vh" Submit="End race" Danger {Busy} on:submit={End} on:close={() => Dialog = false}>
        <p class="t-text">The race stops for everyone. You can't undo this.</p>
    </Modal>
{/if}

<style>
    .detail { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1.5vh; padding: 2vh 2.2vh; }

    .head { flex: none; display: flex; align-items: center; gap: .9vh; }
    .name { flex: 1; min-width: 0; margin-right: 1vh; }
    .title { margin-bottom: .3vh; font-family: var(--font); font-weight: 700; font-size: 2.1vh; line-height: 1.25; overflow: hidden; overflow-wrap: anywhere; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
    .head .t-btn { flex: none; }
    .end { color: #ff9d9d; }

    .rules { flex: none; display: flex; flex-wrap: wrap; gap: .5vh; list-style: none; font-family: var(--font); font-size: 1.2vh; color: #b9bfc7; }
    .rules li { padding: .5vh .9vh; border: .1vh solid var(--line); border-radius: 1.4vh; }

    .columns { flex: 1; min-height: 0; display: grid; grid-template: minmax(0, 1fr) / minmax(0, 1fr) minmax(0, 1.35fr); gap: 1.4vh; }
    section { min-height: 0; display: flex; flex-direction: column; border-radius: .9vh; background: var(--panel); }
    .heading { flex: none; display: flex; justify-content: space-between; padding: 1.2vh 1.4vh 1vh; font-family: var(--font); font-weight: 600; font-size: 1.35vh; }
    .heading span { color: var(--muted); }

    .racers { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .6vh; padding: 0 1vh 1vh; }
    .racer { flex: none; display: flex; align-items: center; gap: 1vh; padding: .9vh 1.1vh; border-radius: .7vh; font-family: var(--font); font-size: 1.35vh; background: var(--card); }
    .racer i { width: 1.8vh; text-align: center; font-size: 1.2vh; color: var(--muted); }
    .racer .host { color: var(--warn); }
    .alias { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

    .closed { margin: auto; padding: 2vh; text-align: center; }
</style>
