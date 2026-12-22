<script>
    import ClassHex from "./ClassHex.svelte";
    import Message from "./Message.svelte";
    import { Matches } from "../components/AppHelpers";
    import { Classes, Gne, Now, Payout, TimeLeft } from "./_boosting";

    export let State;
    export let Show;

    const Sorts = {
        "Lowest price": (A, B) => A.Price - B.Price,
        "Highest payout": (A, B) => B.Reward[1] - A.Reward[1],
        "Highest class": (A, B) => Classes.indexOf(B.Class) - Classes.indexOf(A.Class),
        "Expires last": (A, B) => B.Expire - A.Expire,
    };

    let Query = "", Class = "All", Sort = "Lowest price";

    $: Shown = State.Market
        .filter(Contract => (Class == "All" || Contract.Class == Class) && Matches(`${Contract.VehicleLabel} ${Contract.Contractor} ${Contract.Seller}`, Query))
        .sort(Sorts[Sort]);
</script>

<div class="b-page">
    <div class="b-head">
        <div>
            <h2 class="b-title">Market</h2>
            <p class="b-muted">{State.Market.length == 1 ? "1 contract" : `${State.Market.length} contracts`} for sale</p>
        </div>
        {#if State.Market.length}
            <div class="tools">
                <div class="classes" role="group" aria-label="Class">
                    {#each ["All", ...Classes] as Name}
                        <button type="button" class="b-choice" class:active={Class == Name} aria-pressed={Class == Name} on:click={() => Class = Name}>{Name}</button>
                    {/each}
                </div>
                <input class="b-input" placeholder="Search" aria-label="Search car, contractor or seller" bind:value={Query}/>
                <select class="b-input" aria-label="Sort" bind:value={Sort}>
                    {#each Object.keys(Sorts) as Name}<option>{Name}</option>{/each}
                </select>
            </div>
        {/if}
    </div>

    {#if Shown.length}
        <div class="b-scroll">
            <div class="b-row head b-label"><span>Class</span><span>Vehicle</span><span>Seller</span><span class="right">Pays</span><span class="right">XP</span><span class="right">Expires in</span><span class="right">Price</span></div>
            {#each Shown as Contract (Contract.Id)}
                <button type="button" class="b-row" on:click={() => Show("Contract", Contract.Id)}>
                    <ClassHex Class={Contract.Class}/>
                    <span class="car b-cut" title={Contract.VehicleLabel}>{Contract.VehicleLabel}</span>
                    <span class="b-cut" class:mine={Contract.IsMine} class:seller={!Contract.IsMine}>{Contract.IsMine ? "You" : Contract.Seller}</span>
                    <span class="b-num right">{Payout(Contract.Reward)}</span>
                    <span class="b-num right">{Contract.Xp}</span>
                    <span class="b-num right">{TimeLeft(Contract.Expire - $Now)}</span>
                    <span class="b-num right price" class:short={!Contract.IsMine && Contract.Price > State.Balance}>{Gne(Contract.Price)}</span>
                </button>
            {/each}
        </div>
    {:else if State.Market.length}
        <Message Icon="search" Title="Nothing found" Text="No contract for sale matches your search."/>
    {:else}
        <Message Icon="store" Title="Nothing for sale" Text="Have a contract you won't use? Open it on Home and choose Sell."/>
    {/if}
</div>

<style>
    .tools, .classes { display: flex; gap: var(--gap-1); }
    .tools { gap: var(--gap-3); }
    .tools > .b-input { width: 17vh; }
    option { color: var(--text); background: var(--panel); }

    .b-row { grid-template-columns: 5vh minmax(0, 1fr) 17vh 18vh 6vh 15vh 13vh; }
    .car { font-weight: 600; }
    .seller { color: var(--muted); }
    .mine { color: var(--accent); }
    .price { font-weight: 600; }
    .short { color: var(--muted); }
</style>
