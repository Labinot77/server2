<script>
  import { X, Plus } from 'lucide-svelte';
  import { faClockRotateLeft } from '@fortawesome/free-solid-svg-icons';
  import Fa from './components/Fa.svelte';
  import { outside } from './lib/actions';
  import { tabs, active, session, closeTab, newTab, close, go, query } from './lib/store';
  import { tabLabel, ago } from './lib/util';
  let history = false;
  const list = query('history:list');
  $: if (history) list.set({}, true);
  $: me = $session?.me;
  const pick = e => { history = false; if (e.page && !['citizen', 'staffMember', 'record', 'vehicle', 'board'].includes(e.page)) go(e.page); };
</script>

<div class="mdt-topbar">
  <div style="display:flex;gap:8px;min-width:0;overflow:hidden;flex:1">
    {#each $tabs as t (t.id)}
      <div class="mdt-tab" data-active={t.id === $active ? 'true' : 'false'}>
        <button on:click={() => active.set(t.id)} data-sound="tab" style="max-width:190px;overflow:hidden;text-overflow:ellipsis">{tabLabel(t)}</button>
        <button on:click={() => closeTab(t.id)} data-sound="cancel" style="display:grid;place-items:center"><X class="x" /></button>
      </div>
    {/each}
    <button class="mdt-plus" on:click={() => newTab()} data-sound="select"><Plus /></button>
  </div>
  <div style="position:relative" use:outside={() => (history = false)}>
    <button class="mdt-icon-btn" on:click={() => (history = !history)} data-sound="tab" title="History"><Fa icon={faClockRotateLeft} /></button>
    {#if history}
      <div class="mdt-popover">
        <div class="mdt-h" style="font-size:16px;padding:4px 8px 8px">Recent History</div>
        {#if !($list.data?.list || []).length}<div style="padding:8px;font-size:13px;color:#9aa5b5">Nothing yet.</div>{/if}
        {#each $list.data?.list || [] as e}
          <button on:click={() => pick(e)}><span>{e.label}</span><small>{ago(e.time)}</small></button>
        {/each}
      </div>
    {/if}
  </div>
  {#if me?.callsign}<span class="mdt-callsign mdt-h">{me.callsign}</span>{/if}
  <span class="mdt-hello">Hello, <b>{me?.name || 'Officer'}</b></span>
  <span class="mdt-avatar-dot" />
  <button class="mdt-icon-btn" on:click={close} data-sound="none" title="Close" style="margin-left:8px"><X /></button>
</div>
