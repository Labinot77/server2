<script>
    // What a payment does to the GNE balance.
    import { Cost, Gne } from "./_boosting";

    export let Label = "";
    export let Amount = 0;
    export let Balance = 0;

    $: Left = Balance - Amount;
</script>

<dl class="b-facts">
    <div><dt>Your balance</dt><dd>{Gne(Balance)}</dd></div>
    <div><dt>{Label}</dt><dd>{Amount ? `-${Gne(Amount)}` : Cost(0)}</dd></div>
    <div class:short={Left < 0}><dt>{Left < 0 ? "You're short" : "Balance after"}</dt><dd>{Gne(Math.abs(Left))}</dd></div>
    <slot/>
</dl>

<style>
    .short dt, .short dd { color: var(--warn); }
</style>
