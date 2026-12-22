<script>
    // All classes, from common to rare.
    import ClassHex from "./ClassHex.svelte";
    import { Cost, Count, Payout } from "./_boosting";

    export let State;

    const GetFacts = Class => [
        ["Pays", Payout(Class.Reward)],
        ["Buy-in", Cost(Class.BuyIn)],
        ["Trackers", Count(Class.Trackers)],
        ["Police needed", Count(Class.MinCops)],
    ];

    $: ({ Level, Levels, ContractsDone } = State);
    $: Current = Levels.findIndex(Class => Class.Class == Level.Class);
</script>

<div class="b-page">
    <div class="b-head">
        <div>
            <h2 class="b-title">Levels</h2>
            <p class="b-muted">{Level.Next ? `${Level.To - Level.Xp} XP to go until class ${Level.Next}. Finish contracts to earn XP.` : "You reached the highest class."}</p>
        </div>
        <dl>
            <div><dt class="b-label">Total XP</dt><dd>{Level.Xp}</dd></div>
            <div><dt class="b-label">Contracts done</dt><dd>{ContractsDone}</dd></div>
        </dl>
    </div>

    <ol class="b-scroll">
        {#each Levels as Class, Index (Class.Class)}
            <li class="b-panel" class:current={Index == Current} aria-current={Index == Current ? "step" : null}>
                <ClassHex Class={Class.Class} Size={8} Large Locked={Index > Current}/>
                <p class="status">{Index > Current ? "Locked" : "Unlocked"}</p>
                <p class="name">Class {Class.Class}</p>
                <p class="b-num xp">{Class.Xp} XP</p>

                <dl>
                    {#each GetFacts(Class) as [Label, Value]}<div><dt>{Label}</dt><dd class="b-num">{Value}</dd></div>{/each}
                </dl>
                {#if Class.Special}<p class="special">Never from cards</p>{/if}
            </li>
        {/each}
    </ol>
</div>

<style>
    .b-head dl { display: flex; gap: var(--gap-8); text-align: right; }
    .b-head dd { font: 400 var(--size-l)/1.3 var(--mono); }

    ol { list-style: none; display: grid; grid-auto-flow: column; grid-auto-columns: minmax(0, 1fr); gap: var(--gap-3); }
    li { display: flex; flex-direction: column; align-items: center; padding: var(--gap-6) var(--gap-1) var(--gap-4); text-align: center; background: rgba(0, 0, 0, .25); }
    .current { border-color: var(--accent); background: linear-gradient(160deg, rgba(86, 230, 196, .26), rgba(86, 230, 196, .07)); }

    .status { margin-top: var(--gap-4); font: 600 var(--size-s)/1.4 var(--mono); text-transform: uppercase; }
    .name { margin-top: var(--gap-2); font: 500 var(--size-l)/1.3 var(--font); text-transform: uppercase; }
    .xp { color: var(--muted); }

    li dl { width: 100%; margin-top: var(--gap-4); padding-top: var(--gap-4); border-top: .1vh solid var(--line); display: flex; flex-direction: column; gap: var(--gap-2); }
    li dt { font: 400 var(--size-s)/1.4 var(--font); color: var(--muted); }
    .special { margin-top: auto; padding-top: var(--gap-2); font: 400 var(--size-s)/1.4 var(--font); color: var(--warn); }
</style>
