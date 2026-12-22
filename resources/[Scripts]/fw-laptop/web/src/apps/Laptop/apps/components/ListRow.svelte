<script>
    // Selectable list item: icon, title, subtitle and anything else on the right (slot).
    export let Icon = "";
    export let Title = "";
    export let Text = "";
    export let Selected = false;
</script>

<button type="button" class="row" class:selected={Selected} on:click>
    {#if Icon}<span class="icon"><i class="fas fa-{Icon}" aria-hidden="true"></i></span>{/if}
    <span class="info">
        <b title={Title}>{Title}</b>
        <small>{Text}</small>
    </span>
    <slot/>
</button>

<style>
    .row {
        flex: none;
        display: flex;
        align-items: center;
        gap: 1.3vh;
        width: 100%;
        padding: 1vh 1.4vh 1vh 1vh;
        border: .1vh solid transparent;
        border-radius: .9vh;
        font-family: var(--font);
        text-align: left;
        color: var(--text);
        background: var(--card);
        cursor: pointer;
        transition: background .12s ease;
    }
    .row:hover { background: var(--card-hover); }
    .row.selected { border-color: var(--accent); background: var(--accent-soft); }

    .icon {
        flex: none;
        display: flex;
        align-items: center;
        justify-content: center;
        width: 4vh;
        height: 4vh;
        border-radius: .7vh;
        font-size: 1.6vh;
        color: var(--accent);
        background: var(--accent-soft);
    }

    .info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: .3vh; }
    .info b { font-weight: 600; font-size: 1.45vh; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .info small { font-size: 1.25vh; color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
</style>
