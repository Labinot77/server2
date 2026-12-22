<script>
    // The dialogs behind the realtor buttons. House = the one at the player's position.
    import { createEventDispatcher } from "svelte";
    import Field from "../components/Field.svelte";
    import Modal from "../components/Modal.svelte";
    import { HouseClasses } from "../../../../config";
    import { Notify } from "../../../../utils/Utils";
    import { Call, Money } from "../components/AppHelpers";
    import { Interiors } from "./_property";

    export let Action;
    export let House;
    export let Reload;

    const Dispatch = createEventDispatcher();
    const ClassPrices = [5000, 15000, 25000, 35000, 45000];
    const Options = House ? Interiors(House) : [];

    let Busy = false, Error = "";
    let Tier = Options.find(([Id]) => Id == House?.Tier)?.[0] || Options[0]?.[0];
    let Price = null, Cid = "", Commission = 5, Class = 0;

    $: CommissionOk = Commission !== null && Commission >= 0 && Commission <= 15;

    const Run = async (Event, Data, Done, Failure) => {
        Busy = true;
        Error = "";
        const Result = await Call(`Property/${Event}`, Data);
        Busy = false;
        if (!Result) return Error = Failure;
        Notify("Property", Done, true);
        Dispatch("close");
        Reload();
    };

    const Failed = "This didn't work. Make sure you're still at the property.";
    const Edit = () => Run("Edit", { Tier: House.Mlo ? House.Tier || 1 : Tier, Price }, "Property updated.", Failed);
    const Sell = () => Run("SellTo", { Cid: Cid.trim(), Commission }, "Offer sent to the buyer's phone.", Failed);
    const Delete = () => Run("Delete", {}, "Location deleted.", Failed);
    const Create = () => Run("Create", { Class }, "Location added. Set its interior and price next.", "The business account doesn't have enough money.");
</script>

{#if Action == "Edit"}
    <Modal Title={House.Mlo ? "Set price" : "Set interior and price"} Text={House.Adress} Submit="Save" {Busy} {Error} Disabled={!(Price > 0) || (!House.Mlo && !Tier)} on:submit={Edit} on:close>
        {#if !House.Mlo}
            <Field Label="Interior">
                <select class="t-input" bind:value={Tier}>
                    {#each Options as [Id, Label]}<option value={Id}>{Label}</option>{/each}
                </select>
            </Field>
        {/if}
        <!-- Not prefilled: the server adds tax to what is sent, so sending the old price back would tax it again. -->
        <Field Label="New price" Hint="{House.Price > 0 ? `Now ${Money(House.Price)} including tax. ` : ''}Property tax is added to the price you enter.">
            <input class="t-input" type="number" min="1" step="1" placeholder="Price before tax" bind:value={Price}/>
        </Field>
    </Modal>
{:else if Action == "Sell"}
    <Modal Title="Sell to a citizen" Text={House.Adress} Submit="Send offer" {Busy} {Error} Disabled={!Cid.trim() || !CommissionOk} on:submit={Sell} on:close>
        <Field Label="Buyer's citizen ID" Hint="They must be in the city. They accept the offer on their phone.">
            <input class="t-input" placeholder="CID" bind:value={Cid}/>
        </Field>
        <Field Label="Commission (%)" Hint={CommissionOk ? "Goes to the business, paid by the buyer." : "Commission must be between 0 and 15 percent."}>
            <input class="t-input" type="number" min="0" max="15" step="any" bind:value={Commission}/>
        </Field>
        <p class="sum"><span>Buyer pays</span><b>{CommissionOk ? Money(House.Price * (1 + Commission / 100)) : "-"}</b></p>
    </Modal>
{:else if Action == "Delete"}
    <Modal Title="Delete this location?" Text={House.Adress} Submit="Delete location" Danger {Busy} {Error} on:submit={Delete} on:close>
        <p class="t-text">{House.Owned ? "This house has an owner. They lose the house and everything set up in it." : "The house is removed for good."} You can't undo this.</p>
    </Modal>
{:else}
    <Modal Title="Add a location" Text="The new house gets its front door where you're standing." Submit="Add for {Money(ClassPrices[Class])}" {Busy} {Error} on:submit={Create} on:close>
        <div class="classes" role="radiogroup" aria-label="Class">
            {#each HouseClasses as Label, Index}
                <button type="button" role="radio" aria-checked={Class == Index} class:active={Class == Index} on:click={() => Class = Index}>
                    <span>{Label}</span><b>{Money(ClassPrices[Index])}</b>
                </button>
            {/each}
        </div>
        <p class="t-muted">The class decides which interiors you can pick later.</p>
    </Modal>
{/if}

<style>
    .sum { display: flex; justify-content: space-between; align-items: baseline; padding: 1.2vh 1.4vh; border-radius: .8vh; font-family: var(--font); font-size: 1.35vh; color: var(--muted); background: var(--card); }
    .sum b { font-size: 1.7vh; color: var(--text); }
    .t-text { line-height: 1.5; }

    .classes { display: flex; flex-direction: column; gap: .7vh; }
    .classes button {
        display: flex;
        justify-content: space-between;
        padding: 1.2vh 1.4vh;
        border: .1vh solid transparent;
        border-radius: .8vh;
        font-family: var(--font);
        font-size: 1.4vh;
        color: var(--text);
        background: var(--card);
        cursor: pointer;
    }
    .classes button:hover { background: var(--card-hover); }
    .classes button.active { border-color: var(--accent); background: var(--accent-soft); }
</style>
