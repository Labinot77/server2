<script>
  import { Save } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Select from '../components/Select.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can, go, session } from '../lib/store';
  import { day } from '../lib/util';
  export let cid;
  const get = query('staff:get');
  const ranks = query('ranks:list');
  get.set({ cid });
  ranks.set({});
  let form = { callsign: '', rankId: null, hired: '' }, loadedFor = null;
  $: s = $get.data?.staff;
  $: if (s && loadedFor !== s) { loadedFor = s; form = { callsign: s.callsign || '', rankId: s.rankId ?? null, hired: s.hired || '' }; }
  $: me = $session?.me;
  $: own = me?.cid === s?.cid;
  $: manage = can('staff.edit');
  $: training = (s?.history || []).filter(h => h.kind === 'training');
  const save = async () => {
    const data = { cid, callsign: form.callsign };
    if (manage) Object.assign(data, { rankId: form.rankId, hired: form.hired });
    if ((await act('staff:save', data, 'Staff member updated.'))?.ok !== false && own) session.update(x => ({ ...x, me: { ...x.me, callsign: form.callsign } }));
  };
</script>

{#if $get.loading}
  <Page title="Staff"><div class="mdt-scroll"><Skel height={200} count={2} /></div></Page>
{:else if !s}
  <Page title="Staff"><Empty>{$get.data?.error || 'That staff member does not exist.'}</Empty></Page>
{:else}
  <Page title={s.name} right="{s.department} · {s.rank}" bodyStyle="background:transparent">
    <svelte:fragment slot="actions">
      {#if manage || own}<button class="mdt-btn primary" on:click={save}><Save size={16} /> Save</button>{/if}
    </svelte:fragment>
    <div style="display:grid;grid-template-columns:300px 1fr;gap:12px;flex:1;min-height:0">
      <div class="mdt-panel" style="padding:12px;gap:12px">
        <div class="mdt-photo">
          {#if s.photo}<img src={s.photo} alt="" />{:else}<span class="initials">{s.name.split(' ').map(w => w[0]).join('').slice(0, 2)}</span>{/if}
          <div class="meta"><b>{s.name}</b><span>{s.dob || ''}</span></div>
          <div class="idbar mdt-h">STATE ID {s.cid}</div>
        </div>
        <div class="mdt-tags" style="justify-content:center"><Tag tone="dept">{s.department}</Tag><Tag tone="rank">{s.rank}</Tag>{#if s.callsign}<Tag>{s.callsign}</Tag>{/if}</div>
        <button class="mdt-btn dark" on:click={() => go('citizen', { cid: s.cid })}>View Citizen Profile</button>
      </div>
      <div class="mdt-panel" style="padding:16px;gap:14px;overflow-y:auto">
        <div class="mdt-section-head mdt-h">Employment</div>
        <div class="mdt-grid2">
          <div><label class="mdt-label">Callsign</label><input class="mdt-input" disabled={!manage && !own} value={form.callsign} on:input={e => (form.callsign = e.target.value.slice(0, 24))} placeholder="e.g. 1-ADAM-12" /></div>
          <div>
            <label class="mdt-label">Rank</label>
            {#if manage}
              <Select bind:value={form.rankId} width="100%" options={[{ value: null, label: 'Use job grade' }, ...($ranks.data?.list || []).filter(r => !r.locked || me?.admin).map(r => ({ value: r.id, label: `${r.name} (${r.departmentLabel})` }))]} />
            {:else}<input class="mdt-input" disabled value={s.rank} />{/if}
          </div>
          <div><label class="mdt-label">Hired</label><input class="mdt-input" type="date" disabled={!manage} bind:value={form.hired} /></div>
          <div><label class="mdt-label">Department</label><input class="mdt-input" disabled value="{s.department} · {s.category}" /></div>
        </div>
        <div class="mdt-section-head mdt-h">Training Reports</div>
        {#if !training.length}<Empty>No training reports.</Empty>{/if}
        {#each training as t (t.id)}
          <button class="mdt-action" on:click={() => go('record', { kind: 'training', id: t.id })}><span style="flex:1">#{t.id} {t.title}</span><span style="font-size:12px;color:#9aa5b5">{day(t.time)}</span></button>
        {/each}
      </div>
    </div>
  </Page>
{/if}
