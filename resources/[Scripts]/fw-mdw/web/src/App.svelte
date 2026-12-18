<script>
  import { setContext, onDestroy } from 'svelte';
  import { writable } from 'svelte/store';
  import { ChevronRight } from 'lucide-svelte';
  import Sidebar from './Sidebar.svelte';
  import Topbar from './Topbar.svelte';
  import Router from './Router.svelte';
  import { on, post } from './lib/nui';
  import { open, session, tabs, active, toast, collapsed, close, go, invalidate } from './lib/store';

  const header = writable(null);
  setContext('header', header);
  let scale = 1, headerEl;
  $: header.set(headerEl);
  const resize = () => (scale = Math.min(window.innerWidth / 1920, window.innerHeight / 1080));
  resize();

  const offOpen = on('mdw:open', async page => {
    open.set(true);
    post('mdw:sound', { name: 'open' });
    const res = await post('session');
    if (res?.ok) session.set(res);
    invalidate();
    if (page?.page) go(page.page, page.params || {});
  });
  const offClose = on('mdw:close', () => open.set(false));
  onDestroy(() => { offOpen(); offClose(); });

  const keys = e => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'f') {
      const input = document.querySelector('.mdt-main .mdt-filterbar[data-search] input');
      if (input) { e.preventDefault(); input.focus(); input.select(); }
    } else if (e.key === 'Escape' && !e.defaultPrevented && !document.querySelector('.mdt-modal-wrap') && $open) close();
  };
  $: tab = $tabs.find(t => t.id === $active) || $tabs[0];
  post('loaded');
</script>

<svelte:window on:resize={resize} on:keydown={keys} />

<div class="mdt-ov">
  {#if $toast && !$open}<div class="mdt-ov-toast" data-tone={$toast.tone}>{$toast.text}</div>{/if}
</div>
{#if $open}
  <div class="mdt-root">
    <div class="mdt-scale" style="transform:scale({scale})">
      <div class="mdt-tablet">
        <div class="mdt-screen">
          {#if $collapsed}
            <button class="mdt-icon-btn" style="height:100%;width:36px" on:click={() => collapsed.set(false)} data-sound="tab"><ChevronRight /></button>
          {:else}
            <Sidebar />
          {/if}
          <main class="mdt-main">
            <div class="mdt-top"><Topbar /><div bind:this={headerEl} /></div>
            {#if tab && $header}
              {#key `${tab.id}:${tab.page}:${JSON.stringify(tab.params)}`}<Router {tab} />{/key}
            {/if}
          </main>
          {#if $toast}<div class="mdt-toast" data-tone={$toast.tone}>{$toast.text}</div>{/if}
        </div>
      </div>
    </div>
  </div>
{/if}
