<script>
  import { Plus, Link2 } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, go, can } from '../lib/store';
  import { stamp } from '../lib/util';
  let text = '';
  const list = query('records:list');
  $: list.set({ kind: 'board', query: text });
  $: rows = $list.data?.list || [];
</script>

<Page title="Connection Boards" right="{rows.length} Boards">
  <svelte:fragment slot="actions">{#if can('boards.create')}<button class="mdt-btn primary" on:click={() => go('board', {})}><Plus size={16} /> New Board</button>{/if}</svelte:fragment>
  <FilterBar autofocus bind:value={text} placeholder="Search boards" />
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={76} />{/if}
    {#if $list.data && !rows.length}<Empty>No connection boards yet.</Empty>{/if}
    <div class="mdt-grid2">
      {#each rows as b (b.id)}
        <button class="mdt-card" on:click={() => go('board', { id: b.id })}>
          <span class="mdt-card-avatar"><Link2 size={30} /></span>
          <div><div class="mdt-card-name">{b.title}</div><div class="mdt-card-sub">{b.author} · Updated {stamp(b.updated)}</div></div>
        </button>
      {/each}
    </div>
  </div>
</Page>
