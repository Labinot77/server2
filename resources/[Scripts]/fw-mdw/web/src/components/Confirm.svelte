<script>
  import Modal from './Modal.svelte';
  export let open = false;
  export let title = 'Are you sure?';
  export let text = '';
  export let confirm = 'Confirm';
  export let danger = false;
  export let onConfirm = () => {};
  export let onClose = () => {};
</script>

<Modal {open} {title} {onClose}>
  {#if text}<div style="text-align:center;color:#c9d1dd;font-size:15px;line-height:1.5">{text}</div>{/if}
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={onClose} data-sound="cancel">Cancel</button>
    <button class="mdt-btn {danger ? 'danger' : 'primary'}" on:click={onConfirm}>{confirm}</button>
  </svelte:fragment>
</Modal>
