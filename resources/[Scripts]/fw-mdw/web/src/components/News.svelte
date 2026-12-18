<script>
  import { shortInitials } from '../lib/util';
  export let thumb = null;
  export let name = '';
  export let title = '';
  export let body = '';
</script>

<button class="mdt-news" on:click>
  <span class="mdt-news-thumb">{#if thumb}<img src={thumb} alt="" />{:else}{shortInitials(name || title)}{/if}</span>
  <span style="min-width:0;flex:1">
    <b class="mdt-h">{title}</b>
    {#if body}<p>{body}</p>{/if}
    <span class="mdt-tags" style="margin-top:8px"><slot /></span>
  </span>
</button>
