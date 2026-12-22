<script>
    // Everything you can do with a contract of your own.
    import { createEventDispatcher } from "svelte";
    import Field from "../components/Field.svelte";
    import Modal from "../components/Modal.svelte";
    import Segmented from "../components/Segmented.svelte";
    import ContractFace from "./ContractFace.svelte";
    import Costs from "./Costs.svelte";
    import { Gne, Now, Payout } from "./_boosting";

    export let Contract;
    export let State;
    export let Act;

    const Dispatch = createEventDispatcher();
    const Modes = [["Start", "Start"], ["Sell", "Sell"], ["Give", "Give away"], ["Decline", "Decline"]];

    let Mode = "Start";
    let Vin = false, Price = null, Cid = "";
    let Busy = false;

    const Run = async () => {
        Busy = true;
        const [Event, Data] = Action.Call;
        if (await Act(Event, { Id: Contract.Id, ...Data })) Dispatch("close");
        Busy = false;
    };

    const StartProblem = State => {
        if (State.Run) return "You already have an active job.";
        if (State.Group && !State.Group.IsLeader) return "Only the group leader can start.";
        if (Contract.BuyIn > State.Balance) return "You don't have enough GNE.";
    };

        $: Crew = State.Group ? State.Group.Members : [];
    $: Others = Crew.filter(Member => Member.Cid != State.Cid);
    $: Expired = Contract.Expire <= $Now && "This contract has expired.";
    $: PriceOk = Number.isInteger(Price) && Price >= 1 && Price <= State.MaxPrice;

    $: Action = Contract.Listed ? { Call: ["Unsell"], Submit: "Take off the market" } : {
        Start: { Call: ["Start", { Vin }], Submit: Contract.BuyIn ? `Start for ${Gne(Contract.BuyIn)}` : "Start job", Problem: Expired || StartProblem(State) },
        Sell: { Call: ["Sell", { Price }], Submit: "Put on the market", Problem: Expired, Invalid: !PriceOk },
        Give: { Call: ["Transfer", { Cid: `${Cid}`.trim() }], Submit: "Give contract", Problem: Expired, Invalid: !`${Cid}`.trim() },
        Decline: { Call: ["Decline"], Submit: "Decline contract", Danger: true },
    }[Mode];
</script>

<Modal Title={Contract.VehicleLabel} Text="Class {Contract.Class} contract" Width="76vh" Submit={Action.Submit} Danger={Action.Danger} Disabled={!!Action.Problem || Action.Invalid} {Busy} on:submit={Run} on:close>
    <div class="columns">
        <div class="card"><ContractFace {Contract}/></div>

        <div class="options">
            {#if Contract.Listed}
                <p class="heading">For sale at {Gne(Contract.Price)}</p>
                <p class="t-muted">Other players can buy this contract on the market. Take it off the market to start it, change the price or give it away.</p>
            {:else}
                <Segmented Label="What to do" Options={Modes} bind:Value={Mode}/>

                {#if Mode == "Start"}
                    {#if Contract.ScratchAllowed}
                        <div class="ways" role="radiogroup" aria-label="What to do with the car">
                            <button type="button" role="radio" aria-checked={!Vin} on:click={() => Vin = false}>
                                <b><i class="fas fa-flag-checkered" aria-hidden="true"></i>Deliver it</b>
                                <span>Bring the car to the buyer.</span>
                                <em>Pays {Payout(Contract.Reward)}</em>
                            </button>
                            <button type="button" role="radio" aria-checked={Vin} on:click={() => Vin = true}>
                                <b><i class="fas fa-fingerprint" aria-hidden="true"></i>Scratch the VIN</b>
                                <span>Keep the car. No payout.</span>
                                <em>Costs {Gne(Contract.ScratchPrice)} extra, paid during the job</em>
                            </button>
                        </div>
                    {/if}

                    <div>
                        <p class="heading">Crew</p>
                        <div class="crew">
                            {#each Crew as Member (Member.Cid)}
                                <span class:you={Member.Cid == State.Cid}>{Member.Cid == State.Cid ? "You" : Member.Name}</span>
                            {:else}
                                <span class="you">You</span>
                            {/each}
                        </div>
                        {#if !Others.length}<p class="t-muted hint">You go alone. Want help? Make a group in the Groups app first.</p>{/if}
                    </div>

                    <Costs Balance={State.Balance} Rows={[["Buy-in", Contract.BuyIn]]}/>
                {:else if Mode == "Sell"}
                    <Field Label="Price in GNE" Hint="From 1 to {Gne(State.MaxPrice)}. You can take it off the market until someone buys it.">
                        <!-- svelte-ignore a11y-autofocus -->
                        <input class="t-input" type="number" min="1" max={State.MaxPrice} step="1" autofocus placeholder="25" bind:value={Price}/>
                    </Field>
                {:else if Mode == "Give"}
                    <Field Label="Citizen ID" Hint="The contract is theirs right away. You can't undo this.">
                        <!-- svelte-ignore a11y-autofocus -->
                        <input class="t-input" maxlength="20" autofocus placeholder="2001" bind:value={Cid}/>
                    </Field>
                    {#if Others.length}
                        <div>
                            <p class="heading">Or pick someone from your group</p>
                            <div class="crew">
                                {#each Others as Member (Member.Cid)}
                                    <button type="button" class:you={Cid == Member.Cid} on:click={() => Cid = Member.Cid}>{Member.Name}</button>
                                {/each}
                            </div>
                        </div>
                    {/if}
                {:else}
                    <p class="heading">Throw this contract away?</p>
                    <p class="t-muted">You lose it for good and get nothing back.</p>
                {/if}

                {#if Action.Problem}<p class="problem"><i class="fas fa-lock" aria-hidden="true"></i>{Action.Problem}</p>{/if}
            {/if}
        </div>
    </div>
</Modal>

<style>
    .columns { display: grid; grid-template-columns: 25vh minmax(0, 1fr); gap: 2.2vh; }
    .card { height: 41vh; }
    .options { min-width: 0; display: flex; flex-direction: column; gap: 1.5vh; }

    .heading { font: 600 1.4vh var(--font); }
    .t-muted { line-height: 1.5; }
    .heading + .t-muted { margin-top: -.8vh; }

    .ways { display: grid; grid-template-columns: 1fr 1fr; gap: 1vh; }
    .ways button { display: flex; flex-direction: column; gap: .6vh; padding: 1.2vh; border: .1vh solid var(--line); border-radius: .4vh; text-align: left; font: 1.25vh/1.4 var(--font); color: var(--muted); background: transparent; cursor: pointer; transition: background .12s ease; }
    .ways button:hover { background: var(--card); }
    .ways b { display: flex; align-items: center; gap: .8vh; font-size: 1.4vh; color: var(--text); }
    .ways em { font-style: normal; font-weight: 600; color: var(--text); }
    .ways [aria-checked=true] { border-color: var(--accent); background: var(--accent-soft); }
    .ways [aria-checked=true] i { color: var(--accent); }

    .crew { display: flex; flex-wrap: wrap; gap: .6vh; margin-top: .8vh; }
    .crew > * { padding: .55vh 1vh; border: .1vh solid var(--line); border-radius: .4vh; font: 600 1.25vh var(--font); color: var(--text); background: var(--card); }
    .crew button { cursor: pointer; }
    .crew button:hover { background: var(--card-hover); }
    .crew .you { border-color: var(--accent); color: var(--accent); }
    .hint { margin-top: .8vh; }

    .problem { display: flex; align-items: center; gap: .9vh; font: 600 1.3vh var(--font); color: var(--warn); }
</style>
