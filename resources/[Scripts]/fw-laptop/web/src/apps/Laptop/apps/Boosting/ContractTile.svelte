<script>
    // One of your contracts on the Home page.
    import ClassHex from "./ClassHex.svelte";
    import VehicleImage from "./VehicleImage.svelte";
    import { ClassStyle, Gne, Now, Payout, TimeLeft } from "./_boosting";

    export let Contract;
</script>

<button type="button" class="b-panel" style={ClassStyle(Contract.Class)} on:click>
    <span class="picture"><VehicleImage Vehicle={Contract.Vehicle} IconSize={5}/><span class="class"><ClassHex Class={Contract.Class}/></span></span>
    <span class="info">
        <span class="b-name" title={Contract.VehicleLabel}>{Contract.VehicleLabel}</span>
        <span class="line"><span>{Contract.Listed ? "Price" : "Pays"}</span><span class="b-num">{Contract.Listed ? Gne(Contract.Price) : Payout(Contract.Reward)}</span></span>
        <span class="line"><span>{Contract.Started ? "Status" : "Expires in"}</span><span class="b-num">{Contract.Started ? "Started" : TimeLeft(Contract.Expire - $Now)}</span></span>
    </span>
</button>

<style>
    button { display: grid; grid-template-columns: 13vh minmax(0, 1fr); height: 11.8vh; padding: 0; text-align: left; color: var(--text); cursor: pointer; transition: background .12s ease, border-color .12s ease; }
    button:hover { border-color: rgba(var(--class), .6); background: var(--card-hover); }
    .picture { position: relative; box-sizing: border-box; height: 100%; padding-top: var(--gap-6); display: flex; align-items: center; justify-content: center; background: radial-gradient(ellipse at 50% 55%, rgba(var(--class), .2) 0%, transparent 68%); }
    .picture :global(img) { position: absolute; inset: 0; box-sizing: border-box; padding: var(--gap-4) var(--gap-2) 0; }
    .class { position: absolute; left: var(--gap-2); top: var(--gap-2); }
    .info { min-width: 0; height: 100%; box-sizing: border-box; display: flex; flex-direction: column; padding: var(--gap-3) var(--gap-4) var(--gap-3) var(--gap-2); }
    .b-name { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; margin-bottom: auto; overflow: hidden; overflow-wrap: anywhere; }
    .line { display: flex; justify-content: space-between; gap: var(--gap-2); font: 400 var(--size-m)/1.4 var(--font); white-space: nowrap; color: var(--muted); }
</style>
