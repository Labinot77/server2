<script>
  import { Settings, Shield, Award, Save, Plus, Trash2, Lock, Check } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Select from '../components/Select.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, can, session } from '../lib/store';
  import { day } from '../lib/util';
  export let initial = 'general';
  const sections = [{ id: 'general', label: 'General', icon: Settings }, { id: 'ranks', label: 'Ranks', icon: Shield }, { id: 'training', label: 'Training Ratings', icon: Award }];
  let tab = sections.some(s => s.id === initial) ? initial : 'general';
  $: me = $session?.me;
  $: departments = $session?.departments || [];
  $: permissions = $session?.permissions || [];

  // General
  let callsign = '';
  $: callsign = $session?.me?.callsign || '';
  $: mine = me?.admin ? permissions : permissions.filter(p => me?.perms.includes(p.id));
  const saveCallsign = async () => {
    if ((await act('staff:save', { cid: me.cid, callsign }, 'Callsign updated.'))?.ok !== false) session.update(s => ({ ...s, me: { ...s.me, callsign } }));
  };

  // Ranks
  const ranks = query('ranks:list');
  ranks.set({});
  let deptFilter = '', rank = null, removing = false;
  $: manage = can('ranks.manage');
  $: rankList = ($ranks.data?.list || []).filter(r => !deptFilter || r.department === deptFilter);
  $: groups = permissions.reduce((g, p) => ((g[p.group] ||= []).push(p), g), {});
  const saveRank = async () => { const res = await act('ranks:save', rank, 'Rank saved.'); if (res?.ok !== false) rank = { ...rank, id: res.id }; };
  const deleteRank = async () => { await act('ranks:delete', { id: rank.id }, 'Rank deleted.'); removing = false; rank = null; };
  const togglePerm = id => (rank = { ...rank, perms: rank.perms.includes(id) ? rank.perms.filter(p => p !== id) : [...rank.perms, id] });

  // Training ratings
  const training = query('training:list');
  training.set({});
  $: trainManage = can('training.manage');
  let rating = { name: '', department: $session?.departments?.[0]?.id || 'police', weight: 1, active: true };
  const addRating = async () => { if ((await act('training:save', rating, 'Training rating added.'))?.ok !== false) rating = { ...rating, name: '', weight: 1 }; };
</script>

<Page title="Settings" right={sections.find(s => s.id === tab)?.label}>
  <div class="mdt-settings-tabs">
    {#each sections as s (s.id)}<button data-active={tab === s.id ? 'true' : 'false'} on:click={() => (tab = s.id)} data-sound="tab"><svelte:component this={s.icon} /> {s.label}</button>{/each}
  </div>

  {#if tab === 'general' && me}
    <div class="mdt-scroll" style="display:grid;grid-template-columns:1fr 1fr;gap:12px;align-content:start">
      <div class="mdt-panel" style="padding:16px;gap:12px">
        <div class="mdt-section-head mdt-h">My Profile</div>
        <div class="mdt-grid2">
          <div><label class="mdt-label">Name</label><input class="mdt-input" disabled value={me.name} /></div>
          <div><label class="mdt-label">State ID</label><input class="mdt-input" disabled value={me.cid ?? ''} /></div>
          <div><label class="mdt-label">Department</label><input class="mdt-input" disabled value={me.department} /></div>
          <div><label class="mdt-label">Rank</label><input class="mdt-input" disabled value={me.rank} /></div>
        </div>
        <label class="mdt-label">Callsign</label>
        <div style="display:flex;gap:10px">
          <input class="mdt-input" value={callsign} on:input={e => (callsign = e.target.value.slice(0, 24))} placeholder="e.g. 1-ADAM-12" />
          <button class="mdt-btn primary" on:click={saveCallsign} disabled={callsign === (me.callsign || '')}><Save size={16} /> Save</button>
        </div>
      </div>
      <div class="mdt-panel" style="padding:16px;gap:12px">
        <div class="mdt-section-head mdt-h">My Permissions</div>
        {#if me.admin}<Tag tone="red">MDT Administrator</Tag>{/if}
        <div>
          {#if !mine.length}<Empty>No permissions.</Empty>{/if}
          {#each mine as p (p.id)}<span class="mdt-chip"><Check /> {p.label}</span>{/each}
        </div>
      </div>
    </div>
  {:else if tab === 'ranks'}
    <div style="display:grid;grid-template-columns:440px 1fr;gap:12px;flex:1;min-height:0;padding:12px">
      <div class="mdt-panel" style="min-height:0">
        <div class="mdt-panel-head">
          <Select bind:value={deptFilter} options={[{ value: '', label: 'All Departments' }, ...departments.map(d => ({ value: d.id, label: d.label }))]} />
          {#if manage}<button class="mdt-btn primary" on:click={() => (rank = { id: null, name: '', description: '', department: deptFilter || departments[0]?.id || 'police', sort: 1, perms: [] })}><Plus size={16} /> New Rank</button>{/if}
        </div>
        <div class="mdt-scroll">
          {#if $ranks.loading}<Skel height={64} count={6} />{/if}
          {#if $ranks.data && !rankList.length}<Empty>No ranks.</Empty>{/if}
          {#each rankList as r (r.id)}
            <button class="mdt-card" style="min-height:64px;margin-bottom:8px" data-active={rank?.id === r.id ? 'true' : 'false'} on:click={() => (rank = { ...r, perms: [...(r.perms || [])] })}>
              <div style="flex:1;min-width:0">
                <div class="mdt-card-name" style="font-size:16px">{#if r.locked}<Lock size={13} style="margin-right:6px" />{/if}{r.name}</div>
                <div class="mdt-card-sub">{r.description || 'No description'}</div>
              </div>
              <Tag tone="dept">{r.departmentLabel}</Tag>
            </button>
          {/each}
        </div>
      </div>
      <div class="mdt-panel" style="min-height:0">
        {#if rank}
          <div class="mdt-panel-head">
            <span class="mdt-h">{rank.id ? rank.name || 'Rank' : 'New Rank'}</span>
            {#if manage && !rank.locked}
              <div style="display:flex;gap:8px">
                {#if rank.id}<button class="mdt-btn danger" on:click={() => (removing = true)}><Trash2 size={16} /> Delete</button>{/if}
                <button class="mdt-btn primary" on:click={saveRank} disabled={!rank.name.trim()}><Save size={16} /> Save</button>
              </div>
            {/if}
          </div>
          <div class="mdt-scroll">
            {#if rank.locked}<div style="color:#f3b23c;font-size:13px;margin-bottom:10px">The Admin rank always has every permission and cannot be changed.</div>{/if}
            <div class="mdt-grid2">
              <div><label class="mdt-label">Name</label><input class="mdt-input" disabled={!manage || rank.locked} value={rank.name} on:input={e => (rank.name = e.target.value.slice(0, 48))} /></div>
              <div>
                <label class="mdt-label">Department</label>
                {#if manage && !rank.locked}<Select bind:value={rank.department} width="100%" options={departments.map(d => ({ value: d.id, label: d.label }))} />
                {:else}<input class="mdt-input" disabled value={rank.departmentLabel || rank.department} />{/if}
              </div>
              <div><label class="mdt-label">Description</label><input class="mdt-input" disabled={!manage || rank.locked} value={rank.description} on:input={e => (rank.description = e.target.value.slice(0, 120))} /></div>
              <div><label class="mdt-label">Order</label><input class="mdt-input" type="number" min="0" max="99" disabled={!manage || rank.locked} value={rank.sort} on:input={e => (rank.sort = Number(e.target.value) || 0)} /></div>
            </div>
            {#if rank.id}<div style="font-size:12.5px;color:#8c97a8;margin-top:10px">Created {day(rank.created)} · Updated {day(rank.updated)}</div>{/if}
            {#each Object.entries(groups) as [group, perms] (group)}
              <div style="margin-top:16px">
                <div class="mdt-section-head mdt-h" style="margin-bottom:8px">{group}</div>
                <div style="display:grid;grid-template-columns:1fr 1fr;gap:6px">
                  {#each perms as p (p.id)}
                    {@const on = rank.locked || rank.perms.includes(p.id)}
                    <button class="mdt-action" style="margin-bottom:0" disabled={!manage || rank.locked} on:click={() => togglePerm(p.id)} data-sound={on ? 'toggleOff' : 'toggleOn'}>
                      <span style="flex:1">{p.label}</span>
                      <span class="mdt-toggle" data-disabled={!manage || rank.locked ? 'true' : 'false'}>
                        <span style="width:44px;height:22px;display:grid;place-items:center;font-size:12px;background:{on ? '#bcdcfb' : '#1f2633'};color:{on ? '#182131' : '#9aa5b5'};border-radius:3px">{on ? 'On' : 'Off'}</span>
                      </span>
                    </button>
                  {/each}
                </div>
              </div>
            {/each}
          </div>
        {:else}
          <Empty style="margin:auto">Select a rank to view its permissions.</Empty>
        {/if}
      </div>
    </div>
  {:else if tab === 'training'}
    <div class="mdt-scroll">
      {#if trainManage}
        <div class="mdt-panel" style="padding:14px;margin-bottom:12px">
          <div style="display:grid;grid-template-columns:1fr 220px 140px auto;gap:10px;align-items:end">
            <div><label class="mdt-label">Category Name</label><input class="mdt-input" value={rating.name} on:input={e => (rating.name = e.target.value.slice(0, 64))} placeholder="e.g. Pursuit Driving" /></div>
            <div><label class="mdt-label">Department</label><Select bind:value={rating.department} width="100%" options={departments.map(d => ({ value: d.id, label: d.label }))} /></div>
            <div><label class="mdt-label">Weight</label><input class="mdt-input" type="number" min="1" max="100" value={rating.weight} on:input={e => (rating.weight = Number(e.target.value) || 1)} /></div>
            <button class="mdt-btn primary" on:click={addRating} disabled={!rating.name.trim()}><Plus size={16} /> Add</button>
          </div>
        </div>
      {/if}
      {#if $training.loading}<Skel height={56} count={5} />{/if}
      {#if $training.data && !($training.data.list || []).length}<Empty>No training ratings yet.</Empty>{/if}
      {#each $training.data?.list || [] as t (t.id)}
        <div class="mdt-action" style="height:52px;cursor:default">
          <Award size={16} />
          <b style="flex:1">{t.name}</b>
          <Tag tone="dept">{t.departmentLabel}</Tag>
          <span style="font-size:13px;color:#9aa5b5;width:90px;text-align:right">Weight {t.weight}</span>
          <div class="mdt-toggle" data-disabled={trainManage ? 'false' : 'true'}>
            <button data-on={t.active ? 'true' : 'false'} disabled={!trainManage} on:click={() => act('training:save', { ...t, active: true })} data-sound="toggleOn">Active</button>
            <button data-on={t.active ? 'false' : 'true'} disabled={!trainManage} on:click={() => act('training:save', { ...t, active: false })} data-sound="toggleOff">Hidden</button>
          </div>
          {#if trainManage}<button class="mdt-icon-btn" on:click={() => act('training:delete', { id: t.id }, 'Training rating deleted.')} data-sound="cancel"><Trash2 /></button>{/if}
        </div>
      {/each}
    </div>
  {/if}
</Page>

<Confirm open={removing} title="Delete Rank" text="Staff using this rank will fall back to their job grade rank." confirm="Delete" danger onConfirm={deleteRank} onClose={() => (removing = false)} />
