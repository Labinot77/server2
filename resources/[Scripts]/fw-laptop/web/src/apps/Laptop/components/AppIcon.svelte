<script>
    export let App;
    export let Small = false;
</script>

<div class="tile" class:small={Small}>
    {#if App.Icon}
        <i class="fas fa-{App.Icon}"></i>
    {:else}
        <img alt="" src="./images/app-icons/{App.Image}"/>
    {/if}
</div>

<style>
    .tile {
        width: 5.09vh;
        height: 5.09vh;
        display: flex;
        align-items: center;
        justify-content: center;
        flex-shrink: 0;
        border-radius: 1.39vh;
        background: radial-gradient(90.32% 90.32% at 50% 9.68%, rgba(255, 255, 255, .25) 0%, rgba(119, 119, 119, .25) 100%);
    }

    .tile img { width: 3.24vh; height: 3.24vh; object-fit: contain; }

    .tile i {
        font-size: 2.4vh;
        background: linear-gradient(180deg, #00f8b9 0%, #6a8cff 100%);
        -webkit-background-clip: text;
        -webkit-text-fill-color: transparent;
    }

    .tile.small { width: 2.2vh; height: 2.2vh; border-radius: .5vh; }
    .tile.small img { width: 1.5vh; height: 1.5vh; }
    .tile.small i { font-size: 1.1vh; }
</style>
