<script>
  import { Plus, X } from 'lucide-svelte';
  import Avatar from './Avatar.svelte';
  import PersonPicker from './PersonPicker.svelte';
  import { go } from '../lib/store';
  export let label;
  export let person = null;
  export let staff = false;
  export let disabled = false;
  export let onPick = () => {};
  export let onClear = () => {};
  let picking = false;
</script>

<div style="margin-bottom:10px">
  <label class="mdt-label">{label}</label>
  {#if person}
    <div class="mdt-action" style="cursor:default;margin-bottom:0">
      <Avatar name={person.name} photo={person.photo} size={28} />
      <button style="flex:1;text-align:left" on:click={() => go(staff ? 'staffMember' : 'citizen', { cid: person.cid })}>{person.name} <span style="color:#9aa5b5;font-size:12px">#{person.cid}</span></button>
      {#if !disabled}<button on:click={onClear} data-sound="cancel"><X size={15} /></button>{/if}
    </div>
  {:else}
    <button class="mdt-btn dark" style="width:100%" {disabled} on:click={() => (picking = true)}><Plus size={15} /> Select {label}</button>
  {/if}
  <PersonPicker open={picking} title="Select {label}" {staff} onClose={() => (picking = false)} onPick={p => { onPick(p); picking = false; }} />
</div>
