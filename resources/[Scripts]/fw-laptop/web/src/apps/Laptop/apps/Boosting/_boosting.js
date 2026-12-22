import { derived, readable, writable } from "svelte/store";

// Class -> colour (r, g, b), from common to rare.
export const ClassColors = {
    D: "160, 184, 184",
    C: "88, 224, 140",
    B: "77, 171, 255",
    A: "176, 126, 255",
    "A+": "255, 104, 204",
    S: "255, 172, 64",
    "S+": "255, 88, 76",
};
export const Tabs = ["Home", "Market", "Unlocks", "Contract history", "Market history", "Levels"];

export const Classes = Object.keys(ClassColors);

// Sets --class (colour) and --rank (0 = most common) for a class.
export const ClassStyle = Class => `--class: ${ClassColors[Class] || "86, 230, 196"}; --rank: ${Math.max(0, Classes.indexOf(Class))};`;

export const ReducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

// Server time in ms, ticks every second.
const Offset = writable(0);
const Tick = readable(Date.now(), Set => {
    Set(Date.now());
    const Timer = setInterval(() => Set(Date.now()), 1000);
    return () => clearInterval(Timer);
});
export const Now = derived([Tick, Offset], ([Time, Offset]) => Time + Offset);
export const SyncClock = ServerNow => Offset.set(ServerNow - Date.now());

export const Gne = Value => `${(Value || 0).toLocaleString("en-US")} GNE`;
export const SignedGne = Value => Value ? `${Value > 0 ? "+" : "-"}${Gne(Math.abs(Value))}` : "-";
export const Payout = ([Min, Max]) => Min == Max ? Gne(Max) : `${Min} to ${Gne(Max)}`;

export const Count = Value => Value || "None";
export const Cost = Value => Value ? Gne(Value) : "Free";

// ms -> 03:59:52
export const Countdown = Ms => {
    const Seconds = Math.max(0, Math.floor(Ms / 1000));
    return [Seconds / 3600, Seconds / 60 % 60, Seconds % 60].map(Part => String(Math.floor(Part)).padStart(2, "0")).join(":");
};

// ms -> 5 h 12 min
export const TimeLeft = Ms => {
    const Minutes = Math.floor(Ms / 60000);
    if (Ms <= 0) return "Expired";
    if (Minutes < 1) return "Under a minute";
    if (Minutes < 60) return `${Minutes} min`;
    if (Minutes < 1440) return `${Math.floor(Minutes / 60)} h ${Minutes % 60} min`;
    return `${Math.floor(Minutes / 1440)} d ${Math.floor(Minutes / 60) % 24} h`;
};
