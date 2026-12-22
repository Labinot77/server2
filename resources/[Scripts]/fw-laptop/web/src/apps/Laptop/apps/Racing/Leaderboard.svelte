<script>
    import EmptyState from "../components/EmptyState.svelte";
    import ListRow from "../components/ListRow.svelte";
    import SearchField from "../components/SearchField.svelte";
    import Segmented from "../components/Segmented.svelte";
    import SplitView from "../components/SplitView.svelte";
    import { RacingUsb } from "../../../../stores";
    import { Call, Matches, ToList } from "../components/AppHelpers";
    import { Classes, Km } from "./_racing";

    export let Tracks = [];
    export let TrackId = false;

    // "Open" is a race setting, a vehicle always has a class of its own.
    const ClassFilters = ["All", ...Classes.slice(1)].map(Class => [Class, Class]);

    let Query = "", Class = "All";
    let Players = false; // false while loading
    let Failed = false;
    let ShownId = false;    // track the current times belong to

    const Load = async Id => {
        if (!Id) return;
        if (Id != ShownId) Players = false;
        ShownId = Id;
        Failed = false;
        const Result = await Call("Racing/GetLeaderboard", { Id });
        if (Id != Selected?.Id) return; // another track was picked meanwhile
        Failed = !Result?.Players;
        if (Result?.Players) Players = ToList(Result.Players);
    };

    $: Selected = Tracks.find(Track => Track.Id == TrackId) || Tracks[0];
    $: Load(Selected?.Id); // also after a refresh of the tracks
    $: Shown = (Players || []).filter(Player => Class == "All" || Player.Class == Class);
    $: Listed = Tracks.filter(Track => Matches(Track.Name, Query));
</script>

{#if Selected}
    <SplitView Columns="38vh minmax(0, 1fr)" SideFirst>
        <svelte:fragment slot="side">
            <div class="search"><SearchField bind:Value={Query} Placeholder="Search tracks"/></div>
            <div class="list t-scroll">
                {#each Listed as Track (Track.Id)}
                    <ListRow Title={Track.Name} Text="{Track.Type} · {Km(Track)}" Selected={Track == Selected} on:click={() => TrackId = Track.Id}/>
                {:else}
                    <p class="t-muted none">No track with this name.</p>
                {/each}
            </div>
        </svelte:fragment>

        <svelte:fragment slot="main">
            <div class="head">
                <div>
                    <p class="title">{Selected.Name}</p>
                    <p class="t-muted">Best lap times</p>
                </div>
                <Segmented Label="Vehicle class" Options={ClassFilters} bind:Value={Class}/>
            </div>

            {#if Failed}
                <EmptyState Icon="exclamation-triangle" Title="Couldn't load the times" Text="Something went wrong. Try again in a moment.">
                    <button class="t-btn" on:click={() => Load(Selected.Id)}>Try again</button>
                </EmptyState>
            {:else if !Players}
                <EmptyState Loading Title="Loading times"/>
            {:else if Shown.length > 0}
                <div class="board t-scroll">
                    <div class="tr th"><span>#</span><span>Racer</span><span>Vehicle</span><span>Class</span><span class="num">Lap time</span></div>
                    {#each Shown as Player, Index}
                        <div class="tr" class:me={Player.Alias == $RacingUsb.Alias}>
                            <span class="place" class:top={Index < 3}>{Index + 1}</span>
                            <b>{Player.Alias}</b>
                            <span class="vehicle">{Player.Vehicle}</span>
                            <span>{Player.Class}</span>
                            <span class="num">{Player.Time}</span>
                        </div>
                    {/each}
                </div>
            {:else}
                <EmptyState Icon="stopwatch" Title={Class == "All" ? "No times yet" : `No times in class ${Class}`} Text="Finish a race on this track to set the first one."/>
            {/if}
        </svelte:fragment>
    </SplitView>
{:else}
    <EmptyState Icon="trophy" Title="No tracks yet" Text="Lap times show up here once there are tracks."/>
{/if}

<style>
    .search { flex: none; padding: 1.8vh 1.8vh 1.2vh; }
    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .7vh; padding: 0 1.8vh 1.8vh; }
    .none { padding: 2vh; text-align: center; }

    .head { flex: none; display: flex; align-items: center; justify-content: space-between; gap: 2vh; padding: 1.8vh 2.2vh 1.2vh; }
    .head > div { min-width: 0; }
    .title { margin-bottom: .3vh; font-family: var(--font); font-weight: 700; font-size: 2.1vh; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

    .board { flex: 1; min-height: 0; padding: 0 2.2vh 2vh; font-family: var(--font); font-size: 1.4vh; }
    .tr { display: grid; grid-template-columns: 3vh minmax(0, 1fr) minmax(0, 1fr) 5vh 11vh; align-items: center; gap: 1.4vh; padding: 1.2vh; border-bottom: .1vh solid var(--line); }
    .tr > * { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .tr b { font-weight: 600; }
    .th { position: sticky; top: 0; z-index: 1; padding-top: .8vh; padding-bottom: 1vh; font-weight: 600; font-size: 1.2vh; color: var(--muted); background: var(--bg); }
    .place { font-weight: 700; color: var(--muted); }
    .place.top { color: var(--warn); }
    .vehicle { color: #b9bfc7; }
    .num { text-align: right; font-variant-numeric: tabular-nums; }
    .me { border-radius: .8vh; border-bottom-color: transparent; background: var(--accent-soft); }
    .me b { color: var(--accent); }
</style>
