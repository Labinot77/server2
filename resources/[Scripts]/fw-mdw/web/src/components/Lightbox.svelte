<script>
  export let src = null;
  export let onClose = () => {};
</script>

{#if src}
  <div class="mdt-modal-wrap" on:mousedown={onClose} style="background:rgba(5,7,10,0.85)">
    <img {src} alt="" style="max-width:86%;max-height:86%;border-radius:6px;box-shadow:0 30px 80px rgba(0,0,0,.6)" />
  </div>
{/if}
