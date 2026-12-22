<script>
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import Facts from "../components/Facts.svelte";
    import ListRow from "../components/ListRow.svelte";
    import SearchField from "../components/SearchField.svelte";
    import Segmented from "../components/Segmented.svelte";
    import SplitView from "../components/SplitView.svelte";
    import BuyModal from "./BuyModal.svelte";
    import { HouseCategoryIcons } from "../../../../config";
    import { Matches, Money } from "../components/AppHelpers";
    import { Categories, CategoryLabel, ClassLabel, DistanceLabel, InteriorLabel, PlaceLabel, SetGPS, ZoneLabel } from "./_property";

    export let Houses = [];
    export let Balance = false;
    export let Reload;
    export let OnPurchased;

    const Sorts = {
        "Price: low to high": (A, B) => A.Price - B.Price,
        "Price: high to low": (A, B) => B.Price - A.Price,
        "Nearest first": (A, B) => A.Distance - B.Distance,
    };

    let Query = "", Category = "All", Sort = "Price: low to high";
    let SelectedId = false;
    let Buying = false;

    const ClearFilters = () => { Query = ""; Category = "All"; };

    $: Shown = Houses
        .filter(House => (Category == "All" || House.Category == Category) && Matches(`${House.Adress} ${ZoneLabel(House)}`, Query))
        .sort(Sorts[Sort]);
    $: Selected = Shown.find(House => House.Id == SelectedId) || Shown[0];
    $: Shortage = Selected && typeof Balance == "number" ? Selected.Price - Balance : 0;
</script>

<SplitView>
    <svelte:fragment slot="main">
        <div class="tools">
            <div class="line">
                <SearchField bind:Value={Query} Placeholder="Search by address or area"/>
                <select class="t-input" aria-label="Sort" bind:value={Sort}>
                    {#each Object.keys(Sorts) as Name}<option value={Name}>{Name}</option>{/each}
                </select>
            </div>
            <div class="line">
                <Segmented Label="Category" Options={Categories} bind:Value={Category}/>
                <span class="t-muted count">{Shown.length} for sale</span>
            </div>
        </div>

        <div class="list t-scroll">
            {#each Shown as House (House.Id)}
                <ListRow Icon={HouseCategoryIcons[House.Category] || "home"} Title={House.Adress} Text="{PlaceLabel(House)} · {ClassLabel(House)}"
                    Selected={House == Selected} on:click={() => SelectedId = House.Id}>
                    <b class="price">{Money(House.Price)}</b>
                </ListRow>
            {:else}
                {#if Houses.length > 0}
                    <EmptyState Icon="search" Title="No matches" Text="No listed house fits this search.">
                        <button class="t-btn ghost" on:click={ClearFilters}>Clear filters</button>
                    </EmptyState>
                {:else}
                    <EmptyState Icon="home" Title="Nothing for sale right now" Text="Realtors list new houses here. Check back later."/>
                {/if}
            {/each}
        </div>
    </svelte:fragment>

    <svelte:fragment slot="side">
        {#if Selected}
            <div class="detail t-scroll">
                <div class="hero"><i class="fas fa-{HouseCategoryIcons[Selected.Category] || 'home'}"></i></div>
                <div>
                    <p class="address">{Selected.Adress}</p>
                    <p class="t-muted"><i class="fas fa-map-marker-alt"></i> {ZoneLabel(Selected)}, {DistanceLabel(Selected)} away</p>
                </div>
                <Facts Items={[
                    ["Type", CategoryLabel(Selected)],
                    ["Class", ClassLabel(Selected)],
                    ["Interior", InteriorLabel(Selected)],
                    ["Garage", Selected.Garage ? "Included" : "None"],
                ]}/>
            </div>
            <div class="buy">
                <div class="total">
                    <p class="amount">{Money(Selected.Price)}</p>
                    {#if Shortage > 0}<p class="short">{Money(Shortage)} more needed</p>{/if}
                </div>
                <div class="line">
                    <ActionButton class="ghost" Icon="location-arrow" Label="Set GPS" Action={() => SetGPS(Selected.Coords)}/>
                    <button class="t-btn grow" on:click={() => Buying = Selected}>Buy</button>
                </div>
            </div>
        {:else}
            <EmptyState Icon="home" Title="Nothing to show" Text="The details of a listed house show up here."/>
        {/if}
    </svelte:fragment>
</SplitView>

{#if Buying}
    <!-- Follows the list, so a changed price shows before the next try. -->
    <BuyModal House={Houses.find(House => House.DbId == Buying.DbId) || Buying} {Balance} {Reload} {OnPurchased} on:close={() => Buying = false}/>
{/if}

<style>
    .tools { flex: none; display: flex; flex-direction: column; gap: 1.2vh; padding: 1.8vh 2vh 1.4vh; }
    .line { display: flex; align-items: center; gap: 1.2vh; }
    .tools select { width: 20vh; }
    .count { margin-left: auto; }

    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .7vh; padding: 0 2vh 2vh; }
    .price { font-size: 1.55vh; }

    .detail { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1.6vh; padding: 2vh; }

    /* No photos of the houses exist, so a quiet street-map pattern with the category icon */
    .hero {
        flex: none;
        display: flex;
        align-items: center;
        justify-content: center;
        height: 14vh;
        border-radius: 1vh;
        font-size: 4.6vh;
        color: var(--accent);
        background:
            repeating-linear-gradient(28deg, transparent 0 3.4vh, rgba(255, 255, 255, .05) 3.4vh 3.7vh),
            repeating-linear-gradient(118deg, transparent 0 5.2vh, rgba(255, 255, 255, .05) 5.2vh 5.5vh),
            linear-gradient(160deg, #1f3a2b, #15201b);
    }

    .address { margin-bottom: .5vh; font-family: var(--font); font-weight: 700; font-size: 2vh; line-height: 1.25; overflow-wrap: anywhere; }

    .buy { flex: none; display: flex; flex-direction: column; gap: 1.3vh; padding: 1.6vh 2vh 2vh; border-top: .1vh solid var(--line); }
    .total { display: flex; align-items: baseline; justify-content: space-between; gap: 1vh; }
    .amount { font-family: var(--font); font-weight: 700; font-size: 2.6vh; }
    .short { font-family: var(--font); font-size: 1.3vh; color: var(--warn); }
    .grow { flex: 1; }
</style>
