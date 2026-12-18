<script>
  import { Car } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go } from '../lib/store';
  import { debounce } from '../lib/util';
  import { vehicleFlags } from '../lib/records';
  let text = '';
  const list = query('vehicles:list');
  const load = debounce(q => list.set({ query: q }), 300);
  $: text = text.toUpperCase();
  $: load(text);
  $: rows = $list.data?.list || [];
</script>

<Page title="Vehicles" right="{rows.length} Results">
  <FilterBar autofocus bind:value={text} placeholder="Search by plate" />
  <div class="mdt-scroll">
    {#if ($list.fetching || $list.loading) && !rows.length}<Skel />{/if}
    {#if !$list.fetching && !$list.loading && !rows.length}<Empty>No vehicles found.</Empty>{/if}
    <div class="mdt-grid2">
      {#each rows as v (v.plate)}
        <button class="mdt-card" on:click={() => go('vehicle', { plate: v.plate })}>
          <span class="mdt-card-avatar">{#if v.image}<img src={v.image} alt="" />{:else}<Car size={30} />{/if}</span>
          <div style="min-width:0">
            <div class="mdt-card-name">{v.model || 'Unknown Model'}</div>
            <div class="mdt-card-sub">Owner: {v.ownerName}</div>
            <div class="mdt-tags">
              <Tag tone="amber">{v.plate}</Tag>
              {#if v.bolo}<Tag tone="red">BOLO</Tag>{/if}
              {#each vehicleFlags.filter(f => v.flags?.[f.id]) as f (f.id)}<Tag tone={f.tone}>{f.label}</Tag>{/each}
            </div>
          </div>
        </button>
      {/each}
    </div>
  </div>
</Page>
