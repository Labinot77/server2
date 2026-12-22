<script>
    // What a payment does to the GNE balance: Rows = [[Label, Amount]...]
    import { Gne } from "./_boosting";

    export let Rows = [];
    export let Balance = 0;

    $: Left = Balance - Rows.reduce((Sum, [, Amount]) => Sum + Amount, 0);
</script>

<dl>
    <div><dt>Your balance</dt><dd>{Gne(Balance)}</dd></div>
    {#each Rows as [Label, Amount]}
        <div><dt>{Label}</dt><dd>{Amount ? `-${Gne(Amount)}` : "Free"}</dd></div>
    {/each}
    <div class="after" class:bad={Left < 0}><dt>{Left < 0 ? "You're short" : "Balance after"}</dt><dd>{Gne(Math.abs(Left))}</dd></div>
</dl>

<style>
    dl { flex: none; padding: .3vh 1.3vh; border-radius: .4vh; font: 1.35vh var(--font); background: var(--card); }
    div { display: flex; justify-content: space-between; padding: .75vh 0; }
    dt { color: var(--muted); }
    dd { font-weight: 600; font-variant-numeric: tabular-nums; }
    .after { border-top: .1vh solid var(--line); }
    .after dd { font-weight: 700; }
    .bad dt, .bad dd { color: var(--warn); }
</style>
