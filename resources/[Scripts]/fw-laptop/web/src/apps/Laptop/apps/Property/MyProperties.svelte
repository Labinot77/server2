<script>
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import Facts from "../components/Facts.svelte";
    import ListRow from "../components/ListRow.svelte";
    import SplitView from "../components/SplitView.svelte";
    import KeysCard from "./KeysCard.svelte";
    import { HouseCategoryIcons } from "../../../../config";
    import { Notify } from "../../../../utils/Utils";
    import { Call } from "../components/AppHelpers";
    import { CategoryLabel, ClassLabel, DistanceLabel, InteriorLabel, PlaceLabel, SetGPS, ZoneLabel } from "./_property";

    export let Data;
    export let SelectedId = false;
    export let BoughtId = false;
    export let OpenPlacement;
    export let SetLocked;
    export let Browse;

    const ApartmentCoords = { x: -258.7, y: -976.47 };

    const ToggleLock = async House => {
        if (!await Call("Property/ToggleLock", { Id: House.Id })) return Notify("Property", "Couldn't use the lock.");
        SetLocked(House.Id, !House.Locked);
    };

    $: Groups = [
        ["Owned by you", Data.Mine.filter(House => House.IsOwner)],
        ["You have keys", Data.Mine.filter(House => !House.IsOwner)],
    ].filter(([, Houses]) => Houses.length > 0);

    $: Selected = SelectedId != "apartment" && (Data.Mine.find(House => House.Id == SelectedId) || Groups[0]?.[1][0]);
    $: ShowApartment = Data.Room && !Selected;
</script>

{#if !Data.Room && Groups.length == 0}
    <EmptyState Icon="key" Title="You don't own a house yet" Text="Houses you buy and houses you get keys to show up here.">
        <button class="t-btn" on:click={Browse}>Browse listed houses</button>
        {#if Data.CanQuickEdit}<ActionButton class="ghost" Icon="edit" Label="Edit the house I'm in" Action={() => OpenPlacement(false)}/>{/if}
    </EmptyState>
{:else}
    <SplitView Columns="42vh minmax(0, 1fr)" SideFirst>
        <div class="list t-scroll" slot="side">
            {#if Data.CanQuickEdit}
                <ActionButton class="ghost" Icon="edit" Label="Edit the house I'm in" Action={() => OpenPlacement(false)}/>
            {/if}
            {#if Data.Room}
                <p class="group">Apartment</p>
                <ListRow Icon="building" Title="Room {Data.Room}" Text="Your apartment" Selected={ShowApartment} on:click={() => SelectedId = "apartment"}/>
            {/if}
            {#each Groups as [Name, Houses]}
                <p class="group">{Name}</p>
                {#each Houses as House (House.Id)}
                    <ListRow Icon={HouseCategoryIcons[House.Category] || "home"} Title={House.Adress} Text={PlaceLabel(House)}
                        Selected={House == Selected} on:click={() => SelectedId = House.Id}>
                        <i class="lock fas fa-{House.Locked ? 'lock' : 'lock-open'}" class:open={!House.Locked} title={House.Locked ? "Locked" : "Unlocked"}></i>
                    </ListRow>
                {/each}
            {/each}
        </div>

        <div class="detail t-scroll" slot="main">
            {#if Selected}
                {#if Selected.Id == BoughtId}
                    <p class="bought"><i class="fas fa-check-circle"></i>This property is yours. Set your GPS to go there, or give someone a key.</p>
                {/if}
                <div class="head">
                    <div class="name">
                        <p class="address">{Selected.Adress}</p>
                        <p class="t-muted">{Selected.IsOwner ? "You own this property" : "You have a key"} · {Selected.Locked ? "Locked" : "Unlocked"}</p>
                    </div>
                    <ActionButton class="ghost" Icon="location-arrow" Label="Set GPS" Action={() => SetGPS(Selected.Coords)}/>
                    <ActionButton class="ghost" Icon="edit" Label="Edit placement" Action={() => OpenPlacement(Selected.Id)}/>
                    <ActionButton Icon={Selected.Locked ? "lock-open" : "lock"} Label={Selected.Locked ? "Unlock" : "Lock"} Action={() => ToggleLock(Selected)}/>
                </div>
                <Facts Columns={3} Items={[
                    ["Type", CategoryLabel(Selected)],
                    ["Class", ClassLabel(Selected)],
                    ["Interior", InteriorLabel(Selected)],
                    ["Area", ZoneLabel(Selected)],
                    ["Distance", DistanceLabel(Selected)],
                    ["Garage", Selected.Garage ? "Yes" : "None"],
                ]}/>
                {#if Selected.IsOwner}
                    {#key Selected.Id}<KeysCard HouseId={Selected.Id}/>{/key}
                {:else}
                    <p class="t-muted note"><i class="fas fa-key"></i> Only the owner can give out or take back keys.</p>
                {/if}
            {:else if ShowApartment}
                <div class="head">
                    <div class="name">
                        <p class="address">Room {Data.Room}</p>
                        <p class="t-muted">Your apartment</p>
                    </div>
                    <ActionButton Icon="location-arrow" Label="Set GPS" Action={() => SetGPS(ApartmentCoords)}/>
                </div>
                {#if Groups.length == 0}
                    <EmptyState Icon="home" Title="Ready for your own place?" Text="Houses you buy and houses you get keys to show up here.">
                        <button class="t-btn ghost" on:click={Browse}>Browse listed houses</button>
                    </EmptyState>
                {/if}
            {/if}
        </div>
    </SplitView>
{/if}

<style>
    .list { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: .7vh; padding: 1.8vh; }
    .group { margin: 1vh 0 .3vh .2vh; font-family: var(--font); font-weight: 600; font-size: 1.25vh; color: var(--muted); }
    .group:first-child { margin-top: 0; }
    .lock { font-size: 1.3vh; color: var(--muted); }
    .lock.open { color: var(--warn); }

    .detail { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 1.8vh; padding: 2.4vh; }
    .head { display: flex; align-items: center; gap: 1vh; }
    .name { flex: 1; min-width: 0; margin-right: 1vh; }
    .address { margin-bottom: .4vh; font-family: var(--font); font-weight: 700; font-size: 2.2vh; line-height: 1.25; overflow-wrap: anywhere; }

    .bought { display: flex; align-items: center; gap: 1vh; padding: 1.2vh 1.4vh; border-radius: .8vh; font-family: var(--font); font-size: 1.35vh; color: var(--accent); background: var(--accent-soft); }
    .note { margin-top: .4vh; }
    .note i { margin-right: .6vh; }
</style>
