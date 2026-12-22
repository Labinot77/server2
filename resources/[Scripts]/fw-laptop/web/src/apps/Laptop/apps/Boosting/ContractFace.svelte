<script>
    // Front of a drop card. The slot is the footer.
    import ClassHex from "./ClassHex.svelte";
    import VehicleImage from "./VehicleImage.svelte";
    import { ClassStyle, Cost, Count, Now, Payout, TimeLeft } from "./_boosting";

    export let Contract;

    $: Facts = [
        ["Buy-in", Cost(Contract.BuyIn)],
        ["Trackers", Count(Contract.Trackers)],
        ["Police needed", Count(Contract.MinCops)],
        ["Expires in", TimeLeft(Contract.Expire - $Now)],
    ];
</script>

<div class="face" style={ClassStyle(Contract.Class)}>
    <div class="top">
        <span class="from"><span class="b-label">Contractor</span><span class="b-text b-cut" title={Contract.Contractor}>{Contract.Contractor || "Unknown"}</span></span>
        <span class="b-num">+{Contract.Xp} XP</span>
    </div>

    <div class="picture"><VehicleImage Vehicle={Contract.Vehicle} IconSize={8}/></div>

    <div class="title">
        <ClassHex Class={Contract.Class} Size={4.4}/>
        <p class="b-name" title={Contract.VehicleLabel}>{Contract.VehicleLabel}</p>
    </div>
    <p class="pay">{Payout(Contract.Reward)}</p>

    <dl class="b-facts">
        {#each Facts as [Label, Value]}
            <div><dt>{Label}</dt><dd>{Value}</dd></div>
        {/each}
    </dl>

    <slot/>
</div>

<style>
    .face { box-sizing: border-box; width: 100%; height: 100%; display: flex; flex-direction: column; padding: var(--gap-4); border: .1vh solid rgba(var(--class), .45); border-radius: var(--radius); text-align: left; background: linear-gradient(180deg, rgba(var(--class), .12) 0%, rgba(var(--class), .02) 55%), var(--panel); }

    .top { flex: none; display: flex; align-items: flex-start; justify-content: space-between; gap: var(--gap-2); }
    .from { min-width: 0; }
    .from > span { display: block; }

    .picture { flex: 1 1 0; min-height: 0; display: flex; align-items: center; justify-content: center; margin: var(--gap-2) 0; background: radial-gradient(ellipse at 50% 55%, rgba(var(--class), .24) 0%, transparent 66%); }
    .title { flex: none; display: flex; align-items: center; gap: var(--gap-3); min-height: 4.8vh; }
    .b-name { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; }
    .pay { flex: none; margin: var(--gap-2) 0; font: 400 var(--size-l)/1.4 var(--mono); color: rgb(var(--class)); }
    dl { flex: none; border-top: .1vh solid var(--line); }
</style>
