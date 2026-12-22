<script context="module">
    // Card art, 260 x 445. The seam runs along these points; both halves of the cover are cut on it.
    const Seam = [[30, 0], [82, 62], [82, 146], [178, 299], [178, 383], [230, 445]];
    export const SeamPoints = Seam.map(Point => Point.join(",")).join(" ");

    // Bleed: the halves overlap a little, so the seam doesn't show while the card is closed.
    const Cut = (Corners, Bleed) => `polygon(${[...Seam.map(([X, Y]) => [X + Bleed, Y]), ...Corners].map(([X, Y]) => `${X / 2.6}% ${Y / 4.45}%`).join(", ")})`;
    export const UpperCut = Cut([[260, 445], [260, 0]], -.6);
    export const LowerCut = Cut([[0, 445], [0, 0]], .6);

    const Mirrors = ["", "translate(260 0) scale(-1 1)", "translate(0 445) scale(1 -1)", "translate(260 445) scale(-1 -1)"];
</script>

<script>
    export let Bright = false; // the same lines, lit up
    export let Edge = false;   // only the glowing cut
</script>

<svg viewBox="0 0 260 445" class:bright={Bright} aria-hidden="true">
    {#if Edge}
        <polyline points={SeamPoints} stroke-width="22" opacity=".25"/>
        <polyline points={SeamPoints} stroke-width="5"/>
    {/if}
    {#each Edge ? [] : Mirrors as Transform}
        <g transform={Transform}>
            <path d="M12 70 V12 H72 M12 12 L70 74 V104 M12 118 V210 M12 222.5 H92"/>
            <path class="faint" d="M70 150 V176 L96 200"/>
            <path class="node" d="M12 12 h9 l-9 9z M10.5 68.5 h3 v3 h-3z M70.5 10.5 h3 v3 h-3z M68.5 102.5 h3 v3 h-3z M10.5 116.5 h3 v3 h-3z M68.5 148.5 h3 v3 h-3z"/>
        </g>
    {/each}
</svg>

<style>
    svg { position: absolute; inset: 0; width: 100%; height: 100%; }
    path { fill: none; stroke: rgba(118, 240, 208, .42); stroke-width: 1; }
    polyline { fill: none; stroke: rgb(var(--class)); stroke-linejoin: round; }
    .faint { stroke: rgba(118, 240, 208, .18); }
    .node { fill: #c9fff0; stroke: none; }
    .bright path { stroke: #a5ffe3; stroke-width: 1.6; }
    .bright .node { stroke: none; fill: #fff; }
</style>
