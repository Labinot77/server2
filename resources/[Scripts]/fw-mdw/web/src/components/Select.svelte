<script>
  import { ChevronDown, ChevronUp } from 'lucide-svelte';
  import { outside } from '../lib/actions';
  export let value;
  export let options = [];
  export let placeholder = 'Select';
  export let style = '';
  export let width = null;
  export let onChange = null;
  let open = false;
  $: w = typeof width === "number" ? `${width}px` : width;
  const val = o => (typeof o === 'object' ? o.value : o);
  const label = o => (typeof o === 'object' ? o.label : o);
  $: selected = options.find(o => val(o) === value);
  const pick = o => { value = val(o); open = false; onChange?.(value); };
</script>

<div class="mdt-select" {style} use:outside={() => (open = false)}>
  <button on:click={() => (open = !open)} style={width ? `min-width:${w};width:${w}` : null} data-sound="tab">
    <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap">{selected === undefined ? placeholder : label(selected)}</span>
    {#if open}<ChevronUp />{:else}<ChevronDown />{/if}
  </button>
  {#if open}
    <div class="mdt-menu">
      {#each options as o (String(val(o)))}
        <button data-active={val(o) === value ? 'true' : 'false'} on:click={() => pick(o)}>{label(o)}</button>
      {/each}
    </div>
  {/if}
</div>
