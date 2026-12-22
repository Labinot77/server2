<script>
    // The job you're on.
    import ActionBar from "./ActionBar.svelte";
    import DetailPage from "./DetailPage.svelte";
    import Message from "./Message.svelte";
    import VehiclePanel from "./VehiclePanel.svelte";
    import { ClassStyle, Countdown, Now, Payout } from "./_boosting";

    export let State;
    export let Act;
    export let Go;
    export let Back;
    export let From;

    const Stop = async () => await Act("Cancel") && Go("Home");

    $: ({ Run } = State);
    $: Left = Run.EndsAt - $Now;
    $: Contract = State.Contracts.find(Contract => Contract.Id == Run.Id); // only the leader has it
    $: Facts = Run && [
        ["Job", Run.Vin ? "VIN scratch" : "Delivery"],
        ...(Contract ? [["Pays", Run.Vin ? "Nothing" : Payout(Contract.Reward)], ["XP", Run.Vin ? "None" : `+${Contract.Xp}`]] : []),
        ...Run.Members.map((Member, Index) => [Index ? "Crew" : "Leader", Member.Cid == State.Cid ? "You" : Member.Name]),
    ];
</script>

<DetailPage {Back} {From}>
    {#if Run}
        <VehiclePanel Item={Run} Text={Run.Vin ? "Scratch the VIN and the car is yours" : "Deliver the car to the buyer"} {Facts}/>

        <section class="b-panel" style={ClassStyle(Run.Class)}>
            <div class="top">
                <div>
                    <p class="b-label">Active job</p>
                    <h2 class="b-title">Step {Run.Step} of {Run.Steps.length}</h2>
                </div>
                <div class="time" class:low={Left < 300000}>
                    <p class="b-label">Time left</p>
                    <p class="b-title">{Countdown(Left)}</p>
                </div>
            </div>

            <ol>
                {#each Run.Steps as Step, Index}
                    {@const Done = Index + 1 < Run.Step}
                    {@const Active = Index + 1 == Run.Step}
                    <li class:done={Done} class:active={Active} aria-current={Active ? "step" : null}>
                        <span class="mark">{#if Done}<i class="fas fa-check" aria-hidden="true"></i>{:else}{Index + 1}{/if}</span>
                        <span class="text">{Step.Title}</span>
                        {#if Step.RequiredProgress > 1}<span class="b-num">{Done ? Step.RequiredProgress : Step.Progress} / {Step.RequiredProgress}</span>{/if}
                    </li>
                {/each}
            </ol>

            {#if Run.IsLeader}
                <ActionBar Label="Stop job" Question="Stop it for the whole crew? You get the buy-in back, but the contract is gone." Yes="Stop job" No="Keep going" Danger Action={Stop}/>
            {/if}
        </section>
    {:else}
        <section class="b-panel alone">
            <Message Icon="flag-checkered" Title="This job has ended" Text="You can find the result in your contract history.">
                <button type="button" class="b-btn secondary" on:click={() => Go("Contract history")}>Contract history</button>
                <button type="button" class="b-btn" on:click={Back}>Back to {From}</button>
            </Message>
        </section>
    {/if}
</DetailPage>

<style>
    section { display: flex; flex-direction: column; min-width: 0; }
    .alone { grid-column: 1 / -1; }
    .top { display: flex; justify-content: space-between; padding: var(--gap-4) var(--gap-6); border-bottom: .1vh solid var(--line); }
    .time { text-align: right; }
    .low .b-title { color: var(--bad); }

    ol { list-style: none; padding: var(--gap-4) var(--gap-6); display: flex; flex-direction: column; gap: var(--gap-2); }
    li { display: flex; align-items: center; gap: var(--gap-4); min-height: 5.2vh; padding: 0 var(--gap-4) 0 var(--gap-3); border: .1vh solid transparent; border-radius: var(--radius); font: 400 var(--size-m)/1.4 var(--font); color: var(--muted); }
    .text { flex: 1; }
    .mark { flex: none; width: var(--control-small); height: var(--control-small); box-sizing: border-box; display: flex; align-items: center; justify-content: center; border: .1vh solid var(--line-strong); border-radius: var(--radius); font: 400 var(--size-s)/1 var(--mono); }
    .done .mark { border-color: var(--accent); color: var(--accent); }
    .active { border-color: var(--accent); font-weight: 600; color: var(--text); background: var(--accent-soft); }
    .active .mark { border-color: var(--accent); color: var(--ink); background: var(--accent); }
</style>
