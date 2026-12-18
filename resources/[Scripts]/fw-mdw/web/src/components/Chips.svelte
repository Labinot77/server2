<script>
  import { X } from 'lucide-svelte';
  import Tag from './Tag.svelte';
  export let list = [];
  export let tone = '';
  export let onRemove = null;
</script>

{#each list as item (item)}
  <span class="mdt-chip">
    {#if tone}<Tag {tone}>{item}</Tag>{:else}{item}{/if}
    {#if onRemove}<button on:click={() => onRemove(item)} data-sound="cancel" style="display:grid"><X /></button>{/if}
  </span>
{/each}
