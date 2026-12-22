<script>
    import ClassHex from "./ClassHex.svelte";
    import Message from "./Message.svelte";
    import { Call, ToList } from "../components/AppHelpers";
    import { SignedGne } from "./_boosting";

    export let Kind = "contract"; // contract | market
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

    let Items = false, Failed = false;

    const Load = async () => {
        Failed = false;
        const Result = await Call("Boosting/GetHistory");
        if (Result) Items = ToList(Result).filter(Item => Item.Kind == Kind).sort((A, B) => B.Time - A.Time);
        else Failed = !Items;
    };

    const FormatTime = Time => new Date(Time).toLocaleString("en-GB", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

    $: Updates, Load();
    $: IsMarket = Kind == "market";
</script>

<div class="b-page">
    <div class="b-head">
        <div>
            <h2 class="b-title">{IsMarket ? "Market history" : "Contract history"}</h2>
            <p class="b-muted">{IsMarket ? "Contracts you bought and sold" : "What happened to your contracts"}</p>
        </div>
    </div>

    {#if Failed}
        <Message Icon="exclamation-triangle" Title="Couldn't load your history" Text="Something went wrong. Try again in a moment.">
            <button type="button" class="b-btn" on:click={Load}>Try again</button>
        </Message>
    {:else if !Items}
        <Message Loading Title="Loading history"/>
    {:else if !Items.length}
        <Message Icon="history" Title="Nothing here yet" Text={IsMarket ? "Contracts you buy or sell show up here." : "Contracts you finish, lose or give away show up here."}/>
    {:else}
        <div class="b-scroll">
            <div class="b-row head b-label" class:market={IsMarket}><span>Class</span><span>Vehicle</span><span>Result</span>{#if !IsMarket}<span class="right">XP</span>{/if}<span class="right">Amount</span><span class="right">Date</span></div>
            {#each Items as Item (Item.Id)}
                {@const [Label, Icon, Tone] = Statuses[Item.Status] || [Item.Status, "circle", ""]}
                <div class="b-row" class:market={IsMarket}>
                    <ClassHex Class={Item.Class}/>
                    <span class="car b-cut" title={Item.VehicleLabel}>{Item.VehicleLabel}</span>
                    <span class="status {Tone}"><i class="fas fa-{Icon}" aria-hidden="true"></i>{Label}</span>
                    {#if !IsMarket}<span class="b-num right" class:zero={!Item.Xp}>{Item.Xp ? `${Item.Xp > 0 ? "+" : ""}${Item.Xp}` : "-"}</span>{/if}
                    <span class="b-num right" class:ok={Item.Amount > 0} class:zero={!Item.Amount}>{SignedGne(Item.Amount)}</span>
                    <span class="b-num right zero">{FormatTime(Item.Time)}</span>
                </div>
            {/each}
        </div>
    {/if}
</div>

<style>
    .b-row { grid-template-columns: 5vh minmax(0, 1fr) 22vh 9vh 15vh 18vh; }
    .b-row.market { grid-template-columns: 5vh minmax(0, 1fr) 22vh 15vh 18vh; }
    .car { font-weight: 600; }
    .status { display: flex; align-items: center; gap: var(--gap-3); color: var(--muted); }
    .status i { width: var(--size-l); text-align: center; font-size: var(--size-s); }
    .ok, .status.ok { color: var(--ok); }
    .status.bad { color: var(--bad); }
    .zero { color: var(--muted); }
</style>
