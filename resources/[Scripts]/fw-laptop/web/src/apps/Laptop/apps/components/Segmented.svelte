<script>
    // Pick one of a few options: Options = [[Value, Label]...]
    export let Options = [];
    export let Value;
    export let Label = "";
</script>

<div class="segmented" role="group" aria-label={Label}>
    {#each Options as [OptionValue, OptionLabel] (OptionValue)}
        <button type="button" class:active={Value === OptionValue} aria-pressed={Value === OptionValue} on:click={() => Value = OptionValue}>{OptionLabel}</button>
    {/each}
</div>

<style>
    .segmented { flex: none; display: flex; gap: .3vh; padding: .3vh; border-radius: .8vh; background: var(--card); }

    button {
        flex: 1 0 auto;
        padding: .75vh 1.1vh;
        border: none;
        border-radius: .6vh;
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.25vh;
        white-space: nowrap;
        color: var(--muted);
        background: transparent;
        cursor: pointer;
        transition: background .12s ease, color .12s ease;
    }
    button:hover { color: var(--text); }
    button.active { color: var(--ink); background: var(--accent); }
</style>
