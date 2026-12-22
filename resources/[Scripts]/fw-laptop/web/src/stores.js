import { writable } from "svelte/store";

// Misc
export const ImageHoverData = writable({Show: false, Source: '', Top: 0, Left: 0})
export const DropdownData = writable({Show: false});

// Global
export const PlayerData = writable({});
export const Grants = writable({});
export const RacingUsb = writable(false); // { Alias, Foreign } of the USB in the laptop
export const OpenPanel = writable(false);
export const FocusedApp = writable({});
export const CurrentApps = writable([]);
export const MinimizedApps = writable([]); // ids of open apps whose window is hidden
export const RacingGov = writable(false); // on-duty police with a PD racing USB: the Racing app runs time trials
export const LaptopPreferences = writable({ background: '' })