<script>
    import { createEventDispatcher } from "svelte";
    import Field from "../components/Field.svelte";
    import Modal from "../components/Modal.svelte";
    import Segmented from "../components/Segmented.svelte";
    import Switch from "../components/Switch.svelte";
    import { RacingGov } from "../../../../stores";
    import { Call } from "../components/AppHelpers";
    import { Classes, FormatLabel, Km, Phasings } from "./_racing";

    export let Track;
    export let OnHosted;

    const Dispatch = createEventDispatcher();
    const IsLaps = Track.Type == "Laps";

    // Time trials (police) only have the options they use.
    const Options = [
        ["Reverse", "Reversed route"],
        ["ForceFPP", "Force first person"],
        ["FreezeStart", "Freeze cars until the start"],
        ...($RacingGov ? [] : [["ShowPosition", "Show position"], ["AllowNitrous", "Allow nitrous"], ["SendNotification", "Notify other racers"]]),
    ];

    let Busy = false, Error = "";
    let Form = {
        Name: "", Countdown: 10, CheckpointPenalty: 0, Phasing: "None", Reverse: false, ForceFPP: false, FreezeStart: false,
        ...(IsLaps && { Laps: Math.max(2, Track.MinLaps || 0) }),
        ...(!$RacingGov && {
            Class: "Open", Amount: 0, Password: "", DNFPosition: 3, DNFCountdown: 120,
            ShowPosition: false, SendNotification: false, AllowNitrous: true,
        }),
    };

    const Limits = { Laps: Track.MinLaps || 1, Amount: 0, Countdown: 3, CheckpointPenalty: 0, DNFPosition: 1, DNFCountdown: 1 };

    const Create = async () => {
        Busy = true;
        Error = "";
        const Result = await Call("Racing/CreateRace", { ...Form, Name: Form.Name.trim(), Type: Track.Type, TrackId: Track.Id });
        Busy = false;
        if (Result?.Success) OnHosted();
        else Error = Result?.Msg || "Couldn't create the race. Try again.";
    };

    // Number inputs give null when they're empty or invalid.
    $: Valid = Form.Name.trim() && Object.keys(Limits).every(Key => !(Key in Form) || (Form[Key] !== null && Form[Key] >= Limits[Key]));
</script>

<Modal Title={$RacingGov ? "Host a time trial" : "Host a race"} Text="{Track.Name} · {IsLaps ? 'Laps' : FormatLabel(Track)} · {Km(Track)}" Width="84vh"
    Submit={$RacingGov ? "Create trial" : "Create race"} Disabled={!Valid} {Busy} {Error} on:submit={Create} on:close={() => Dispatch("close")}>
    <div class="columns">
        <section>
            <h3>Basics</h3>
            <Field Label="Name"><input class="t-input" maxlength="50" placeholder="Name of the event" bind:value={Form.Name}/></Field>
            {#if !$RacingGov}
                <div>
                    <p class="label">Vehicle class</p>
                    <Segmented Label="Vehicle class" Options={Classes.map(Class => [Class, Class])} bind:Value={Form.Class}/>
                </div>
            {/if}
            <div class="pair">
                {#if IsLaps}<Field Label="Laps"><input class="t-input" type="number" min={Limits.Laps} bind:value={Form.Laps}/></Field>{/if}
                {#if !$RacingGov}<Field Label="Buy-in ($)"><input class="t-input" type="number" min="0" bind:value={Form.Amount}/></Field>{/if}
                {#if $RacingGov}<Field Label="Countdown (seconds)"><input class="t-input" type="number" min="3" bind:value={Form.Countdown}/></Field>{/if}
            </div>
            {#if !$RacingGov}
                <Field Label="Password"><input class="t-input" maxlength="50" placeholder="Leave empty to let anyone join" bind:value={Form.Password}/></Field>
            {/if}
        </section>

        <section>
            <h3>Rules</h3>
            <div class="pair">
                {#if !$RacingGov}
                    <Field Label="Countdown (seconds)"><input class="t-input" type="number" min="3" bind:value={Form.Countdown}/></Field>
                {/if}
                <Field Label="Penalty per hit (seconds)"><input class="t-input" type="number" min="0" bind:value={Form.CheckpointPenalty}/></Field>
                {#if !$RacingGov}
                    <Field Label="DNF after position"><input class="t-input" type="number" min="1" bind:value={Form.DNFPosition}/></Field>
                    <Field Label="DNF timer (seconds)"><input class="t-input" type="number" min="1" bind:value={Form.DNFCountdown}/></Field>
                {/if}
            </div>
            {#if !$RacingGov && Form.DNFPosition > 0}
                <p class="hint">After {Form.DNFPosition} {Form.DNFPosition == 1 ? "racer finishes" : "racers finish"}, the others have {Form.DNFCountdown || 0} seconds left.</p>
            {/if}
            <div>
                <p class="label">Phasing</p>
                <Segmented Label="Phasing" Options={Phasings} bind:Value={Form.Phasing}/>
                <p class="hint">How long cars drive through each other after the start.</p>
            </div>
        </section>
    </div>

    <section>
        <h3>Options</h3>
        <div class="options">
            {#each Options as [Key, Label]}
                <Switch {Label} Checked={Form[Key]} on:click={() => Form[Key] = !Form[Key]}/>
            {/each}
        </div>
    </section>
</Modal>

<style>
    .columns { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 3vh; }
    section { min-width: 0; display: flex; flex-direction: column; gap: 1.1vh; }
    h3 { font-family: var(--font); font-weight: 700; font-size: 1.45vh; color: var(--accent); }
    .pair { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1.2vh; }
    .pair > :global(:only-child) { grid-column: span 2; }
    .label { margin-bottom: .6vh; font-family: var(--font); font-weight: 600; font-size: 1.3vh; }
    .hint { margin-top: .5vh; font-family: var(--font); font-size: 1.2vh; line-height: 1.4; color: var(--muted); }
    .pair + .hint { margin-top: -.6vh; }
    .options { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: .9vh; }
</style>
