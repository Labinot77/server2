<script>
    import { onDestroy, onMount, tick } from "svelte";
    import AppContainer from "../components/AppContainer.svelte";
    import ContractPage from "./ContractPage.svelte";
    import History from "./History.svelte";
    import Home from "./Home.svelte";
    import Levels from "./Levels.svelte";
    import Market from "./Market.svelte";
    import Message from "./Message.svelte";
    import NavBar from "./NavBar.svelte";
    import RunPage from "./RunPage.svelte";
    import Unlocks from "./Unlocks.svelte";
    import { Notify, OnEvent } from "../../../../utils/Utils";
    import { Call, ToList } from "../components/AppHelpers";
    import { Now, SyncClock } from "./_boosting";
    import "./boosting.css";

    let Tab = "Home";
    let Detail = false; // page on top of the tab: { Page: "Contract" | "Run", Id }. The tab stays mounted, so Back finds its scroll and filters as they were
    let Opener;         // gets the focus back
    let State = false, Failed = false;
    let Updates = 0; // changes when History has to reload
    let UpdateTimer, LastDue = 0;

    const Go = NewTab => {
        Tab = NewTab;
        Detail = false;
    };

    const Show = (Page, Id) => {
        if (!Detail) Opener = document.activeElement;
        Detail = { Page, Id };
    };

    const Back = async () => {
        Detail = false;
        await tick();
        Opener?.focus({ preventScroll: true });
    };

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
</script>

<AppContainer class="t-app" AppId="Boosting" App="Boosting">
    <div class="boosting">
        {#if State}
            <NavBar {State} {Tab} {Go}/>

            <main>
                <div class="tab" class:covered={Detail}>
                    {#if Tab == "Home"}
                        <Home {State} {Go} {Show}/>
                    {:else if Tab == "Market"}
                        <Market {State} {Show}/>
                    {:else if Tab == "Unlocks"}
                        <Unlocks {State} {Act} {Show}/>
                    {:else if Tab == "Levels"}
                        <Levels {State}/>
                    {:else}
                        {#key Tab}<History {Updates} Kind={Tab == "Market history" ? "market" : "contract"}/>{/key}
                    {/if}
                </div>

                {#if Detail.Page == "Run"}
                    <RunPage {State} {Act} {Go} {Back} From={Tab}/>
                {:else if Detail}
                    {#key Detail.Id}<ContractPage Id={Detail.Id} {State} {Act} {Show} {Back} From={Tab}/>{/key}
                {/if}
            </main>
        {:else if Failed}
            <Message Icon="exclamation-triangle" Title="Couldn't load your contracts" Text="Something went wrong. Try again in a moment.">
                <button type="button" class="b-btn" on:click={Load}>Try again</button>
            </Message>
        {:else}
            <Message Loading Title="Loading contracts"/>
        {/if}
    </div>
</AppContainer>

<style>
    .boosting { box-sizing: border-box; height: calc(100% - 3vh); display: flex; flex-direction: column; font-family: var(--font); color: var(--text); background: radial-gradient(ellipse at 50% 60%, rgba(12, 60, 54, .38) 0%, transparent 70%), var(--bg); }
    main { position: relative; flex: 1; min-height: 0; }
    .tab { position: absolute; inset: 0; }
    .covered { visibility: hidden; }
</style>
