<script>
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import Modal from "../components/Modal.svelte";
    import SearchField from "../components/SearchField.svelte";
    import Segmented from "../components/Segmented.svelte";
    import SplitView from "../components/SplitView.svelte";
    import ClassBadge from "./ClassBadge.svelte";
    import ContractFace from "./ContractFace.svelte";
    import Costs from "./Costs.svelte";
    import { Matches } from "../components/AppHelpers";
    import { Classes, Gne, Now, Payout, TimeLeft } from "./_boosting";

    export let State;
    export let Act;

    const Filters = ["All", ...Classes].map(Class => [Class, Class]);
    const Sorts = {
        "Lowest price": (A, B) => A.Price - B.Price,
        "Highest payout": (A, B) => B.Reward[1] - A.Reward[1],
        "Highest class": (A, B) => Classes.indexOf(B.Class) - Classes.indexOf(A.Class),
        "Expires last": (A, B) => B.Expire - A.Expire,
    };

    let Query = "", Class = "All", Sort = "Lowest price";
    let SelectedId = false;
    let Buying = false; // the contract being confirmed: its price can't change behind the dialog
    let Busy = false;

    const Buy = async () => {
        Busy = true;
        if (await Act("Buy", { Id: Buying.Id, Price: Buying.Price })) Buying = false;
        Busy = false;
    };

    const GetProblem = (State, Contract) => {
        if (Contract.Expire <= $Now) return "This contract has expired.";
        if (State.Contracts.length >= State.MaxContracts) return `You already hold ${State.MaxContracts} contracts.`;
        if (Contract.Price > State.Balance) return `You're ${Gne(Contract.Price - State.Balance)} short.`;
    };

    $: Shown = State.Market
        .filter(Contract => (Class == "All" || Contract.Class == Class) && Matches(`${Contract.VehicleLabel} ${Contract.Contractor} ${Contract.Seller}`, Query))
        .sort(Sorts[Sort]);
    $: Selected = Shown.find(Contract => Contract.Id == SelectedId) || Shown[0];
    $: Problem = Selected && GetProblem(State, Selected, $Now);
    $: if (Buying && !Busy && !State.Market.some(Contract => Contract.Id == Buying.Id)) Buying = false; // someone was faster
</script>

{#if State.Market.length > 0}
    <SplitView Columns="minmax(0, 1fr) 33vh">
        <svelte:fragment slot="main">
            <div class="tools">
                <SearchField bind:Value={Query} Placeholder="Search car, contractor or seller"/>
                <Segmented Label="Class" Options={Filters} bind:Value={Class}/>
                <select class="t-input" aria-label="Sort" bind:value={Sort}>
                    {#each Object.keys(Sorts) as Name}<option>{Name}</option>{/each}
                </select>
            </div>

            {#if Shown.length > 0}
                <div class="tr th"><span></span><span>Car</span><span>Payout</span><span>XP</span><span>Expires in</span><span class="num">Price</span></div>
                <div class="list t-scroll">
                    {#each Shown as Contract (Contract.Id)}
                        <button type="button" class="tr" class:selected={Contract == Selected} aria-pressed={Contract == Selected} on:click={() => SelectedId = Contract.Id}>
                            <ClassBadge Class={Contract.Class} Size={3.8}/>
                            <span class="car"><b>{Contract.VehicleLabel}</b><small>{Contract.IsMine ? "Your listing" : `Sold by ${Contract.Seller}`}</small></span>
                            <span>{Payout(Contract.Reward)}</span>
                            <span>{Contract.Xp}</span>
                            <span>{TimeLeft(Contract.Expire - $Now)}</span>
                            <b class="num" class:short={!Contract.IsMine && Contract.Price > State.Balance}>{Gne(Contract.Price)}</b>
                        </button>
                    {/each}
                </div>
            {:else}
                <EmptyState Icon="search" Title="Nothing found" Text="No contract for sale matches your search."/>
            {/if}
        </svelte:fragment>

        <div slot="side" class="detail">
            {#if Selected}
                <div class="card"><ContractFace Contract={Selected}/></div>
                <p class="price"><span>{Selected.IsMine ? "Your price" : `Sold by ${Selected.Seller}`}</span><b>{Gne(Selected.Price)}</b></p>
                {#if Selected.IsMine}
                    <ActionButton class="ghost" Label="Take off the market" Action={() => Act("Unsell", { Id: Selected.Id })}/>
                {:else}
                    <button type="button" class="t-btn" disabled={!!Problem} on:click={() => Buying = Selected}>{Problem || "Buy contract"}</button>
                {/if}
            {/if}
        </div>
    </SplitView>
{:else}
    <EmptyState Icon="store" Title="Nothing for sale" Text="Have a contract you won't use? Open it under Contracts and put it up for sale."/>
{/if}

{#if Buying}
    <Modal Title="Buy this contract?" Text="{Buying.VehicleLabel}, class {Buying.Class}" Width="42vh" Submit="Buy for {Gne(Buying.Price)}" Disabled={Buying.Price > State.Balance} {Busy} on:submit={Buy} on:close={() => Buying = false}>
        <Costs Balance={State.Balance} Rows={[["Price", Buying.Price]]}/>
        {#if Buying.BuyIn}<p class="t-muted">Starting the job costs another {Gne(Buying.BuyIn)} buy-in.</p>{/if}
    </Modal>
{/if}

<style>
    .tools { flex: none; display: flex; align-items: center; gap: 1.2vh; padding: 1.8vh 2vh 1.4vh; }
    .tools .t-input { flex: none; width: 17vh; }
    option { color: var(--text); background: var(--card); }

    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .6vh; padding: 0 2vh 2vh; }
    .tr { flex: none; display: grid; grid-template-columns: 3.8vh minmax(0, 1fr) 15vh 4vh 12vh 10vh; align-items: center; gap: 1.4vh; box-sizing: border-box; width: 100%; padding: .9vh 1.4vh .9vh .9vh; border: .1vh solid transparent; border-radius: .4vh; text-align: left; font: 1.35vh var(--font); font-variant-numeric: tabular-nums; color: var(--text); background: var(--card); }
    button.tr { cursor: pointer; transition: background .12s ease; }
    button.tr:hover { background: var(--card-hover); }
    button.tr.selected { border-color: var(--accent); background: var(--accent-soft); }
    .th { width: auto; margin: 0 2vh; padding-top: 0; padding-bottom: .8vh; font-size: 1.2vh; color: var(--muted); background: none; }
    .car { min-width: 0; }
    .car b, .car small { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .car b { font-weight: 600; font-size: 1.45vh; }
    .car small { margin-top: .2vh; font-size: 1.2vh; color: var(--muted); }
    .num { text-align: right; }
    b.num { font: 700 1.4vh var(--mono); }
    .short { color: var(--muted); }

    .detail { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1.4vh; padding: 2vh; }
    .card { flex: 1; min-height: 0; }
    .price { flex: none; display: flex; align-items: baseline; justify-content: space-between; gap: 1vh; font: 1.3vh var(--font); color: var(--muted); }
    .price span { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .price b { flex: none; font: 700 2vh var(--mono); color: var(--text); }
    .t-muted { line-height: 1.45; }
</style>
