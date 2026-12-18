<script>
  import { Copy, Trash2, Plus } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, notify } from '../lib/store';
  import { stamp } from '../lib/util';
  let mine = false, photo = null, caption = '', removing = false, adding = null;
  const list = query('gallery:list');
  $: list.set({ mine });
  $: rows = $list.data?.list || [];
  const open = p => { photo = p; caption = p.caption || ''; };
  const copy = url => { const t = document.createElement('textarea'); t.value = url; document.body.appendChild(t); t.select(); document.execCommand('copy'); t.remove(); notify('Link copied.'); };
  const remove = async () => { const res = await act('gallery:delete', { id: photo.id }, 'Photo deleted.'); removing = false; if (res?.ok !== false) photo = null; };
  const add = async () => { if ((await act('gallery:add', adding, 'Photo added.'))?.ok !== false) adding = null; };
</script>

<Page title="Gallery" right="{rows.length} Photos">
  <svelte:fragment slot="actions"><button class="mdt-btn primary" on:click={() => (adding = { url: '', caption: '' })}><Plus size={16} /> Add Photo</button></svelte:fragment>
  <div class="mdt-settings-tabs">
    <button data-active={mine ? 'false' : 'true'} on:click={() => (mine = false)} data-sound="tab">All Photos</button>
    <button data-active={mine ? 'true' : 'false'} on:click={() => (mine = true)} data-sound="tab">My Photos</button>
    <span style="flex:1" />
    <span style="font-size:12.5px;color:#8c97a8;align-self:center">Photos added to the MDT appear here.</span>
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={150} count={3} />{/if}
    {#if $list.data && !rows.length}<Empty>No photos yet.</Empty>{/if}
    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:10px">
      {#each rows as p (p.id)}
        <button on:click={() => open(p)} style="border-radius:4px;overflow:hidden;background:#222a39;text-align:left">
          <img src={p.url} alt="" style="width:100%;aspect-ratio:16 / 10;object-fit:cover;display:block" />
          <div style="padding:8px 10px">
            <div style="font-size:13.5px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{p.caption || p.location || 'Photo'}</div>
            <div style="font-size:12px;color:#8c97a8">{p.author} · {stamp(p.time)}</div>
          </div>
        </button>
      {/each}
    </div>
  </div>
</Page>

<Modal open={!!photo && !removing} onClose={() => (photo = null)} wide style="width:1100px;padding:24px">
  {#if photo}
    <img src={photo.url} alt="" style="width:100%;max-height:560px;object-fit:contain;border-radius:4px;background:#111" />
    <div style="display:flex;gap:10px;margin-top:14px">
      <input class="mdt-input" value={caption} on:input={e => (caption = e.target.value.slice(0, 160))} placeholder="Add a caption" />
      <button class="mdt-btn primary" on:click={() => act('gallery:caption', { id: photo.id, caption }, 'Caption saved.')}>Save</button>
      <button class="mdt-btn dark" on:click={() => copy(photo.url)}><Copy size={16} /> Copy Link</button>
      <button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /></button>
    </div>
    <div style="font-size:12.5px;color:#8c97a8;margin-top:8px">Taken by {photo.author} at {photo.location || 'an unknown location'} · {stamp(photo.time)}</div>
  {/if}
</Modal>
<Confirm open={removing} title="Delete Photo" confirm="Delete" danger onConfirm={remove} onClose={() => (removing = false)} />
<Modal open={!!adding} title="Add Photo" onClose={() => (adding = null)}>
  {#if adding}
    <label class="mdt-label">Image URL</label>
    <input class="mdt-input" bind:value={adding.url} placeholder="https://..." />
    <label class="mdt-label" style="margin-top:12px">Caption</label>
    <input class="mdt-input" value={adding.caption} on:input={e => (adding.caption = e.target.value.slice(0, 160))} />
  {/if}
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (adding = null)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={add} disabled={!/^https?:\/\//i.test(adding?.url || '')}>Add</button>
  </svelte:fragment>
</Modal>
