<script>
    // Left side of a contract or job page: the car, its class and Facts = [[Label, Value]...].
    import ClassHex from "./ClassHex.svelte";
    import VehicleImage from "./VehicleImage.svelte";
    import { ClassStyle } from "./_boosting";

    export let Item; // Contract | Run
    export let Text = "";
    export let Facts = [];
</script>

<section class="b-panel" style={ClassStyle(Item.Class)}>
    <div class="picture">
        <VehicleImage Vehicle={Item.Vehicle} IconSize={11}/>
        <span class="class"><ClassHex Class={Item.Class} Size={8} Large/></span>
    </div>

    <div class="about">
        <h2 class="b-title" title={Item.VehicleLabel}>{Item.VehicleLabel}</h2>
        <p class="b-muted">{Text}</p>
    </div>

    <dl class="b-facts">
        {#each Facts as [Label, Value]}
            <div><dt>{Label}</dt><dd class="b-cut">{Value}</dd></div>
        {/each}
    </dl>
</section>

<style>
    section { display: flex; flex-direction: column; min-width: 0; }
    .picture { position: relative; flex: 1 1 0; min-height: 12vh; display: flex; align-items: center; justify-content: center; border-bottom: .1vh solid var(--line); background: radial-gradient(ellipse at 50% 60%, rgba(var(--class), .2) 0%, transparent 68%); }
    .picture :global(img) { position: absolute; inset: 0; box-sizing: border-box; padding: var(--gap-3); }
    .class { position: absolute; left: var(--gap-4); top: var(--gap-4); }
    .about { flex: none; padding: var(--gap-4) var(--gap-4) var(--gap-2); }
    h2 { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; }
    dl { flex: none; padding: 0 var(--gap-4) var(--gap-2); }
</style>
