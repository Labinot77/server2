<script>
  import { Search, Plus, Minus } from 'lucide-svelte';
  import Modal from './Modal.svelte';
  import Tag from './Tag.svelte';
  import Skel from './Skel.svelte';
  import Empty from './Empty.svelte';
  import { query } from '../lib/store';
  import { money } from '../lib/util';
  import { classTone } from '../lib/records';
  export let open = false;
  export let citizen = null;
  export let onClose = () => {};
  export let onSave = () => {};
  const charges = query('charges:list');
  let text = '', picked = [];
  $: if (open) { charges.set({}); text = ''; picked = (citizen?.charges || []).map(c => ({ id: c.id, count: c.count || 1 })); }
  $: byId = Object.fromEntries(($charges.data?.groups || []).flatMap(g => g.items).map(c => [c.id, c]));
  $: q = text.toLowerCase();
  const add = id => (picked = picked.find(p => p.id === id) ? picked.map(p => (p.id === id ? { ...p, count: Math.min(20, p.count + 1) } : p)) : [...picked, { id, count: 1 }]);
  const sub = id => (picked = picked.flatMap(p => (p.id === id ? (p.count > 1 ? [{ ...p, count: p.count - 1 }] : []) : [p])));
  $: total = picked.reduce((t, p) => { const c = byId[p.id]; return c ? { months: t.months + c.months * p.count, fine: t.fine + c.fine * p.count, points: t.points + c.points * p.count, life: t.life || c.life } : t; }, { months: 0, fine: 0, points: 0, life: false });
  const save = () => onSave(picked.map(p => { const c = byId[p.id] || {}; return { ...p, title: c.title, class: c.class, months: c.months, fine: c.fine, life: c.life }; }));
</script>

<Modal {open} title="Edit Charges{citizen ? ` · ${citizen.name}` : ''}" {onClose} wide style="width:1180px;padding:24px 32px 28px">
  <div style="display:grid;grid-template-columns:1.4fr 1fr;gap:16px;height:520px">
    <div style="display:flex;flex-direction:column;min-height:0">
      <div class="mdt-search" style="background:#222a39;height:42px">
        <!-- svelte-ignore a11y-autofocus -->
        <input autofocus bind:value={text} placeholder="Search the penal code" />
        <Search />
      </div>
      <div class="mdt-scroll" style="padding:0;margin-top:8px">
        {#if !$charges.data}<Skel height={44} count={8} />{/if}
        {#each $charges.data?.groups || [] as g (g.category)}
          {@const items = g.items.filter(c => !q || c.title.toLowerCase().includes(q) || g.category.toLowerCase().includes(q))}
          {#if items.length}
            <div style="margin-bottom:10px">
              <div class="mdt-h" style="font-size:15px;color:#9aa5b5;margin:6px 2px">{g.category}</div>
              {#each items as c (c.id)}
                <button class="mdt-action" style="height:auto;min-height:42px;padding:6px 12px;margin-bottom:5px" on:click={() => add(c.id)} title={c.description}>
                  <Tag tone={classTone[c.class]}>{c.class}</Tag>
                  <span style="flex:1;font-size:14px">{c.title}</span>
                  <span style="font-size:12.5px;color:#c4ccd8;white-space:nowrap">{c.life ? 'Life' : `${c.months} mo`} · {money(c.fine)}</span>
                  <Plus size={14} />
                </button>
              {/each}
            </div>
          {/if}
        {/each}
      </div>
    </div>
    <div class="mdt-panel" style="min-height:0">
      <div class="mdt-panel-head"><span class="mdt-h">Selected Charges</span><small class="mdt-h">{picked.reduce((n, p) => n + p.count, 0)}</small></div>
      <div class="mdt-scroll">
        {#if !picked.length}<Empty>No charges selected.</Empty>{/if}
        {#each picked as p (p.id)}
          {@const c = byId[p.id]}
          {#if c}
            <div class="mdt-action" style="cursor:default;height:auto;min-height:44px;padding:6px 10px">
              <Tag tone={classTone[c.class]}>{c.class[0]}</Tag>
              <span style="flex:1;font-size:13.5px">{c.title}</span>
              <button class="mdt-icon-btn" style="width:26px;height:26px" on:click={() => sub(p.id)} data-sound="cancel"><Minus size={13} /></button>
              <b style="width:22px;text-align:center">{p.count}</b>
              <button class="mdt-icon-btn" style="width:26px;height:26px" on:click={() => add(p.id)}><Plus size={13} /></button>
            </div>
          {/if}
        {/each}
      </div>
      <div style="padding:12px;border-top:1px solid rgba(255,255,255,0.06);display:grid;grid-template-columns:repeat(3,1fr);gap:8px;text-align:center">
        <div><div class="mdt-h" style="font-size:24px">{total.life ? 'LIFE' : total.months}</div><div style="font-size:12px;color:#9aa5b5">Months</div></div>
        <div><div class="mdt-h" style="font-size:24px">{money(total.fine)}</div><div style="font-size:12px;color:#9aa5b5">Fine</div></div>
        <div><div class="mdt-h" style="font-size:24px">{total.points}</div><div style="font-size:12px;color:#9aa5b5">Points</div></div>
      </div>
    </div>
  </div>
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={onClose} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={save}>Save Charges</button>
  </svelte:fragment>
</Modal>
