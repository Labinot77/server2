<script>
  import { ChevronDown, ChevronUp } from 'lucide-svelte';
  export let title = "";
  export let count = undefined;
  export let open = false;
  export let style = '';
  const toggle = () => (open = !open);
</script>

<div class="mdt-acc" {style} data-open={open ? 'true' : 'false'}>
  <header>
    <button class="mdt-acc-toggle" on:click={toggle} data-sound={open ? 'toggleOff' : 'toggleOn'}>
      <span class="mdt-h" style="font-size:18px"><slot name="title">{title}</slot></span>
      {#if count !== undefined}<span style="color:#9aa5b5;font-size:13px">({count})</span>{/if}
      <span class="sp" />
    </button>
    <slot name="actions" />
    <button on:click={toggle} data-sound="none" style="display:grid;place-items:center">
      {#if open}<ChevronUp />{:else}<ChevronDown />{/if}
    </button>
  </header>
  {#if open}<div class="mdt-acc-body"><slot /></div>{/if}
</div>
