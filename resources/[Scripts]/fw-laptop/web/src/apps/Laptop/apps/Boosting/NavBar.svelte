<script>
    import { Gne, Tabs } from "./_boosting";

    export let State;
    export let Tab;
    export let Go;

    $: ({ Level, Balance } = State);
    $: Part = Level.Next ? Math.min(1, Math.max(0, (Level.Xp - Level.From) / (Level.To - Level.From))) : 1;
</script>

<header>
    <nav>
        {#each Tabs as Name (Name)}
            <button type="button" class:active={Tab == Name} aria-current={Tab == Name ? "page" : null} on:click={() => Go(Name)}>{Name}</button>
        {/each}
    </nav>

    <span class="balance" title="Your balance">{Gne(Balance)}</span>

    <button type="button" class="level" title={Level.Next ? `${Level.To - Level.Xp} XP to go until class ${Level.Next}` : "You reached the highest class"} on:click={() => Go("Levels")}>
        <span class="text"><span>Class {Level.Class}</span><span>{Level.Next ? `${Level.Xp} / ${Level.To}` : Level.Xp} XP</span></span>
        <span class="track"><span style="transform: scaleX({Part});"></span></span>
    </button>
</header>

<style>
    header { flex: none; display: flex; align-items: center; height: 6.4vh; padding: 0 var(--gap-8); border-bottom: .1vh solid var(--line); }
    button { padding: 0; border: none; color: var(--muted); background: none; cursor: pointer; }

    nav { flex: 1; display: flex; align-self: stretch; gap: 2.8vh; }
    nav button { position: relative; font: 500 var(--size-s)/1 var(--font); letter-spacing: .03em; text-transform: uppercase; white-space: nowrap; transition: color .12s ease; }
    nav button:hover, .active { color: var(--text); }
    .active::after { content: ""; position: absolute; left: 0; right: 0; bottom: -.1vh; height: .2vh; background: var(--accent); }

    .balance { flex: none; margin-right: var(--gap-6); font: 600 var(--size-l)/1 var(--font); font-variant-numeric: tabular-nums; }

    .level { flex: none; width: 23vh; }
    .text { display: flex; justify-content: space-between; font: 400 var(--size-s)/1.4 var(--mono); text-transform: uppercase; color: var(--text); }
    .track { display: block; height: .4vh; margin-top: .6vh; overflow: hidden; background: var(--line); }
    .track span { display: block; height: 100%; transform-origin: left; background: var(--accent); transition: transform .5s ease-out; }
</style>
