<script>
    // Centered message for empty, loading and error states. Buttons go in the slot.
    export let Icon = "";
    export let Title = "";
    export let Text = "";
    export let Loading = false;
</script>

<div class="empty">
    <i class="fas {Loading ? 'fa-circle-notch fa-spin' : `fa-${Icon}`}" aria-hidden="true"></i>
    <p class="t-title">{Title}</p>
    {#if Text}<p class="t-muted">{Text}</p>{/if}
    <slot/>
</div>

<style>
    .empty { margin: auto; padding: 2vh; max-width: 40vh; display: flex; flex-direction: column; align-items: center; gap: 1vh; text-align: center; }
    .empty > i { margin-bottom: .8vh; font-size: 3.6vh; color: var(--accent); }
    .t-title { font-size: 1.7vh; }
    .t-muted { margin-bottom: .6vh; line-height: 1.5; }
</style>
