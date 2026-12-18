<script>
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Select from '../components/Select.svelte';
  import Avatar from '../components/Avatar.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go } from '../lib/store';
  import { debounce } from '../lib/util';
  let text = '', dna = '', sort = 'id:desc';
  const list = query('citizens:list');
  const load = debounce((q, d, s) => { const [by, order] = s.split(':'); list.set({ query: q, dna: d, sort: by, order }); }, 300);
  $: load(text, dna, sort);
  $: people = $list.data?.list || [];
</script>

<Page title="Citizens" right="{$list.data?.total ?? 0} Registered">
  <FilterBar autofocus bind:value={text} placeholder="Search by name or State ID" />
  <div class="mdt-filters">
    <input class="mdt-input" style="width:260px" bind:value={dna} placeholder="Filter by DNA" />
    <Select bind:value={sort} options={[{ value: 'id:desc', label: 'Newest First' }, { value: 'id:asc', label: 'Oldest First' }, { value: 'name:asc', label: 'Name A-Z' }, { value: 'name:desc', label: 'Name Z-A' }]} />
  </div>
  <div class="mdt-scroll">
    {#if ($list.fetching || $list.loading) && !people.length}<Skel />{/if}
    {#if !$list.fetching && !$list.loading && !people.length}<Empty>No citizens found.</Empty>{/if}
    <div class="mdt-grid2">
      {#each people as p (p.cid)}
        <button class="mdt-card" on:click={() => go('citizen', { cid: p.cid })}>
          <Avatar name={p.name} photo={p.photo} />
          <div><div class="mdt-card-name">{p.name}</div><div class="mdt-card-sub">State ID #{p.cid}</div></div>
        </button>
      {/each}
    </div>
  </div>
</Page>
