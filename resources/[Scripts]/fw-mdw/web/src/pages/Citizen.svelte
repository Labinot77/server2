<script>
  import { FilePlus, Pencil, Save, Copy } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Acc from '../components/Acc.svelte';
  import Tag from '../components/Tag.svelte';
  import Modal from '../components/Modal.svelte';
  import Select from '../components/Select.svelte';
  import Editor from '../components/Editor.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can, go, notify } from '../lib/store';
  import { day, money } from '../lib/util';
  export let cid;
  const tabsList = [
    { id: 'criminalNotes', label: 'Criminal Notes', perm: 'citizens.notes' },
    { id: 'sharedNotes', label: 'Shared Notes', perm: 'citizens.shared' },
    { id: 'intel', label: 'Intel', perm: 'citizens.notes' },
  ];
  const tones = { Felony: 'red', Misdemeanor: 'amber' };
  const get = query('citizens:get');
  get.set({ cid });
  let tab = 'criminalNotes', notes = {}, dirty = [], editing = null, loadedFor = null;
  $: c = $get.data?.citizen;
  $: if (c && loadedFor !== c) { loadedFor = c; notes = { criminalNotes: c.criminalNotes || '', sharedNotes: c.sharedNotes || '', intel: c.intel || '' }; dirty = []; }
  $: crimes = (c?.history || []).filter(h => h.kind === 'incident' && h.role === 'citizen');
  $: other = (c?.history || []).filter(h => h.kind !== 'incident' || h.role !== 'citizen');
  $: totals = crimes.reduce((t, h) => ({ months: t.months + (h.months || 0), fine: t.fine + (h.fine || 0) }), { months: 0, fine: 0 });
  $: current = tabsList.find(t => t.id === tab);
  $: writable = can(current.perm);
  const change = (id, html) => { if (notes[id] === html) return; notes[id] = html; if (!dirty.includes(id)) dirty = [...dirty, id]; };
  const saveNotes = async () => {
    const data = { cid };
    dirty.forEach(id => { if (can(tabsList.find(t => t.id === id).perm)) data[id] = notes[id]; });
    if ((await act('citizens:save', data, 'Notes saved.'))?.ok !== false) dirty = [];
  };
  const edit = () => (editing = { dna: c.dna || '', bodyType: c.bodyType || 'A', licensePoints: c.licensePoints || 0, photo: c.photo || '', phones: (c.phones || []).join(', ') });
  const saveProfile = async () => {
    const phones = editing.phones.split(/[,\n]/).map(p => p.trim()).filter(Boolean);
    if ((await act('citizens:save', { cid, dna: editing.dna, bodyType: editing.bodyType, licensePoints: Number(editing.licensePoints) || 0, photo: editing.photo, phones }, 'Profile updated.'))?.ok !== false) editing = null;
  };
  const copy = text => { navigator.clipboard?.writeText(text).catch(() => {}); const t = document.createElement('textarea'); t.value = text; document.body.appendChild(t); t.select(); document.execCommand('copy'); t.remove(); notify('Number copied.'); };
  const sex = s => (/^(f|female|1)$/i.test(String(s)) ? 'Female' : /^(m|male|0)$/i.test(String(s)) ? 'Male' : '—');
</script>

{#if $get.loading}
  <Page title="Profile"><div class="mdt-scroll"><Skel height={200} count={3} /></div></Page>
{:else if !c}
  <Page title="Profile"><Empty>{$get.data?.error || 'That citizen does not exist.'}</Empty></Page>
{:else}
  <Page title={c.name} right="State ID #{c.cid}" bodyStyle="background:transparent">
    <svelte:fragment slot="actions">
      {#if can('incidents.create')}<button class="mdt-btn primary" on:click={() => go('record', { kind: 'incident', preset: { citizens: [{ cid: c.cid, name: c.name }] } })}><FilePlus size={16} /> New Incident</button>{/if}
      {#if can('citizens.edit')}<button class="mdt-btn dark" on:click={edit}><Pencil size={16} /> Edit</button>{/if}
    </svelte:fragment>
    <div style="display:grid;grid-template-columns:300px 1fr 420px;gap:12px;min-height:0;flex:1">
      <div class="mdt-panel" style="padding:12px;gap:12px;overflow-y:auto">
        <div class="mdt-photo">
          {#if c.photo}<img src={c.photo} alt="" />{:else}<span class="initials">{c.name.split(' ').map(w => w[0]).join('').slice(0, 2)}</span>{/if}
          <div class="meta"><b>{c.name}</b><span>{c.dob || 'Unknown DOB'}</span></div>
          <div class="idbar mdt-h">STATE ID {c.cid}</div>
        </div>
        <div>
          {#each [['Sex', sex(c.sex)], ['Body Type', c.bodyType || '—']] as [label, value]}
            <div class="mdt-acc-row" style="padding:8px 0;border-bottom:1px solid rgba(255,255,255,0.05)"><span style="color:#9aa5b5;font-size:13px">{label}</span><b style="font-size:14px;text-align:right">{value}</b></div>
          {/each}
          <div class="mdt-acc-row" style="padding:8px 0;border-bottom:1px solid rgba(255,255,255,0.05)"><span style="color:#9aa5b5;font-size:13px">DNA</span><b style="font-size:14px;text-align:right"><span style="font-family:monospace">{c.dna || 'Not on file'}</span></b></div>
          <div class="mdt-acc-row" style="padding:8px 0;border-bottom:1px solid rgba(255,255,255,0.05)"><span style="color:#9aa5b5;font-size:13px">License Points</span><b style="font-size:14px;text-align:right"><Tag tone={c.licensePoints >= 12 ? 'red' : c.licensePoints > 0 ? 'amber' : 'green'}>{c.licensePoints}</Tag></b></div>
          <div class="mdt-acc-row" style="padding:8px 0;border-bottom:1px solid rgba(255,255,255,0.05)"><span style="color:#9aa5b5;font-size:13px">Status</span><b style="font-size:14px;text-align:right">
            {#if c.jailed}<Tag tone="red">In Prison</Tag>{:else if (c.warrants || []).length}<Tag tone="red">Wanted</Tag>{:else}<Tag tone="green">Clear</Tag>{/if}
          </b></div>
          <div style="margin-top:12px">
            <div class="mdt-label">Phone Numbers</div>
            {#if !(c.phones || []).length}<div style="font-size:13px;color:#8c97a8">None on file</div>{/if}
            {#each c.phones || [] as phone (phone)}<button class="mdt-chip" on:click={() => copy(phone)}>{phone} <Copy /></button>{/each}
          </div>
        </div>
      </div>
      <div class="mdt-panel" style="min-height:0">
        <div class="mdt-settings-tabs" style="align-items:center">
          {#each tabsList as t (t.id)}<button data-active={tab === t.id ? 'true' : 'false'} on:click={() => (tab = t.id)} data-sound="tab">{t.label}</button>{/each}
          <span style="flex:1" />
          {#if writable}<button class="mdt-btn primary" style="height:32px" on:click={saveNotes} disabled={!dirty.length}><Save size={15} /> Save</button>{/if}
        </div>
        <div style="padding:12px;flex:1;min-height:0;display:flex">
          {#key tab}
            <Editor value={notes[tab]} on:change={e => change(tab, e.detail)} readOnly={!writable} placeholder={writable ? `Write ${current.label.toLowerCase()}...` : 'Your rank cannot edit these notes.'} style="flex:1" />
          {/key}
        </div>
      </div>
      <div class="mdt-scroll" style="padding:0">
        <Acc title="Licenses" count={(c.licenses || []).length} open>
          {#if !(c.licenses || []).length}<div style="color:#8c97a8">No licenses.</div>{/if}
          {#each c.licenses || [] as l (l.type)}<span class="mdt-chip">{l.label}</span>{/each}
        </Acc>
        <Acc title="Warrants" count={(c.warrants || []).length} open={(c.warrants || []).length > 0}>
          {#if !(c.warrants || []).length}<div style="color:#8c97a8">No active warrants.</div>{/if}
          {#each c.warrants || [] as w (w.id)}
            <button class="mdt-action" on:click={() => w.incident && go('record', { kind: 'incident', id: w.incident })}><Tag tone="red">Warrant</Tag><span style="flex:1">{w.title}</span><span style="font-size:12px;color:#9aa5b5">Expires {day(w.expires)}</span></button>
          {/each}
        </Acc>
        <Acc title="Criminal History" count={crimes.length} open={crimes.length > 0}>
          {#if !crimes.length}<div style="color:#8c97a8">No criminal history.</div>{:else}
            <div style="display:flex;gap:8px;margin-bottom:8px"><Tag tone="white">{totals.months} months total</Tag><Tag tone="white">{money(totals.fine)} in fines</Tag></div>
          {/if}
          {#each crimes as h (h.id)}
            <button class="mdt-action" style="height:auto;padding:8px 12px;flex-direction:column;align-items:flex-start;gap:6px" on:click={() => go('record', { kind: 'incident', id: h.id })}>
              <div style="display:flex;width:100%;gap:8px"><b style="flex:1;font-size:14px">#{h.id} {h.title}</b><span style="font-size:12px;color:#9aa5b5">{day(h.time)}</span></div>
              <div class="mdt-tags" style="margin-top:0">{#each h.charges || [] as ch}<Tag tone={tones[ch.class] || 'green'}>{ch.count > 1 ? `${ch.count}x ` : ''}{ch.title}</Tag>{/each}</div>
            </button>
          {/each}
        </Acc>
        <Acc title="Vehicles" count={(c.vehicles || []).length}>
          {#if !(c.vehicles || []).length}<div style="color:#8c97a8">No registered vehicles.</div>{/if}
          {#each c.vehicles || [] as v (v.plate)}<button class="mdt-action" on:click={() => go('vehicle', { plate: v.plate })}><Tag tone="amber">{v.plate}</Tag><span>{v.model || 'Unknown'}</span></button>{/each}
        </Acc>
        <Acc title="Properties" count={(c.properties || []).length}>
          {#if !(c.properties || []).length}<div style="color:#8c97a8">No properties.</div>{/if}
          {#each c.properties || [] as p}<div class="mdt-acc-row"><b>{p.name}</b><span>{p.kind}</span></div>{/each}
        </Acc>
        <Acc title="Other Records" count={other.length}>
          {#if !other.length}<div style="color:#8c97a8">No other records.</div>{/if}
          {#each other as r (`${r.id}:${r.role}`)}
            <button class="mdt-action" on:click={() => go('record', { kind: r.kind, id: r.id })}><Tag tone="dept">{r.kind}</Tag><span style="flex:1">{r.title}</span><span style="font-size:12px;color:#9aa5b5">{day(r.time)}</span></button>
          {/each}
        </Acc>
      </div>
    </div>
  </Page>
{/if}

<Modal open={!!editing} title="Edit Citizen" onClose={() => (editing = null)}>
  {#if editing}
    <label class="mdt-label">Photo URL</label>
    <input class="mdt-input" bind:value={editing.photo} placeholder="https://..." />
    <div class="mdt-grid2" style="margin-top:12px">
      <div><label class="mdt-label">DNA</label><input class="mdt-input" value={editing.dna} on:input={e => (editing.dna = e.target.value.toUpperCase().slice(0, 64))} /></div>
      <div><label class="mdt-label">Body Type</label><Select bind:value={editing.bodyType} options={['A', 'B', 'C', 'D', 'E']} width="100%" /></div>
    </div>
    <div class="mdt-grid2" style="margin-top:12px">
      <div><label class="mdt-label">License Points</label><input class="mdt-input" type="number" min="0" max="99" bind:value={editing.licensePoints} /></div>
      <div><label class="mdt-label">Phone Numbers</label><input class="mdt-input" bind:value={editing.phones} placeholder="Comma separated" /></div>
    </div>
  {/if}
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (editing = null)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={saveProfile}>Save</button>
  </svelte:fragment>
</Modal>
