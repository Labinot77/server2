<script>
    export let App;
</script>

<div class="tile" style="background: {App.Color}; color: {App.Ink || '#fff'};"><i class="fas fa-{App.Icon}"></i></div>

<style>
    .tile {
        width: 6vh;
        height: 6vh;
        display: flex;
        align-items: center;
        justify-content: center;
        font-size: 2.8vh;
        border-radius: 1.5vh;
        box-shadow: 0 .2vh .7vh rgba(0, 0, 0, .25);
    }
</style>
