<script>
    // Bottom row of an action. With a Question the button asks first, in the same row.
    import { tick } from "svelte";

    export let Label = "";
    export let Action;        // async
    export let Question = "";
    export let Yes = Label;
    export let No = "Cancel";
    export let Problem = "";  // why it can't be done now
    export let Disabled = false;
    export let Danger = false;
    export let Secondary = false;

    let Asking = false, Busy = false, NoButton;

    const Run = async () => {
        if (Busy || Problem || Disabled) return;
        Busy = true;
        await Action();
        Busy = Asking = false;
    };

    const Press = async () => {
        if (!Question) return Run();
        if (Problem || Disabled) return;
        Asking = true;
        await tick();
        NoButton?.focus();
    };

    $: Question, Problem, Asking = false; // it changed: ask again
</script>

<div class="bar" class:asking={Asking}>
    {#if Asking}
        <p class="b-text" role="alert">{Question}</p>
        <!-- No takes the place of the first button: a double click can't confirm -->
        <button type="button" class="b-btn" class:danger={Danger} disabled={Busy} on:click={Run}>{#if Busy}<i class="fas fa-circle-notch fa-spin" aria-hidden="true"></i>{/if}{Yes}</button>
        <button type="button" class="b-btn secondary" disabled={Busy} bind:this={NoButton} on:click={() => Asking = false}>{No}</button>
    {:else}
        <p class="problem">{#if Problem}<i class="fas fa-lock" aria-hidden="true"></i>{Problem}{/if}</p>
        <button type="button" class="b-btn" class:danger={Danger} class:secondary={Secondary} disabled={Busy || Disabled || !!Problem} on:click={Press}>{#if Busy}<i class="fas fa-circle-notch fa-spin" aria-hidden="true"></i>{/if}{Label}</button>
    {/if}
</div>

<style>
    .bar { flex: none; display: flex; align-items: center; gap: var(--gap-3); margin-top: auto; padding: var(--gap-4) var(--gap-6); border-top: .1vh solid var(--line); }
    .asking { background: var(--accent-soft); }
    p { flex: 1; min-width: 0; }
    .problem { display: flex; align-items: center; gap: var(--gap-2); font: 500 var(--size-m)/1.4 var(--font); color: var(--warn); }
</style>
