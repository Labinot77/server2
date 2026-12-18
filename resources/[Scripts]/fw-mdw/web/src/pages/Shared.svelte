<script>
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go } from '../lib/store';
  import { kindLabel, stamp } from '../lib/util';
  const list = query('records:shared');
  list.set({});
  let tab = 'with', text = '';
  $: rows = ($list.data?.list || []).filter(r => (tab === 'with' ? !r.byMe : r.byMe)).filter(r => !text || `${r.title} ${r.author} ${r.id}`.toLowerCase().includes(text.toLowerCase()));
</script>

<Page title="Shared Reports" right="{rows.length} Records">
  <FilterBar autofocus bind:value={text} placeholder="Search shared records" />
  <div class="mdt-settings-tabs">
    <button data-active={tab === 'with' ? 'true' : 'false'} on:click={() => (tab = 'with')} data-sound="tab">Shared With Me</button>
    <button data-active={tab === 'by' ? 'true' : 'false'} on:click={() => (tab = 'by')} data-sound="tab">Shared By Me</button>
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={76} />{/if}
    {#if $list.data && !rows.length}<Empty>Nothing has been shared {tab === 'with' ? 'with you' : 'by you'} yet.</Empty>{/if}
    {#each rows as r (r.id)}
      <button class="mdt-card" style="min-height:76px;margin-bottom:8px" on:click={() => go('record', { kind: r.kind, id: r.id })}>
        <span class="mdt-h" style="font-size:22px;color:#8c97a8;width:70px">#{r.id}</span>
        <div style="flex:1;min-width:0"><div class="mdt-card-name" style="font-size:17px">{r.title}</div><div class="mdt-card-sub">{r.author} · {r.department} · {stamp(r.updated)}</div></div>
        <Tag tone="dept">{kindLabel[r.kind] || r.kind}</Tag>
      </button>
    {/each}
  </div>
</Page>
