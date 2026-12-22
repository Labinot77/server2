<script>
    // What you can do with a contract of your own.
    import ActionBar from "./ActionBar.svelte";
    import Costs from "./Costs.svelte";
    import { Gne, Now, Payout } from "./_boosting";

    export let Contract;
    export let State;
    export let Act;
    export let Show;
    export let Back;

    const Modes = ["Start", "Sell", "Give away", "Decline"];

    let Mode = "Start";
    let Vin = false, Price = null, Cid = "";

    const Do = (Event, Data) => Act(Event, { Id: Contract.Id, ...Data });
    const Start = async () => await Do("Start", { Vin }) && Show("Run");
    const Leave = async (Event, Data) => await Do(Event, Data) && Back();

    const Sell = async () => {
        if (await Do("Sell", { Price })) Mode = "Start"; // where it is when it comes off the market
    };

    const Focus = Input => Input.focus();

    const StartProblem = State => {
        if (State.Run) return "You already have an active job.";
        if (State.Group && !State.Group.IsLeader) return "Only the group leader can start.";
        if (Contract.BuyIn > State.Balance) return "You don't have enough GNE.";
    };

    $: Crew = State.Group ? State.Group.Members : [];
    $: Others = Crew.filter(Member => Member.Cid != State.Cid);
    $: Expired = Contract.Expire <= $Now && "This contract has expired.";
    $: Target = `${Cid}`.trim();
    $: TargetName = Others.find(Member => Member.Cid == Target)?.Name || Target;
    $: Ways = [
        { Id: false, Icon: "flag-checkered", Name: "Deliver the car", Text: "Bring it to the buyer.", Result: `Pays ${Payout(Contract.Reward)}` },
        { Id: true, Icon: "fingerprint", Name: "Scratch the VIN", Text: "Keep the car, no payout or XP.", Result: Contract.ScratchAllowed ? `Costs ${Gne(Contract.ScratchPrice)} during the job` : "Not possible for this contract" },
    ];
</script>

{#if Contract.Listed}
    <div class="body">
        <div>
            <p class="b-label">For sale at</p>
            <p class="price">{Gne(Contract.Price)}</p>
        </div>
        <p class="b-muted">Other players can buy this contract on the market. Take it off the market if you want to start it, change the price or give it away.</p>
    </div>
    <ActionBar Label="Take off the market" Secondary Action={() => Do("Unsell")}/>
{:else}
    <div class="modes" role="group" aria-label="What to do with this contract">
        {#each Modes as Name}
            <button type="button" class="b-choice" class:active={Mode == Name} aria-pressed={Mode == Name} on:click={() => Mode = Name}>{Name}</button>
        {/each}
    </div>

    {#if Mode == "Start"}
        <div class="body">
            <div class="ways" role="radiogroup" aria-label="What to do with the car">
                {#each Ways as Way}
                    <button type="button" class="way" class:active={Vin == Way.Id} role="radio" aria-checked={Vin == Way.Id} disabled={Way.Id && !Contract.ScratchAllowed} on:click={() => Vin = Way.Id}>
                        <i class="fas fa-{Way.Icon}" aria-hidden="true"></i>
                        <span class="b-name">{Way.Name}</span>
                        <span class="b-muted">{Way.Text}</span>
                        <span class="b-text">{Way.Result}</span>
                    </button>
                {/each}
            </div>

            <div class="split">
                <div>
                    <h3 class="b-label">Crew</h3>
                    <ul>
                        {#each Crew as Member (Member.Cid)}
                            <li class="b-text b-cut">{Member.Name}{#if Member.Cid == State.Cid}<span>(you)</span>{/if}</li>
                        {:else}
                            <li class="b-text">Only you</li>
                        {/each}
                    </ul>
                    {#if !Others.length}<p class="b-muted">Want help? Make a group in the Groups app first.</p>{/if}
                </div>
                <div>
                    <h3 class="b-label">Costs</h3>
                    <Costs Balance={State.Balance} Label="Buy-in" Amount={Contract.BuyIn}>
                        {#if Vin}<div><dt>Later, for the VIN</dt><dd>{Gne(Contract.ScratchPrice)}</dd></div>{/if}
                    </Costs>
                </div>
            </div>
        </div>
        <ActionBar Label={Contract.BuyIn ? `Start for ${Gne(Contract.BuyIn)}` : "Start job"} Problem={Expired || StartProblem(State)} Action={Start}/>
    {:else if Mode == "Sell"}
        <div class="body">
            <label>
                <span class="b-label">Price in GNE</span>
                <input class="b-input" type="number" min="1" max={State.MaxPrice} step="1" placeholder="25" use:Focus bind:value={Price}/>
            </label>
            <p class="b-muted">From 1 to {Gne(State.MaxPrice)}. You can take the contract off the market until someone buys it. It still expires at the same time.</p>
        </div>
        <ActionBar Label="Put on the market" Problem={Expired} Disabled={!Number.isInteger(Price) || Price < 1 || Price > State.MaxPrice} Action={Sell}/>
    {:else if Mode == "Give away"}
        <div class="body">
            <label>
                <span class="b-label">Citizen ID</span>
                <input class="b-input" maxlength="20" placeholder="2001" use:Focus bind:value={Cid}/>
            </label>
            {#if Others.length}
                <div>
                    <h3 class="b-label">Or pick someone from your group</h3>
                    <div class="people">
                        {#each Others as Member (Member.Cid)}
                            <button type="button" class="b-choice name" class:active={Target == Member.Cid} aria-pressed={Target == Member.Cid} on:click={() => Cid = Member.Cid}>{Member.Name}</button>
                        {/each}
                    </div>
                </div>
            {/if}
            <p class="b-muted">The player has to be in the city. The contract is theirs right away and you get nothing for it.</p>
        </div>
        <ActionBar Label="Give contract" Question="Give this contract to {TargetName}? You can't undo this." Yes="Give away" Problem={Expired} Disabled={!Target} Action={() => Leave("Transfer", { Cid: Target })}/>
    {:else}
        <div class="body">
            <div>
                <p class="b-name">Throw this contract away?</p>
                <p class="b-muted">You lose it for good and get nothing back. It frees up a place for another contract.</p>
            </div>
        </div>
        <ActionBar Label="Decline contract" Question="Decline this contract? You can't undo this." Yes="Decline" Danger Action={() => Leave("Decline")}/>
    {/if}
{/if}

<style>
    .modes { flex: none; display: grid; grid-template-columns: repeat(4, 1fr); gap: var(--gap-2); padding: var(--gap-4) var(--gap-6); border-bottom: .1vh solid var(--line); }
    .body { display: flex; flex-direction: column; gap: var(--gap-6); padding: var(--gap-6); }
    .price { margin-top: var(--gap-1); font: 400 var(--size-xxl)/1.2 var(--mono); }

    .ways, .split { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: var(--gap-4); }
    .split { gap: var(--gap-8); }
    .way { position: relative; display: flex; flex-direction: column; padding: var(--gap-4); border: .1vh solid var(--line); border-radius: var(--radius); text-align: left; background: transparent; cursor: pointer; transition: background .12s ease, border-color .12s ease; }
    .way:hover:enabled { border-color: var(--line-strong); background: var(--card); }
    .way.active, .way.active:hover { border-color: var(--accent); background: var(--accent-soft); }
    .way:disabled { opacity: .55; }
    .way .b-text { margin-top: var(--gap-2); font-weight: 500; }
    .way i { position: absolute; right: var(--gap-4); top: var(--gap-4); font-size: var(--size-l); color: var(--muted); }
    .way.active i { color: var(--accent); }

    ul { list-style: none; }
    li { min-height: 3.2vh; line-height: 3.2vh; border-bottom: .1vh solid var(--line); }
    li:last-child { border-bottom: none; }
    li span { margin-left: var(--gap-1); color: var(--muted); }
    h3 { margin-bottom: var(--gap-1); }

    label { display: block; }
    label .b-label { display: block; margin-bottom: var(--gap-2); }
    .people { display: flex; flex-wrap: wrap; gap: var(--gap-2); margin-top: var(--gap-2); }
    .name { text-transform: none; letter-spacing: 0; font-size: var(--size-m); }
</style>
