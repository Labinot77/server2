<script>
    // One card of the drop: face down until it's opened, then the contract. Card = false | Contract.
    import { tick } from "svelte";
    import { fly } from "svelte/transition";
    import CardCover, { LowerCut, SeamPoints, UpperCut } from "./CardCover.svelte";
    import ContractFace from "./ContractFace.svelte";
    import { Delay } from "../../../../utils/Utils";
    import { Classes, ClassStyle, ReducedMotion } from "./_boosting";

    export let Card = false;
    export let Index = 0;
    export let Open;             // async: asks the server, true when it opened
    export let Status = "";      // text under an opened card
    export let Gone = false;     // opened, but not yours anymore
    export let Started = false;
    export let Disabled = false;
    export let Revealing = false; // bound: nothing outside this card should show the contract yet

    let Phase = "idle"; // idle | charging | opening | failed

    const Reveal = async () => {
        if (Phase != "idle") return;
        Revealing = true;
        Phase = "charging";
        const [Opened] = await Promise.all([Open(Index), Delay(.55)]);
        await tick();

        const Works = Opened && Card;
        Phase = Works ? "opening" : "failed";
        await Delay(Works ? (ReducedMotion ? .3 : 1.15) : .4);
        Phase = "idle";
        Revealing = false;
    };

    // Sparks leave from the seam. The rarer the class, the more there are.
    const GetSparks = Class => Array.from({ length: 4 + Classes.indexOf(Class) * 3 }, (_, Spark, Side = Spark % 2 ? 1 : -1) => ({
        Left: 30 + Spark * 37 % 41,
        Top: 14 + Spark * 53 % 72,
        X: Side * (9 + Spark * 7 % 13),
        Y: Side * -(5 + Spark * 5 % 11),
        Delay: .16 + (14 + Spark * 53 % 72) * .0025, // follows the light down
    }));

    $: Covered = !Card || Phase != "idle";
</script>

<div class="card {Phase}" class:gone={Gone} style={ClassStyle(Card?.Class)}>
    {#if Card}<div class="glow"></div>{/if}

    <div class="frame">
        {#if Card}
            <button type="button" class="contract" disabled={Covered || Gone || Started} on:click>
                <ContractFace Contract={Card}><span class="status">{Status}</span></ContractFace>
            </button>
        {/if}

        {#if Covered}
            <button type="button" class="cover" aria-label="Open card {Index + 1}" disabled={Disabled || Phase != "idle"} on:click={Reveal}
                in:fly={{ y: 40, delay: Index * 90, duration: ReducedMotion ? 0 : 320 }}>
                <span class="half lower" style="clip-path: {LowerCut};"><CardCover/>{#if Phase == "opening"}<span class="edge"><CardCover Edge/></span>{/if}</span>
                <span class="half upper" style="clip-path: {UpperCut};"><CardCover/>{#if Phase == "opening"}<span class="edge"><CardCover Edge/></span>{/if}</span>
                <span class="lit"><CardCover Bright/></span>
                <span class="ring"></span>
                <span class="core">
                    <svg viewBox="-50 -50 100 100" aria-hidden="true">
                        {#each [0, 90, 180, 270] as Angle}
                            <path transform="rotate({Angle})" d="M0 -39 l5.5 7 h-11z M23 -26 l3 3 l-3 3 l-3 -3z"/>
                        {/each}
                    </svg>
                </span>
                {#if Phase == "opening"}
                    <span class="flash"></span>
                    <!-- Two opposite slides uncover the light from top to bottom -->
                    <span class="seam"><span>
                        <svg viewBox="0 0 260 445" aria-hidden="true">
                            <polyline points={SeamPoints} stroke-width="26" opacity=".18"/>
                            <polyline points={SeamPoints} stroke-width="12" opacity=".4"/>
                            <polyline points={SeamPoints} stroke-width="3" class="hot"/>
                        </svg>
                    </span></span>
                {/if}
            </button>
        {/if}
    </div>

    {#if Phase == "opening" && !ReducedMotion}
        {#each GetSparks(Card.Class) as Spark}
            <span class="spark" style="left: {Spark.Left}%; top: {Spark.Top}%; --x: {Spark.X}vh; --y: {Spark.Y}vh; animation-delay: {Spark.Delay}s;"></span>
        {/each}
    {/if}
</div>

<style>
    .card { position: relative; width: min(100%, 28.5vh); aspect-ratio: 260 / 445; }
    .frame { position: absolute; inset: 0; overflow: hidden; border-radius: .5vh; }

    /* Rarer = stronger */
    .glow { position: absolute; inset: 0; border-radius: .5vh; box-shadow: 0 0 3.4vh .2vh rgb(var(--class)); opacity: calc(.12 + var(--rank) * .085); }

    button { position: absolute; inset: 0; display: block; width: 100%; height: 100%; padding: 0; border: none; color: inherit; background: none; cursor: pointer; }
    button:focus-visible { outline: .2vh solid var(--accent); outline-offset: -.2vh; }

    .contract:disabled { cursor: default; }
    .gone .contract, .gone .glow { opacity: .38; }
    .status { flex: none; margin: 1.3vh -1.5vh -1.5vh; padding: 1.05vh; text-align: center; font: 700 1.3vh var(--mono); color: rgb(var(--class)); background: rgba(var(--class), .12); transition: background .12s ease; }
    .contract:hover:enabled .status { color: var(--ink); background: rgb(var(--class)); }

    .half, .lit, .edge { position: absolute; inset: 0; }
    .half { inset: -1px; background: radial-gradient(ellipse at 50% 50%, rgba(2, 14, 12, .95) 0%, rgba(2, 14, 12, 0) 64%), linear-gradient(150deg, #08614c 0%, #064039 48%, #0b5463 100%); }
    .lit { opacity: 0; transition: opacity .25s ease; }

    .core { position: absolute; left: 50%; top: 50%; width: 11vh; height: 11vh; margin: -5.5vh; opacity: .75; transition: transform .35s ease, opacity .25s ease; }
    .core svg { display: block; width: 100%; height: 100%; fill: #d6fff3; }
    .ring { position: absolute; left: 50%; top: 50%; width: 15vh; height: 15vh; margin: -7.6vh; border: .1vh solid #a5ffe3; border-radius: 50%; opacity: 0; }

    .cover:hover:enabled .lit { opacity: .45; }
    .cover:hover:enabled .core { opacity: 1; transform: scale(1.1); }
    .cover:disabled { cursor: default; }
    .idle .cover:disabled { opacity: .5; }

    /* Charging: loops until the server answered */
    .charging .contract { opacity: 0; }
    .charging .lit { opacity: .9; }
    .charging .core { opacity: 1; transform: scale(.72); }
    .charging .core svg { animation: spin .9s linear infinite; }
    .charging .ring { animation: gather .55s ease-in infinite; }
    .failed .frame { animation: shake .4s ease-out; }

    .opening .half { will-change: transform, opacity; animation: upper 1.15s both; }
    .opening .half.lower { animation-name: lower; }
    .edge { animation: appear 1.15s both; }
    .opening .core { opacity: 0; transform: scale(2.4); }
    .opening .contract { animation: arrive 1.15s both; }
    .opening .glow { animation: flare 1.15s ease-out both; }

    .seam, .seam > span { position: absolute; inset: 0; overflow: hidden; animation: down .27s ease-in both; }
    .seam > span { overflow: visible; animation-name: up; }
    .seam svg { width: 100%; height: 100%; overflow: visible; animation: dim 1.15s ease-in both; }
    polyline { fill: none; stroke: rgb(var(--class)); stroke-linejoin: round; }
    .hot { stroke: #fff; }

    .flash { position: absolute; inset: 0; background: radial-gradient(ellipse at 50% 50%, rgba(var(--class), .95) 0%, rgba(var(--class), .3) 45%, transparent 75%); opacity: 0; animation: flash 1.15s ease-out both; }

    .spark { position: absolute; width: .7vh; height: .7vh; margin: -.35vh; background: rgb(var(--class)); opacity: 0; pointer-events: none; animation: spark .8s cubic-bezier(.1, .7, .3, 1); }

    @keyframes spin { to { transform: rotate(360deg); } }
    @keyframes gather { from { opacity: 0; transform: scale(1.9); } 60% { opacity: .8; } to { opacity: 0; transform: scale(.35); } }
    @keyframes shake { 20%, 60% { transform: translateX(-.6vh); } 40%, 80% { transform: translateX(.6vh); } }

    @keyframes upper {
        0%, 22% { transform: none; }
        34%, 40% { transform: translate(3.5%, -1.4%); animation-timing-function: cubic-bezier(.7, 0, .25, 1); }
        80% { opacity: 1; }
        100% { transform: translate(88%, -46%); opacity: 0; }
    }
    @keyframes lower {
        0%, 22% { transform: none; }
        34%, 40% { transform: translate(-3.5%, 1.4%); animation-timing-function: cubic-bezier(.7, 0, .25, 1); }
        80% { opacity: 1; }
        100% { transform: translate(-88%, 46%); opacity: 0; }
    }
    @keyframes down { from { transform: translateY(-100%); } to { transform: none; } }
    @keyframes up { from { transform: translateY(100%); } to { transform: none; } }
    @keyframes dim { 0%, 34% { opacity: 1; } 48%, 100% { opacity: 0; } }
    @keyframes appear { 0%, 24% { opacity: 0; } 36%, 100% { opacity: 1; } }
    @keyframes flash { 0%, 14% { opacity: 0; } 38% { opacity: .75; } 100% { opacity: 0; } }
    @keyframes flare { 0%, 14% { opacity: 0; } 50% { opacity: calc(.55 + var(--rank) * .075); } }
    @keyframes arrive { 0%, 20% { opacity: 0; transform: scale(1.1); } 22% { opacity: 1; } 100% { opacity: 1; transform: none; } }
    @keyframes spark { 0% { opacity: 1; transform: rotate(45deg); } 100% { opacity: 0; transform: translate(var(--x), var(--y)) rotate(45deg) scale(.2); } }
    @keyframes fade { to { opacity: 0; } }

    @media (prefers-reduced-motion: reduce) {
        .charging .core svg, .charging .ring, .failed .frame, .seam, .seam *, .flash, .edge, .opening .contract, .opening .glow { animation: none; }
        .seam { display: none; }
        .core { transform: none !important; transition: none; }
        .opening .half, .opening .half.lower { animation: fade .3s linear both; }
    }
</style>
