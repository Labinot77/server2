<script>
  import { getContext } from 'svelte';
  import { faChevronLeft } from '@fortawesome/free-solid-svg-icons';
  import Fa from './Fa.svelte';
  import { portal } from '../lib/actions';
  import { tabs, active, back } from '../lib/store';
  import { subtitles } from '../lib/util';
  export let title = '';
  export let right = null;
  export let sub = null;
  export let bodyStyle = '';
  export let noBody = false;
  const header = getContext('header');
  $: tab = $tabs.find(t => t.id === $active);
  $: subtitle = sub ?? (tab && (subtitles[tab.params?.kind] || subtitles[tab.page]));
</script>

<div use:portal={$header}>
  <div class="mdt-header">
    <button class="mdt-back" on:click={back} disabled={!tab || !tab.back.length} data-sound="none"><Fa icon={faChevronLeft} /></button>
    <div class="mdt-titlebar">
      <span class="t mdt-h">{title}</span>
      {#if right}<span class="r mdt-h">{right}</span>{/if}
    </div>
    <slot name="actions" />
  </div>
  {#if subtitle}<div class="mdt-subtitle">{subtitle}</div>{/if}
</div>
{#if noBody}<slot />{:else}<div class="mdt-body" style={bodyStyle || null}><slot /></div>{/if}
