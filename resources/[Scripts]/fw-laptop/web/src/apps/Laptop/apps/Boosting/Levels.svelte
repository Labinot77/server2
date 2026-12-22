<script>
    // The class ladder: every class is a step higher.
    import { ClassStyle, Gne, Payout } from "./_boosting";

    export let State;

    const Facts = Class => [
        ["Payout", Payout(Class.Reward)],
        ["Buy-in", Class.BuyIn ? Gne(Class.BuyIn) : "Free"],
        ["Trackers", Class.Trackers || "None"],
        ["Police needed", Class.MinCops || "None"],
    ];

    $: ({ Level, Levels, ContractsDone } = State);
    $: Current = Levels.findIndex(Class => Class.Class == Level.Class);
    $: ToGo = Level.To - Level.Xp;
</script>

<div class="levels">
    <div class="head">
        <div>
            <h2>Class {Level.Class}</h2>
            <p class="t-muted">{Level.Next ? `${ToGo} XP to go until class ${Level.Next}. Finish contracts to earn XP.` : "You reached the highest class."}</p>
        </div>
        <dl>
            <div><dt>Total XP</dt><dd>{Level.Xp}</dd></div>
            <div><dt>Contracts done</dt><dd>{ContractsDone}</dd></div>
        </dl>
    </div>

    <ol>
        {#each Levels as Class, Index (Class.Class)}
            <li class:current={Index == Current} class:locked={Index > Current} style="{ClassStyle(Class.Class)} height: {70 + Index * 30 / (Levels.length - 1 || 1)}%;" aria-current={Index == Current ? "step" : null}>
                <div class="top">
                    <b>{Class.Class}</b>
                    <i class="fas fa-{Index > Current ? 'lock' : Index == Current ? 'map-marker-alt' : 'check'}" title={Index > Current ? "Locked" : Index == Current ? "You are here" : "Reached"}></i>
                </div>
                <p class="xp">{Class.Xp} XP</p>
                <dl>
                    {#each Facts(Class) as [Label, Value]}<div><dt>{Label}</dt><dd>{Value}</dd></div>{/each}
                </dl>
                {#if Class.Special}<p class="special"><i class="fas fa-gem" aria-hidden="true"></i>Never comes from cards</p>{/if}
            </li>
        {/each}
    </ol>
</div>

<style>
    .levels { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1vh; padding: 2vh 2.4vh 2.4vh; }
    .head { flex: none; display: flex; align-items: center; justify-content: space-between; }
    h2 { font: 600 2.5vh/1.3 var(--mono); }
    .head dl { display: flex; gap: 3vh; text-align: right; }
    .head dd { font: 700 1.9vh/1.2 var(--mono); }
    dt { font: 1.15vh/1.4 var(--font); color: var(--muted); }

    ol { flex: 1; min-height: 0; list-style: none; display: grid; grid-auto-flow: column; grid-auto-columns: minmax(0, 1fr); align-items: end; gap: 1vh; }
    li { position: relative; box-sizing: border-box; display: flex; flex-direction: column; padding: 1.5vh; border: .1vh solid var(--line); border-top: .3vh solid rgb(var(--class)); border-radius: .4vh; background: linear-gradient(180deg, rgba(var(--class), .16) 0%, rgba(var(--class), .03) 60%), var(--panel); }
    .current { border-color: rgb(var(--class)); background: linear-gradient(180deg, rgba(var(--class), .3) 0%, rgba(var(--class), .08) 100%), var(--panel); }
    .locked .top i { color: var(--muted); }

    .top { display: flex; align-items: flex-start; justify-content: space-between; color: rgb(var(--class)); }
    .top b { font: 700 5vh/1 var(--mono); }
    .top i { font-size: 1.4vh; }
    .xp { margin-top: .6vh; font: 600 1.4vh var(--mono); }
    li dl { margin-top: 1.6vh; display: flex; flex-direction: column; gap: 1vh; }
    li dd { font: 600 1.35vh/1.3 var(--font); }
    .special { margin-top: auto; padding-top: 1vh; font: 600 1.2vh/1.4 var(--font); color: rgb(var(--class)); }
    .special i { margin-right: .7vh; }
</style>
