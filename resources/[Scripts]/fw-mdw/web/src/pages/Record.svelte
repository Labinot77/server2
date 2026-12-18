<script>
  import { Share2, Trash2, Save, X, Plus, Link2, ImagePlus, Gavel, Receipt } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Acc from '../components/Acc.svelte';
  import Tag from '../components/Tag.svelte';
  import Avatar from '../components/Avatar.svelte';
  import Select from '../components/Select.svelte';
  import Editor from '../components/Editor.svelte';
  import Chips from '../components/Chips.svelte';
  import AddInput from '../components/AddInput.svelte';
  import PersonSlot from '../components/PersonSlot.svelte';
  import PersonPicker from '../components/PersonPicker.svelte';
  import RecordPicker from '../components/RecordPicker.svelte';
  import ChargeEditor from '../components/ChargeEditor.svelte';
  import ShareModal from '../components/ShareModal.svelte';
  import ImagePicker from '../components/ImagePicker.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Lightbox from '../components/Lightbox.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, go, replace, can, notify } from '../lib/store';
  import { kindLabel, kindPage, day, stamp, money } from '../lib/util';
  import { reportTypes, documentTypes, classTone } from '../lib/records';
  export let kind;
  export let id = null;
  export let preset = null;

  const blank = () => ({
    title: '', body: '', tags: [], officers: [], citizens: (preset?.citizens || []).map(c => ({ ...c, charges: [], warrant: false })),
    vehicles: preset?.vehicles || [], evidence: [], images: [], linked: [], location: '',
    type: kind === 'report' || kind === 'document' ? 'General' : undefined, patient: null, injuries: [],
    status: kind === 'legislation' ? 'Draft' : kind === 'docket' ? 'Scheduled' : undefined,
    date: '', judge: null, defendant: null, case: null, outcome: '', trainee: null, ratings: {}, result: '',
  });
  const fromRecord = r => {
    const d = r.data || {};
    return {
      title: r.title, body: r.body || '', tags: d.tags || [], officers: r.officers || [],
      citizens: (r.citizens || []).map(c => ({ ...c, charges: (c.charges || []).map(ch => ({ ...ch })) })),
      vehicles: d.vehicles || [], evidence: d.evidence || [], images: d.images || [], linked: r.linked || [], location: d.location || '',
      type: d.type, patient: r.patient || null, injuries: d.injuries || [], status: d.status, date: d.date || '', judge: r.judge || null,
      defendant: r.defendant || null, case: r.caseRecord || null, outcome: d.outcome || '', trainee: r.trainee || null, ratings: d.ratings || {}, result: d.result || '',
    };
  };
  const toData = f => ({
    tags: f.tags, officers: f.officers.map(o => ({ cid: o.cid })),
    citizens: f.citizens.map(c => ({ cid: c.cid, role: c.role, charges: (c.charges || []).map(ch => ({ id: ch.id, count: ch.count })), warrant: c.warrant === true, guilty: c.guilty === true, plea: c.plea, reduction: c.reduction || 0 })),
    vehicles: f.vehicles, evidence: f.evidence, images: f.images, linked: f.linked.map(l => l.id), location: f.location, type: f.type,
    patient: f.patient?.cid, injuries: f.injuries, status: f.status, date: f.date, judge: f.judge?.cid, defendant: f.defendant?.cid,
    case: f.case?.id, outcome: f.outcome, trainee: f.trainee?.cid, ratings: f.ratings, result: f.result,
  });
  const sentence = c => {
    let months = 0, fine = 0, life = false;
    for (const ch of c.charges || []) { months += (ch.months || 0) * (ch.count || 1); fine += (ch.fine || 0) * (ch.count || 1); if (ch.life) life = true; }
    const factor = 1 - (c.reduction || 0) / 100;
    return { months: Math.round(months * factor), fine: Math.round(fine * factor), life };
  };

  const get = query('records:get', { enabled: !!id });
  if (id) get.set({ id });
  const training = query('training:list', { enabled: kind === 'training' });
  training.set({});

  const init = blank();
  let form = init, dirty = false, saving = false, loadedFor = null;
  let picker = null, charging = null, sharing = false, attaching = false, linking = false, linkingCase = false, removing = false, preview = null;
  $: record = $get.data?.record;
  $: if (record && loadedFor !== record) { loadedFor = record; form = fromRecord(record); dirty = false; }
  $: editable = !id || record?.canEdit;
  $: label = kindLabel[kind];
  const edit = patch => { form = { ...form, ...(typeof patch === 'function' ? patch(form) : patch) }; dirty = true; };
  const setCitizen = (cid, patch) => edit(f => ({ citizens: f.citizens.map(c => (c.cid === cid ? { ...c, ...patch } : c)) }));

  async function save(quiet) {
    if (!form.title.trim()) { notify('Give it a title.', 'error'); return null; }
    saving = true;
    const res = await act('records:save', { id, kind, title: form.title, body: form.body, data: toData(form) }, quiet ? null : `${label} saved.`);
    saving = false;
    if (res?.ok === false) return null;
    dirty = false;
    if (!id && res?.id) replace('record', { kind, id: res.id });
    return res?.id || id;
  }
  async function remove() {
    const res = await act('records:delete', { id }, `${label} deleted.`);
    removing = false;
    if (res?.ok !== false) go(kindPage[kind]);
  }
  async function process(c, action) {
    const target = dirty || !id ? await save(true) : id;
    if (target) await act('justice:process', { id: target, cid: c.cid, action }, true);
  }
  $: incident = kind === 'incident';
  $: activeRatings = ($training.data?.list || []).filter(t => t.active);
</script>

{#if id && $get.loading}
  <Page title={label}><div class="mdt-scroll"><Skel height={240} count={2} /></div></Page>
{:else if id && !record}
  <Page title={label}><Empty>{$get.data?.error || 'That record does not exist.'}</Empty></Page>
{:else}
  <Page title={id ? `${label} #${id}` : `New ${label}`} right={record ? `${record.author} · ${day(record.time)}` : 'Draft'} bodyStyle="background:transparent">
    <svelte:fragment slot="actions">
      {#if record}<button class="mdt-btn dark" on:click={() => (sharing = true)}><Share2 size={16} /> Share</button>{/if}
      {#if record?.canDelete}<button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /></button>{/if}
      {#if editable}<button class="mdt-btn primary" on:click={() => save(false)} disabled={saving || (!dirty && !!id)}><Save size={16} /> {saving ? 'Saving...' : 'Save'}</button>{/if}
    </svelte:fragment>
    <div style="display:grid;grid-template-columns:1fr 470px;gap:12px;flex:1;min-height:0">
      <div class="mdt-panel" style="min-height:0;padding:12px;gap:10px">
        <input class="mdt-input" style="font-size:18px;height:44px;font-weight:600" disabled={!editable} value={form.title} on:input={e => edit({ title: e.target.value.slice(0, 160) })} placeholder="Title" />
        {#if ['incident', 'report', 'medical'].includes(kind)}
          <input class="mdt-input" disabled={!editable} value={form.location} on:input={e => edit({ location: e.target.value.slice(0, 120) })} placeholder="Location" />
        {/if}
        <Editor value={form.body} readOnly={!editable} on:change={e => edit({ body: e.detail })} placeholder="Write the details here..." style="flex:1" />
      </div>
      <div class="mdt-scroll" style="padding:0">
        {#if record}
          <div class="mdt-acc" style="padding:12px">
            <div style="display:flex;gap:8px;flex-wrap:wrap">
              <Tag tone="dept">{record.department}</Tag><Tag tone="white">Created {stamp(record.time)}</Tag><Tag tone="white">Updated {stamp(record.updated)}</Tag>
              {#if record.shared}<Tag tone="purple">Shared</Tag>{/if}
            </div>
          </div>
        {/if}
        {#if kind === 'report' || kind === 'document'}
          <div class="mdt-acc" style="padding:12px"><label class="mdt-label">Type</label><Select value={form.type} onChange={v => edit({ type: v })} options={kind === 'report' ? reportTypes : documentTypes} width="100%" /></div>
        {/if}
        {#if kind === 'legislation'}
          <div class="mdt-acc" style="padding:12px"><label class="mdt-label">Status</label><Select value={form.status} onChange={v => edit({ status: v })} options={['Draft', 'Proposed', 'Enacted', 'Repealed']} width="100%" /></div>
        {/if}
        {#if kind === 'docket'}
          <div class="mdt-acc" style="padding:12px">
            <div class="mdt-grid2">
              <div><label class="mdt-label">Hearing Date</label><input class="mdt-input" type="datetime-local" disabled={!editable} value={form.date} on:input={e => edit({ date: e.target.value })} /></div>
              <div><label class="mdt-label">Status</label><Select value={form.status} onChange={v => edit({ status: v })} options={['Scheduled', 'In Session', 'Postponed', 'Concluded', 'Dismissed']} width="100%" /></div>
            </div>
            <div style="margin-top:10px">
              <PersonSlot label="Defendant" person={form.defendant} disabled={!editable} onPick={p => edit({ defendant: p })} onClear={() => edit({ defendant: null })} />
              <PersonSlot label="Judge" staff person={form.judge} disabled={!editable} onPick={p => edit({ judge: p })} onClear={() => edit({ judge: null })} />
            </div>
            <label class="mdt-label">Case</label>
            {#if form.case}
              <div class="mdt-action" style="cursor:default">
                <button style="flex:1;text-align:left" on:click={() => go('record', { kind: 'incident', id: form.case.id })}>#{form.case.id} {form.case.title}</button>
                {#if editable}<button on:click={() => edit({ case: null })} data-sound="cancel"><X size={15} /></button>{/if}
              </div>
            {:else}
              <button class="mdt-btn dark" style="width:100%" disabled={!editable} on:click={() => (linkingCase = true)}><Link2 size={15} /> Link Incident</button>
            {/if}
            <label class="mdt-label" style="margin-top:10px">Outcome</label>
            <input class="mdt-input" disabled={!editable} value={form.outcome} on:input={e => edit({ outcome: e.target.value.slice(0, 120) })} placeholder="Verdict or ruling" />
          </div>
        {/if}
        {#if kind === 'medical'}
          <div class="mdt-acc" style="padding:12px">
            <PersonSlot label="Patient" person={form.patient} disabled={!editable} onPick={p => edit({ patient: p })} onClear={() => edit({ patient: null })} />
            <label class="mdt-label">Injuries</label>
            <Chips list={form.injuries} tone="red" onRemove={editable ? i => edit(f => ({ injuries: f.injuries.filter(x => x !== i) })) : null} />
            {#if editable}<AddInput placeholder="Add injury" max={64} onAdd={i => edit(f => ({ injuries: f.injuries.includes(i) ? f.injuries : [...f.injuries, i] }))} />{/if}
          </div>
        {/if}
        {#if kind === 'training'}
          <div class="mdt-acc" style="padding:12px">
            <PersonSlot label="Trainee" staff person={form.trainee} disabled={!editable} onPick={p => edit({ trainee: p })} onClear={() => edit({ trainee: null })} />
            <label class="mdt-label">Ratings</label>
            {#if !activeRatings.length}<div style="font-size:13px;color:#8c97a8">Add training ratings in Settings first.</div>{/if}
            {#each activeRatings as t (t.id)}
              <div class="mdt-acc-row" style="padding:6px 0">
                <b style="font-size:13.5px">{t.name}</b>
                <div style="display:flex;gap:4px">
                  {#each [1, 2, 3, 4, 5] as n}
                    {@const on = (form.ratings[t.id] || 0) >= n}
                    <button disabled={!editable} on:click={() => edit(f => ({ ratings: { ...f.ratings, [t.id]: f.ratings[t.id] === n ? 0 : n } }))} style="width:26px;height:26px;border-radius:3px;background:{on ? '#bcdcfb' : '#1f2633'};color:{on ? '#182131' : '#9aa5b5'};font-size:12px" data-sound="tab">{n}</button>
                  {/each}
                </div>
              </div>
            {/each}
            <label class="mdt-label" style="margin-top:8px">Result</label>
            <Select value={form.result || ''} onChange={v => edit({ result: v })} options={[{ value: '', label: 'Pending' }, 'Pass', 'Fail', 'Remedial']} width="100%" />
          </div>
        {/if}
        <Acc title="Tags" count={form.tags.length} open={init.tags.length > 0}>
          <Chips list={form.tags} onRemove={editable ? t => edit(f => ({ tags: f.tags.filter(x => x !== t) })) : null} />
          {#if editable}<AddInput placeholder="Add tag" onAdd={t => edit(f => ({ tags: f.tags.includes(t) || f.tags.length >= 12 ? f.tags : [...f.tags, t] }))} />{/if}
        </Acc>
        <Acc title={kind === 'training' ? 'Trainers' : 'Involved Staff'} count={form.officers.length} open>
          <svelte:fragment slot="actions">{#if editable}<button class="mdt-small-btn" on:click={() => (picker = 'staff')}><Plus size={12} /> Add</button>{/if}</svelte:fragment>
          {#if !form.officers.length}<div style="color:#8c97a8;font-size:13px">No staff added.</div>{/if}
          {#each form.officers as o (o.cid)}
            <div class="mdt-action" style="cursor:default">
              <Avatar name={o.name} photo={o.photo} size={28} />
              <button style="flex:1;text-align:left" on:click={() => go('staffMember', { cid: o.cid })}>{#if o.callsign}<span style="color:#36e0bc;margin-right:6px">{o.callsign}</span>{/if}{o.name}</button>
              {#if o.department}<Tag tone="dept">{o.department}</Tag>{/if}
              {#if editable}<button on:click={() => edit(f => ({ officers: f.officers.filter(x => x.cid !== o.cid) }))} data-sound="cancel"><X size={15} /></button>{/if}
            </div>
          {/each}
        </Acc>
        {#if kind !== 'training'}
          <Acc title={kind === 'legislation' ? 'Sponsors' : 'Citizens Involved'} count={form.citizens.length} open>
            <svelte:fragment slot="actions">{#if editable}<button class="mdt-small-btn" on:click={() => (picker = 'citizen')}><Plus size={12} /> Add</button>{/if}</svelte:fragment>
            {#if !form.citizens.length}<div style="color:#8c97a8;font-size:13px">No citizens added.</div>{/if}
            {#each form.citizens as c (c.cid)}
              {@const s = sentence(c)}
              {@const done = c.processed || {}}
              <div style="background:#262e3e;border-radius:4px;padding:10px;margin-bottom:8px">
                <div style="display:flex;align-items:center;gap:8px">
                  <Avatar name={c.name} photo={c.photo} size={34} />
                  <button style="flex:1;text-align:left" on:click={() => go('citizen', { cid: c.cid })}><b style="font-size:14.5px">{c.name}</b> <span style="color:#9aa5b5;font-size:12px">#{c.cid}</span></button>
                  {#if editable}<button on:click={() => edit(f => ({ citizens: f.citizens.filter(x => x.cid !== c.cid) }))} data-sound="cancel"><X size={15} /></button>{/if}
                </div>
                {#if incident}
                  <div class="mdt-tags">
                    {#if !(c.charges || []).length}<span style="font-size:12.5px;color:#8c97a8">No charges.</span>{/if}
                    {#each c.charges || [] as ch (ch.id)}<Tag tone={classTone[ch.class]}>{ch.count > 1 ? `${ch.count}x ` : ''}{ch.title}</Tag>{/each}
                  </div>
                  <div style="display:flex;gap:8px;margin-top:8px;font-size:12.5px;color:#c4ccd8">
                    <span>{s.life ? 'Life sentence' : `${s.months} months`}</span>·<span>{money(s.fine)}</span>
                    {#if c.reduction > 0}<span style="color:#3ddc84">(-{c.reduction}%)</span>{/if}
                  </div>
                  <div style="display:flex;align-items:center;gap:8px;margin-top:8px;flex-wrap:wrap">
                    {#if editable}<button class="mdt-small-btn" on:click={() => (charging = c)}>Edit Charges</button>{/if}
                    <span style="font-size:12.5px;color:#9aa5b5">Warrant</span>
                    <div class="mdt-toggle" data-disabled={!editable || !can('warrants.manage') ? 'true' : 'false'}>
                      <button data-on={c.warrant ? 'true' : 'false'} disabled={!editable || !can('warrants.manage')} on:click={() => setCitizen(c.cid, { warrant: true })} data-sound="toggleOn">Yes</button>
                      <button data-on={c.warrant ? 'false' : 'true'} disabled={!editable || !can('warrants.manage')} on:click={() => setCitizen(c.cid, { warrant: false })} data-sound="toggleOff">No</button>
                    </div>
                    <span style="font-size:12.5px;color:#9aa5b5">Reduction</span>
                    <Select value={c.reduction || 0} onChange={v => setCitizen(c.cid, { reduction: v })} options={[0, 10, 20, 25, 30, 40, 50, 75].map(v => ({ value: v, label: `${v}%` }))} width={86} style="transform:scale(0.85);transform-origin:left center" />
                  </div>
                  {#if can('justice.process')}
                    <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:10px">
                      <button class="mdt-btn primary" style="height:32px" disabled={!!done.jail || !(c.charges || []).length} on:click={() => process(c, 'jail')}><Gavel size={15} /> {done.jail ? `Jailed ${done.jail} mo` : 'Jail'}</button>
                      <button class="mdt-btn dark" style="height:32px" disabled={!!done.fine || !(c.charges || []).length} on:click={() => process(c, 'fine')}><Receipt size={15} /> {done.fine ? `Fined ${money(done.fine)}` : 'Send Fine'}</button>
                    </div>
                  {/if}
                  {#if done.by}<div style="font-size:11.5px;color:#8c97a8;margin-top:6px">Processed by {done.by} · {stamp(done.at)}</div>{/if}
                {/if}
              </div>
            {/each}
          </Acc>
        {/if}
        {#if kind === 'incident' || kind === 'report'}
          <Acc title="Vehicles" count={form.vehicles.length} open={init.vehicles.length > 0}>
            {#each form.vehicles as plate (plate)}
              <span class="mdt-chip">
                <button on:click={() => go('vehicle', { plate })}><Tag tone="amber">{plate}</Tag></button>
                {#if editable}<button on:click={() => edit(f => ({ vehicles: f.vehicles.filter(v => v !== plate) }))} data-sound="cancel" style="display:grid"><X /></button>{/if}
              </span>
            {/each}
            {#if editable}<AddInput placeholder="Add plate" upper max={12} onAdd={p => edit(f => ({ vehicles: f.vehicles.includes(p) ? f.vehicles : [...f.vehicles, p] }))} />{/if}
          </Acc>
        {/if}
        {#if incident}
          <Acc title="Evidence" count={(record?.evidenceItems || []).length}>
            {#if !(record?.evidenceItems || []).length}<div style="color:#8c97a8;font-size:13px">Move evidence to this case from the Evidence page.</div>{/if}
            {#each record?.evidenceItems || [] as e (e.id)}
              <button class="mdt-action" on:click={() => go('evidence')}><Tag tone="white">#{e.id}</Tag><span style="flex:1">{e.label}</span><span style="font-size:12px;color:#9aa5b5">{day(e.time)}</span></button>
            {/each}
          </Acc>
        {/if}
        <Acc title="Images" count={form.images.length} open={init.images.length > 0}>
          <svelte:fragment slot="actions">{#if editable}<button class="mdt-small-btn" on:click={() => (attaching = true)}><ImagePlus size={12} /> Attach</button>{/if}</svelte:fragment>
          {#if !form.images.length}<div style="color:#8c97a8;font-size:13px">No images attached.</div>{/if}
          <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px">
            {#each form.images as src (src)}
              <div style="position:relative">
                <button on:click={() => (preview = src)} style="width:100%;aspect-ratio:16 / 10;border-radius:4px;overflow:hidden"><img {src} alt="" style="width:100%;height:100%;object-fit:cover" /></button>
                {#if editable}<button on:click={() => edit(f => ({ images: f.images.filter(i => i !== src) }))} style="position:absolute;top:4px;right:4px;background:rgba(0,0,0,.6);border-radius:3px;display:grid;padding:2px" data-sound="cancel"><X size={13} /></button>{/if}
              </div>
            {/each}
          </div>
        </Acc>
        <Acc title="Linked Records" count={form.linked.length}>
          <svelte:fragment slot="actions">{#if editable}<button class="mdt-small-btn" on:click={() => (linking = true)}><Link2 size={12} /> Link</button>{/if}</svelte:fragment>
          {#if !form.linked.length}<div style="color:#8c97a8;font-size:13px">No linked records.</div>{/if}
          {#each form.linked as l (l.id)}
            <div class="mdt-action" style="cursor:default">
              <button style="flex:1;text-align:left" on:click={() => go('record', { kind: l.kind, id: l.id })}><Tag tone="dept">{kindLabel[l.kind] || l.kind}</Tag> #{l.id} {l.title}</button>
              {#if editable}<button on:click={() => edit(f => ({ linked: f.linked.filter(x => x.id !== l.id) }))} data-sound="cancel"><X size={15} /></button>{/if}
            </div>
          {/each}
        </Acc>
      </div>
    </div>
  </Page>
{/if}

<PersonPicker open={picker === 'staff'} title="Add Involved Staff" staff multi exclude={form.officers.map(o => o.cid)} onClose={() => (picker = null)} onPick={list => { edit(f => ({ officers: [...f.officers, ...list] })); picker = null; }} />
<PersonPicker open={picker === 'citizen'} title="Add Involved Citizen" multi exclude={form.citizens.map(c => c.cid)} onClose={() => (picker = null)} onPick={list => { edit(f => ({ citizens: [...f.citizens, ...list.map(p => ({ ...p, charges: [], warrant: false }))] })); picker = null; }} />
<ChargeEditor open={!!charging} citizen={charging} onClose={() => (charging = null)} onSave={charges => { setCitizen(charging.cid, { charges }); charging = null; }} />
<ShareModal open={sharing} {record} onClose={() => (sharing = false)} />
<ImagePicker open={attaching} images={form.images} onClose={() => (attaching = false)} onAdd={url => edit(f => ({ images: f.images.includes(url) ? f.images : [...f.images, url].slice(0, 30) }))} />
<RecordPicker open={linking} exclude={[id, ...form.linked.map(l => l.id)]} onClose={() => (linking = false)} onPick={r => { edit(f => ({ linked: [...f.linked, { id: r.id, kind: r.kind, title: r.title }] })); linking = false; }} />
<RecordPicker open={linkingCase} title="Link Incident" kind="incident" onClose={() => (linkingCase = false)} onPick={r => { edit({ case: { id: r.id, title: r.title } }); linkingCase = false; }} />
<Confirm open={removing} title="Delete {label}" text="This cannot be undone. Linked warrants will be voided." confirm="Delete" danger onConfirm={remove} onClose={() => (removing = false)} />
<Lightbox src={preview} onClose={() => (preview = null)} />
