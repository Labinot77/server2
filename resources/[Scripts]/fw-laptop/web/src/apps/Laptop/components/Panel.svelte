<script>
    import { fly } from "svelte/transition";

    export let Icon;
    export let Title;
    export let Description = "";
</script>

<div class="panel" transition:fly={{ y: -20, duration: 150 }}>
    <div class="header">
        <i class="fas fa-{Icon}"></i>
        <div>
            <h1 class="t-title">{Title}</h1>
            <p class="t-muted">{Description}</p>
        </div>
    </div>
    <div class="t-splitter"></div>
    <div class="body t-scroll"><slot/></div>
    <slot name="footer"/>
</div>

<style>
    /* Light menu bar panel: the t-* classes inside it pick these colours up */
    .panel {
        --text: #1d1f24;
        --muted: #6b7280;
        --line: rgba(29, 31, 36, .12);
        --card: #fff;
        --card-hover: #eef1f5;

        position: absolute;
        z-index: 200;
        top: calc(var(--menubar) + 1vh);
        right: 1vh;
        width: 34vh;
        max-height: 62vh;
        box-sizing: border-box;
        display: flex;
        flex-direction: column;
        padding: 1.6vh;
        border-radius: 1.2vh;
        background: #f5f7fa;
        box-shadow: 0 2vh 5vh rgba(0, 0, 0, .35);
    }

    .header { display: flex; gap: 1.2vh; align-items: flex-start; }
    .header i { font-size: 1.85vh; color: var(--text); margin-top: .3vh; }
    .header .t-muted { margin-top: .3vh; }

    .body {
        flex: 1;
        min-height: 0;
        display: flex;
        flex-direction: column;
        gap: .93vh;
        padding-right: .4vh;
        margin-bottom: 1.2vh;
    }
</style>
