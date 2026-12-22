<script>
    // Your job, your contracts and what you have for sale.
    import ClassHex from "./ClassHex.svelte";
    import ContractTile from "./ContractTile.svelte";
    import { ClassStyle, Countdown, Now } from "./_boosting";

    export let State;
    export let Go;
    export let Show;

    $: ({ Run, Contracts, MaxContracts } = State);
    $: Listed = Contracts.filter(Contract => Contract.Listed);
    $: Own = Contracts.filter(Contract => !Contract.Listed && Contract.Id != Run.Id);
    $: Closed = State.Cards.filter(Card => !Card).length;
    $: Step = Run && Run.Steps[Run.Step - 1];
</script>

<div class="b-page">
    <div class="b-scroll">
        {#if Run}
            <button type="button" class="run b-panel" style={ClassStyle(Run.Class)} on:click={() => Show("Run")}>
                <ClassHex Class={Run.Class} Size={6}/>
                <span class="info">
                    <span class="b-label">Active job, {Run.Vin ? "VIN scratch" : "delivery"}</span>
                    <span class="b-name b-cut">{Run.VehicleLabel}</span>
                    {#if Step}<span class="b-muted b-cut">Step {Run.Step} of {Run.Steps.length}: {Step.Title}</span>{/if}
                </span>
                <span class="time"><span class="b-label">Time left</span><span class="clock">{Countdown(Run.EndsAt - $Now)}</span></span>
                <span class="b-btn">Open job</span>
            </button>
        {/if}

        {#if Closed && Own.length && Contracts.length < MaxContracts}
            <div class="notice b-panel">
                <p class="b-text">{Closed == 1 ? "1 card is" : `${Closed} cards are`} waiting to be opened.</p>
                {#if State.NextAt}<p class="b-muted">Replaced in {Countdown(State.NextAt - $Now)}</p>{/if}
                <button type="button" class="b-btn secondary small" on:click={() => Go("Unlocks")}>Open cards</button>
            </div>
        {/if}

        <section>
            <div class="head">
                <h2 class="b-title">Your contracts<span>{Own.length}</span></h2>
                <p class="b-muted">You hold {Contracts.length} of {MaxContracts}</p>
            </div>
            {#if Own.length}
                <div class="tiles">
                    {#each Own as Contract (Contract.Id)}<ContractTile {Contract} on:click={() => Show("Contract", Contract.Id)}/>{/each}
                </div>
            {:else}
                <div class="none b-panel">
                    <div>
                        <p class="b-name">{Run ? "No other contracts" : "No contracts yet"}</p>
                        <p class="b-muted">{Closed ? "Open a card to get one, or buy one on the market." : "New cards are on their way. Until then you can buy one on the market."}</p>
                    </div>
                    <button type="button" class="b-btn secondary" on:click={() => Go("Market")}>Go to market</button>
                    <button type="button" class="b-btn" on:click={() => Go("Unlocks")}>Go to unlocks</button>
                </div>
            {/if}
        </section>

        <section>
            <div class="head"><h2 class="b-title">Listed for sale<span>{Listed.length}</span></h2></div>
            {#if Listed.length}
                <div class="tiles">
                    {#each Listed as Contract (Contract.Id)}<ContractTile {Contract} on:click={() => Show("Contract", Contract.Id)}/>{/each}
                </div>
            {:else}
                <div class="none b-panel">
                    <div>
                        <p class="b-name">Nothing for sale</p>
                        <p class="b-muted">Have a contract you won't use? Open it and choose Sell.</p>
                    </div>
                </div>
            {/if}
        </section>
    </div>
</div>

<style>
    .b-scroll { padding-top: var(--gap-4); }
    .b-scroll > * + * { margin-top: var(--gap-6); }

    .run { display: flex; align-items: center; gap: var(--gap-6); width: 100%; padding: var(--gap-4) var(--gap-6) var(--gap-4) var(--gap-4); text-align: left; border-color: rgba(var(--class), .5); background: linear-gradient(90deg, rgba(var(--class), .16), rgba(var(--class), .03)); cursor: pointer; }
    .run:hover { border-color: rgb(var(--class)); }
    .info { flex: 1; min-width: 0; display: flex; flex-direction: column; }
    .time { flex: none; display: flex; flex-direction: column; text-align: right; }
    .clock { font: 400 var(--size-xl)/1.25 var(--mono); color: var(--text); }

    .notice { display: flex; align-items: center; gap: var(--gap-6); padding: var(--gap-2) var(--gap-2) var(--gap-2) var(--gap-4); }
    .notice .b-text { flex: 1; }

    .head { display: flex; align-items: baseline; justify-content: space-between; margin-bottom: var(--gap-3); }
    .head span { margin-left: var(--gap-4); color: var(--accent); }
    .tiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(34vh, 1fr)); gap: var(--gap-4); }

    .none { display: flex; align-items: center; gap: var(--gap-3); min-height: 10vh; padding: var(--gap-4) var(--gap-6); }
    .none div { flex: 1; }
</style>
