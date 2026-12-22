<script>
    import { fly } from "svelte/transition";
    import { Notifications, TempNotifications } from "../../../utils/Utils";
    import Panel from "../components/Panel.svelte";

    export let ShowContainer = false;

    const Remove = Id => Notifications.set($Notifications.filter(Val => Val.Id != Id));
    const IsImage = Icon => Icon.endsWith('.svg') || Icon.endsWith('.png');
</script>

{#if ShowContainer}
    <Panel Icon="bell" Title="Notifications" Description="Everything that happened while you were away.">
        {#each $Notifications as Data (Data.Id)}
            <div class="note">
                <div class="icon" style="background: {IsImage(Data.Icon) ? '' : Data.Colors[0]}; color: {Data.Colors[1]};">
                    {#if IsImage(Data.Icon)}<img alt="" src="./images/app-icons/{Data.Icon}"/>{:else}<i class="fas fa-{Data.Icon}"></i>{/if}
                </div>
                <div class="text"><p class="title">{Data.Header}</p><p class="t-muted">{Data.Text}</p></div>
                <i class="fas fa-times close" on:keyup on:click={() => Remove(Data.Id)}></i>
            </div>
        {:else}
            <p class="t-muted">No notifications.</p>
        {/each}

        <button slot="footer" class="t-btn ghost" disabled={$Notifications.length == 0} on:click={() => Notifications.set([])}>Clear All</button>
    </Panel>
{:else}
    <div class="toasts">
        {#each $TempNotifications as Data (Data.Id)}
            <div class="note toast" transition:fly={{ x: 300, duration: 250 }}>
                <div class="icon" style="background: {IsImage(Data.Icon) ? '' : Data.Colors[0]}; color: {Data.Colors[1]};">
                    {#if IsImage(Data.Icon)}<img alt="" src="./images/app-icons/{Data.Icon}"/>{:else}<i class="fas fa-{Data.Icon}"></i>{/if}
                </div>
                <div class="text"><p class="title">{Data.Header}</p><p class="t-muted">{Data.Text}</p></div>
            </div>
        {/each}
    </div>
{/if}

<style>
    .toasts {
        position: absolute;
        right: 1vh;
        top: calc(var(--menubar) + 1vh);
        z-index: 1000;
        display: flex;
        flex-direction: column;
        gap: .93vh;
        pointer-events: none;
    }

    .note {
        position: relative;
        display: flex;
        gap: 1.2vh;
        padding: 1.2vh;
        border-radius: 1vh;
        background: var(--card);
    }

    .toast {
        --text: #1d1f24;
        --muted: #6b7280;
        width: 32vh;
        box-sizing: border-box;
        background: #f5f7fa;
        box-shadow: 0 1vh 3vh rgba(0, 0, 0, .3);
    }

    .icon {
        display: flex;
        align-items: center;
        justify-content: center;
        flex-shrink: 0;
        width: 3.7vh;
        height: 3.7vh;
        border-radius: 1vh;
        font-size: 1.5vh;
    }

    .icon img { width: 2.6vh; height: 2.6vh; object-fit: contain; }

    .text { min-width: 0; padding-right: 1.4vh; }
    .title { font-family: var(--font); font-weight: 600; font-size: 1.48vh; color: var(--text); margin-bottom: .28vh; }

    .close { position: absolute; top: 1vh; right: 1vh; font-size: 1.2vh; color: var(--muted); cursor: pointer; }
    .close:hover { color: var(--text); }
</style>
