<script>
    // Form label around an input (slot), with an optional hint.
    export let Label = "";
    export let Hint = "";
</script>

<label>
    <span class="t-text">{Label}</span>
    <slot/>
    {#if Hint}<small>{Hint}</small>{/if}
</label>

<style>
    label { min-width: 0; display: flex; flex-direction: column; gap: .6vh; }
    .t-text { font-weight: 600; font-size: 1.3vh; }
    small { font-family: var(--font); font-size: 1.2vh; line-height: 1.4; color: var(--muted); }
    label :global(option) { color: var(--text); background: var(--card); }
</style>
