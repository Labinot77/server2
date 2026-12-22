<script>
    import { onMount } from "svelte";
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import Facts from "../components/Facts.svelte";
    import SearchField from "../components/SearchField.svelte";
    import SplitView from "../components/SplitView.svelte";
    import Switch from "../components/Switch.svelte";
    import RealtorModals from "./RealtorModals.svelte";
    import { HouseCategoryIcons } from "../../../../config";
    import { Notify } from "../../../../utils/Utils";
    import { Call, Matches, Money } from "../components/AppHelpers";
    import { CategoryLabel, ClassLabel, InteriorLabel, SetGPS, ZoneLabel } from "./_property";

    export let Unsold = [];
    export let Reload;
    export let OpenPlacement;

    let Query = "";
    let Current = false;
    let Checking = true;
    let Action = false;    // open modal: Edit | Sell | Delete | Create
    let Switching = false; // DbId whose "For sale" switch is saving

    const LoadCurrent = async () => {
        Current = await Call("Property/GetCurrent");
        Checking = false;
    };

    const ReloadAll = () => Promise.all([Reload(), LoadCurrent()]);

    const SetListed = async House => {
        Switching = House.DbId;
        const Result = await Call("Property/SetListed", { DbId: House.DbId, State: !House.Selling });
        if (Result?.Success) await ReloadAll();
        else Notify("Property", Result?.Msg || "Couldn't change the listing.");
        Switching = false;
    };

    onMount(LoadCurrent);

    // The list comes from the server, so its price and listing are newer than what the client knows about this house.
    $: Here = Current && { ...Current, ...Unsold.find(House => House.DbId == Current.DbId) };
    $: Shown = Unsold.filter(House => Matches(`${House.Adress} ${ZoneLabel(House)} ${CategoryLabel(House)}`, Query)).sort((A, B) => `${A.Adress}`.localeCompare(`${B.Adress}`));
    $: ListedCount = Unsold.filter(House => House.Selling).length;
</script>

<SplitView Columns="44vh minmax(0, 1fr)" SideFirst>
    <div class="side t-scroll" slot="side">
        <div class="head">
            <p class="t-title">Current location</p>
            <ActionButton class="ghost" Icon="sync-alt" Title="Check again" Action={LoadCurrent}/>
        </div>

        {#if Here}
            <div>
                <p class="address">{Here.Adress}</p>
                <p class="t-muted">{Here.Owned ? "Sold, has an owner" : Here.Selling ? "Listed for sale" : "Not listed"}</p>
            </div>
            <Facts Items={[
                ["Price", Here.Price > 0 ? Money(Here.Price) : "Not set"],
                ["Interior", InteriorLabel(Here)],
                ["Class", ClassLabel(Here)],
                ["Type", CategoryLabel(Here)],
            ]}/>
            <div class="actions">
                <button class="t-btn wide" on:click={() => Action = "Edit"}><i class="fas fa-tag"></i>{Here.Mlo ? "Set price" : "Set interior and price"}</button>
                <button class="t-btn ghost" disabled={Here.Owned || !(Here.Price > 0)} on:click={() => Action = "Sell"}><i class="fas fa-handshake"></i>Sell to a citizen</button>
                <ActionButton class="ghost" Icon="map-pin" Label="Edit placement" Action={() => OpenPlacement(Here.Id)}/>
                <button class="t-btn ghost delete wide" on:click={() => Action = "Delete"}><i class="fas fa-trash"></i>Delete location</button>
            </div>
            {#if Here.Owned}
                <p class="t-muted">This house already has an owner, so it can't be sold.</p>
            {:else if !(Here.Price > 0)}
                <p class="t-muted">Set a price before you sell or list this house.</p>
            {/if}
        {:else}
            <p class="t-muted">{Checking ? "Checking where you are" : "No property here. Stand at the front door of a house and check again."}</p>
        {/if}

        <div class="add">
            <p class="t-title">New location</p>
            <p class="t-muted">Stand at the front door of a building to add it. The business pays for it.</p>
            <button class="t-btn ghost" on:click={() => Action = "Create"}><i class="fas fa-plus"></i>Add location here</button>
        </div>
    </div>

    <svelte:fragment slot="main">
        <div class="tools">
            <SearchField bind:Value={Query} Placeholder="Search unsold houses"/>
            <span class="t-muted">{ListedCount} of {Unsold.length} for sale</span>
        </div>

        {#if Shown.length > 0}
            <div class="table t-scroll">
                <div class="tr th"><span>Address</span><span>Type</span><span class="num">Price</span><span></span><span>For sale</span></div>
                {#each Shown as House (House.DbId)}
                    <div class="tr">
                        <div class="cell">
                            <i class="fas fa-{HouseCategoryIcons[House.Category] || 'home'}"></i>
                            <div>
                                <p class="t-text" title={House.Adress}>{House.Adress}</p>
                                <p class="t-muted">{ZoneLabel(House)}</p>
                            </div>
                        </div>
                        <div>
                            <p class="t-text">{InteriorLabel(House)}</p>
                            <p class="t-muted">{ClassLabel(House)}</p>
                        </div>
                        <span class="num" class:unset={!(House.Price > 0)}>{House.Price > 0 ? Money(House.Price) : "No price"}</span>
                        <ActionButton class="ghost" Icon="location-arrow" Title="Set GPS" Action={() => SetGPS(House.Coords)}/>
                        <Switch Label="For sale: {House.Adress}" ShowLabel={false} Checked={House.Selling} Disabled={Switching !== false} on:click={() => SetListed(House)}/>
                    </div>
                {/each}
            </div>
        {:else if Unsold.length > 0}
            <EmptyState Icon="search" Title="No matches" Text="No unsold house fits this search."/>
        {:else}
            <EmptyState Icon="home" Title="Every house is sold" Text="Add a location to have something to sell."/>
        {/if}
    </svelte:fragment>
</SplitView>

{#if Action}
    <RealtorModals {Action} House={Here} Reload={ReloadAll} on:close={() => Action = false}/>
{/if}

<style>
    .side { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1.5vh; padding: 2vh; }
    .head { display: flex; align-items: center; justify-content: space-between; }
    .t-title { font-size: 1.6vh; }
    .address { margin-bottom: .3vh; font-family: var(--font); font-weight: 700; font-size: 1.8vh; line-height: 1.25; overflow-wrap: anywhere; }
    .side .t-muted { line-height: 1.45; }

    .actions { display: grid; grid-template-columns: 1fr 1fr; gap: .8vh; }
    .actions .wide { grid-column: span 2; }
    .delete { color: #ff9d9d; }

    .add { margin-top: auto; display: flex; flex-direction: column; gap: .9vh; padding-top: 1.8vh; border-top: .1vh solid var(--line); }

    .tools { flex: none; display: flex; align-items: center; gap: 1.6vh; padding: 1.8vh 2vh 1vh; }

    .table { flex: 1; min-height: 0; padding: 0 2vh 2vh; font-family: var(--font); font-size: 1.4vh; }
    .tr { display: grid; grid-template-columns: minmax(0, 2.2fr) minmax(0, 1.3fr) 11vh 3.7vh 6vh; align-items: center; gap: 1.4vh; padding: .9vh .8vh; border-bottom: .1vh solid var(--line); }
    .tr p { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .tr .t-muted { margin-top: .2vh; font-size: 1.2vh; }
    .tr :global([role="switch"]) { justify-self: center; }
    .th { position: sticky; top: 0; z-index: 1; font-weight: 600; font-size: 1.2vh; color: var(--muted); background: var(--bg); }
    .cell { min-width: 0; display: flex; align-items: center; gap: 1.2vh; }
    .cell > i { width: 2vh; text-align: center; font-size: 1.5vh; color: var(--accent); }
    .cell > div { min-width: 0; }
    .num { text-align: right; font-weight: 600; font-variant-numeric: tabular-nums; }
    .th .num { font-weight: inherit; }
    .unset { font-weight: 400; color: var(--warn); }
</style>
