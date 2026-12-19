<script>
    // Reusable NP-style left sidebar (from np-quickmenu).
    // Items: [{ Label, Value? }] - Value shows "‹ Value ›" and arrows emit "change".
    import { createEventDispatcher } from "svelte";

    export let Title = "";
    export let Items = [];
    export let Index = 0;
    export let Keys = true;
    export let Hints = [["▴▾", "Move"], ["⏎", "Select"], ["ESC", "Back"]];

    const Emit = createEventDispatcher();
    const Facets = [["0,0 190,0 105,140","#fbfdff"],["190,0 345,0 230,160","#eff6fb"],["0,0 105,140 0,260","#f6fafd"],["105,140 230,160 145,310","#e5f0f7"],["230,160 345,0 305,280","#dbeef8"],["0,260 105,140 145,310","#f0f7fc"],["0,260 145,310 0,460","#f8fcfe"],["145,310 230,160 305,280","#d7eaf6"],["145,310 305,280 230,450","#cee4f2"],["145,310 230,450 120,520","#e2f0f8"],["0,460 145,310 120,520","#ecf5fb"],["0,460 120,520 0,650","#f6fafd"],["120,520 230,450 195,630","#d9edf7"],["230,450 305,280 270,570","#cbe2f0"],["230,450 270,570 195,630","#d2e7f4"],["0,650 120,520 195,630","#e7f2f9"],["0,650 195,630 85,810","#f0f7fc"],["0,650 85,810 0,880","#f8fcfe"],["195,630 270,570 210,780","#d5e9f5"],["195,630 210,780 85,810","#e0f0f8"],["0,880 85,810 120,1010","#eaf4fa"],["0,880 120,1010 0,1080","#f5fafd"],["85,810 210,780 150,980","#d8ecf6"],["85,810 150,980 120,1010","#deeff8"],["120,1010 150,980 115,1080","#cfe5f2"],["120,1010 115,1080 0,1080","#daf0f8"]];

    const Select = (i) => {
        Index = i;
        if (Items[i].Value !== undefined) Emit("change", { Index: i, Dir: 1 });
        else Emit("select", { Index: i, Item: Items[i] });
    };

    const OnKey = (e) => {
        if (!Keys || !Items.length) return;
        const Len = Items.length;
        if (e.key == "ArrowUp") Index = (Index + Len - 1) % Len;
        else if (e.key == "ArrowDown") Index = (Index + 1) % Len;
        else if ((e.key == "ArrowLeft" || e.key == "ArrowRight") && Items[Index].Value !== undefined) Emit("change", { Index, Dir: e.key == "ArrowLeft" ? -1 : 1 });
        else if (e.key == "Enter") Select(Index);
        else if (e.key == "Escape" || e.key == "Backspace") Emit("back");
    };
</script>

<svelte:window on:keydown={OnKey} />

<div class="sidebar">
    <svg viewBox="0 0 1000 1080" preserveAspectRatio="none">
        <clipPath id="sidebar-clip"><polygon points="0,0 345,0 115,1080 0,1080" /></clipPath>
        <polygon points="0,0 345,0 115,1080 0,1080" fill="#f5fafd" />
        <g clip-path="url(#sidebar-clip)">
            {#each Facets as [P, F]}<polygon points={P} fill={F} />{/each}
        </g>
        <polygon class="band" points="345,0 357,0 127,1080 115,1080" />
    </svg>

    <div class="content">
        <h1>{Title}</h1>
        <hr />
        {#each Items as Item, i}
            <div class="item" class:active={Index == i} on:mouseenter={() => Index = i} on:click={() => Select(i)} on:keyup>
                <span>{Item.Label}</span>
                {#if Item.Value !== undefined}<span class="value">{Index == i ? `‹ ${Item.Value} ›` : Item.Value}</span>{/if}
            </div>
        {/each}
    </div>
</div>

{#if Hints.length}
    <div class="hints">
        {#each Hints as [Key, Label], i}
            {#if i}<i>/</i>{/if}<span class="key">{Key}</span>{Label}
        {/each}
    </div>
{/if}

<style>
    .sidebar, svg, .content { position: absolute; inset: 0; }
    .sidebar { z-index: 10; pointer-events: none; animation: slide .25s cubic-bezier(.16, 1, .3, 1); }
    svg { width: 100vw; height: 100vh; }
    .band { fill: rgba(18, 28, 40, .52); }

    .content {
        padding-top: 4.5vh;
        pointer-events: auto;
        clip-path: polygon(0 0, 34.5vw 0, 11.5vw 100vh, 0 100vh);
        font-family: 'Barlow Semi Condensed', sans-serif;
        font-style: italic;
        font-weight: 800;
        text-transform: uppercase;
        color: #000;
        user-select: none;
    }

    h1 { padding-left: 2.5vw; font-size: 4vh; line-height: 1; }
    hr { margin: 1.1vh 0 1.6vh; border: 0; height: .3vh; background: #000; }

    .item {
        position: relative;
        box-sizing: border-box;
        width: 31.5vw;
        height: 4.5vh;
        margin-bottom: .35vh;
        padding: 0 3vw 0 2.5vw;
        display: flex;
        align-items: center;
        justify-content: space-between;
        font-size: 2.3vh;
        cursor: pointer;
    }
    .item:hover:not(.active) { background: rgba(95, 225, 247, .2); }
    .item.active { background: #5fe3f8; }
    .item.active::after {
        content: '';
        position: absolute;
        inset: 0 0 0 auto;
        width: 45%;
        background: linear-gradient(118deg, transparent 25%, rgba(255, 255, 255, .32) 65%, rgba(255, 255, 255, .52));
        clip-path: polygon(30% 0, 100% 0, 100% 100%, 0 100%);
    }
    .value { font-size: 1.9vh; opacity: .75; }

    .hints {
        position: absolute;
        right: 2.5vw;
        bottom: 2.5vh;
        z-index: 50;
        display: flex;
        align-items: center;
        gap: .6vh;
        font: italic 800 1.6vh 'Barlow Semi Condensed', sans-serif;
        text-transform: uppercase;
        color: #fff;
        text-shadow: 0 .1vh .3vh rgba(0, 0, 0, .9);
    }
    .hints i { margin: 0 .6vh; opacity: .4; }
    .key {
        min-width: 1.8vh;
        height: 1.8vh;
        padding: 0 .4vh;
        display: inline-flex;
        align-items: center;
        justify-content: center;
        border-radius: .2vh;
        background: #fff;
        color: #000;
        font-size: 1.2vh;
        font-style: normal;
        text-shadow: none;
    }

    @keyframes slide { from { transform: translateX(-100%); } }
</style>
