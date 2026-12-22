<script>
    // Centered message for empty, loading and error states. Buttons go in the slot.
    export let Icon = "";
    export let Title = "";
    export let Text = "";
    export let Loading = false;
</script>

<div class="message">
    <i class="fas {Loading ? 'fa-circle-notch fa-spin' : `fa-${Icon}`}" aria-hidden="true"></i>
    <p class="b-name">{Title}</p>
    {#if Text}<p class="b-muted">{Text}</p>{/if}
    {#if $$slots.default}<div><slot/></div>{/if}
</div>

<style>
    .message { margin: auto; padding: var(--gap-6); max-width: 52vh; display: flex; flex-direction: column; align-items: center; gap: var(--gap-1); text-align: center; }
    i { margin-bottom: var(--gap-3); font-size: var(--size-xl); color: var(--accent); }
    div { display: flex; gap: var(--gap-3); margin-top: var(--gap-4); }
</style>
