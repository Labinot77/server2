<script>
  import { FolderInput, Trash2, Plus } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import FilterBar from '../components/FilterBar.svelte';
  import Modal from '../components/Modal.svelte';
  import Select from '../components/Select.svelte';
  import RecordPicker from '../components/RecordPicker.svelte';
  import Confirm from '../components/Confirm.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, go, can } from '../lib/store';
  import { stamp, debounce } from '../lib/util';
  const tones = { casing: 'amber', blood: 'red', projectile: 'white', item: 'dept' };
  const kinds = [{ value: 'casing', label: 'Casing' }, { value: 'projectile', label: 'Projectile' }, { value: 'blood', label: 'Blood' }, { value: 'fingerprint', label: 'Fingerprint' }, { value: 'item', label: 'Item' }];
  let text = '', moving = null, removing = null, logging = null;
  const list = query('evidence:list');
  const load = debounce(q => list.set({ query: q }), 300);
  $: load(text);
  $: rows = $list.data?.list || [];
  $: manage = can('evidence.manage');
  const move = async r => { await act('evidence:move', { id: moving.id, case: r.id }, `Evidence #${moving.id} moved to incident #${r.id}.`); moving = null; };
  const remove = async () => { await act('evidence:delete', { id: removing }, 'Evidence deleted.'); removing = null; };
  const log = async () => { if ((await act('evidence:save', logging, 'Evidence logged.'))?.ok !== false) logging = null; };
</script>

<Page title="Evidence" right="{rows.length} Items">
  <svelte:fragment slot="actions">
    {#if manage}<button class="mdt-btn primary" on:click={() => (logging = { kind: 'casing', label: '', location: '', serial: '', dna: '', weapon: '' })}><Plus size={16} /> Log Evidence</button>{/if}
  </svelte:fragment>
  <FilterBar autofocus bind:value={text} placeholder="Search by evidence #, case #, serial or DNA" />
  <div class="mdt-scroll">
    {#if ($list.fetching || $list.loading) && !rows.length}<Skel height={64} />{/if}
    {#if !$list.fetching && !$list.loading && !rows.length}<Empty>No evidence logged.</Empty>{/if}
    {#if rows.length}
      <table class="mdt-table">
        <thead><tr><th style="width:90px">#</th><th>Evidence</th><th>Details</th><th style="width:180px">Collected</th><th style="width:150px">Case</th>{#if manage}<th style="width:96px" />{/if}</tr></thead>
        <tbody>
          {#each rows as e (e.id)}
            <tr>
              <td style="border-left-color:{e.kind === 'blood' ? '#ff4d6d' : '#f3b23c'}"><b class="mdt-h" style="font-size:18px">{e.id}</b></td>
              <td><Tag tone={tones[e.kind] || 'white'}>{e.kind}</Tag><div style="margin-top:4px;font-weight:600">{e.label}</div><div style="font-size:12px;color:#9aa5b5">{e.location || 'Unknown location'}</div></td>
              <td style="font-size:12.5px">
                {#if !e.inspected}<span style="color:#f3b23c">Awaiting inspection</span>{/if}
                {#if e.inspected && e.data?.weapon}<div>Weapon: {e.data.weapon}</div>{/if}
                {#if e.inspected && e.data?.serial}<div>Serial: {e.data.serial}</div>{/if}
                {#if e.inspected && e.data?.dna}<div style="font-family:monospace">DNA: {e.data.dna}</div>{/if}
              </td>
              <td style="font-size:12.5px">{e.collected_by || 'Unknown'}<div style="color:#9aa5b5">{stamp(e.time)}</div></td>
              <td>{#if e.case}<button on:click={() => go('record', { kind: 'incident', id: e.case })}><Tag tone="dept">Incident #{e.case}</Tag></button>{:else}<span style="font-size:12.5px;color:#8c97a8">Unassigned</span>{/if}</td>
              {#if manage}
                <td><div style="display:flex;gap:6px">
                  <button class="mdt-icon-btn" style="width:32px;height:32px" title="Move to Case" on:click={() => (moving = e)}><FolderInput size={15} /></button>
                  <button class="mdt-icon-btn" style="width:32px;height:32px" on:click={() => (removing = e.id)} data-sound="cancel"><Trash2 size={15} /></button>
                </div></td>
              {/if}
            </tr>
          {/each}
        </tbody>
      </table>
    {/if}
  </div>
</Page>

<RecordPicker open={!!moving} title="Move to Case" kind="incident" onClose={() => (moving = null)} onPick={move} />
<Confirm open={!!removing} title="Delete Evidence" text="This removes the evidence log entry." confirm="Delete" danger onConfirm={remove} onClose={() => (removing = null)} />
<Modal open={!!logging} title="Log Evidence" onClose={() => (logging = null)}>
  {#if logging}
    <div class="mdt-grid2">
      <div><label class="mdt-label">Type</label><Select bind:value={logging.kind} options={kinds} width="100%" /></div>
      <div><label class="mdt-label">Label</label><input class="mdt-input" value={logging.label} on:input={e => (logging.label = e.target.value.slice(0, 120))} placeholder="e.g. Pistol casing" /></div>
    </div>
    <label class="mdt-label" style="margin-top:12px">Location</label>
    <input class="mdt-input" value={logging.location} on:input={e => (logging.location = e.target.value.slice(0, 120))} />
    <div class="mdt-grid2" style="margin-top:12px">
      <div><label class="mdt-label">Serial</label><input class="mdt-input" value={logging.serial} on:input={e => (logging.serial = e.target.value.slice(0, 64))} /></div>
      <div><label class="mdt-label">DNA / Fingerprint</label><input class="mdt-input" value={logging.dna} on:input={e => (logging.dna = e.target.value.slice(0, 64))} /></div>
    </div>
    <label class="mdt-label" style="margin-top:12px">Weapon</label>
    <input class="mdt-input" value={logging.weapon} on:input={e => (logging.weapon = e.target.value.slice(0, 64))} />
  {/if}
  <svelte:fragment slot="actions">
    <button class="mdt-btn dark" on:click={() => (logging = null)} data-sound="cancel">Cancel</button>
    <button class="mdt-btn primary" on:click={log} disabled={!logging?.label?.trim()}>Save</button>
  </svelte:fragment>
</Modal>
