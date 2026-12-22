<script>
    // Button that stays disabled while its Action runs, so nothing is sent twice. Shows a check when the Action returns true.
    export let Action = () => {};
    export let Icon = "";
    export let Label = "";
    export let Title = "";
    export let Disabled = false;
    export let Submit = false; // Enter in the form around it runs the Action

    let Busy = false, Done = false;

    const Run = async () => {
        if (Busy) return;
        Busy = true;
        Done = await Action() === true;
        Busy = false;
        if (Done) setTimeout(() => Done = false, 1500);
    };
</script>

<button type={Submit ? "submit" : "button"} class="t-btn {$$restProps.class || ''}" class:icon-only={!Label} title={Title || null} aria-label={Title || Label} disabled={Disabled || Busy} on:click|stopPropagation={Run}>
    {#if Icon || Busy}<i class="fas {Busy ? 'fa-circle-notch fa-spin' : Done ? 'fa-check done' : `fa-${Icon}`}" aria-hidden="true"></i>{/if}
    {#if Label}<span>{Label}</span>{/if}
</button>

<style>
    .t-btn { flex: none; white-space: nowrap; }
    .ghost .done { color: var(--ok); }
    .icon-only { width: 3.7vh; height: 3.7vh; padding: 0; }
</style>
