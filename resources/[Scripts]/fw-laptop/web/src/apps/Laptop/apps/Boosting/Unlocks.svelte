<script>
    // The three cards of the current drop.
    import DropCard from "./DropCard.svelte";
    import { Countdown, Gne, Now } from "./_boosting";

    export let State;
    export let Act;
    export let Show;

    const Open = Index => Act("OpenCard", { Index }, true);

    const GetStatus = Contract => {
        if (!Contract) return "Not yours anymore";
        if (Contract.Started) return Contract.Id == State.Run.Id ? "Open job" : "Job started";
        return Contract.Listed ? `For sale: ${Gne(Contract.Price)}` : "View contract";
    };

    $: Own = Id => State.Contracts.find(Contract => Contract.Id == Id);
    $: IsFull = State.Contracts.length >= State.MaxContracts;
    $: Hint = State.Cards.every(Card => Card) ? "All opened. New cards come when the timer ends."
        : IsFull ? `You hold ${State.MaxContracts} contracts. Start, sell or decline one to open more cards.`
        : State.NextAt ? "Cards you don't open are replaced when the timer ends."
        : "Press a card to open it. New cards come 4 hours after the first one.";
</script>

<div class="b-page">
    <div class="b-head">
        <div>
            <h2 class="b-title">Unlock contracts</h2>
            <p class="b-muted">{Hint}</p>
        </div>
        <div class="timer b-panel" class:waiting={!State.NextAt}>
            <span class="b-label">{State.NextAt ? "New cards in" : "Timer not started"}</span>
            <i class="fas fa-hourglass-{State.NextAt ? 'half' : 'start'}" aria-hidden="true"></i>
            <span class="clock">{State.NextAt ? Countdown(State.NextAt - $Now) : "04:00:00"}</span>
        </div>
    </div>

    <div class="cards">
        {#each State.Cards as Card, Index}
            <DropCard {Card} {Index} {Open} Disabled={IsFull} Gone={Card && !Own(Card.Id)} Status={Card ? GetStatus(Own(Card.Id), State) : ""}
                on:click={() => Card.Id == State.Run.Id ? Show("Run") : Show("Contract", Card.Id)}/>
        {/each}
    </div>
</div>

<style>
    .timer { flex: none; display: flex; align-items: center; gap: var(--gap-3); height: 4.8vh; padding: 0 var(--gap-4); }
    .timer i { font-size: var(--size-m); color: var(--accent); }
    .clock { font: 400 var(--size-l)/1 var(--mono); }
    .waiting i, .waiting .clock { color: var(--muted); }

    .cards { flex: 1; min-height: 0; display: flex; justify-content: center; gap: 5.6vh; padding: 0 var(--gap-8) var(--gap-6); }
</style>
