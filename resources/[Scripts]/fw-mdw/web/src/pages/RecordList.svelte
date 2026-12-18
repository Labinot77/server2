<script>
  import { Plus } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go, can } from '../lib/store';
  import { pageLabels, kindPage, kindLabel, stamp, debounce } from '../lib/util';
  import { createPerm } from '../lib/records';
  export let kind;
  let text = '';
  const list = query('records:list');
  const load = debounce(q => list.set({ kind, query: q }), 300);
  $: load(text);
  $: rows = $list.data?.list || [];
  $: label = pageLabels[kindPage[kind]];
</script>

<Page title={label} right="{rows.length}{$list.data?.more ? '+' : ''} {rows.length === 1 ? 'Record' : 'Records'}">
  <svelte:fragment slot="actions">
    {#if can(createPerm[kind])}<button class="mdt-btn primary" on:click={() => go('record', { kind })}><Plus size={16} /> New {kindLabel[kind]}</button>{/if}
  </svelte:fragment>
  <FilterBar autofocus bind:value={text} placeholder="Search {label.toLowerCase()} by title, author or #ID" />
  <div class="mdt-scroll">
    {#if ($list.fetching || $list.loading) && !rows.length}<Skel height={76} />{/if}
    {#if !$list.fetching && !$list.loading && !rows.length}<Empty>No {label.toLowerCase()} found.</Empty>{/if}
    {#each rows as r (r.id)}
      <button class="mdt-card" style="min-height:76px;margin-bottom:8px" on:click={() => go('record', { kind, id: r.id })}>
        <span class="mdt-h" style="font-size:22px;color:#8c97a8;width:70px">#{r.id}</span>
        <div style="flex:1;min-width:0">
          <div class="mdt-card-name" style="font-size:17px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{r.title}</div>
          <div class="mdt-card-sub">{r.author} · {r.department} · {stamp(r.time)}</div>
        </div>
        <div class="mdt-tags" style="margin-top:0;justify-content:flex-end;max-width:420px">
          {#if r.status}<Tag tone={r.status === 'Enacted' || r.status === 'Concluded' ? 'green' : 'amber'}>{r.status}</Tag>{/if}
          {#if r.shared}<Tag tone="purple">Shared</Tag>{/if}
          {#each (r.tags || []).slice(0, 4) as t (t)}<Tag>{t}</Tag>{/each}
        </div>
      </button>
    {/each}
  </div>
</Page>
