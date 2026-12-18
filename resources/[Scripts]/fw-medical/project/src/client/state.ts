import { DownState, InjuryRecord, NewRecord, PartId, DamageType } from "../shared/injuries";

export const State = {
    injuries: NewRecord() as InjuryRecord,
    down: 'alive' as DownState,
    painMaskedUntil: 0,
    lastHit: { part: 'BODY' as PartId, type: 'other' as DamageType, at: 0 },
    lastAttacker: 0,
};

export const Nui = (action: string, data?: unknown) => SendNuiMessage(JSON.stringify({ action, data }));

export const LoadDict = async (Dict: string) => {
    RequestAnimDict(Dict);
    while (!HasAnimDictLoaded(Dict)) await new Promise(R => setTimeout(R, 50));
};
