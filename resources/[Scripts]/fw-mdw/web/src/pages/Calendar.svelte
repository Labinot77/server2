<script>
  import { ChevronLeft, ChevronRight, Plus, Trash2 } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Select from '../components/Select.svelte';
  import { query, act, can, session } from '../lib/store';
  import { pad, time } from '../lib/util';
  const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const colors = { 'Law Enforcement': '#5aa6ff', Medical: '#ff6b8a', Judicial: '#b77cff' };
  const toInput = t => { const d = new Date(t * 1000); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`; };
  const fromInput = v => (v ? Math.floor(new Date(v).getTime() / 1000) : null);
  const today = new Date();
  let view = { year: today.getFullYear(), month: today.getMonth() }, event = null, removing = false;
  $: categories = $session?.categories || ['Law Enforcement', 'Medical', 'Judicial'];
  $: manage = can('calendar.manage');
  const list = query('calendar:list');
  $: list.set({ year: view.year, month: view.month + 1 });
  $: grid = (() => { const start = new Date(view.year, view.month, 1); start.setDate(1 - start.getDay()); return Array.from({ length: 42 }, (_, i) => { const d = new Date(start); d.setDate(start.getDate() + i); return d; }); })();
  $: events = $list.data?.list || [];
  const on = d => events.filter(e => new Date(e.starts * 1000).toDateString() === d.toDateString());
  const shift = n => { const d = new Date(view.year, view.month + n, 1); view = { year: d.getFullYear(), month: d.getMonth() }; };
  function openEvent(d, e) {
    if (e) return (event = { ...e, startsInput: toInput(e.starts), endsInput: e.ends ? toInput(e.ends) : '' });
    if (!manage) return;
    const noon = new Date(d); noon.setHours(12, 0, 0, 0);
    event = { id: null, title: '', description: '', category: categories[0], startsInput: toInput(noon.getTime() / 1000), endsInput: '' };
  }
  const save = async () => {
    const res = await act('calendar:save', { id: event.id, title: event.title, description: event.description, category: event.category, starts: fromInput(event.startsInput), ends: fromInput(event.endsInput) }, 'Event saved.');
    if (res?.ok !== false) event = null;
  };
  const remove = async () => { await act('calendar:delete', { id: event.id }, 'Event deleted.'); removing = false; event = null; };
</script>

<Page title="Calendar" right="{months[view.month]} {view.year}">
  <svelte:fragment slot="actions">
    <button class="mdt-icon-btn" on:click={() => shift(-1)} data-sound="sweep"><ChevronLeft /></button>
    <button class="mdt-btn dark" on:click={() => (view = { year: today.getFullYear(), month: today.getMonth() })}>Today</button>
    <button class="mdt-icon-btn" on:click={() => shift(1)} data-sound="sweep"><ChevronRight /></button>
    {#if manage}<button class="mdt-btn primary" on:click={() => openEvent(new Date())}><Plus size={16} /> New Event</button>{/if}
  </svelte:fragment>
  <div style="display:grid;grid-template-columns:repeat(7,1fr);padding:10px 12px 0;gap:6px">
    {#each days as d}<div class="mdt-h" style="font-size:15px;color:#9aa5b5;padding:0 6px">{d}</div>{/each}
  </div>
  <div style="flex:1;min-height:0;display:grid;grid-template-columns:repeat(7,1fr);grid-template-rows:repeat(6,1fr);gap:6px;padding:12px">
    {#each grid as d (d.toISOString())}
      {@const inMonth = d.getMonth() === view.month}
      {@const isToday = d.toDateString() === today.toDateString()}
      {@const items = on(d)}
      <div on:click={() => openEvent(d)} style="background:{inMonth ? '#222a39' : '#1f2634'};border-radius:4px;padding:6px;display:flex;flex-direction:column;gap:3px;min-height:0;overflow:hidden;cursor:{manage ? 'pointer' : 'default'};box-shadow:{isToday ? 'inset 0 0 0 2px #bcdcfb' : 'none'};opacity:{inMonth ? 1 : 0.5}">
        <span class="mdt-h" style="font-size:16px;color:{isToday ? '#bcdcfb' : '#c4ccd8'}">{d.getDate()}</span>
        {#each items.slice(0, 3) as e (e.id)}
          <button on:click|stopPropagation={() => openEvent(d, e)} style="text-align:left;font-size:11.5px;padding:2px 5px;border-radius:3px;background:rgba(255,255,255,0.05);border-left:3px solid {colors[e.category] || '#bcdcfb'};white-space:nowrap;overflow:hidden;text-overflow:ellipsis">{time(e.starts)} {e.title}</button>
        {/each}
        {#if items.length > 3}<span style="font-size:11px;color:#9aa5b5">+{items.length - 3} more</span>{/if}
      </div>
    {/each}
  </div>
</Page>

<Modal open={!!event} title={event?.id ? (manage ? 'Edit Event' : event.title) : 'New Event'} onClose={() => (event = null)}>
  {#if event}
    <label class="mdt-label">Title</label>
    <input class="mdt-input" disabled={!manage} value={event.title} on:input={e => (event.title = e.target.value.slice(0, 120))} />
    <div class="mdt-grid2" style="margin-top:12px">
      <div><label class="mdt-label">Starts</label><input class="mdt-input" type="datetime-local" disabled={!manage} bind:value={event.startsInput} /></div>
      <div><label class="mdt-label">Ends</label><input class="mdt-input" type="datetime-local" disabled={!manage} bind:value={event.endsInput} /></div>
    </div>
    <label class="mdt-label" style="margin-top:12px">Category</label>
    {#if manage}<Select bind:value={event.category} options={categories} width="100%" />{:else}<input class="mdt-input" disabled value={event.category} />{/if}
    <label class="mdt-label" style="margin-top:12px">Description</label>
    <textarea class="mdt-input" style="height:110px;padding:12px;resize:none" disabled={!manage} value={event.description || ''} on:input={e => (event.description = e.target.value.slice(0, 1000))} />
    {#if event.author}<div style="font-size:12.5px;color:#8c97a8;margin-top:8px">Created by {event.author}</div>{/if}
  {/if}
  <svelte:fragment slot="actions">
    {#if manage}
      {#if event?.id}<button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /> Delete</button>
      {:else}<button class="mdt-btn dark" on:click={() => (event = null)} data-sound="cancel">Cancel</button>{/if}
      <button class="mdt-btn primary" on:click={save} disabled={!event?.title?.trim() || !event?.startsInput}>Save</button>
    {:else}
      <button class="mdt-btn dark" style="grid-column:1 / -1" on:click={() => (event = null)}>Close</button>
    {/if}
  </svelte:fragment>
</Modal>
<Confirm open={removing} title="Delete Event" confirm="Delete" danger onConfirm={remove} onClose={() => (removing = false)} />
