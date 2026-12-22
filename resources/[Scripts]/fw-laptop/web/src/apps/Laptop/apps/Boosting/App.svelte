<script>
    import { onDestroy, onMount } from "svelte";
    import AppContainer from "../components/AppContainer.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import TabBar from "../components/TabBar.svelte";
    import Contracts from "./Contracts.svelte";
    import History from "./History.svelte";
    import LevelProgress from "./LevelProgress.svelte";
    import Levels from "./Levels.svelte";
    import Market from "./Market.svelte";
    import { Notify, OnEvent } from "../../../../utils/Utils";
    import { Call, ToList } from "../components/AppHelpers";
    import { Gne, Now, SyncClock } from "./_boosting";

    let Tab = "Contracts";
    let State = false, Failed = false;
    let Updates = 0; // changes when History has to reload
    let UpdateTimer, LastDue = 0;

    // Replies can arrive out of order: an older one never replaces a newer one.
    const Apply = New => {
        if (!New || New.Now < State.Now) return;
        SyncClock(New.Now);
        State = {
            ...New,
            Levels: ToList(New.Levels), Cards: ToList(New.Cards), Contracts: ToList(New.Contracts), Market: ToList(New.Market),
            Group: New.Group && { ...New.Group, Members: ToList(New.Group.Members) },
            Run: New.Run && { ...New.Run, Steps: ToList(New.Run.Steps), Members: ToList(New.Run.Members) },
        };
    };

    const Load = async () => {
        Failed = false;
        const Result = await Call("Boosting/GetState");
        if (Result?.Levels) Apply(Result);
        else Failed = !State;
    };

    // Runs an action and returns if it worked. Quiet = no message when it did.
    const Act = async (Event, Data = {}, Quiet = false) => {
        const Result = await Call(`Boosting/${Event}`, Data);
        const Success = !!Result?.Success;
        Apply(Result?.State);
        if (!Success) Notify("Boosting", Result?.Msg || "Something went wrong. Try again.");
        else if (Result.Msg && !Quiet) Notify("Boosting", Result.Msg, true);
        return Success;
    };

    const OnDue = Time => {
        if (!State.NextAt || Time < State.NextAt || Time - LastDue < 5000) return;
        LastDue = Time;
        Load();
    };

    OnEvent("Boosting/Update", () => {
        clearTimeout(UpdateTimer);
        UpdateTimer = setTimeout(() => {
            Updates++;
            Load();
        }, 200);
    });

    onMount(Load);
    onDestroy(() => clearTimeout(UpdateTimer));

    $: OnDue($Now); // the timer ran out: get the new cards
    $: Tabs = [
        { Id: "Contracts", Icon: "layer-group" },
        { Id: "Market", Icon: "store", Count: State ? State.Market.length : undefined },
        { Id: "History", Icon: "history" },
        { Id: "Levels", Icon: "signal" },
    ];
</script>

<AppContainer class="t-app" AppId="Boosting" App="Boosting" style="--accent: #3df0b0; --accent-soft: rgba(61, 240, 176, .1); --ink: #03130e;
    --bg: #050d0c; --panel: #081412; --card: #0d1e1b; --card-hover: #13302a; --line: rgba(130, 255, 215, .11); --muted: #8aa79f;
    --mono: 'Cascadia Mono', Consolas, 'JetBrains Mono', 'DejaVu Sans Mono', monospace;">
    <div class="boosting">
        {#if State}
            <div class="bar">
                <TabBar {Tabs} bind:Active={Tab}>
                    <LevelProgress Level={State.Level} on:click={() => Tab = "Levels"}/>
                    <span class="balance" title="Your balance"><i class="fas fa-coins" aria-hidden="true"></i>{Gne(State.Balance)}</span>
                </TabBar>
            </div>

            {#if Tab == "Contracts"}
                <Contracts {State} {Act}/>
            {:else if Tab == "Market"}
                <Market {State} {Act}/>
            {:else if Tab == "History"}
                <History {Updates}/>
            {:else}
                <Levels {State}/>
            {/if}
        {:else if Failed}
            <EmptyState Icon="exclamation-triangle" Title="Couldn't load your contracts" Text="Something went wrong. Try again in a moment.">
                <button class="t-btn" on:click={Load}>Try again</button>
            </EmptyState>
        {:else}
            <EmptyState Loading Title="Loading contracts"/>
        {/if}
    </div>
</AppContainer>

<style>
    .boosting {
        position: relative;
        box-sizing: border-box;
        height: calc(100% - 3vh);
        display: flex;
        flex-direction: column;
        background: radial-gradient(ellipse at 32% 58%, #0b2621 0%, transparent 62%);
    }
    /* Squarer than the other apps, to match the cards */
    .boosting :global(.t-btn), .boosting :global(.t-input), .boosting :global(.segmented), .boosting :global(.segmented button), .boosting :global(form[role=dialog]) { border-radius: .4vh; }

    .bar { flex: none; --font: var(--mono); }
    .balance { display: flex; align-items: center; gap: .9vh; padding-left: 1.6vh; border-left: .1vh solid var(--line); line-height: 2.8vh; font: 700 1.45vh/2.8vh var(--mono); white-space: nowrap; }
    .balance i { color: var(--accent); }
</style>
