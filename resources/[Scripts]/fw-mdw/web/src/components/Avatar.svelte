<script>
  import { initials } from '../lib/util';
  export let name = '';
  export let photo = null;
  export let size = 74;
  export let style = '';
</script>

<span class="mdt-card-avatar" style="width:{size}px;height:{size}px;font-size:{size * 0.26}px;{style}">
  {#if photo}<img src={photo} alt="" />{:else}{initials(name)}{/if}
</span>
