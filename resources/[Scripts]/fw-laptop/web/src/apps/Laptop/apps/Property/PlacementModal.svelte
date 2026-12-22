<script>
    import ActionButton from "../components/ActionButton.svelte";
    import Modal from "../components/Modal.svelte";
    import { Call } from "../components/AppHelpers";

    export let House; // { Id, Adress, Mlo }
    export let IsRealtor = false;

    const Spots = [
        { Id: "Stash", Icon: "box-open", Text: "Storage. Stand inside the house." },
        { Id: "Wardrobe", Icon: "tshirt", Text: "Change outfits. Stand inside the house." },
        { Id: "Backdoor", Icon: "door-open", Text: "Place it once inside and once outside.", Realtor: true },
        { Id: "Garage", Icon: "warehouse", Text: "Stand outside, facing the way cars leave.", Realtor: true },
    ];

    let Results = {}; // interaction -> { Success, Msg }

    const Place = async Interaction => {
        const Result = await Call("Property/SetLocation", { Id: House.Id, Interaction });
        Results = { ...Results, [Interaction]: Result || { Success: false, Msg: "Something went wrong. Try again." } };
    };

    // Walk-in homes have real doors and furniture, only the garage is placed here.
    $: Shown = House.Mlo ? Spots.filter(Spot => Spot.Id == "Garage") : Spots;
</script>

<Modal Title="Edit placement" Text="{House.Adress}. A spot is saved where you're standing." Width="56vh" on:close>
    {#each Shown as { Id, Icon, Text, Realtor } (Id)}
        {@const Locked = Realtor && !IsRealtor && !House.Mlo}
        <div class="spot" class:locked={Locked}>
            <i class="fas fa-{Icon}"></i>
            <div class="info">
                <p class="t-text">{Id}</p>
                {#if Results[Id]}
                    <p class="t-muted" class:ok={Results[Id].Success} class:bad={!Results[Id].Success}>{Results[Id].Success ? "Location sent." : Results[Id].Msg || "This didn't work."}</p>
                {:else}
                    <p class="t-muted">{Locked ? "Only a realtor can place this." : Text}</p>
                {/if}
            </div>
            <ActionButton class="ghost" Icon="map-pin" Label="Place here" Disabled={Locked} Action={() => Place(Id)}/>
        </div>
    {/each}
    {#if House.Mlo}<p class="t-muted">This is a walk-in home: doors are real, and storage and wardrobes are furniture you place in decorate mode.</p>{/if}
</Modal>

<style>
    .spot { display: flex; align-items: center; gap: 1.4vh; padding: 1.1vh 1.2vh 1.1vh 1.6vh; border-radius: .9vh; background: var(--card); }
    .spot > i { width: 2.4vh; font-size: 1.8vh; text-align: center; color: var(--accent); }
    .locked > i { color: var(--muted); }
    .info { flex: 1; min-width: 0; }
    .t-text { font-weight: 600; }
    .t-muted { margin-top: .2vh; line-height: 1.4; }
    .ok { color: var(--ok); }
    .bad { color: #ffb4b4; }
</style>
