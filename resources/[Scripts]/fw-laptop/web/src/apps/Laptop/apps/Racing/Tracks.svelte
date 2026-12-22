<script>
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import SearchField from "../components/SearchField.svelte";
    import Segmented from "../components/Segmented.svelte";
    import TrackCreation from "./TrackCreation.svelte";
    import { RacingGov } from "../../../../stores";
    import { Matches } from "../components/AppHelpers";
    import { Km, Preview, SetGPS } from "./_racing";

    export let Tracks = [];
    export let Reload;
    export let ShowLeaderboard;
    export let Host;

    const Types = [["All", "All"], ["Laps", "Laps"], ["Sprint", "Sprint"]];
    const Distances = [["0-999", "Any distance"], ["0-3", "Under 3 km"], ["3-8", "3 to 8 km"], ["8-999", "Over 8 km"]];

    let Query = "", Type = "All", Range = "0-999";

    const ClearFilters = () => {
        Query = "";
        Type = "All";
        Range = "0-999";
    };

    $: [Min, Max] = Range.split("-").map(Number);
    $: Shown = Tracks.filter(Track => Matches(Track.Name, Query) && (Type == "All" || Track.Type == Type) && Track.Distance >= Min && Track.Distance < Max);
</script>

<TrackCreation {Reload}>
    <SearchField bind:Value={Query} Placeholder="Search tracks"/>
    <Segmented Label="Type" Options={Types} bind:Value={Type}/>
    <Segmented Label="Distance" Options={Distances} bind:Value={Range}/>
</TrackCreation>

{#if Shown.length > 0}
    <div class="table t-scroll">
        <div class="tr th"><span>Track</span><span>Type</span><span>Distance</span><span></span></div>
        {#each Shown as Track (Track.Id)}
            <div class="tr">
                <div class="name"><i class="fas fa-{Track.Type == 'Laps' ? 'redo-alt' : 'route'}"></i><b title={Track.Name}>{Track.Name}</b></div>
                <span>{Track.Type}</span>
                <span>{Km(Track)}</span>
                <div class="actions">
                    <ActionButton class="ghost" Icon="trophy" Title="Leaderboard" Action={() => ShowLeaderboard(Track.Id)}/>
                    <ActionButton class="ghost" Icon="eye" Title="Show on your map for 15 seconds" Action={() => Preview(Track.Id)}/>
                    <ActionButton class="ghost" Icon="location-arrow" Title="Set GPS to the start" Action={() => SetGPS(Track.Id)}/>
                    <button class="t-btn host" on:click={() => Host(Track)}>{$RacingGov ? "Host trial" : "Host race"}</button>
                </div>
            </div>
        {/each}
    </div>
{:else if Tracks.length > 0}
    <EmptyState Icon="search" Title="No matches" Text="No track fits these filters.">
        <button class="t-btn ghost" on:click={ClearFilters}>Clear filters</button>
    </EmptyState>
{:else}
    <EmptyState Icon="route" Title="No tracks yet" Text="Tracks show up here once someone creates them."/>
{/if}

<style>
    .table { flex: 1; min-height: 0; padding: 0 2vh 2vh; font-family: var(--font); font-size: 1.4vh; }
    .tr { display: grid; grid-template-columns: minmax(0, 1fr) 12vh 14vh auto; align-items: center; gap: 1.6vh; padding: .9vh 1vh; border-radius: .8vh; border-bottom: .1vh solid var(--line); }
    .tr:not(.th):hover { background: var(--panel); }
    .tr > span { color: #b9bfc7; }

    .th { position: sticky; top: 0; z-index: 1; border-radius: 0; font-weight: 600; font-size: 1.2vh; background: var(--bg); }
    .th > span { color: var(--muted); }
    .th > :last-child { width: 26.4vh; } /* same as .actions, so the columns line up */

    .name { min-width: 0; display: flex; align-items: center; gap: 1.4vh; }
    .name i { width: 1.8vh; text-align: center; color: var(--accent); }
    .name b { font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

    .actions { width: 26.4vh; display: flex; gap: .7vh; }
    .host { flex: 1; white-space: nowrap; color: var(--accent); background: var(--accent-soft); }
    .tr:hover .host, .host:focus-visible { color: var(--ink); background: var(--accent); }
</style>
