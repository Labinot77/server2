<script>
    import { fly } from "svelte/transition";
    import SplitView from "../components/SplitView.svelte";
    import ClassBadge from "./ClassBadge.svelte";
    import ContractModal from "./ContractModal.svelte";
    import DropCard from "./DropCard.svelte";
    import RunPanel from "./RunPanel.svelte";
    import { Countdown, Gne, Now, Payout, ReducedMotion, TimeLeft } from "./_boosting";

    export let State;
    export let Act;

    let SelectedId = false;
    let Revealing = []; // per card: its opening animation runs

    const Open = Index => Act("OpenCard", { Index }, true);

    const GetStatus = Contract => {
        if (!Contract) return "Not yours anymore";
        if (Contract.Started) return "Job started";
        return Contract.Listed ? `For sale: ${Gne(Contract.Price)}` : "View contract";
    };

    $: Own = Id => State.Contracts.find(Contract => Contract.Id == Id);
    $: Selected = Own(SelectedId);
    $: IsFull = State.Contracts.length >= State.MaxContracts;
    $: Closed = State.Cards.filter(Card => !Card).length;
    $: Hidden = State.Cards.filter((Card, Index) => Card && Revealing[Index]).map(Card => Card.Id);
    $: Listed = State.Contracts.filter(Contract => !Hidden.includes(Contract.Id) && Contract.Id != State.Run.Id);

    $: Hint = !Closed && !Hidden.length ? "All opened. New cards come when the timer ends."
        : IsFull ? `You can hold ${State.MaxContracts} contracts. Start, sell or decline one to open more cards.`
        : State.NextAt ? "Cards you don't open are replaced when the timer ends."
        : "Press a card to open it. New cards come 4 hours after the first one.";
</script>

<SplitView Columns="minmax(0, 1fr) 36vh">
    <div slot="main" class="drop">
        <div class="head">
            <div>
                <h2>New contracts</h2>
                <p class="t-muted">{Hint}</p>
            </div>
            <div class="timer" class:waiting={!State.NextAt}>
                <i class="fas fa-hourglass-{State.NextAt ? 'half' : 'start'}" aria-hidden="true"></i>
                <span><small>{State.NextAt ? "New cards in" : "Timer not started"}</small><b>{State.NextAt ? Countdown(State.NextAt - $Now) : "04:00:00"}</b></span>
            </div>
        </div>

        <div class="cards">
            {#each State.Cards as Card, Index}
                <DropCard {Card} {Index} {Open} Disabled={IsFull} Gone={Card && !Own(Card.Id)} Started={Own(Card.Id)?.Started} Status={Card ? GetStatus(Own(Card.Id)) : ""}
                    bind:Revealing={Revealing[Index]} on:click={() => SelectedId = Card.Id}/>
            {/each}
        </div>
    </div>

    <div slot="side" class="side">
        {#if State.Run}<RunPanel Run={State.Run} Cid={State.Cid} {Act}/>{/if}

        <h3>My contracts<span>{State.Contracts.length - Hidden.length} / {State.MaxContracts}</span></h3>
        <div class="list t-scroll">
            {#each Listed as Contract (Contract.Id)}
                <button type="button" class="row" disabled={Contract.Started} in:fly|local={{ x: 30, duration: ReducedMotion ? 0 : 260 }} on:click={() => SelectedId = Contract.Id}>
                    <ClassBadge Class={Contract.Class} Size={3.8}/>
                    <span class="info">
                        <b title={Contract.VehicleLabel}>{Contract.VehicleLabel}</b>
                        <small>{Contract.Started ? "Job started" : `Pays ${Payout(Contract.Reward)}`}</small>
                    </span>
                    <span class="state" class:listed={Contract.Listed}>
                        {#if Contract.Listed}<small>For sale</small>{Gne(Contract.Price)}
                        {:else if !Contract.Started}<small>Expires in</small>{TimeLeft(Contract.Expire - $Now)}{/if}
                    </span>
                </button>
            {:else}
                <div class="none">
                    <i class="fas fa-file-signature" aria-hidden="true"></i>
                    <p class="t-text">{State.Run ? "No other contracts" : "No contracts yet"}</p>
                    <p class="t-muted">Open a card or buy one on the market.</p>
                </div>
            {/each}
        </div>
    </div>
</SplitView>

{#if Selected && !Selected.Started}
    {#key Selected.Id}<ContractModal Contract={Selected} {State} {Act} on:close={() => SelectedId = false}/>{/key}
{/if}

<style>
    .drop { flex: 1; min-height: 0; display: flex; flex-direction: column; padding: 2vh 2.4vh; overflow: hidden; }
    .head { flex: none; display: flex; align-items: center; justify-content: space-between; gap: 2vh; }
    h2 { font: 600 2.5vh/1.3 var(--mono); }

    .timer { flex: none; display: flex; align-items: center; gap: 1.3vh; padding: .9vh 1.5vh; border: .1vh solid var(--line); border-radius: .4vh; background: rgba(5, 13, 12, .6); }
    .timer i { font-size: 1.8vh; color: var(--accent); }
    .timer b { font: 600 1.9vh/1.2 var(--mono); }
    .timer.waiting b, .timer.waiting i { color: var(--muted); }
    small { display: block; font: 1.15vh/1.4 var(--font); color: var(--muted); }

    .cards { flex: 1; min-height: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 2.2vh; align-items: center; justify-items: center; }

    .side { flex: 1; min-height: 0; display: flex; flex-direction: column; }
    h3 { flex: none; display: flex; justify-content: space-between; padding: 2vh 1.8vh 1.2vh; font: 600 1.6vh var(--mono); }
    h3 span { font-size: 1.3vh; font-weight: 400; color: var(--muted); }

    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .7vh; padding: 0 1.8vh 1.8vh; }
    .row { flex: none; display: flex; align-items: center; gap: 1.1vh; padding: .9vh 1.1vh .9vh .9vh; border: .1vh solid transparent; border-radius: .4vh; text-align: left; font-family: var(--font); color: var(--text); background: var(--card); cursor: pointer; transition: background .12s ease; }
    .row:hover:enabled { background: var(--card-hover); }
    .row:focus-visible { outline: none; border-color: var(--accent); }
    .row:disabled { cursor: default; opacity: .6; }
    .info { flex: 1; min-width: 0; }
    .info b { display: block; font-weight: 600; font-size: 1.4vh; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .info small { margin-top: .2vh; font-size: 1.2vh; }
    .state { flex: none; text-align: right; font: 600 1.2vh var(--font); font-variant-numeric: tabular-nums; }
    .state.listed { color: var(--warn); }

    .none { margin: auto; padding-bottom: 6vh; display: flex; flex-direction: column; align-items: center; gap: .7vh; text-align: center; }
    .none i { margin-bottom: .8vh; font-size: 3vh; color: var(--muted); }
</style>
