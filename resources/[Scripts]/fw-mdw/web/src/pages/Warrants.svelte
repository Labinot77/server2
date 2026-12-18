<script>
  import { Ban, RotateCcw } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Avatar from '../components/Avatar.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, go, can } from '../lib/store';
  import { ago, day } from '../lib/util';
  const statuses = [{ id: 'active', label: 'Active' }, { id: 'expired', label: 'Expired' }, { id: 'served', label: 'Served' }, { id: 'void', label: 'Void' }];
  let status = 'active', text = '';
  const list = query('warrants:list');
  $: list.set({ status });
  $: rows = ($list.data?.list || []).filter(w => !text || `${w.name} ${w.title} ${w.cid} ${w.incident}`.toLowerCase().includes(text.toLowerCase()));
</script>

<Page title="Warrants" right="{rows.length} {statuses.find(s => s.id === status).label}">
  <FilterBar autofocus bind:value={text} placeholder="Search by name, charge or incident" />
  <div class="mdt-settings-tabs">
    {#each statuses as s (s.id)}<button data-active={status === s.id ? 'true' : 'false'} on:click={() => (status = s.id)} data-sound="tab">{s.label}</button>{/each}
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel />{/if}
    {#if $list.data && !rows.length}<Empty>No {status} warrants.</Empty>{/if}
    <div class="mdt-grid2">
      {#each rows as w (w.id)}
        <div class="mdt-card" style="cursor:default">
          <button on:click={() => w.cid && go('citizen', { cid: w.cid })}><Avatar name={w.name} photo={w.photo} /></button>
          <div style="flex:1;min-width:0">
            <button class="mdt-card-name" style="text-align:left" on:click={() => w.cid && go('citizen', { cid: w.cid })}>{w.name}</button>
            <div class="mdt-card-sub">{w.title}</div>
            <div class="mdt-tags">
              <Tag tone={status === 'active' ? 'red' : 'white'}>{status === 'active' ? 'Wanted' : status}</Tag>
              {#if w.incident}<button on:click={() => go('record', { kind: 'incident', id: w.incident })}><Tag tone="dept">Incident #{w.incident}</Tag></button>{/if}
              <Tag tone="white">Issued {ago(w.time)}</Tag>
              {#if w.expires}<Tag tone="white">Expires {day(w.expires)}</Tag>{/if}
            </div>
          </div>
          {#if can('warrants.manage')}
            <div style="display:flex;flex-direction:column;gap:6px">
              {#if status === 'active'}<button class="mdt-btn danger" style="height:32px" on:click={() => act('warrants:void', { id: w.id }, 'Warrant voided.')}><Ban size={15} /> Void</button>{/if}
              {#if status === 'expired' || status === 'active'}<button class="mdt-btn dark" style="height:32px" on:click={() => act('warrants:extend', { id: w.id }, 'Warrant renewed.')}><RotateCcw size={15} /> Renew</button>{/if}
            </div>
          {/if}
        </div>
      {/each}
    </div>
  </div>
</Page>
