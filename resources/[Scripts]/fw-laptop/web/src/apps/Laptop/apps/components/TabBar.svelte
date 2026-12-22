<script>
    // App header: Tabs = [{ Id, Icon, Count? }], extra controls go in the slot on the right.
    export let Tabs = [];
    export let Active = "";
</script>

<header>
    <nav>
        {#each Tabs as Tab (Tab.Id)}
            <button type="button" class:active={Active == Tab.Id} on:click={() => Active = Tab.Id}>
                <i class="fas fa-{Tab.Icon}" aria-hidden="true"></i>
                {Tab.Id}
                {#if Tab.Count != undefined}<em>{Tab.Count}</em>{/if}
            </button>
        {/each}
    </nav>
    <div class="right"><slot/></div>
</header>

<style>
    header {
        flex: none;
        display: flex;
        align-items: stretch;
        justify-content: space-between;
        height: 6vh;
        padding: 0 2vh;
        border-bottom: .1vh solid var(--line);
        background: var(--panel);
    }

    nav { display: flex; gap: .4vh; }

    button {
        position: relative;
        display: flex;
        align-items: center;
        gap: .9vh;
        padding: 0 1.5vh;
        border: none;
        font-family: var(--font);
        font-weight: 600;
        font-size: 1.45vh;
        color: var(--muted);
        background: transparent;
        cursor: pointer;
        transition: color .12s ease;
    }
    button:hover, button.active { color: var(--text); }
    button.active i { color: var(--accent); }

    button::after {
        content: "";
        position: absolute;
        left: 1.2vh;
        right: 1.2vh;
        bottom: 0;
        height: .3vh;
        border-radius: .3vh .3vh 0 0;
        background: var(--accent);
        opacity: 0;
        transition: opacity .12s ease;
    }
    button.active::after { opacity: 1; }

    em {
        min-width: 1.2vh;
        padding: .15vh .6vh;
        border-radius: 1vh;
        font-style: normal;
        font-size: 1.2vh;
        text-align: center;
        color: var(--text);
        background: rgba(255, 255, 255, .1);
    }

    .right { display: flex; align-items: center; gap: 1.2vh; }
</style>
