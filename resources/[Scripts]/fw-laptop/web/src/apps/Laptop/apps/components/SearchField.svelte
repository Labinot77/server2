<script>
    export let Value = "";
    export let Placeholder = "Search";
</script>

<label>
    <i class="fas fa-search" aria-hidden="true"></i>
    <input class="t-input" placeholder={Placeholder} aria-label={Placeholder} bind:value={Value}/>
</label>

<style>
    label { position: relative; flex: 1; min-width: 0; display: block; }
    i { position: absolute; left: 1.3vh; top: 50%; transform: translateY(-50%); font-size: 1.3vh; color: var(--muted); }
    .t-input { padding-left: 3.6vh; }
</style>
