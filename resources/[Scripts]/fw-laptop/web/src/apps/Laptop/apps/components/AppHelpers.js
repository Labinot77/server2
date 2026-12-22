// Shared by the Property and Racing apps.
import { SendEvent } from "../../../../utils/Utils";

// NUI call that always settles: false when it fails or stays unanswered (some server callbacks never reply).
export const Call = (Event, Data = {}) => new Promise(Res => {
    const Timeout = setTimeout(() => Res(false), 15000);
    SendEvent(Event, Data, (Ok, Result) => {
        clearTimeout(Timeout);
        Res(Ok ? Result : false);
    });
});

// Lua can send an empty list as {}, a missing reply is "Ok".
export const ToList = Value => typeof Value == "object" ? Object.values(Value || {}) : [];

export const Money = Value => `${Value < 0 ? "-" : ""}$${Math.round(Math.abs(Value || 0)).toLocaleString("en-US")}`;

export const Matches = (Text, Query) => `${Text}`.toLowerCase().includes(Query.trim().toLowerCase());
