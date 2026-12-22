<script>
    import EmptyState from "../components/EmptyState.svelte";
    import Segmented from "../components/Segmented.svelte";
    import ClassBadge from "./ClassBadge.svelte";
    import { Call, ToList } from "../components/AppHelpers";
    import { SignedGne } from "./_boosting";

    export let Updates = 0;

    // Status: [label, icon, tone]
    const Statuses = {
        Completed: ["Delivered", "check", "ok"],
        Scratched: ["VIN scratched", "fingerprint", "ok"],
        Failed: ["Failed", "times", "bad"],
        Cancelled: ["Cancelled", "ban", ""],
        Declined: ["Declined", "trash", ""],
        Expired: ["Expired", "clock", ""],
        Transferred: ["Given away", "share", ""],
        Received: ["Received", "gift", "ok"],
        Sold: ["Sold", "arrow-up", "ok"],
        Bought: ["Bought", "arrow-down", ""],
    };

    let Kind = "contract";
    let Items = false, Failed = false;

    const Load = async () => {
        Failed = false;
        const Result = await Call("Boosting/GetHistory");
        if (Result) Items = ToList(Result).sort((A, B) => B.Time - A.Time);
        else Failed = !Items;
    };

    const FormatTime = Time => new Date(Time).toLocaleString("en-GB", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

    $: Updates, Load();
    $: Shown = (Items || []).filter(Item => Item.Kind == Kind);
</script>

<div class="history">
    <div class="head">
        <h2>{Kind == "contract" ? "Contract history" : "Market history"}</h2>
        <Segmented Label="History" Options={[["contract", "Contracts"], ["market", "Market"]]} bind:Value={Kind}/>
    </div>

    {#if Failed}
        <EmptyState Icon="exclamation-triangle" Title="Couldn't load your history" Text="Something went wrong. Try again in a moment.">
            <button class="t-btn" on:click={Load}>Try again</button>
        </EmptyState>
    {:else if !Items}
        <EmptyState Loading Title="Loading history"/>
    {:else if Shown.length == 0}
        <EmptyState Icon="history" Title="Nothing here yet" Text={Kind == "contract" ? "Contracts you finish, lose or give away show up here." : "Contracts you buy or sell show up here."}/>
    {:else}
        <div class="table t-scroll">
            <div class="tr th" class:market={Kind == "market"}><span>Result</span><span></span><span>Car</span>{#if Kind == "contract"}<span class="num">XP</span>{/if}<span class="num">GNE</span><span class="num">Date</span></div>
            {#each Shown as Item (Item.Id)}
                {@const [Label, Icon, Tone] = Statuses[Item.Status] || [Item.Status, "circle", ""]}
                <div class="tr" class:market={Kind == "market"}>
                    <span class="status {Tone}"><i class="fas fa-{Icon}" aria-hidden="true"></i>{Label}</span>
                    <ClassBadge Class={Item.Class}/>
                    <b>{Item.VehicleLabel}</b>
                    {#if Kind == "contract"}<span class="num">{Item.Xp ? `${Item.Xp > 0 ? "+" : ""}${Item.Xp}` : "-"}</span>{/if}
                    <span class="num amount" class:plus={Item.Amount > 0} class:zero={!Item.Amount}>{SignedGne(Item.Amount)}</span>
                    <span class="num date">{FormatTime(Item.Time)}</span>
                </div>
            {/each}
        </div>
    {/if}
</div>

<style>
    .history { flex: 1; min-height: 0; display: flex; flex-direction: column; }
    .head { flex: none; display: flex; align-items: center; justify-content: space-between; padding: 2vh 2.4vh 1.2vh; }
    h2 { font: 600 2.5vh/1.3 var(--mono); }

    .table { flex: 1; min-height: 0; padding: 0 2.4vh 2vh; }
    .tr { display: grid; grid-template-columns: 18vh 3vh minmax(0, 1fr) 9vh 14vh 16vh; align-items: center; gap: 1.6vh; padding: 1vh 1.2vh; border-bottom: .1vh solid var(--line); font: 1.4vh var(--font); }
    .tr.market { grid-template-columns: 18vh 3vh minmax(0, 1fr) 14vh 16vh; }
    .tr b { font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .th { position: sticky; top: 0; z-index: 1; font-size: 1.2vh; color: var(--muted); background: var(--bg); }

    .status { display: flex; align-items: center; gap: 1vh; color: var(--muted); }
    .status i { width: 1.6vh; text-align: center; font-size: 1.2vh; }
    .ok, .plus { color: var(--ok); }
    .bad { color: var(--bad); }
    .num { text-align: right; font-variant-numeric: tabular-nums; }
    .amount { font: 600 1.4vh var(--mono); }
    .zero, .date { color: var(--muted); }
</style>
