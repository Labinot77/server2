<script>
    // Current class -> next class in the header.
    import ClassBadge from "./ClassBadge.svelte";
    import { ClassStyle } from "./_boosting";

    export let Level;

    $: Part = Level.Next ? Math.min(1, Math.max(0, (Level.Xp - Level.From) / (Level.To - Level.From))) : 1;
</script>

<button type="button" class="level" title="See all classes" style={ClassStyle(Level.Class)} on:click>
    <ClassBadge Class={Level.Class}/>
    <span class="info">
        <span class="text"><span>{Level.Next ? `Next: class ${Level.Next}` : "Highest class"}</span><b>{Level.Next ? `${Level.Xp} / ${Level.To}` : Level.Xp} XP</b></span>
        <span class="track"><span style="transform: scaleX({Part});"></span></span>
    </span>
</button>

<style>
    .level { display: flex; align-items: center; gap: 1.1vh; padding: .6vh .8vh; border: none; color: var(--text); background: transparent; cursor: pointer; }
    .level:hover { background: var(--card); }
    .info { width: 27vh; display: flex; flex-direction: column; gap: .7vh; }
    .text { display: flex; justify-content: space-between; font: 1.2vh var(--mono); color: var(--muted); }
    .text b { font-weight: 600; color: var(--text); }
    .track { height: .45vh; overflow: hidden; background: rgba(255, 255, 255, .1); }
    .track span { display: block; height: 100%; transform-origin: left; background: rgb(var(--class)); transition: transform .5s ease-out; }
</style>
