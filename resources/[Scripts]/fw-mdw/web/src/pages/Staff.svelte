<script>
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Select from '../components/Select.svelte';
  import Avatar from '../components/Avatar.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go, session } from '../lib/store';
  let text = '', department = '', category = '';
  const list = query('staff:list');
  list.set({});
  $: filtered = ($list.data?.list || [])
    .filter(s => (!department || s.department === department) && (!category || s.category === category))
    .filter(s => !text || `${s.name} ${s.callsign || ''} ${s.cid}`.toLowerCase().includes(text.toLowerCase()))
    .sort((a, b) => String(a.callsign || 'zzz').localeCompare(String(b.callsign || 'zzz'), undefined, { numeric: true }));
</script>

<Page title="Staff" right="{filtered.length} Members">
  <FilterBar autofocus bind:value={text} placeholder="Search by name, callsign or State ID" />
  <div class="mdt-filters">
    <Select bind:value={category} options={[{ value: '', label: 'All Categories' }, ...($session?.categories || []).map(c => ({ value: c, label: c }))]} />
    <Select bind:value={department} options={[{ value: '', label: 'All Departments' }, ...($session?.departments || []).map(d => ({ value: d.label, label: d.label }))]} />
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel />{/if}
    {#if $list.data && !filtered.length}<Empty>No staff found.</Empty>{/if}
    <div class="mdt-grid2">
      {#each filtered as s (s.cid)}
        <button class="mdt-card" on:click={() => go('staffMember', { cid: s.cid })}>
          <Avatar name={s.name} photo={s.photo} />
          <div style="min-width:0">
            <div class="mdt-card-name">{#if s.callsign}<span style="color:#36e0bc;margin-right:8px">{s.callsign}</span>{/if}{s.name}</div>
            <div class="mdt-card-sub">State ID #{s.cid}</div>
            <div class="mdt-tags"><Tag tone="dept">{s.department}</Tag><Tag tone="rank">{s.rank}</Tag></div>
          </div>
        </button>
      {/each}
    </div>
  </div>
</Page>
