<script>
  import { Plus, Trash2 } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Select from '../components/Select.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Editor from '../components/Editor.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can, session } from '../lib/store';
  import { sanitize, ago } from '../lib/util';
  $: categories = $session?.categories || ['Law Enforcement', 'Medical', 'Judicial'];
  let category = '', creating = false, removing = null;
  let form = { title: '', body: '', category: 'Law Enforcement', image: '' };
  const list = query('announcements:list');
  $: list.set({ category: category || undefined });
  const post = async () => {
    if ((await act('announcements:create', form, 'Announcement posted.'))?.ok === false) return;
    creating = false;
    form = { title: '', body: '', category: categories[0], image: '' };
  };
  const remove = async () => { await act('announcements:delete', { id: removing }, 'Announcement deleted.'); removing = null; };
</script>

<Page title="Announcements" right="{$list.data?.list?.length ?? 0} posted">
  <svelte:fragment slot="actions">
    {#if can('announcements.create')}<button class="mdt-btn primary" on:click={() => (creating = true)}><Plus size={16} /> New Announcement</button>{/if}
  </svelte:fragment>
  <div class="mdt-filters"><Select bind:value={category} options={[{ value: '', label: 'All Categories' }, ...categories.map(c => ({ value: c, label: c }))]} /></div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={160} count={3} />{/if}
    {#if $list.data && !($list.data.list || []).length}<Empty>No announcements yet.</Empty>{/if}
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px">
      {#each $list.data?.list || [] as a (a.id)}
        <article class="mdt-panel" style="padding:16px;gap:10px">
          <div style="display:flex;align-items:center;gap:10px">
            <span class="mdt-h" style="font-size:22px;flex:1">{a.title}</span>
            <Tag tone="dept">{a.category}</Tag>
            {#if can('announcements.delete')}<button class="mdt-icon-btn" on:click={() => (removing = a.id)} data-sound="cancel"><Trash2 /></button>{/if}
          </div>
          {#if a.image}<img src={a.image} alt="" style="width:100%;max-height:220px;object-fit:cover;border-radius:4px" />{/if}
          <div class="mdt-editor-area" style="background:transparent;padding:0;min-height:0">{@html sanitize(a.body)}</div>
          <div style="font-size:12.5px;color:#8c97a8">Posted by {a.author} · {ago(a.time)}</div>
        </article>
      {/each}
    </div>
  </div>
</Page>

<Modal open={creating} title="New Announcement" wide onClose={() => (creating = false)}>
  <div class="mdt-grid2">
    <div><label class="mdt-label">Title</label><input class="mdt-input" bind:value={form.title} maxlength="120" /></div>
    <div><label class="mdt-label">Category</label><Select bind:value={form.category} options={categories} width="100%" /></div>
  </div>
  <label class="mdt-label" style="margin-top:12px">Image URL (optional)</label>
  <input class="mdt-input" bind:value={form.image} placeholder="https://..." />
  <label class="mdt-label" style="margin-top:12px">Message</label>
  <Editor value={form.body} on:change={e => form && (form.body = e.detail)} minHeight={180} />
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (creating = false)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={post} disabled={!form.title.trim()}>Post</button>
  </svelte:fragment>
</Modal>
<Confirm open={!!removing} title="Delete Announcement" text="This announcement will be removed for everyone." confirm="Delete" danger onConfirm={remove} onClose={() => (removing = null)} />
