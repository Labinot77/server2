<script>
  import { Plus, Pencil, Trash2, ImagePlus } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Select from '../components/Select.svelte';
  import Editor from '../components/Editor.svelte';
  import ImagePicker from '../components/ImagePicker.svelte';
  import Lightbox from '../components/Lightbox.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can } from '../lib/store';
  import { sanitize, ago } from '../lib/util';
  const blank = () => ({ id: null, title: '', body: '', plate: '', data: { kind: 'vehicle', model: '', color: '', images: [] } });
  let active = true, text = '', form = null, attaching = false, removing = null, preview = null;
  const list = query('bolos:list');
  $: list.set({ active });
  $: manage = can('bolos.manage');
  $: rows = ($list.data?.list || []).filter(b => !text || `${b.title} ${b.plate || ''} ${b.data?.model || ''}`.toLowerCase().includes(text.toLowerCase()));
  const tone = k => (k === 'person' ? 'purple' : k === 'vehicle' ? 'amber' : 'white');
  const save = async () => { if ((await act('bolos:save', form, 'BOLO saved.'))?.ok !== false) form = null; };
  const remove = async () => { await act('bolos:delete', { id: removing }, 'BOLO deleted.'); removing = null; };
</script>

<Page title="BOLOs" right="{rows.length} {active ? 'Active' : 'Cleared'}">
  <svelte:fragment slot="actions">{#if manage}<button class="mdt-btn primary" on:click={() => (form = blank())}><Plus size={16} /> New BOLO</button>{/if}</svelte:fragment>
  <FilterBar autofocus bind:value={text} placeholder="Search by title, plate or model" />
  <div class="mdt-settings-tabs">
    <button data-active={active ? 'true' : 'false'} on:click={() => (active = true)} data-sound="tab">Active</button>
    <button data-active={active ? 'false' : 'true'} on:click={() => (active = false)} data-sound="tab">Cleared</button>
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={140} count={4} />{/if}
    {#if $list.data && !rows.length}<Empty>No BOLOs.</Empty>{/if}
    <div class="mdt-grid2">
      {#each rows as b (b.id)}
        <article class="mdt-panel" style="padding:14px;gap:10px">
          <div style="display:flex;align-items:center;gap:8px">
            <Tag tone={tone(b.data?.kind)}>{b.data?.kind || 'vehicle'}</Tag>
            <span class="mdt-h" style="font-size:20px;flex:1">{b.title}</span>
            {#if manage}
              <button class="mdt-icon-btn" on:click={() => (form = { ...b, plate: b.plate || '', data: { kind: 'vehicle', model: '', color: '', images: [], ...(b.data || {}) } })}><Pencil /></button>
              <button class="mdt-icon-btn" on:click={() => (removing = b.id)} data-sound="cancel"><Trash2 /></button>
            {/if}
          </div>
          <div class="mdt-tags" style="margin-top:0">
            {#if b.plate}<Tag tone="amber">Plate {b.plate}</Tag>{/if}
            {#if b.data?.model}<Tag tone="white">{b.data.model}</Tag>{/if}
            {#if b.data?.color}<Tag tone="white">{b.data.color}</Tag>{/if}
          </div>
          {#if (b.data?.images || []).length}
            <div style="display:flex;gap:6px">
              {#each b.data.images.slice(0, 4) as src (src)}<button on:click={() => (preview = src)} style="width:92px;height:58px;border-radius:4px;overflow:hidden"><img {src} alt="" style="width:100%;height:100%;object-fit:cover" /></button>{/each}
            </div>
          {/if}
          <div class="mdt-editor-area" style="background:transparent;padding:0;min-height:0;font-size:14px">{@html sanitize(b.body)}</div>
          <div style="display:flex;align-items:center;gap:8px">
            <span style="font-size:12.5px;color:#8c97a8;flex:1">{b.author} · {ago(b.time)}</span>
            {#if manage}<button class="mdt-btn dark" style="height:30px" on:click={() => act('bolos:toggle', { id: b.id, active: !b.active }, b.active ? 'BOLO cleared.' : 'BOLO reactivated.')}>{b.active ? 'Clear BOLO' : 'Reactivate'}</button>{/if}
          </div>
        </article>
      {/each}
    </div>
  </div>
</Page>

<Modal open={!!form && !attaching} title={form?.id ? 'Edit BOLO' : 'New BOLO'} wide onClose={() => (form = null)}>
  {#if form}
    <div style="display:grid;grid-template-columns:180px 1fr;gap:12px">
      <div><label class="mdt-label">Type</label><Select bind:value={form.data.kind} options={[{ value: 'vehicle', label: 'Vehicle' }, { value: 'person', label: 'Person' }, { value: 'other', label: 'Other' }]} width="100%" /></div>
      <div><label class="mdt-label">Title</label><input class="mdt-input" value={form.title} on:input={e => (form.title = e.target.value.slice(0, 120))} /></div>
    </div>
    <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:12px;margin-top:12px">
      <div><label class="mdt-label">Plate</label><input class="mdt-input" value={form.plate} on:input={e => (form.plate = e.target.value.toUpperCase().slice(0, 12))} /></div>
      <div><label class="mdt-label">{form.data.kind === 'person' ? 'Description' : 'Model'}</label><input class="mdt-input" value={form.data.model || ''} on:input={e => (form.data.model = e.target.value.slice(0, 48))} /></div>
      <div><label class="mdt-label">Color</label><input class="mdt-input" value={form.data.color || ''} on:input={e => (form.data.color = e.target.value.slice(0, 32))} /></div>
    </div>
    <div style="display:flex;align-items:center;gap:8px;margin-top:12px">
      <label class="mdt-label" style="margin:0;flex:1">Details</label>
      <button class="mdt-small-btn" on:click={() => (attaching = true)}><ImagePlus size={12} /> Images ({(form.data.images || []).length})</button>
    </div>
    <div style="margin-top:6px"><Editor value={form.body} on:change={e => form && (form.body = e.detail)} minHeight={160} /></div>
  {/if}
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (form = null)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={save} disabled={!form?.title?.trim()}>Save</button>
  </svelte:fragment>
</Modal>
<ImagePicker open={attaching} images={form?.data?.images || []} onClose={() => (attaching = false)} onAdd={url => (form.data.images = [...new Set([...(form.data.images || []), url])].slice(0, 12))} />
<Confirm open={!!removing} title="Delete BOLO" confirm="Delete" danger onConfirm={remove} onClose={() => (removing = null)} />
<Lightbox src={preview} onClose={() => (preview = null)} />
