<script>
  import { ChevronLeft, ChevronDown, ChevronUp } from 'lucide-svelte';
  import * as fa from '@fortawesome/free-solid-svg-icons';
  import Fa from './components/Fa.svelte';
  import { session, tabs, active, go, can, collapsed } from './lib/store';

  const nav = [
    { page: 'dashboard', label: 'Dashboard', icon: fa.faGrip },
    { page: 'announcements', label: 'Announcements', icon: fa.faBullhorn },
    { page: 'citizens', label: 'Citizens', icon: fa.faAddressCard, perm: 'citizens.view' },
    { page: 'incidents', label: 'Incidents', icon: fa.faTriangleExclamation, category: ['Law Enforcement', 'Judicial'] },
    { page: 'reports', label: 'Reports', icon: fa.faFlag, category: ['Law Enforcement', 'Judicial'] },
    { page: 'medical', label: 'Medical', icon: fa.faNotesMedical, category: ['Medical'] },
    { page: 'warrants', label: 'Warrants', icon: fa.faLocationDot, category: ['Law Enforcement', 'Judicial'] },
    { page: 'bolos', label: 'BOLOs', icon: fa.faBinoculars, category: ['Law Enforcement'] },
    { page: 'calendar', label: 'Calendar', icon: fa.faCalendarDays },
    { page: 'staff', label: 'Staff', icon: fa.faUserGear, perm: 'staff.view' },
    { group: 'doj', label: 'DOJ', icon: fa.faBuildingColumns, items: [
      { page: 'docket', label: 'Docket', icon: fa.faGavel },
      { page: 'legislation', label: 'Legislation', icon: fa.faBook },
      { page: 'penalcode', label: 'Penal Code', icon: fa.faScaleBalanced },
    ] },
    { group: 'records', label: 'Records', icon: fa.faBoxArchive, items: [
      { page: 'documents', label: 'Documents', icon: fa.faFileLines },
      { page: 'vehicles', label: 'Vehicles', icon: fa.faCar, category: ['Law Enforcement', 'Judicial'] },
      { page: 'training', label: 'Training Reports', icon: fa.faGraduationCap },
      { page: 'shared', label: 'Shared Reports', icon: fa.faShareNodes },
      { page: 'evidence', label: 'Evidence', icon: fa.faFingerprint, category: ['Law Enforcement', 'Judicial'] },
      { page: 'gallery', label: 'Gallery', icon: fa.faImages },
      { page: 'boards', label: 'Connection Boards', icon: fa.faDiagramProject, category: ['Law Enforcement', 'Judicial'] },
    ] },
  ];
  const parents = { citizen: 'citizens', staffMember: 'staff', vehicle: 'vehicles', board: 'boards' };
  const recordPages = { incident: 'incidents', report: 'reports', medical: 'medical', document: 'documents', legislation: 'legislation', docket: 'docket', training: 'training' };

  let search = '';
  let groups = { doj: false, records: false };
  $: me = $session?.me;
  $: category = ($session?.departments || []).find(d => d.label === me?.department)?.category || 'Law Enforcement';
  $: tab = $tabs.find(t => t.id === $active);
  $: current = tab?.page === 'record' ? recordPages[tab.params.kind] : parents[tab?.page] || tab?.page;
  $: visible = item => !(item.perm && !can(item.perm)) && !(item.category && !me?.admin && !item.category.includes(category)) && !(search && !item.label.toLowerCase().includes(search.toLowerCase()));
</script>

<aside class="mdt-side">
  <div class="mdt-brand">
    <span class="mdt-seal">LS</span>
    <span><b class="mdt-h">{$session?.title || 'Los Santos MDT'}</b><small>{$session?.subtitle || 'Public Service Management System'}</small></span>
    <button class="mdt-collapse" on:click={() => collapsed.set(true)} data-sound="tab"><ChevronLeft /></button>
  </div>
  <label class="mdt-search"><input bind:value={search} placeholder="Search..." /><Fa icon={fa.faMagnifyingGlass} /></label>
  <nav class="mdt-nav">
    {#each nav as item (item.page || item.group)}
      {#if !item.group}
        {#if visible(item)}
          <button class="mdt-nav-item" data-active={current === item.page ? 'true' : 'false'} on:click={() => go(item.page)} data-sound="nav"><Fa icon={item.icon} />{item.label}</button>
        {/if}
      {:else}
        {@const items = item.items.filter(visible)}
        {#if items.length}
          {@const expanded = groups[item.group] || !!search}
          <div class="mdt-nav-group">
            <button class="mdt-nav-item" data-active={!expanded && items.some(i => i.page === current) ? 'true' : 'false'} on:click={() => (groups[item.group] = !groups[item.group])} data-sound={expanded ? 'toggleOff' : 'toggleOn'}>
              <Fa icon={item.icon} />{item.label}
              {#if expanded}<ChevronUp class="chev" />{:else}<ChevronDown class="chev" />{/if}
            </button>
            {#if expanded}
              <div class="mdt-nav-children">
                {#each items as sub (sub.page)}
                  <button class="mdt-nav-item mdt-nav-sub" data-active={current === sub.page ? 'true' : 'false'} on:click={() => go(sub.page)} data-sound="nav"><Fa icon={sub.icon} />{sub.label}</button>
                {/each}
              </div>
            {/if}
          </div>
        {/if}
      {/if}
    {/each}
  </nav>
  <div class="mdt-side-foot">
    <button class="mdt-nav-item" data-active={current === 'settings' ? 'true' : 'false'} on:click={() => go('settings')} data-sound="nav"><Fa icon={fa.faGear} />Settings</button>
  </div>
</aside>
