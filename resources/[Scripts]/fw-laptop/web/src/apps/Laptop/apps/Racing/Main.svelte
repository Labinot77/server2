<script>
    import ActionButton from "../components/ActionButton.svelte";
    import EmptyState from "../components/EmptyState.svelte";
    import TabBar from "../components/TabBar.svelte";
    import HostModal from "./HostModal.svelte";
    import Leaderboard from "./Leaderboard.svelte";
    import Races from "./Races.svelte";
    import Tracks from "./Tracks.svelte";
    import { MinimizedApps, PlayerData, RacingGov, RacingUsb } from "../../../../stores";
    import { Notify, OnEvent } from "../../../../utils/Utils";
    import { Call, ToList } from "../components/AppHelpers";
    import { OpenChat } from "./_racing";

    const Tabs = [
        { Id: "Races", Icon: "flag-checkered" },
        { Id: "Tracks", Icon: "route" },
        { Id: "Leaderboard", Icon: "trophy" },
    ];

    let Tab = "Races";
    let RaceList = false, TrackList = false; // false until loaded
    let Failed = false;
    let SelectedRace = false;  // race Id
    let BoardTrack = false;    // track Id on the leaderboard
    let Hosting = false;       // track a race is being created for

    const LoadRaces = async () => {
        const Result = await Call("Racing/GetRaces");
        if (Result) RaceList = ToList(Result).map(Race => ({ ...Race, Racers: ToList(Race.Racers), Settings: Race.Settings || {} }));
        Failed = !Result && !RaceList;
    };

    const LoadTracks = async () => {
        const Result = await Call("Racing/GetTracks");
        if (Result) TrackList = ToList(Result).sort((A, B) => A.Name.localeCompare(B.Name));
        Failed = !Result && !TrackList;
    };

    const Load = Tab => {
        Failed = false;
        return Tab == "Races" ? LoadRaces() : LoadTracks();
    };

    const ShowLeaderboard = TrackId => {
        BoardTrack = TrackId;
        Tab = "Leaderboard";
    };

    const OnHosted = () => {
        Notify("Racing", "Your race is ready. Drive to the start and wait for the others.", true);
        Hosting = false;
        SelectedRace = false; // falls back to the race you're in
        Tab = "Races";
    };

    OnEvent("Racing/UpdateChat", ({ RaceId, Texts }) => {
        const List = ToList(Texts), IsOpen = $OpenChat && $OpenChat.RaceId == RaceId;
        if (IsOpen) OpenChat.set({ RaceId, Texts: List });
        if ((IsOpen && !$MinimizedApps.includes("Racing")) || !List[0] || List[0].Sender == $PlayerData.Phone) return;
        Notify("Racing", `${List[0].TimestampLabel}: ${List[0].Message || "Sent an image"}`, true);
    });

    $: Load(Tab);
    $: Loaded = Tab == "Races" ? RaceList : TrackList;
</script>

<TabBar {Tabs} bind:Active={Tab}>
    <span class="who t-text"><i class="fas fa-{$RacingGov ? 'shield-alt' : 'user-secret'}"></i>{$RacingGov ? "Police" : $RacingUsb.Alias}</span>
    <ActionButton class="ghost" Icon="sync-alt" Title="Refresh" Action={() => Load(Tab)}/>
</TabBar>

{#if Failed}
    <EmptyState Icon="exclamation-triangle" Title="Couldn't load the {Tab == 'Races' ? 'races' : 'tracks'}" Text="Something went wrong. Try again in a moment.">
        <button class="t-btn" on:click={() => Load(Tab)}>Try again</button>
    </EmptyState>
{:else if !Loaded}
    <EmptyState Loading Title="Loading {Tab == 'Races' ? 'races' : 'tracks'}"/>
{:else if Tab == "Races"}
    <Races Races={RaceList} bind:SelectedId={SelectedRace} Reload={LoadRaces} {ShowLeaderboard} PickTrack={() => Tab = "Tracks"}/>
{:else if Tab == "Tracks"}
    <Tracks Tracks={TrackList} Reload={LoadTracks} {ShowLeaderboard} Host={Track => Hosting = Track}/>
{:else}
    <Leaderboard Tracks={TrackList} bind:TrackId={BoardTrack}/>
{/if}

{#if Hosting}
    <HostModal Track={Hosting} {OnHosted} on:close={() => Hosting = false}/>
{/if}

<style>
    .who { display: flex; align-items: center; gap: .8vh; font-weight: 600; }
    .who i { color: var(--accent); }
</style>
