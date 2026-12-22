<script>
    // Toolbar of the Tracks tab (filters in the slot) with the tools of track creators.
    import { onMount } from "svelte";
    import ActionButton from "../components/ActionButton.svelte";
    import Field from "../components/Field.svelte";
    import Modal from "../components/Modal.svelte";
    import Segmented from "../components/Segmented.svelte";
    import { Notify } from "../../../../utils/Utils";
    import { Call } from "../components/AppHelpers";

    export let Reload;

    let CanCreate = false, IsCreating = false;
    let Dialog = false; // Save | Discard
    let Busy = false, Error = "";
    let Name = "", Type = "Sprint", MinLaps = 1;

    onMount(async () => {
        CanCreate = await Call("Racing/CanCreateTracks") === true;
        if (CanCreate) IsCreating = await Call("Racing/IsCreatingTrack") === true;
    });

    const OpenDialog = Type => {
        Dialog = Type;
        Error = "";
    };

    const Create = async () => {
        await Call("Racing/CreateRaceTrack");
        IsCreating = await Call("Racing/IsCreatingTrack") === true;
        if (!IsCreating) Notify("Racing", "Get in a vehicle first, then create the track.");
    };

    const Save = async () => {
        Busy = true;
        const Result = await Call("Racing/SaveRaceTrack", { Name: Name.trim(), Type, MinLaps: Type == "Laps" ? MinLaps : 1 });
        Busy = false;
        if (!Result?.Success) return Error = Result?.Msg || "Couldn't save the track. Try again.";
        Notify("Racing", "Track saved.", true);
        IsCreating = Dialog = false;
        Name = "";
        await Reload();
    };

    const Discard = async () => {
        Busy = true;
        const Ok = await Call("Racing/CancelCreation");
        Busy = false;
        if (!Ok) return Error = "Couldn't discard the track. Try again.";
        IsCreating = Dialog = false;
    };
</script>

<div class="tools">
    <slot/>
    {#if CanCreate && !IsCreating}<ActionButton class="ghost" Icon="plus" Label="Create track" Action={Create}/>{/if}
</div>

{#if IsCreating}
    <div class="creating">
        <i class="fas fa-map-signs"></i>
        <div>
            <p class="t-text">You're creating a track</p>
            <p class="t-muted">Close the laptop and drive the route. Press E to place a checkpoint, Shift + E to remove the last one, and the up and down arrows to change its width. You need at least 3.</p>
        </div>
        <button class="t-btn ghost" on:click={() => OpenDialog("Discard")}>Discard</button>
        <button class="t-btn" on:click={() => OpenDialog("Save")}>Save track</button>
    </div>
{/if}

{#if Dialog == "Save"}
    <Modal Title="Save track" Width="42vh" Submit="Save track" Disabled={!Name.trim() || (Type == "Laps" && !(MinLaps > 0))} {Busy} {Error} on:submit={Save} on:close={() => Dialog = false}>
        <Field Label="Name"><input class="t-input" maxlength="50" bind:value={Name}/></Field>
        <div>
            <p class="t-text label">Type</p>
            <Segmented Label="Type" Options={[["Sprint", "Sprint"], ["Laps", "Laps"]]} bind:Value={Type}/>
            <p class="t-muted">{Type == "Laps" ? "A circuit: the last checkpoint leads back to the first." : "From the first checkpoint to the last."}</p>
        </div>
        {#if Type == "Laps"}
            <Field Label="Minimum laps"><input class="t-input" type="number" min="1" bind:value={MinLaps}/></Field>
        {/if}
    </Modal>
{:else if Dialog == "Discard"}
    <Modal Title="Discard this track?" Width="38vh" Submit="Discard" Danger {Busy} {Error} on:submit={Discard} on:close={() => Dialog = false}>
        <p class="t-text">All checkpoints you placed are lost.</p>
    </Modal>
{/if}

<style>
    .tools { flex: none; display: flex; align-items: center; gap: 1.2vh; padding: 1.8vh 2vh 1.2vh; }

    .creating { flex: none; display: flex; align-items: center; gap: 1vh; margin: 0 2vh 1.2vh; padding: 1.4vh 1.6vh; border: .1vh solid var(--accent); border-radius: .9vh; background: var(--accent-soft); }
    .creating > i { margin-right: .6vh; font-size: 2.2vh; color: var(--accent); }
    .creating > div { flex: 1; margin-right: 1vh; }
    .creating .t-text { font-weight: 600; }
    .creating .t-muted { margin-top: .3vh; line-height: 1.45; color: #b9bfc7; }

    .label { margin-bottom: .6vh; font-weight: 600; font-size: 1.3vh; }
    .t-muted { margin-top: .6vh; font-size: 1.2vh; }
</style>
