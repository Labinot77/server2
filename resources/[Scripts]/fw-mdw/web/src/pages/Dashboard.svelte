<script>
  import { faLocationDot, faBullhorn, faBinoculars } from '@fortawesome/free-solid-svg-icons';
  import Page from '../components/Page.svelte';
  import Fa from '../components/Fa.svelte';
  import News from '../components/News.svelte';
  import Tag from '../components/Tag.svelte';
  import Skel from '../components/Skel.svelte';
  import { query, go } from '../lib/store';
  import { iso, pad, plain } from '../lib/util';
  const dash = query('dashboard', { interval: 30000 });
  dash.set({});
  $: d = $dash.data;
  $: updated = $dash.updatedAt ? new Date($dash.updatedAt) : null;
  $: warrants = d?.warrants || [];
  $: announcements = d?.announcements || [];
  $: bolos = d?.bolos || [];
  $: stats = [
    { icon: faLocationDot, value: d?.stats?.warrants ?? warrants.length, label: 'Warrants' },
    { icon: faBullhorn, value: d?.announcementCount ?? announcements.length, label: 'Announcements' },
    { icon: faBinoculars, value: d?.stats?.bolos ?? bolos.length, label: 'BOLO' },
  ];
</script>

<Page title="Dashboard" right={updated ? `Updated - ${pad(updated.getHours())}:${pad(updated.getMinutes())}` : null}>
  <div class="mdt-dash">
    <div class="mdt-dash-stats">
      {#each stats as s}
        <div class="mdt-stat"><i><Fa icon={s.icon} /></i><div><b class="mdt-h">{s.value ?? 0}</b><span>{s.label}</span></div></div>
      {/each}
    </div>
    <div class="mdt-dash-cols">
      <div class="mdt-dash-col">
        {#if $dash.loading}<Skel height={96} count={4} />{/if}
        {#if d && !warrants.length}<div class="mdt-dash-empty">No warrants available at the moment</div>{/if}
        {#if warrants.length}<div class="mdt-dash-head"><span class="mdt-h">Warrants</span></div>{/if}
        {#each warrants as w (w.id)}
          <News name={w.name} title={w.name} body={w.title} on:click={() => w.cid && go('citizen', { cid: w.cid })}>
            <Tag tone="red">Warrant</Tag>{#if w.expires}<Tag tone="white">Expires {iso(w.expires)}</Tag>{/if}
          </News>
        {/each}
      </div>
      <div class="mdt-dash-col">
        {#if $dash.loading}<Skel height={96} count={4} />{/if}
        {#if d && !announcements.length}<div class="mdt-dash-empty">No announcements available at the moment</div>{/if}
        {#if announcements.length}<div class="mdt-dash-head"><span class="mdt-h">Announcements</span></div>{/if}
        {#each announcements as a (a.id)}
          <News thumb={a.image} name={a.author} title={a.title} body={plain(a.body)} on:click={() => go('announcements')}>
            <Tag tone="white">{iso(a.time)}</Tag><Tag>ID: {a.id}</Tag>
          </News>
        {/each}
      </div>
      <div class="mdt-dash-col">
        {#if $dash.loading}<Skel height={96} count={4} />{/if}
        {#if d && !bolos.length}<div class="mdt-dash-empty">No BOLOs available at the moment</div>{/if}
        {#if bolos.length}<div class="mdt-dash-head"><span class="mdt-h">BOLOs</span></div>{/if}
        {#each bolos as b (b.id)}
          <News thumb={b.image} name={b.title} title={b.title} body={plain(b.body)} on:click={() => go('bolos')}>
            {#if b.plate}<Tag tone="amber">{b.plate}</Tag>{/if}<Tag tone="white">{iso(b.time)}</Tag><Tag>ID: {b.id}</Tag>
          </News>
        {/each}
      </div>
    </div>
  </div>
</Page>
