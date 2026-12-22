<script>
    // The job you're on.
    import Modal from "../components/Modal.svelte";
    import ClassBadge from "./ClassBadge.svelte";
    import { ClassStyle, Countdown, Now } from "./_boosting";

    export let Run;
    export let Cid;
    export let Act;

    let Confirming = false, Busy = false;

    const Cancel = async () => {
        Busy = true;
        await Act("Cancel");
        Busy = Confirming = false;
    };

    $: Left = Run.EndsAt - $Now;
    $: Crew = Run.Members.map(Member => Member.Cid == Cid ? "you" : Member.Name).join(", ");
</script>

<section style={ClassStyle(Run.Class)}>
    <div class="head">
        <ClassBadge Class={Run.Class} Size={3.8}/>
        <div class="name">
            <b title={Run.VehicleLabel}>{Run.VehicleLabel}</b>
            <small>{Run.Vin ? "VIN scratch, you keep the car" : "Delivery"}</small>
        </div>
        <span class="time" class:low={Left < 300000}><small>Time left</small>{Countdown(Left)}</span>
    </div>

    <ol>
        {#each Run.Steps as Step, Index}
            {@const Done = Index + 1 < Run.Step}
            {@const Active = Index + 1 == Run.Step}
            <li class:done={Done} class:active={Active} aria-current={Active ? "step" : null}>
                <i class="fas fa-{Done ? 'check' : Active ? 'caret-right' : 'minus'}" aria-hidden="true"></i>
                <span>{Step.Title}</span>
                {#if Step.RequiredProgress > 1}<em>{Done ? Step.RequiredProgress : Step.Progress} / {Step.RequiredProgress}</em>{/if}
            </li>
        {/each}
    </ol>

    <div class="foot">
        <small title={Crew}>Crew: {Crew}</small>
        {#if Run.IsLeader}<button type="button" class="t-btn ghost" on:click={() => Confirming = true}>Stop job</button>{/if}
    </div>
</section>

{#if Confirming}
    <Modal Title="Stop this job?" Text={Run.VehicleLabel} Width="40vh" Submit="Stop job" Danger {Busy} on:submit={Cancel} on:close={() => Confirming = false}>
        <p class="t-muted">You get the buy-in back, but the contract is gone. The job ends for the whole crew.</p>
    </Modal>
{/if}

<style>
    section { flex: none; padding: 1.6vh 1.8vh; border-bottom: .1vh solid var(--line); background: linear-gradient(180deg, rgba(var(--class), .16), rgba(var(--class), .03)); }
    .head { display: flex; align-items: center; gap: 1.1vh; }
    .name { flex: 1; min-width: 0; }
    .name b { display: block; font: 700 1.45vh/1.3 var(--font); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    small { font: 1.2vh/1.4 var(--font); color: var(--muted); }
    .time { flex: none; text-align: right; font: 700 1.5vh/1.2 var(--mono); }
    .time small { display: block; }
    .time.low { color: var(--bad); }

    ol { list-style: none; margin: 1.2vh 0; }
    li { display: flex; align-items: center; gap: .9vh; padding: .75vh .9vh; border-left: .2vh solid var(--line); font: 1.3vh/1.35 var(--font); color: var(--muted); }
    li span { flex: 1; min-width: 0; }
    li i { width: 1.3vh; font-size: 1.1vh; text-align: center; }
    li em { flex: none; font: 600 1.2vh var(--mono); }
    .done { border-color: rgba(var(--class), .5); }
    .done i { color: rgb(var(--class)); }
    .active { border-color: rgb(var(--class)); font-weight: 600; color: var(--text); background: rgba(var(--class), .13); }

    .foot { display: flex; align-items: center; justify-content: space-between; gap: 1vh; min-height: 3vh; }
    .foot small { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .foot .t-btn { flex: none; padding: .65vh 1vh; font-size: 1.2vh; }
    .t-muted { line-height: 1.5; }
</style>
