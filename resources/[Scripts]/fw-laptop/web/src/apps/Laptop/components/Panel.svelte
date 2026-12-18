<script>
    import { fly } from "svelte/transition";

    export let Icon;
    export let Title;
    export let Description = "";
</script>

<div class="panel" transition:fly={{ x: 300, duration: 200 }}>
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
    .panel {
        position: absolute;
        z-index: 200;
        top: 2.78vh;
        bottom: 11.5vh;
        right: 2.78vh;
        width: 29.6vh;
        display: flex;
        flex-direction: column;
        padding: 1.67vh 1.2vh;
        border-radius: .37vh;
        border: .28vh solid rgba(16, 23, 41, .48);
        background: var(--surface);
        backdrop-filter: blur(1.39vh);
    }

    .header { display: flex; gap: 1.2vh; align-items: flex-start; }
    .header i { font-size: 1.85vh; color: #fff; margin-top: .2vh; }
    .header .t-muted { margin-top: .46vh; }

    .body {
        flex: 1;
        display: flex;
        flex-direction: column;
        gap: .93vh;
        padding-right: .4vh;
        margin-bottom: 1.2vh;
    }
</style>
