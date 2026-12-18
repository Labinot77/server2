<script>
  import { Plus } from 'lucide-svelte';
  export let placeholder = '';
  export let upper = false;
  export let max = 32;
  export let onAdd = () => {};
  let value = '';
  const add = () => { const v = (upper ? value.toUpperCase() : value).trim(); if (v) { onAdd(v); value = ''; } };
</script>

<div style="display:flex;gap:6px;margin-top:6px">
  <input class="mdt-input" style="height:32px;font-size:13px" {value} on:input={e => (value = e.target.value.slice(0, max))} on:keydown={e => e.key === 'Enter' && add()} {placeholder} />
  <button class="mdt-small-btn" style="height:32px" on:click={add}><Plus size={12} /></button>
</div>
