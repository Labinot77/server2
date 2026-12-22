<script>
    import EmptyState from "../components/EmptyState.svelte";
    import { PlayerData, RacingGov } from "../../../../stores";
    import { Money } from "../components/AppHelpers";
    import { FormatTime } from "./_racing";

    export let Race;

    // A race that was ended early has racers without a total time.
    const DidFinish = Racer => Racer.Finished && Racer.TotalTime > 0;

    $: Rows = [...Race.Racers.filter(DidFinish), ...Race.Racers.filter(Racer => !DidFinish(Racer))];
</script>

{#if Rows.length > 0}
    <div class="results t-scroll">
        <table>
            <thead>
                <tr>
                    <th class="place">#</th><th>Racer</th><th class="num">Best lap</th><th class="num">Total time</th>
                    {#if !$RacingGov}<th class="num">Money</th><th class="num">GNE</th>{/if}
                </tr>
            </thead>
            <tbody>
                {#each Rows as Racer, Index (Racer.Cid)}
                    {@const Finished = DidFinish(Racer)}
                    <tr class:me={Racer.Cid == $PlayerData.Cid}>
                        <td class="place" class:first={Finished && Index == 0}>{Finished ? Index + 1 : "-"}</td>
                        <td class="alias">{Racer.Alias}</td>
                        <td class="num">{FormatTime(Racer.BestTime)}</td>
                        <td class="num">{#if Finished}{FormatTime(Racer.TotalTime)}{:else}<span class="dnf" title="Did not finish">DNF</span>{/if}</td>
                        {#if !$RacingGov}
                            <td class="num">{Money(Racer.MoneyReward)}</td>
                            <td class="num">{Racer.GNEReward || 0}</td>
                        {/if}
                    </tr>
                {/each}
            </tbody>
        </table>
    </div>
{:else}
    <EmptyState Icon="flag-checkered" Title="No results" Text="Nobody was left in this race when it ended."/>
{/if}

<style>
    .results { flex: 1; min-height: 0; padding: 0 1.4vh; border-radius: .9vh; background: var(--panel); }
    table { width: 100%; table-layout: fixed; border-collapse: collapse; font-family: var(--font); font-size: 1.4vh; }
    th { position: sticky; top: 0; padding: 1.3vh .6vh 1vh; font-weight: 600; font-size: 1.2vh; text-align: left; color: var(--muted); background: var(--panel); }
    td { padding: 1.1vh .6vh; border-top: .1vh solid var(--line); }
    .place { width: 3.6vh; font-weight: 700; color: var(--muted); }
    .first { color: var(--warn); }
    .alias { font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .num { text-align: right; font-variant-numeric: tabular-nums; }
    .me .alias { color: var(--accent); }
    .dnf { color: var(--warn); }
</style>
