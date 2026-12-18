<script>
    import { Attachments } from "../../../stores";
    import { ApplyAttachments, SendEvent } from "../../../utils/Utils";
    import Panel from "../components/Panel.svelte";

    let Busy = false;

    const Action = (Event, Data) => {
        if (Busy) return;
        Busy = true;
        SendEvent(Event, Data, (Ok, Res) => {
            Busy = false;
            ApplyAttachments(Ok ? Res : { Success: false });
        });
    };

    $: UsedPorts = $Attachments.Slots.filter(Port => Port.Item).map(Port => Port.Id);
</script>

<Panel Icon="plug" Title="Attachments" Description="Plug hardware into your laptop.">
    {#each $Attachments.Slots as Port (Port.Id)}
        <div class="item t-card" class:empty={!Port.Item}>
            {#if Port.Item}
                <img alt="" src={Port.Item.Image}/>
                <div class="info">
                    <p class="t-text">{Port.Item.Label}</p>
                    <p class="t-muted"><i class="fas fa-{Port.Icon}"></i> {Port.Label}</p>
                    <div class="quality"><div style="width: {Port.Item.Quality}%"></div></div>
                </div>
                <button class="t-btn ghost" disabled={Busy} on:click={() => Action("Attachments/Detach", { Port: Port.Id })}>Eject</button>
            {:else}
                <div class="port-icon"><i class="fas fa-{Port.Icon}"></i></div>
                <div class="info">
                    <p class="t-text">{Port.Label}</p>
                    <p class="t-muted">Empty</p>
                </div>
            {/if}
        </div>
    {/each}

    <div class="t-splitter"></div>
    <span class="t-text">In your inventory</span>

    {#each $Attachments.Available as Item (Item.Slot)}
        <div class="item t-card">
            <img alt="" src={Item.Image}/>
            <div class="info">
                <p class="t-text">{Item.Label}</p>
                <p class="t-muted">{Item.Alias ? `Alias: ${Item.Alias}` : `Slot ${Item.Slot}`}</p>
            </div>
            <button class="t-btn" disabled={Busy || UsedPorts.includes(Item.Port)} on:click={() => Action("Attachments/Attach", { Slot: Item.Slot })}>Insert</button>
        </div>
    {:else}
        <p class="t-muted">No compatible hardware in your inventory.</p>
    {/each}
</Panel>

<style>
    .item { display: flex; align-items: center; gap: 1.1vh; padding: 1vh; }
    .item.empty { border-style: dashed; }
    .item img { width: 4.2vh; height: 4.2vh; object-fit: contain; }

    .port-icon {
        width: 4.2vh;
        height: 4.2vh;
        display: flex;
        align-items: center;
        justify-content: center;
        border-radius: .74vh;
        font-size: 1.6vh;
        color: rgba(255, 255, 255, .4);
        background: rgba(255, 255, 255, .05);
    }

    .info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: .3vh; }

    .quality { height: .37vh; border-radius: .37vh; background: rgba(255, 255, 255, .1); overflow: hidden; }
    .quality > div { height: 100%; background: var(--gradient); }
</style>
