<script>
  import { onMount } from 'svelte';
  import { Search, X } from 'lucide-svelte';
  export let value = '';
  export let placeholder = 'Search';
  export let autofocus = false;
  let input;
  onMount(() => autofocus && input.focus());
</script>

<div class="mdt-filterbar" data-search="true" on:mousedown={e => e.target === e.currentTarget && input.focus()}>
  <Search />
  <input bind:this={input} bind:value {placeholder} spellcheck="false" />
  {#if value}
    <button class="mdt-filterbar-clear" on:click={() => { value = ''; input.focus(); }} data-sound="cancel" title="Clear"><X /></button>
  {:else}
    <span class="mdt-filterbar-key">Ctrl F</span>
  {/if}
  <slot />
</div>
