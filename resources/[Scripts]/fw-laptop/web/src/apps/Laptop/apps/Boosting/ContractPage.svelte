<script>
    // Everything about one contract: yours, or one on the market.
    import ActionBar from "./ActionBar.svelte";
    import ContractActions from "./ContractActions.svelte";
    import Costs from "./Costs.svelte";
    import DetailPage from "./DetailPage.svelte";
    import Message from "./Message.svelte";
    import VehiclePanel from "./VehiclePanel.svelte";
    import { Cost, Count, Gne, Now, Payout, TimeLeft } from "./_boosting";

    export let Id;
    export let State;
    export let Act;
    export let Show;
    export let Back;
    export let From;

    let Contract; // stays when it's gone from the lists, so the page still tells which one it was

    // The price goes along, so nobody pays another price than they saw.
    const Buy = () => Act("Buy", { Id, Price: Contract.Price });

    const GetProblem = (State, Expired) => {
        if (Expired) return "This contract has expired.";
        if (State.Contracts.length >= State.MaxContracts) return `You already hold ${State.MaxContracts} contracts.`;
        if (Contract.Price > State.Balance) return "You don't have enough GNE.";
    };

    $: Own = State.Contracts.find(Contract => Contract.Id == Id);
    $: Sale = !Own && State.Market.find(Contract => Contract.Id == Id);
    $: Contract = Own || Sale || Contract;
    $: Expired = Contract && !Contract.Started && Contract.Expire <= $Now;
    $: Facts = Contract && [
        ["Pays", Payout(Contract.Reward)],
        ["XP", `+${Contract.Xp}`],
        ["Buy-in", Cost(Contract.BuyIn)],
        ["Trackers to hack", Count(Contract.Trackers)],
        ["Police needed", Count(Contract.MinCops)],
        ["VIN scratch", Contract.ScratchAllowed ? Gne(Contract.ScratchPrice) : "Not possible"],
        ["Expires in", TimeLeft(Contract.Expire - $Now)],
    ];
</script>

<DetailPage {Back} {From}>
    {#if Contract}
        <VehiclePanel Item={Contract} Text="Contract from {Contract.Contractor || 'an unknown contractor'}" {Facts}/>
    {/if}

    <section class="b-panel" class:alone={!Contract}>
        {#if (!Own && !Sale) || (Expired && !Contract.Listed)}
            <Message Icon="ban" Title={Expired ? "This contract has expired" : "This contract isn't available anymore"} Text={Expired ? "It was not started in time." : "It was sold, given away, finished or taken off the market."}>
                <button type="button" class="b-btn" on:click={Back}>Back to {From}</button>
            </Message>
        {:else if Own?.Started}
            <Message Icon="car-side" Title="This job has started" Text={Id == State.Run.Id ? "You can follow it on the job page." : "It's not available anymore."}>
                <button type="button" class="b-btn secondary" on:click={Back}>Back to {From}</button>
                {#if Id == State.Run.Id}<button type="button" class="b-btn" on:click={() => Show("Run")}>Open job</button>{/if}
            </Message>
        {:else if Own}
            <ContractActions Contract={Own} {State} {Act} {Show} {Back}/>
        {:else}
            <div class="body">
                <div>
                    <p class="b-label">Sold by {Sale.Seller}</p>
                    <p class="price">{Gne(Sale.Price)}</p>
                </div>
                <Costs Balance={State.Balance} Label="Price" Amount={Sale.Price}/>
                <p class="b-muted">The contract is yours right away. {Sale.BuyIn ? `Starting the job costs another ${Gne(Sale.BuyIn)} buy-in.` : "Starting the job is free."}</p>
            </div>
            <ActionBar Label="Buy contract" Question="Buy it for {Gne(Sale.Price)}? You can't undo this." Yes="Buy for {Gne(Sale.Price)}" Problem={GetProblem(State, Expired)} Action={Buy}/>
        {/if}
    </section>
</DetailPage>

<style>
    section { display: flex; flex-direction: column; min-width: 0; }
    .alone { grid-column: 1 / -1; }
    .body { display: flex; flex-direction: column; gap: var(--gap-6); padding: var(--gap-6); }
    .price { margin-top: var(--gap-1); font: 400 var(--size-xxl)/1.2 var(--mono); }
</style>
