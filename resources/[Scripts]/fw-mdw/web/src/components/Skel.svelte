<script>
  export let height = 102;
  export let count = 6;
  export let style = '';
</script>

{#each Array(count) as _}<div class="mdt-skel" style="height:{height}px;margin-bottom:10px;{style}" />{/each}
