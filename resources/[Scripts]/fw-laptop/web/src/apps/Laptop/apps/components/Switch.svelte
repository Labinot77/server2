<script>
    export let Checked = false;
    export let Disabled = false;
    export let Label = "";
    export let ShowLabel = true;
</script>

<button type="button" role="switch" aria-checked={Checked} aria-label={Label} class:wide={ShowLabel} class:on={Checked} disabled={Disabled} on:click>
    {#if ShowLabel}<span>{Label}</span>{/if}
    <i></i>
</button>

<style>
    button {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 1vh;
        padding: 0;
        border: none;
        font-family: var(--font);
        font-size: 1.3vh;
        text-align: left;
        color: var(--text);
        background: transparent;
        cursor: pointer;
    }
    button.wide { width: 100%; padding: .9vh 1.2vh; border-radius: .7vh; background: var(--card); }
    button.wide:hover { background: var(--card-hover); }
    button:disabled { opacity: .4; pointer-events: none; }

    i { position: relative; flex: none; width: 3.4vh; height: 1.9vh; border-radius: 1vh; background: rgba(255, 255, 255, .18); transition: background .12s ease; }
    i::after {
        content: "";
        position: absolute;
        top: .25vh;
        left: .25vh;
        width: 1.4vh;
        height: 1.4vh;
        border-radius: 50%;
        background: #fff;
        transition: transform .12s ease;
    }
    .on i { background: var(--accent); }
    .on i::after { transform: translateX(1.5vh); }
</style>
