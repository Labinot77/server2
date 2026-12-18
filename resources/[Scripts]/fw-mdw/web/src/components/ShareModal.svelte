<script>
  import { Plus, X } from 'lucide-svelte';
  import Modal from './Modal.svelte';
  import PersonPicker from './PersonPicker.svelte';
  import { act, session } from '../lib/store';
  export let open = false;
  export let record = null;
  export let onClose = () => {};
  let departments = [], staff = [], picking = false;
  $: if (open && record) { departments = record.sharedWith?.departments || []; staff = (record.sharedWith?.staff || []).map(s => (typeof s === 'object' ? s : { cid: s, name: `Staff #${s}` })); }
  const toggle = id => (departments = departments.includes(id) ? departments.filter(d => d !== id) : [...departments, id]);
  const save = async () => {
    const res = await act('records:share', { id: record.id, departments, staff: staff.map(s => s.cid) }, departments.length || staff.length ? 'Document shared.' : 'Sharing removed.');
    if (res?.ok !== false) onClose();
  };
</script>

<Modal open={open && !picking} title="Share Document" {onClose}>
  <label class="mdt-label">Departments</label>
  <div style="display:flex;flex-wrap:wrap;gap:6px">
    {#each $session?.departments || [] as d (d.id)}
      {@const on = departments.includes(d.id)}
      <button class="mdt-btn" style="height:32px;background:{on ? '#bcdcfb' : '#222a39'};color:{on ? '#182131' : '#e3e8f0'}" on:click={() => toggle(d.id)} data-sound={on ? 'toggleOff' : 'toggleOn'}>{d.label}</button>
    {/each}
  </div>
  <label class="mdt-label" style="margin-top:16px">Staff</label>
  {#if !staff.length}<div style="font-size:13px;color:#8c97a8;margin-bottom:6px">Not shared with anyone directly.</div>{/if}
  {#each staff as s (s.cid)}
    <div class="mdt-pick" style="cursor:default">
      <span class="av">{String(s.name).slice(0, 2).toUpperCase()}</span>
      <span><b>{s.name}</b><small>#{s.cid}</small></span>
      <button style="margin-left:auto" on:click={() => (staff = staff.filter(x => x.cid !== s.cid))} data-sound="cancel"><X size={15} /></button>
    </div>
  {/each}
  <button class="mdt-btn dark" style="width:100%;margin-top:6px" on:click={() => (picking = true)}><Plus size={15} /> Add Staff</button>
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={onClose} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={save}>Save</button>
  </svelte:fragment>
</Modal>
<PersonPicker open={open && picking} title="Share With Staff" staff multi exclude={staff.map(s => s.cid)} actionLabel="Add" onClose={() => (picking = false)} onPick={list => { staff = [...staff, ...list]; picking = false; }} />
