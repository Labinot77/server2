<script>
    import AppContainer from "../components/AppContainer.svelte";
    import { PlayerData, RacingUsb } from "../../../../stores";
    import { ApplyAttachments, Notify, SendEvent } from "../../../../utils/Utils";

    const Classes = ["Open", "S", "A", "B", "C", "D", "M"];

    let Tab = "Races";
    let Races = [], Tracks = [];
    let AliasInput = '';
    let Hosting = false;     // track being hosted
    let Leaderboard = false; // { Track, Rows }
    let Form = {};

    $: Usb = $RacingUsb;
    $: if (Usb?.Alias) Refresh(Tab);

    const Call = (Event, Data = {}) => new Promise(Res => SendEvent(`Racing/${Event}`, Data, (Ok, Result) => Res(Ok ? Result : false)));

    const Refresh = async (Current) => {
        if (Current == "Races") Races = (await Call("GetRaces")) || [];
        else Tracks = (await Call("GetTracks")) || [];
    };

    const SetAlias = async () => {
        ApplyAttachments(await Call("SetAlias", { Alias: AliasInput }), "Racing");
    };

    const RaceAction = async (Event, Race) => {
        const Result = await Call(Event, { Id: Race.Id });
        if (Result?.Msg) Notify("Racing", Result.Msg, Result.Success);
        Refresh("Races");
    };

    const OpenHost = Track => {
        Hosting = Track;
        Form = { Name: `${Track.Name}`, Laps: 2, Class: "Open", Password: "" };
    };

    const HostRace = async () => {
        const Result = await Call("CreateRace", {
            TrackId: Hosting.Id, Type: Hosting.Type, Name: Form.Name, Laps: Number(Form.Laps),
            Class: Form.Class, Password: Form.Password, Amount: 0, Countdown: 10, SendNotification: 1,
        });
        if (!Result?.Success) return Notify("Racing", Result?.Msg || "Couldn't create the race.");
        Hosting = false;
        Tab = "Races";
    };

    const ShowLeaderboard = async Track => {
        Leaderboard = { Track, Rows: (await Call("GetLeaderboard", { Id: Track.Id })) || [] };
    };

    const IsRacing = Race => Race.Racers.some(Racer => Racer.Cid == $PlayerData.Cid);
</script>

<AppContainer class="t-app" AppId="Racing" App="Racing">
    <div class="racing">
        {#if !Usb}
            <div class="center"><p class="t-muted">Put a Racing USB in this laptop from your inventory (right-click the laptop → Attachments).</p></div>
        {:else if Usb.Foreign}
            <div class="center">
                <i class="fas fa-lock big"></i>
                <p class="t-title">Access denied</p>
                <p class="t-muted">This USB is registered to someone else.</p>
            </div>
        {:else if !Usb.Alias}
            <div class="center setup">
                <i class="fas fa-flag-checkered big"></i>
                <p class="t-title">Welcome to the underground</p>
                <p class="t-muted">Choose your racer name. Everyone will know you by it, and it can't be changed later.</p>
                <input class="t-input" maxlength="20" placeholder="Your racer name" bind:value={AliasInput} on:keyup={e => e.key == 'Enter' && SetAlias()}/>
                <button class="t-btn" disabled={AliasInput.trim().length < 3} on:click={SetAlias}>Confirm Name</button>
            </div>
        {:else}
            <div class="head">
                <div class="tabs">
                    {#each ["Races", "Tracks"] as Name}
                        <button class="tab" class:active={Tab == Name} on:click={() => Tab = Name}>{Name}</button>
                    {/each}
                </div>
                <div class="who">
                    <button class="t-btn ghost" on:click={() => Refresh(Tab)}><i class="fas fa-sync-alt"></i></button>
                    <span class="t-badge"><i class="fas fa-user-secret"></i> {Usb.Alias}</span>
                </div>
            </div>
            <div class="t-splitter"></div>

            <div class="list t-scroll">
                {#if Tab == "Races"}
                    {#each Races as Race (Race.Id)}
                        <div class="row t-card">
                            <div class="info">
                                <p class="t-text">{Race.Name}</p>
                                <p class="t-muted">{Race.Type == "Laps" ? `${Race.Laps} laps` : "Sprint"} · {Number(Race.Distance).toFixed(2)} km · {Race.Racers.length} racers</p>
                            </div>
                            <span class="t-badge" class:muted={Race.State != "Pending"}>{Race.State}</span>
                            {#if Race.State == "Pending"}
                                {#if IsRacing(Race)}
                                    <button class="t-btn ghost" on:click={() => RaceAction("LeaveRace", Race)}>Leave</button>
                                {:else}
                                    <button class="t-btn" on:click={() => RaceAction("JoinRace", Race)}>Join</button>
                                {/if}
                            {/if}
                            {#if Race.Creator == $PlayerData.Cid}
                                {#if Race.State == "Pending"}<button class="t-btn" on:click={() => RaceAction("StartRace", Race)}>Start</button>{/if}
                                <button class="t-btn danger" on:click={() => RaceAction("EndRace", Race)}>End</button>
                            {/if}
                        </div>
                    {:else}
                        <p class="t-muted">No races right now. Host one from the Tracks tab.</p>
                    {/each}
                {:else}
                    {#each Tracks as Track (Track.Id)}
                        <div class="row t-card">
                            <div class="info">
                                <p class="t-text">{Track.Name}</p>
                                <p class="t-muted">{Track.Type} · {Number(Track.Distance).toFixed(2)} km</p>
                            </div>
                            <button class="t-btn ghost" title="Set GPS" on:click={() => Call("SetGPS", { TrackId: Track.Id })}><i class="fas fa-map-marker-alt"></i></button>
                            <button class="t-btn ghost" title="Preview" on:click={() => Call("Preview", { TrackId: Track.Id })}><i class="fas fa-eye"></i></button>
                            <button class="t-btn ghost" title="Leaderboard" on:click={() => ShowLeaderboard(Track)}><i class="fas fa-trophy"></i></button>
                            <button class="t-btn" on:click={() => OpenHost(Track)}>Host</button>
                        </div>
                    {:else}
                        <p class="t-muted">No tracks found.</p>
                    {/each}
                {/if}
            </div>
        {/if}

        {#if Hosting}
            <div class="overlay">
                <div class="modal t-card">
                    <p class="t-title">Host race · {Hosting.Name}</p>
                    <input class="t-input" placeholder="Race name" bind:value={Form.Name}/>
                    {#if Hosting.Type == "Laps"}<input class="t-input" type="number" min="1" placeholder="Laps" bind:value={Form.Laps}/>{/if}
                    <select class="t-input" bind:value={Form.Class}>
                        {#each Classes as Class}<option value={Class}>Class {Class}</option>{/each}
                    </select>
                    <input class="t-input" placeholder="Password (optional)" bind:value={Form.Password}/>
                    <div class="buttons">
                        <button class="t-btn ghost" on:click={() => Hosting = false}>Cancel</button>
                        <button class="t-btn" disabled={!Form.Name} on:click={HostRace}>Create</button>
                    </div>
                </div>
            </div>
        {/if}

        {#if Leaderboard}
            <div class="overlay" on:keyup on:click|self={() => Leaderboard = false}>
                <div class="modal t-card">
                    <p class="t-title">Leaderboard · {Leaderboard.Track.Name}</p>
                    <div class="board t-scroll">
                        {#each Leaderboard.Rows as Row}
                            <div class="board-row t-text"><span>#{Row.Position}</span><span>{Row.Alias}</span><span class="t-muted">{Row.Vehicle} ({Row.Class})</span><span>{Row.Time}</span></div>
                        {:else}
                            <p class="t-muted">No times set yet.</p>
                        {/each}
                    </div>
                    <button class="t-btn ghost" on:click={() => Leaderboard = false}>Close</button>
                </div>
            </div>
        {/if}
    </div>
</AppContainer>

<style>
    .racing { position: relative; height: calc(100% - 3vh); box-sizing: border-box; padding: 2.5vh 3vh; display: flex; flex-direction: column; }

    .center { margin: auto; max-width: 42vh; display: flex; flex-direction: column; align-items: center; gap: 1.2vh; text-align: center; }
    .big { font-size: 5vh; margin-bottom: 1vh; background: var(--gradient); -webkit-background-clip: text; -webkit-text-fill-color: transparent; }

    .head { display: flex; align-items: center; justify-content: space-between; }
    .tabs { display: flex; gap: .5vh; }
    .tab {
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.48vh;
        padding: .9vh 1.6vh;
        border: none;
        border-radius: .37vh;
        color: rgba(255, 255, 255, .55);
        background: transparent;
        cursor: pointer;
    }
    .tab.active { color: #fff; background: rgba(255, 255, 255, .1); box-shadow: inset 0 -.19vh 0 var(--accent); }

    .who { display: flex; align-items: center; gap: 1vh; }
    .t-badge.muted { background: rgba(255, 255, 255, .16); color: #fff; }

    .list { flex: 1; display: flex; flex-direction: column; gap: .93vh; padding-right: .5vh; }
    .row { display: flex; align-items: center; gap: 1vh; padding: 1.1vh 1.4vh; }
    .row .info { flex: 1; min-width: 0; }

    .overlay { position: absolute; inset: 0; z-index: 5; display: flex; align-items: center; justify-content: center; background: rgba(0, 0, 0, .55); }
    .modal { width: 42vh; display: flex; flex-direction: column; gap: 1.1vh; padding: 2vh; background-color: #121828; }
    .modal option { color: #000; }
    .buttons { display: flex; justify-content: flex-end; gap: 1vh; }

    .board { max-height: 40vh; display: flex; flex-direction: column; gap: .6vh; }
    .board-row { display: grid; grid-template-columns: 4vh 1fr 1fr 9vh; gap: 1vh; }
</style>
