<script>
  import { Plus, Pencil, Trash2 } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Select from '../components/Select.svelte';
  import Acc from '../components/Acc.svelte';
  import Mark from '../components/Mark.svelte';
  import Modal from '../components/Modal.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can } from '../lib/store';
  import { money } from '../lib/util';
  import { classTone } from '../lib/records';
  const border = { Felony: '#ff4d6d', Misdemeanor: '#f3b23c', Infraction: '#3ddc84' };
  const list = query('charges:list');
  list.set({});
  let text = '', cls = '', open = {}, charge = null, removing = false;
  $: manage = can('penalcode.manage');
  $: q = text.trim().toLowerCase();
  $: groups = ($list.data?.groups || []).map(g => {
    const hit = q && g.category.toLowerCase().includes(q);
    return { ...g, items: g.items.filter(c => (!cls || c.class === cls) && (!q || hit || `${c.title} ${c.description || ''} ${c.class}`.toLowerCase().includes(q))) };
  }).filter(g => g.items.length);
  $: total = ($list.data?.groups || []).reduce((n, g) => n + g.items.length, 0);
  $: shown = groups.reduce((n, g) => n + g.items.length, 0);
  $: text, (open = {});
  const all = v => (open = Object.fromEntries(groups.map(g => [g.category, v])));
  const save = async () => { if ((await act('charges:save', charge, 'Charge saved.'))?.ok !== false) charge = null; };
  const remove = async () => { await act('charges:delete', { id: charge.id }, 'Charge deleted.'); removing = false; charge = null; };
</script>

<Page title="Penal Code" right="{total} Charges">
  <svelte:fragment slot="actions">
    {#if manage}<button class="mdt-btn primary" on:click={() => (charge = { id: null, title: '', category: $list.data?.groups?.[0]?.category || '', class: 'Misdemeanor', description: '', months: 0, fine: 0, points: 0, life: false })}><Plus size={16} /> New Charge</button>{/if}
  </svelte:fragment>
  <FilterBar autofocus bind:value={text} placeholder="Search charges by name, description or category" />
  <div class="mdt-filters">
    <Select bind:value={cls} options={[{ value: '', label: 'All Classes' }, 'Felony', 'Misdemeanor', 'Infraction']} />
    {#if q || cls}<span style="font-size:13px;color:#9aa5b5">{shown} of {total} charges</span>{/if}
    <span style="flex:1" />
    <button class="mdt-btn dark" on:click={() => all(true)} disabled={!groups.length} data-sound="toggleOn">Expand All</button>
    <button class="mdt-btn dark" on:click={() => all(false)} disabled={!groups.length} data-sound="toggleOff">Collapse All</button>
  </div>
  <div class="mdt-scroll">
    {#if $list.loading}<Skel height={46} count={8} />{/if}
    {#if $list.data && !groups.length}<Empty>{q ? `No charges match "${text.trim()}".` : 'No charges match.'}</Empty>{/if}
    {#each groups as g (g.category)}
      <Acc count={g.items.length} open={open[g.category] ?? !!q}>
        <Mark slot="title" text={g.category} query={q} />
        <table class="mdt-table">
          <thead><tr><th>Charge</th><th style="width:120px">Class</th><th style="width:100px">Time</th><th style="width:110px">Fine</th><th style="width:70px">Points</th>{#if manage}<th style="width:50px" />{/if}</tr></thead>
          <tbody>
            {#each g.items as c (c.id)}
              <tr>
                <td style="border-left-color:{border[c.class]}"><b style="font-size:14px"><Mark text={c.title} query={q} /></b>{#if c.description}<div style="font-size:12.5px;color:#9aa5b5;margin-top:3px"><Mark text={c.description} query={q} /></div>{/if}</td>
                <td><Tag tone={classTone[c.class]}>{c.class}</Tag></td>
                <td>{c.life ? 'Life' : `${c.months} mo`}</td>
                <td>{money(c.fine)}</td>
                <td>{c.points}</td>
                {#if manage}<td><button class="mdt-icon-btn" style="width:30px;height:30px" on:click={() => (charge = { ...c })}><Pencil size={14} /></button></td>{/if}
              </tr>
            {/each}
          </tbody>
        </table>
      </Acc>
    {/each}
  </div>
</Page>

<Modal open={!!charge} title={charge?.id ? 'Edit Charge' : 'New Charge'} onClose={() => (charge = null)} wide>
  {#if charge}
    <div class="mdt-grid2">
      <div><label class="mdt-label">Title</label><input class="mdt-input" value={charge.title} on:input={e => (charge.title = e.target.value.slice(0, 120))} /></div>
      <div>
        <label class="mdt-label">Category</label>
        <input class="mdt-input" list="mdt-charge-categories" value={charge.category} on:input={e => (charge.category = e.target.value.slice(0, 80))} />
        <datalist id="mdt-charge-categories">{#each $list.data?.groups || [] as g (g.category)}<option value={g.category} />{/each}</datalist>
      </div>
    </div>
    <div style="display:grid;grid-template-columns:1.2fr 1fr 1fr 1fr 1fr;gap:12px;margin-top:12px">
      <div><label class="mdt-label">Class</label><Select bind:value={charge.class} options={['Felony', 'Misdemeanor', 'Infraction']} width="100%" /></div>
      <div><label class="mdt-label">Months</label><input class="mdt-input" type="number" min="0" value={charge.months} on:input={e => (charge.months = Number(e.target.value) || 0)} /></div>
      <div><label class="mdt-label">Fine</label><input class="mdt-input" type="number" min="0" value={charge.fine} on:input={e => (charge.fine = Number(e.target.value) || 0)} /></div>
      <div><label class="mdt-label">Points</label><input class="mdt-input" type="number" min="0" max="20" value={charge.points} on:input={e => (charge.points = Number(e.target.value) || 0)} /></div>
      <div>
        <label class="mdt-label">Life</label>
        <div class="mdt-toggle" style="height:40px;align-items:center">
          <button data-on={charge.life ? 'true' : 'false'} on:click={() => (charge.life = true)} data-sound="toggleOn" style="height:40px">Yes</button>
          <button data-on={charge.life ? 'false' : 'true'} on:click={() => (charge.life = false)} data-sound="toggleOff" style="height:40px">No</button>
        </div>
      </div>
    </div>
    <label class="mdt-label" style="margin-top:12px">Description</label>
    <textarea class="mdt-input" style="height:90px;padding:12px;resize:none" value={charge.description || ''} on:input={e => (charge.description = e.target.value.slice(0, 500))} />
  {/if}
  <svelte:fragment slot="actions">
    {#if charge?.id}<button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /> Delete</button>
    {:else}<button class="mdt-btn dark" on:click={() => (charge = null)} data-sound="cancel">Cancel</button>{/if}
    <button class="mdt-btn primary" on:click={save} disabled={!charge?.title?.trim() || !charge?.category?.trim()}>Save</button>
  </svelte:fragment>
</Modal>
<Confirm open={removing} title="Delete Charge" text="Incidents that used this charge will no longer list it. Edit the charge instead if you only need to change it." confirm="Delete" danger onConfirm={remove} onClose={() => (removing = false)} />
