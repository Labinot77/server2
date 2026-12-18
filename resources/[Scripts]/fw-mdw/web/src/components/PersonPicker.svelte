<script>
  import { Search } from 'lucide-svelte';
  import Modal from './Modal.svelte';
  import Skel from './Skel.svelte';
  import Empty from './Empty.svelte';
  import { query } from '../lib/store';
  import { initials, debounce } from '../lib/util';
  export let open = false;
  export let title = '';
  export let staff = false;
  export let exclude = [];
  export let multi = false;
  export let actionLabel = 'Add';
  export let onPick = () => {};
  export let onClose = () => {};
  let text = '', picked = [];
  const people = query('search:people');
  const search = debounce(q => people.set({ query: q, staff }), 300);
  $: if (open) search(text);
  $: if (!open) { text = ''; picked = []; }
  $: list = ($people.data?.list || []).filter(p => !exclude.includes(p.cid));
  const toggle = p => (picked = picked.some(x => x.cid === p.cid) ? picked.filter(x => x.cid !== p.cid) : [...picked, p]);
</script>

<Modal {open} {title} {onClose}>
  <div class="mdt-search" style="background:#222a39;height:42px">
    <!-- svelte-ignore a11y-autofocus -->
    <input autofocus bind:value={text} placeholder={staff ? 'Search staff by name or ID' : 'Search citizens by name or ID'} />
    <Search />
  </div>
  <div style="max-height:330px;overflow-y:auto;margin-top:8px" class="mdt-scroll">
    {#if $people.fetching && !list.length}<Skel height={52} count={4} />{/if}
    {#if !$people.fetching && !list.length}<Empty>No one found.</Empty>{/if}
    {#each list as p (p.cid)}
      <button class="mdt-pick" data-active={picked.some(x => x.cid === p.cid) ? 'true' : 'false'} on:click={() => (multi ? toggle(p) : onPick(p))}>
        <span class="av">{initials(p.name)}</span>
        <span><b>{p.name}</b><small>{staff ? `${p.department || ''}${p.callsign ? ` · ${p.callsign}` : ''}` : `State ID ${p.cid}`}</small></span>
        <span class="num">#{p.cid}</span>
      </button>
    {/each}
  </div>
  <svelte:fragment slot="actions">
    {#if multi}
      <button class="mdt-btn dark" on:click={onClose} data-sound="cancel">Cancel</button>
      <button class="mdt-btn primary" disabled={!picked.length} on:click={() => onPick(picked)}>{actionLabel} {picked.length ? `(${picked.length})` : ''}</button>
    {/if}
  </svelte:fragment>
</Modal>
