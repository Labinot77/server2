<script>
    import EmptyState from "../components/EmptyState.svelte";
    import ListRow from "../components/ListRow.svelte";
    import SplitView from "../components/SplitView.svelte";
    import RaceDetail from "./RaceDetail.svelte";
    import { PlayerData, RacingGov } from "../../../../stores";
    import { FormatLabel, Km } from "./_racing";

    export let Races = [];
    export let SelectedId = false;
    export let Reload;
    export let ShowLeaderboard;
    export let PickTrack;

    const IsRacer = Race => Race.Racers.some(Racer => Racer.Cid == $PlayerData.Cid);

    $: Groups = ["Pending", "Active", "Completed"]
        .map(State => [State, Races.filter(Race => Race.State == State)])
        .filter(([, List]) => List.length > 0);
    $: Selected = Races.find(Race => Race.Id === SelectedId)
        || Races.find(Race => Race.State != "Completed" && IsRacer(Race))
        || Groups[0]?.[1][0];
</script>

{#if Selected}
    <SplitView Columns="44vh minmax(0, 1fr)" SideFirst>
        <div class="list t-scroll" slot="side">
            {#each Groups as [State, List]}
                <p class="group">{State}<span>{List.length}</span></p>
                {#each List as Race (Race.Id)}
                    <ListRow Icon={Race.Type == "Laps" ? "redo-alt" : "route"} Title={Race.Name} Selected={Race == Selected} on:click={() => SelectedId = Race.Id}
                        Text="{FormatLabel(Race)} · {Km(Race)} · {Race.Racers.length} {Race.Racers.length == 1 ? 'racer' : 'racers'}">
                        {#if Race.Settings.Password && !$RacingGov}<i class="fas fa-lock" title="Password needed"></i>{/if}
                        {#if State != "Completed" && IsRacer(Race)}<span class="joined">Joined</span>{/if}
                        {#if !$RacingGov && Race.Settings.Class && Race.Settings.Class != "Open"}<b class="class" title="Vehicle class">{Race.Settings.Class}</b>{/if}
                    </ListRow>
                {/each}
            {/each}
        </div>
        <RaceDetail slot="main" Race={Selected} IsRacer={IsRacer(Selected)} {Reload} {ShowLeaderboard}/>
    </SplitView>
{:else}
    <EmptyState Icon="flag-checkered" Title="No {$RacingGov ? 'time trials' : 'races'} right now" Text="Pick a track and host one yourself.">
        <button class="t-btn" on:click={PickTrack}>Choose a track</button>
    </EmptyState>
{/if}

<style>
    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .7vh; padding: 1.8vh; }
    .group { display: flex; justify-content: space-between; margin: 1vh .2vh .3vh; font-family: var(--font); font-weight: 600; font-size: 1.25vh; color: var(--muted); }
    .group:first-child { margin-top: 0; }

    i { font-size: 1.2vh; color: var(--muted); }
    .joined { font-size: 1.2vh; font-weight: 600; color: var(--accent); }
    .class { min-width: 1.4vh; padding: .35vh .7vh; border-radius: .5vh; font-size: 1.2vh; text-align: center; background: rgba(255, 255, 255, .1); }
</style>
