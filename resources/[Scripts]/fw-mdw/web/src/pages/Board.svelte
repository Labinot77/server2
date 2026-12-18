<script>
  import { onDestroy } from 'svelte';
  import { Trash2, Save, User, Car, FileText, StickyNote, ImagePlus, Link2 } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Avatar from '../components/Avatar.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import PersonPicker from '../components/PersonPicker.svelte';
  import RecordPicker from '../components/RecordPicker.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, go, replace, notify } from '../lib/store';
  import { stamp } from '../lib/util';
  export let id = null;
  const W = 200, H = 76;
  const colors = { citizen: '#5aa6ff', vehicle: '#f3b23c', record: '#b77cff', note: '#36e0bc', image: '#ff6b8a' };
  let seq = 0;
  const uid = () => `n${Date.now().toString(36)}${(seq++).toString(36)}`;
  const get = query('records:get', { enabled: !!id });
  if (id) get.set({ id });
  let title = '', nodes = [], links = [], selected = null, linkFrom = null, connecting = false, dirty = false, adding = null, input = '', removing = false, board, drag = null, loadedFor = null;
  $: record = $get.data?.record;
  $: if (record && loadedFor !== record) { loadedFor = record; title = record.title; nodes = record.data?.nodes || []; links = record.data?.links || []; dirty = false; }
  $: editable = !id || record?.canEdit;
  $: byId = Object.fromEntries(nodes.map(n => [n.id, n]));
  const spot = () => ({ x: (board?.scrollLeft || 0) + 120 + ((nodes.length * 37) % 400), y: (board?.scrollTop || 0) + 100 + ((nodes.length * 53) % 300) });
  const add = node => { nodes = [...nodes, { id: uid(), ...spot(), ...node }]; dirty = true; adding = null; input = ''; };
  function down(e, n) {
    if (!editable) return;
    e.stopPropagation();
    if (connecting) {
      if (!linkFrom) linkFrom = n.id;
      else {
        if (linkFrom !== n.id && !links.some(l => (l.from === linkFrom && l.to === n.id) || (l.from === n.id && l.to === linkFrom))) { links = [...links, { from: linkFrom, to: n.id }]; dirty = true; }
        linkFrom = null;
      }
      return;
    }
    selected = { type: 'node', id: n.id };
    const scale = board && board.offsetWidth ? board.getBoundingClientRect().width / board.offsetWidth : 1;
    drag = { id: n.id, sx: e.clientX, sy: e.clientY, nx: n.x, ny: n.y, scale: scale || 1, moved: false };
  }
  function move(e) {
    if (!drag) return;
    const x = Math.max(0, Math.min(2200, Math.round(drag.nx + (e.clientX - drag.sx) / drag.scale)));
    const y = Math.max(0, Math.min(1524, Math.round(drag.ny + (e.clientY - drag.sy) / drag.scale)));
    drag.moved = true;
    nodes = nodes.map(n => (n.id === drag.id ? { ...n, x, y } : n));
  }
  const up = () => { if (drag?.moved) dirty = true; drag = null; };
  function removeSelected() {
    if (!selected) return;
    if (selected.type === 'node') { nodes = nodes.filter(n => n.id !== selected.id); links = links.filter(l => l.from !== selected.id && l.to !== selected.id); }
    else links = links.filter((_, i) => i !== selected.index);
    selected = null; dirty = true;
  }
  function open(n) {
    if (n.type === 'citizen' && n.ref) go('citizen', { cid: n.ref });
    if (n.type === 'record' && n.ref) go('record', { kind: n.sub || 'incident', id: n.ref });
    if (n.type === 'vehicle') go('vehicle', { plate: n.label });
  }
  async function save() {
    if (!title.trim()) return notify('Give the board a title.', 'error');
    const res = await act('records:save', { id, kind: 'board', title, body: '', data: { nodes, links } }, 'Board saved.');
    if (res?.ok === false) return;
    dirty = false;
    if (!id && res?.id) replace('board', { id: res.id });
  }
  async function remove() { const res = await act('records:delete', { id }, 'Board deleted.'); removing = false; if (res?.ok !== false) go('boards'); }
  const keys = e => { if ((e.key === 'Delete' || e.key === 'Backspace') && selected && editable && !['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName)) removeSelected(); };
  window.addEventListener('keydown', keys);
  onDestroy(() => window.removeEventListener('keydown', keys));
  const sub = n => (n.type === 'record' ? `${n.sub || 'record'} #${n.ref}` : n.type === 'citizen' ? `State ID #${n.ref}` : n.type);
  $: addValid = input.trim() && !(adding === 'image' && !/^https?:\/\//i.test(input.trim()));
  const confirmAdd = () => add(adding === 'vehicle' ? { type: 'vehicle', label: input.trim().toUpperCase() } : adding === 'note' ? { type: 'note', label: input.trim() } : { type: 'image', label: 'Image', image: input.trim() });
</script>

{#if id && $get.loading}
  <Page title="Connection Board"><div class="mdt-scroll"><Skel height={400} count={1} /></div></Page>
{:else if id && !record}
  <Page title="Connection Board"><Empty>{$get.data?.error || 'That board does not exist.'}</Empty></Page>
{:else}
  <Page title={id ? `Board #${id}` : 'New Board'} right={record ? `${record.author} · ${stamp(record.updated)}` : 'Draft'}>
    <svelte:fragment slot="actions">
      {#if record?.canDelete}<button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /></button>{/if}
      {#if editable}<button class="mdt-btn primary" on:click={save} disabled={!dirty && !!id && title === record?.title}><Save size={16} /> Save</button>{/if}
    </svelte:fragment>
    <div class="mdt-filters">
      <input class="mdt-input" style="width:360px" disabled={!editable} value={title} on:input={e => { title = e.target.value.slice(0, 160); dirty = true; }} placeholder="Board title" />
      {#if editable}
        <button class="mdt-btn dark" on:click={() => (adding = 'citizen')}><User size={15} /> Citizen</button>
        <button class="mdt-btn dark" on:click={() => (adding = 'vehicle')}><Car size={15} /> Vehicle</button>
        <button class="mdt-btn dark" on:click={() => (adding = 'record')}><FileText size={15} /> Record</button>
        <button class="mdt-btn dark" on:click={() => (adding = 'note')}><StickyNote size={15} /> Note</button>
        <button class="mdt-btn dark" on:click={() => (adding = 'image')}><ImagePlus size={15} /> Image</button>
        <button class="mdt-btn {connecting ? 'primary' : 'dark'}" on:click={() => { connecting = !connecting; linkFrom = null; }} data-sound={connecting ? 'toggleOff' : 'toggleOn'}><Link2 size={15} /> {connecting ? (linkFrom ? 'Pick second item' : 'Pick first item') : 'Connect'}</button>
        <button class="mdt-btn dark" disabled={!selected} on:click={removeSelected} data-sound="cancel"><Trash2 size={15} /> Remove</button>
      {/if}
    </div>
    <div style="flex:1;min-height:0;padding:12px;display:flex">
      <div class="mdt-board" bind:this={board} style="overflow:auto" on:pointermove={move} on:pointerup={up} on:pointerleave={up} on:pointerdown={() => (selected = null)}>
        <div style="position:relative;width:2400px;height:1600px">
          <svg width="2400" height="1600" style="position:absolute;inset:0">
            {#each links as l, i}
              {@const a = byId[l.from]}
              {@const b = byId[l.to]}
              {#if a && b}
                {@const on = selected?.type === 'link' && selected.index === i}
                <line x1={a.x + W / 2} y1={a.y + H / 2} x2={b.x + W / 2} y2={b.y + H / 2} stroke={on ? '#bcdcfb' : '#ff4d6d'} stroke-width={on ? 4 : 2.5} style="cursor:{editable ? 'pointer' : 'default'};pointer-events:stroke" on:pointerdown|stopPropagation={() => editable && (selected = { type: 'link', index: i })} />
              {/if}
            {/each}
          </svg>
          {#each nodes as n (n.id)}
            <div class="mdt-node" on:pointerdown={e => down(e, n)} on:dblclick={() => open(n)} style="left:{n.x}px;top:{n.y}px;width:{W}px;min-height:{H}px;border-top:3px solid {colors[n.type] || '#bcdcfb'};outline:{selected?.type === 'node' && selected.id === n.id ? '2px solid #bcdcfb' : linkFrom === n.id ? '2px dashed #ff4d6d' : 'none'};cursor:{connecting ? 'crosshair' : editable ? 'grab' : 'default'}">
              {#if n.type === 'image' && n.image}<img src={n.image} alt="" style="width:100%;height:110px;object-fit:cover;border-radius:3px;display:block;margin-bottom:6px;pointer-events:none" />{/if}
              <div style="display:flex;gap:8px;align-items:center;pointer-events:none">
                {#if n.type === 'citizen'}<Avatar name={n.label} photo={n.image} size={34} />{/if}
                <div style="min-width:0"><b>{n.label}</b><span style="font-size:11.5px;color:#9aa5b5;text-transform:capitalize">{sub(n)}</span></div>
              </div>
            </div>
          {/each}
        </div>
      </div>
    </div>
  </Page>
{/if}

<PersonPicker open={adding === 'citizen'} title="Add Citizen" onClose={() => (adding = null)} onPick={p => add({ type: 'citizen', label: p.name, ref: p.cid })} />
<RecordPicker open={adding === 'record'} title="Add Record" onClose={() => (adding = null)} onPick={r => add({ type: 'record', label: r.title, ref: r.id, sub: r.kind })} />
<Modal open={['vehicle', 'note', 'image'].includes(adding)} title={adding === 'vehicle' ? 'Add Vehicle' : adding === 'note' ? 'Add Note' : 'Add Image'} onClose={() => (adding = null)}>
  <!-- svelte-ignore a11y-autofocus -->
  <input class="mdt-input" autofocus value={input} on:input={e => (input = e.target.value.slice(0, adding === 'image' ? 255 : 80))} placeholder={adding === 'vehicle' ? 'Plate' : adding === 'note' ? 'Note text' : 'https://...'} />
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (adding = null)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" disabled={!addValid} on:click={confirmAdd}>Add</button>
  </svelte:fragment>
</Modal>
<Confirm open={removing} title="Delete Board" confirm="Delete" danger onConfirm={remove} onClose={() => (removing = false)} />
