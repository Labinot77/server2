<script>
    // Hexagon emblem of a class. Large = with the broken outer lines. Locked = a lock instead of the class.
    import { ClassStyle } from "./_boosting";

    export let Class = "D";
    export let Size = 3.6; // vh
    export let Large = false;
    export let Locked = false;
</script>

<svg viewBox="0 0 100 110" role="img" aria-label={Locked ? `Class ${Class}, locked` : `Class ${Class}`} class:locked={Locked} style="{ClassStyle(Class)} width: {Size}vh; height: {Size * 1.1}vh;">
    {#if Large}
        <path d="M50 3 L95 29 V66 M50 107 L5 81 V44"/>
        <path class="faint" d="M50 17 L17 36 V74 L30 81.500 M50 93 L83 74 V36 L70 28.500"/>
        <path class="node" d="M48 1 h4 v4 h-4z M93 64 h4 v4 h-4z M48 105 h4 v4 h-4z M3 42 h4 v4 h-4z"/>
    {:else}
        <path class="full" d="M50 4 L94 29.500 V80.500 L50 106 L6 80.500 V29.500 Z"/>
    {/if}

    {#if Locked}
        <path class="node" d="M37 52 V44 h4 V38 h4 V34 h10 v4 h4 v6 h4 v8 h4 v24 h-34 v-24z M43 52 h14 v-7 h-4 v-5 h-6 v5 h-4z M47 60 v8 h6 v-8z" fill-rule="evenodd"/>
    {:else}
        <text x="50" y="55" dy=".34em" font-size={Large ? 36 : 46}>{Class}</text>
    {/if}
</svg>

<style>
    svg { flex: none; display: block; --hex: rgb(var(--class)); }
    path { fill: none; stroke: var(--hex); stroke-width: 2.6; }
    .full { stroke-width: 5; fill: rgba(var(--class), .1); }
    .faint { opacity: .45; }
    .node { fill: var(--hex); stroke: none; }
    text { font-family: var(--font); font-weight: 600; text-anchor: middle; fill: var(--hex); }
    .locked { --hex: #7fb5a9; }
</style>
