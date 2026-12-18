<script>
  import { Search } from 'lucide-svelte';
  import Modal from './Modal.svelte';
  import Skel from './Skel.svelte';
  import Empty from './Empty.svelte';
  import { query } from '../lib/store';
  import { day, debounce } from '../lib/util';
  export let open = false;
  export let title = 'Link Record';
  export let kind = undefined;
  export let exclude = [];
  export let onPick = () => {};
  export let onClose = () => {};
  let text = '';
  const records = query('search:records');
  const search = debounce(q => records.set({ query: q, kind }), 300);
  $: if (open) search(text);
  $: if (!open) text = '';
  $: list = ($records.data?.list || []).filter(r => !exclude.includes(r.id));
</script>

<Modal {open} {title} {onClose}>
  <div class="mdt-search" style="background:#222a39;height:42px">
    <!-- svelte-ignore a11y-autofocus -->
    <input autofocus bind:value={text} placeholder="Search by title or #ID" />
    <Search />
  </div>
  <div style="max-height:330px;overflow-y:auto;margin-top:8px" class="mdt-scroll">
    {#if $records.fetching && !list.length}<Skel height={52} count={4} />{/if}
    {#if !$records.fetching && !list.length}<Empty>No records found.</Empty>{/if}
    {#each list as r (r.id)}
      <button class="mdt-pick" on:click={() => onPick(r)}>
        <span><b>{r.title}</b><small>{r.author} · {day(r.time)}</small></span>
        <span class="num">#{r.id}</span>
      </button>
    {/each}
  </div>
</Modal>
