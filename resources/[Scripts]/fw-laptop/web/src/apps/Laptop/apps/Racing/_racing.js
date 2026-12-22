import { writable } from "svelte/store";
import { Notify } from "../../../../utils/Utils";
import { Call } from "../components/AppHelpers";

export const OpenChat = writable(false); // { RaceId, Texts } of the chat on screen, texts are newest first

export const Classes = ["Open", "S", "A", "B", "C", "D", "E", "M"];
export const Phasings = [["None", "Off"], ["30", "30 s"], ["60", "60 s"], ["90", "90 s"], ["Full", "Full race"]];

export const Km = Item => `${Number(Item.Distance || 0).toFixed(2)} km`;
export const FormatLabel = Race => Race.Type != "Laps" ? "Sprint" : `${Race.Laps} ${Race.Laps == 1 ? "lap" : "laps"}`;

// ms -> mm:ss.SSS. Without a finished lap the best time is missing or a huge placeholder.
export const FormatTime = Ms => {
    if (!Ms || Ms > 86400000) return "-";
    const Pad = (Value, Length = 2) => String(Math.floor(Value)).padStart(Length, "0");
    return `${Pad(Ms / 60000)}:${Pad(Ms % 60000 / 1000)}.${Pad(Ms % 1000, 3)}`;
};

export const SetGPS = async TrackId => {
    const Ok = await Call("Racing/SetGPS", { TrackId });
    if (!Ok) Notify("Racing", "Couldn't set the GPS.");
    return !!Ok;
};

export const Preview = async TrackId => {
    const Ok = await Call("Racing/Preview", { TrackId });
    if (!Ok) Notify("Racing", "Couldn't show the track.");
    return !!Ok;
};
