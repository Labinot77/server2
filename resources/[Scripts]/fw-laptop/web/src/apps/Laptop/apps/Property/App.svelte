<script>
    import { onMount } from "svelte";
    import AppContainer from "../components/AppContainer.svelte";
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import TabBar from "../components/TabBar.svelte";
    import Listings from "./Listings.svelte";
    import MyProperties from "./MyProperties.svelte";
    import PlacementModal from "./PlacementModal.svelte";
    import Realtor from "./Realtor.svelte";
    import { Notify } from "../../../../utils/Utils";
    import { Call, Money, ToList } from "../components/AppHelpers";

    let Tab = "Listed houses";
    let Data = false;
    let Failed = false;
    let SelectedMine = false; // house Id or "apartment"
    let BoughtId = false;     // shows "it's yours" on that house
    let Placement = false;    // { Id, Adress, Mlo } being edited

    const Load = async () => {
        Failed = false;
        const Result = await Call("Property/GetData");
        if (Result) Data = { ...Result, Listed: ToList(Result.Listed), Mine: ToList(Result.Mine), Unsold: ToList(Result.Unsold) };
        else if (Data) Notify("Property", "Couldn't refresh the properties.");
        else Failed = true;
    };

    const OnPurchased = async House => {
        BoughtId = SelectedMine = House.Id;
        await Load();
        if (!Data.Mine.some(Mine => Mine.Id == House.Id)) Notify("Property", `You bought ${House.Adress}.`, true); // the list is behind
        Tab = "My properties";
    };

    // Id = false: the house the player is at.
    const OpenPlacement = async Id => {
        Placement = await Call("Property/CanEdit", Id ? { Id } : {});
        if (!Placement) Notify("Property", "You must be near the property to do this.");
    };

    const SetLocked = (Id, Locked) => {
        Data.Mine = Data.Mine.map(House => House.Id == Id ? { ...House, Locked } : House);
    };

    onMount(Load);

    $: Tabs = [
        { Id: "Listed houses", Icon: "store", Count: Data?.Listed?.length },
        { Id: "My properties", Icon: "key", Count: Data?.Mine?.length },
        ...(Data?.IsRealtor ? [{ Id: "Realtor", Icon: "briefcase" }] : []),
    ];
</script>

<AppContainer class="t-app" AppId="Property" App="Property" style="--accent: #5ee08a; --accent-soft: rgba(94, 224, 138, .13);">
    <div class="property">
        {#if Data}
            <TabBar {Tabs} bind:Active={Tab}>
                {#if typeof Data.Balance == "number"}
                    <div class="balance" title="Your bank account">
                        <i class="fas fa-wallet"></i>
                        <span class="t-muted">Bank</span>
                        <b>{Money(Data.Balance)}</b>
                    </div>
                {/if}
                <ActionButton class="ghost" Icon="sync-alt" Title="Refresh" Action={Load}/>
            </TabBar>

            {#if Tab == "Listed houses"}
                <Listings Houses={Data.Listed} Balance={Data.Balance} Reload={Load} {OnPurchased}/>
            {:else if Tab == "My properties"}
                <MyProperties {Data} {BoughtId} {OpenPlacement} {SetLocked} bind:SelectedId={SelectedMine} Browse={() => Tab = "Listed houses"}/>
            {:else}
                <Realtor Unsold={Data.Unsold} Reload={Load} {OpenPlacement}/>
            {/if}

            {#if Placement}
                <PlacementModal House={Placement} IsRealtor={Data.IsRealtor} on:close={() => Placement = false}/>
            {/if}
        {:else if Failed}
            <EmptyState Icon="exclamation-triangle" Title="Couldn't load the properties" Text="Something went wrong. Try again in a moment.">
                <button class="t-btn" on:click={Load}>Try again</button>
            </EmptyState>
        {:else}
            <EmptyState Loading Title="Loading properties"/>
        {/if}
    </div>
</AppContainer>

<style>
    .property { position: relative; box-sizing: border-box; height: calc(100% - 3vh); display: flex; flex-direction: column; }

    .balance { display: flex; align-items: center; gap: .8vh; font-family: var(--font); }
    .balance i { font-size: 1.4vh; color: var(--accent); }
    .balance b { font-size: 1.5vh; }
</style>
