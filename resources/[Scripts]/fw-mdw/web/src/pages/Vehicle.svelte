<script>
  import { Car, Save } from 'lucide-svelte';
  import Page from '../components/Page.svelte';
  import Acc from '../components/Acc.svelte';
  import Editor from '../components/Editor.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import Empty from '../components/Empty.svelte';
  import { query, act, go, can } from '../lib/store';
  import { day } from '../lib/util';
  import { vehicleFlags } from '../lib/records';
  export let plate;
  const get = query('vehicles:get');
  get.set({ plate });
  let form = null, dirty = false, loadedFor = null;
  $: v = $get.data?.vehicle;
  $: if (v && loadedFor !== v) { loadedFor = v; form = { notes: v.notes || '', image: v.image || '', flags: { ...(v.flags || {}) } }; dirty = false; }
  $: manage = can('vehicles.edit');
  const edit = patch => { form = { ...form, ...patch }; dirty = true; };
  const save = async () => { if ((await act('vehicles:save', { plate: v.plate, ...form }, 'Vehicle updated.'))?.ok !== false) dirty = false; };
</script>

{#if $get.loading || (v && !form)}
  <Page title="Vehicle"><div class="mdt-scroll"><Skel height={200} count={2} /></div></Page>
{:else if !v}
  <Page title="Vehicle"><Empty>{$get.data?.error || 'That vehicle is not registered.'}</Empty></Page>
{:else}
  <Page title={v.model || 'Vehicle'} right="Plate {v.plate}" bodyStyle="background:transparent">
    <svelte:fragment slot="actions">{#if manage}<button class="mdt-btn primary" on:click={save} disabled={!dirty}><Save size={16} /> Save</button>{/if}</svelte:fragment>
    <div style="display:grid;grid-template-columns:340px 1fr 380px;gap:12px;flex:1;min-height:0">
      <div class="mdt-panel" style="padding:12px;gap:12px">
        <div class="mdt-photo" style="aspect-ratio:16 / 11">
          {#if form.image}<img src={form.image} alt="" />{:else}<span class="initials"><Car size={60} /></span>{/if}
          <div class="meta"><b>{v.model || 'Unknown'}</b></div>
          <div class="idbar mdt-h">{v.plate}</div>
        </div>
        {#if manage}<input class="mdt-input" value={form.image} on:input={e => edit({ image: e.target.value })} placeholder="Image URL" />{/if}
        <div>
          <div class="mdt-label">Registered Owner</div>
          {#if v.owner}<button class="mdt-action" on:click={() => go('citizen', { cid: v.owner.cid })}>{v.owner.name} <span style="color:#9aa5b5;font-size:12px">#{v.owner.cid}</span></button>
          {:else}<div style="color:#8c97a8;font-size:13px">Unknown</div>{/if}
        </div>
        <div>
          <div class="mdt-label">Flags</div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:6px">
            {#each vehicleFlags as f (f.id)}
              {@const on = form.flags[f.id] === true}
              <button class="mdt-btn" disabled={!manage} style="background:{on ? '#4a2230' : '#222a39'};color:{on ? '#ff8aa0' : '#c4ccd8'}" on:click={() => edit({ flags: { ...form.flags, [f.id]: !on } })} data-sound={on ? 'toggleOff' : 'toggleOn'}>{f.label}</button>
            {/each}
          </div>
        </div>
      </div>
      <div class="mdt-panel" style="padding:12px;min-height:0">
        <div class="mdt-section-head mdt-h" style="margin-bottom:10px">Vehicle Notes</div>
        <Editor value={form.notes} readOnly={!manage} on:change={e => edit({ notes: e.detail })} placeholder="Notes about this vehicle" style="flex:1" />
      </div>
      <div class="mdt-scroll" style="padding:0">
        <Acc title="BOLOs" count={(v.bolos || []).length} open>
          {#if !(v.bolos || []).length}<div style="color:#8c97a8">No BOLOs.</div>{/if}
          {#each v.bolos || [] as b (b.id)}<button class="mdt-action" on:click={() => go('bolos')}><Tag tone={b.active ? 'red' : 'white'}>{b.active ? 'Active' : 'Cleared'}</Tag><span>{b.title}</span></button>{/each}
        </Acc>
        <Acc title="Linked Records" count={(v.incidents || []).length} open>
          {#if !(v.incidents || []).length}<div style="color:#8c97a8">No records mention this plate.</div>{/if}
          {#each v.incidents || [] as r (r.id)}<button class="mdt-action" on:click={() => go('record', { kind: r.kind, id: r.id })}><span style="flex:1">#{r.id} {r.title}</span><span style="font-size:12px;color:#9aa5b5">{day(r.time)}</span></button>{/each}
        </Acc>
      </div>
    </div>
  </Page>
{/if}
