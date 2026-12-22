<script>
    import { createEventDispatcher } from "svelte";
    import Modal from "../components/Modal.svelte";
    import { Call, Money } from "../components/AppHelpers";

    export let House;
    export let Balance = false;
    export let Reload;
    export let OnPurchased;

    const Dispatch = createEventDispatcher();
    let Busy = false, Error = "";

    $: HasBalance = typeof Balance == "number";
    $: CanAfford = !HasBalance || Balance >= House.Price;

    const Purchase = async () => {
        Busy = true;
        Error = "";
        const Result = await Call("Property/Purchase", { Id: House.Id, DbId: House.DbId, Price: House.Price });
        if (Result?.Success) {
            await OnPurchased(House);
            return Dispatch("close");
        }
        // The listing or the balance may have changed.
        await Reload();
        Error = Result ? Result.Msg || "The purchase failed." : "No answer from the bank. Check My properties before you try again.";
        Busy = false;
    };
</script>

<Modal Title="Buy this property?" Text={House.Adress} Width="42vh" Submit={CanAfford ? `Buy for ${Money(House.Price)}` : "Not enough money"}
    Disabled={!CanAfford} {Busy} {Error} on:submit={Purchase} on:close>
    <dl>
        {#if HasBalance}<div><dt>Bank balance</dt><dd>{Money(Balance)}</dd></div>{/if}
        <div><dt>Price</dt><dd>{HasBalance ? "-" : ""}{Money(House.Price)}</dd></div>
        {#if HasBalance}
            <div class="after" class:bad={!CanAfford}>
                <dt>{CanAfford ? "Balance after" : "You're short"}</dt>
                <dd>{Money(Math.abs(Balance - House.Price))}</dd>
            </div>
        {/if}
    </dl>
    {#if CanAfford}<p class="t-muted">The money leaves your bank account right away and the keys are yours.</p>{/if}
</Modal>

<style>
    dl { padding: .4vh 1.4vh; border-radius: .9vh; font-family: var(--font); font-size: 1.4vh; background: var(--card); }
    div { display: flex; justify-content: space-between; padding: 1.1vh 0; }
    dt { color: var(--muted); }
    dd { font-weight: 600; font-variant-numeric: tabular-nums; }
    .after { border-top: .1vh solid var(--line); }
    .after dd { font-weight: 700; font-size: 1.6vh; }
    .bad dt, .bad dd { color: var(--warn); }
    .t-muted { line-height: 1.45; }
</style>
