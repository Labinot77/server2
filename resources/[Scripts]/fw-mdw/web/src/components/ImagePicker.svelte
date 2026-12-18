<script>
  import Modal from './Modal.svelte';
  import Empty from './Empty.svelte';
  import { query } from '../lib/store';
  export let open = false;
  export let images = [];
  export let onAdd = () => {};
  export let onClose = () => {};
  let url = '', mode = 'url';
  const gallery = query('gallery:list');
  $: if (open && mode === 'gallery') gallery.set({ mine: false });
  $: if (!open) url = '';
  const valid = u => /^https?:\/\//i.test(u);
  const attach = u => { if (valid(u)) onAdd(u); url = ''; };
</script>

<Modal {open} title="Attach Images" {onClose} wide>
  <div class="mdt-seg" style="margin-bottom:14px">
    <button data-active={mode === 'url' ? 'true' : 'false'} on:click={() => (mode = 'url')} data-sound="tab">Image URL</button>
    <button data-active={mode === 'gallery' ? 'true' : 'false'} on:click={() => (mode = 'gallery')} data-sound="tab">MDT Gallery</button>
  </div>
  {#if mode === 'url'}
    <div style="display:flex;gap:10px">
      <!-- svelte-ignore a11y-autofocus -->
      <input class="mdt-input" autofocus bind:value={url} on:keydown={e => e.key === 'Enter' && attach(url)} placeholder="https://..." />
      <button class="mdt-btn primary" on:click={() => attach(url)} disabled={!valid(url)}>Attach</button>
    </div>
  {:else}
    <div class="mdt-scroll" style="max-height:360px;display:grid;grid-template-columns:repeat(4,1fr);gap:8px;padding:0">
      {#if !($gallery.data?.list || []).length}<Empty style="grid-column:1 / -1">No photos in the gallery yet.</Empty>{/if}
      {#each $gallery.data?.list || [] as g (g.id)}
        <button on:click={() => attach(g.url)} style="aspect-ratio:16 / 10;border-radius:4px;overflow:hidden;outline:{images.includes(g.url) ? '2px solid #bcdcfb' : 'none'}">
          <img src={g.url} alt="" style="width:100%;height:100%;object-fit:cover" />
        </button>
      {/each}
    </div>
  {/if}
  {#if images.length}
    <div style="display:flex;gap:8px;flex-wrap:wrap;margin-top:14px">
      {#each images as src (src)}<img {src} alt="" style="width:96px;height:60px;object-fit:cover;border-radius:4px" />{/each}
    </div>
  {/if}
  <div class="mdt-modal-actions" style="grid-template-columns:1fr"><button class="mdt-btn primary" on:click={onClose}>Done</button></div>
</Modal>
