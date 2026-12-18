<script>
  import { onDestroy } from 'svelte';
  export let open = false;
  export let title = '';
  export let wide = false;
  export let style = '';
  export let onClose = () => {};

  const esc = e => { if (open && e.key === 'Escape') { e.stopPropagation(); onClose(); } };
  window.addEventListener('keydown', esc, true);
  onDestroy(() => window.removeEventListener('keydown', esc, true));
</script>

{#if open}
  <div class="mdt-modal-wrap" on:mousedown={e => e.target === e.currentTarget && onClose()}>
    <div class="mdt-modal" class:wide {style}>
      {#if title}<h2>{title}</h2>{/if}
      <slot />
      {#if $$slots.actions}<div class="mdt-modal-actions"><slot name="actions" /></div>{/if}
    </div>
  </div>
{/if}
