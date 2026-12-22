<script>
    // A page with a Back button and two columns.
    import { onMount } from "svelte";

    export let Back;
    export let From = ""; // tab it goes back to

    let Button;
    onMount(() => Button.focus({ preventScroll: true }));
</script>

<div class="b-page">
    <div class="b-head">
        <button type="button" class="b-btn secondary small" bind:this={Button} on:click={Back}><i class="fas fa-arrow-left" aria-hidden="true"></i>Back to {From}</button>
    </div>
    <div class="b-scroll"><div class="columns"><slot/></div></div>
</div>

<style>
    .columns { box-sizing: border-box; min-height: 100%; display: grid; grid-template-columns: minmax(42vh, 2fr) minmax(0, 3fr); gap: var(--gap-6); }
</style>
