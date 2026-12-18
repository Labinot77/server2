<script>
  import Dashboard from './pages/Dashboard.svelte';
  import Announcements from './pages/Announcements.svelte';
  import Citizens from './pages/Citizens.svelte';
  import Citizen from './pages/Citizen.svelte';
  import Staff from './pages/Staff.svelte';
  import StaffMember from './pages/StaffMember.svelte';
  import Settings from './pages/Settings.svelte';
  import RecordList from './pages/RecordList.svelte';
  import Record from './pages/Record.svelte';
  import Warrants from './pages/Warrants.svelte';
  import Bolos from './pages/Bolos.svelte';
  import Calendar from './pages/Calendar.svelte';
  import PenalCode from './pages/PenalCode.svelte';
  import Vehicles from './pages/Vehicles.svelte';
  import Vehicle from './pages/Vehicle.svelte';
  import Shared from './pages/Shared.svelte';
  import Evidence from './pages/Evidence.svelte';
  import Gallery from './pages/Gallery.svelte';
  import Boards from './pages/Boards.svelte';
  import Board from './pages/Board.svelte';
  export let tab;
  const lists = { incidents: 'incident', reports: 'report', medical: 'medical', documents: 'document', legislation: 'legislation', docket: 'docket', training: 'training' };
  const pages = { announcements: Announcements, citizens: Citizens, citizen: Citizen, staff: Staff, staffMember: StaffMember, settings: Settings, record: Record, warrants: Warrants, bolos: Bolos, calendar: Calendar, penalcode: PenalCode, vehicles: Vehicles, vehicle: Vehicle, shared: Shared, evidence: Evidence, gallery: Gallery, boards: Boards, board: Board };
  $: ({ page, params } = tab);
</script>

{#if lists[page]}
  <RecordList kind={lists[page]} />
{:else if page === 'settings'}
  <Settings initial={params.tab} />
{:else}
  <svelte:component this={pages[page] || Dashboard} {...params} />
{/if}
