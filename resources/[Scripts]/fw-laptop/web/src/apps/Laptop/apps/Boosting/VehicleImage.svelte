<script>
    // Picture from the FiveM docs. Custom cars have none, they get an icon.
    export let Vehicle = "";
    export let IconSize = 6; // vh

    let Failed = false;

    $: Source = `https://docs.fivem.net/vehicles/${encodeURIComponent(`${Vehicle}`.toLowerCase())}.webp`;
    $: Source, Failed = false;
</script>

{#if Failed}
    <i class="fas fa-car-side" aria-hidden="true" style="font-size: {IconSize}vh;"></i>
{:else}
    <img src={Source} alt="" draggable="false" on:error={() => Failed = true}/>
{/if}

<style>
    img { display: block; width: 100%; height: 100%; object-fit: contain; }
    i { color: rgba(var(--class), .55); }
</style>
