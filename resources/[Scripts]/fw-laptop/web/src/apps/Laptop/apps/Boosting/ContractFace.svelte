<script>
    // Front of a contract card. The slot is the footer.
    import ClassBadge from "./ClassBadge.svelte";
    import VehicleImage from "./VehicleImage.svelte";
    import { ClassStyle, Gne, Now, Payout, TimeLeft } from "./_boosting";

    export let Contract;

    $: Details = [
        ["Buy-in", Contract.BuyIn ? Gne(Contract.BuyIn) : "Free"],
        ["Trackers", Contract.Trackers || "None"],
        ["Police needed", Contract.MinCops || "None"],
        ["Expires in", TimeLeft(Contract.Expire - $Now)],
    ];
</script>

<div class="face" style={ClassStyle(Contract.Class)}>
    <div class="top">
        <ClassBadge Class={Contract.Class} Size={3.6}/>
        <span class="from"><small>Contractor</small><span title={Contract.Contractor}>{Contract.Contractor || "Unknown"}</span></span>
        <b>+{Contract.Xp} XP</b>
    </div>

    <div class="picture">
        <span class="letter" aria-hidden="true">{Contract.Class}</span>
        <span class="vehicle"><VehicleImage Vehicle={Contract.Vehicle}/></span>
    </div>

    <p class="name" title={Contract.VehicleLabel}>{Contract.VehicleLabel}</p>
    <p class="pay">{Payout(Contract.Reward)}</p>

    <dl>
        {#each Details as [Label, Value]}
            <div><dt>{Label}</dt><dd>{Value}</dd></div>
        {/each}
    </dl>

    <slot/>
</div>

<style>
    .face {
        position: relative;
        box-sizing: border-box;
        width: 100%;
        height: 100%;
        display: flex;
        flex-direction: column;
        padding: 1.5vh;
        border: .1vh solid rgba(var(--class), .4);
        border-radius: .5vh;
        text-align: left;
        font-family: var(--font);
        color: var(--text);
        background: linear-gradient(180deg, rgba(var(--class), .13) 0%, rgba(var(--class), .02) 55%), #071210;
    }

    .top { flex: none; display: flex; align-items: center; gap: 1vh; }
    .top b { flex: none; font: 700 1.3vh var(--mono); color: rgb(var(--class)); }
    .from { flex: 1; min-width: 0; font-size: 1.3vh; }
    .from span { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    small { display: block; font-size: 1.15vh; color: var(--muted); }

    .picture { position: relative; flex: 1 1 0; min-height: 10vh; display: flex; align-items: center; justify-content: center; margin: .8vh 0; background: radial-gradient(ellipse at 50% 55%, rgba(var(--class), .3) 0%, transparent 66%); }
    .letter { position: absolute; font: 700 15vh/1 var(--mono); letter-spacing: -1.6vh; text-indent: -1.6vh; color: rgba(var(--class), .16); }
    .vehicle { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; }

    .name { flex: none; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; font: 700 1.85vh/1.3 var(--mono); }
    .pay { flex: none; margin-top: .2vh; font: 600 1.5vh/1.4 var(--mono); color: rgb(var(--class)); }

    dl { flex: none; margin-top: 1vh; border-top: .1vh solid rgba(var(--class), .25); }
    dl div { display: flex; justify-content: space-between; gap: 1vh; padding-top: .75vh; font-size: 1.3vh; }
    dt { color: var(--muted); }
    dd { font-weight: 600; font-variant-numeric: tabular-nums; }
</style>
