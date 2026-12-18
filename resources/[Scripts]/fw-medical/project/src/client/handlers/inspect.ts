import { InjuryConfig as C, InjuryRecord, Parts, PartAnchor } from "../../shared/injuries";
import { _L } from "../../shared/locale";
import { FW } from "../client";
import { State, Nui } from "../state";

interface Wound { key: string; bone: number; z: number; title: string; sub: string; color: string; }
export interface TreatStart { ok?: boolean; error?: string; arg?: string; duration: number; label: string; anim: [string, string]; }

// Where the injuries come from and how a treatment is carried out.
export interface Patient {
    ped: number;
    self?: boolean;
    fetch: () => Promise<InjuryRecord | null>;
    begin: (Key: string) => Promise<TreatStart | null>;
    finish: () => Promise<InjuryRecord | null>;
}

const Colors = ['#22b8cf', '#fab005', '#fd7e14', '#e03131', '#e03131'];
const Magenta = '#d6336c';

let Active = false, Busy = false, Tick = 0, Selected = 0;
let Current: Patient | null = null, List: Wound[] = [];

const Build = (R: InjuryRecord): Wound[] => {
    const W: Wound[] = [];
    if (R.state != 'alive') W.push({ key: 'revive', bone: PartAnchor.HEAD, z: 0.3, title: `${_L('part_VITALS')} – ${_L(`vitals_${R.state}`)}`, sub: _L('vitals_sub'), color: Magenta });
    if (R.bleed > 0) W.push({ key: 'bleeding', bone: 11816, z: 0, title: `${_L('part_BLEEDING')} – ${_L(`bleed_${R.bleed}`)}`, sub: _L(`severity_${Math.min(R.bleed, 3)}`), color: Colors[Math.min(R.bleed, 3)] });

    for (const P of Parts) {
        const S = R.parts[P];
        if (S.level == 0 && !S.fracture) continue;
        W.push({
            key: P, bone: PartAnchor[P], z: 0,
            title: `${_L(`part_${P}`)} – ${_L(`level_${S.level}`)}`,
            sub: S.fracture ? _L('fracture') : _L(`severity_${S.level}`),
            color: S.fracture && S.level < 3 ? '#fd7e14' : Colors[S.level],
        });
    }

    if (!W.length) W.push({ key: 'none', bone: PartAnchor.BODY, z: 0, title: `${_L('part_BODY')} – ${_L('level_0')}`, sub: _L('severity_0'), color: Colors[0] });
    return W;
};

const SetRecord = (R: InjuryRecord) => {
    List = Build(R);
    Selected = Math.min(Selected, List.length - 1);
};

const Close = () => {
    if (!Active) return;
    Active = false;
    Current = null;
    if (Tick) clearTick(Tick);
    Tick = 0;
    Nui('labels', []);
    Nui('keybinds', { visible: false });
};

const Treat = async (P: Patient, W: Wound) => {
    if (W.key == 'none') return FW.Functions.Notify(_L('no_wounds'), 'error');
    Busy = true;

    const Start = await P.begin(W.key);
    if (!Start?.ok) {
        FW.Functions.Notify(_L(Start?.error ?? 'no_wounds', Start?.arg ?? ''), 'error');
        Busy = false;
        return;
    }

    const Finished = await FW.Functions.CompactProgressbar(Start.duration, Start.label, false, true, {
        disableMovement: true, disableCarMovement: true, disableMouse: false, disableCombat: true,
    }, { animDict: Start.anim[0], anim: Start.anim[1], flags: P.self ? 49 : 1 }, {}, {}, false);
    StopAnimTask(PlayerPedId(), Start.anim[0], Start.anim[1], 1.0);

    if (Finished) {
        const Updated = await P.finish();
        if (Updated && Active && Current == P) SetRecord(Updated);
    }
    Busy = false;
};

const Frame = () => {
    const P = Current;
    if (!P) return Close();

    const [px, py, pz] = GetEntityCoords(PlayerPedId(), false), [tx, ty, tz] = GetEntityCoords(P.ped, false);
    const TooFar = !P.self && Math.hypot(px - tx, py - ty, pz - tz) > C.InspectRange + 1.0;
    if (!DoesEntityExist(P.ped) || State.down != 'alive' || TooFar) return Close();

    for (const Ctrl of [24, 25, 14, 15, 16, 17, 37, 68, 70, 91, 92, 140, 141, 142, 257, 263]) DisableControlAction(0, Ctrl, true);

    if (IsDisabledControlJustPressed(0, 25)) return Close(); // RMB
    if (!Busy) {
        if (IsDisabledControlJustPressed(0, 14) || IsDisabledControlJustPressed(0, 16)) Selected = (Selected + 1) % List.length;
        if (IsDisabledControlJustPressed(0, 15) || IsDisabledControlJustPressed(0, 17)) Selected = (Selected - 1 + List.length) % List.length;
        if (IsDisabledControlJustPressed(0, 24)) Treat(P, List[Selected]);
    }

    Nui('labels', List.map((W, i) => {
        const [x, y, z] = GetPedBoneCoords(P.ped, W.bone, 0.0, 0.0, 0.0);
        const [OnScreen, sx, sy] = GetScreenCoordFromWorldCoord(x, y, z + W.z);
        return { id: W.key, x: sx, y: sy, visible: OnScreen, title: W.title, sub: W.sub, color: W.color, selected: i == Selected };
    }));
};

export const Inspect = async (P: Patient) => {
    if (Active || State.down != 'alive') return;

    const R = await P.fetch();
    if (!R) return FW.Functions.Notify(_L('no_player'), 'error');

    Current = P;
    Selected = 0;
    SetRecord(R);
    Active = true;

    Nui('keybinds', { visible: true, heal: _L('key_heal'), next: _L('key_next'), close: _L('key_close') });
    Tick = setTick(Frame);
};

// Another player, or yourself: the server holds the record and validates everything.
export const ServerPatient = (ServerId: number, Ped: number, Self = false): Patient => ({
    ped: Ped,
    self: Self,
    fetch: () => FW.SendCallback('fw-medical:Server:GetInjuries', ServerId),
    begin: (Key) => FW.SendCallback('fw-medical:Server:BeginTreat', ServerId, Key),
    finish: () => FW.SendCallback('fw-medical:Server:FinishTreat'),
});

export const InspectPlayer = (Ped: number) => {
    if (!IsPedAPlayer(Ped) || Ped == PlayerPedId()) return;
    Inspect(ServerPatient(GetPlayerServerId(NetworkGetPlayerIndexFromPed(Ped)), Ped));
};

export const InspectSelf = () => Inspect(ServerPatient(GetPlayerServerId(PlayerId()), PlayerPedId(), true));

on('onResourceStop', (Name: string) => { if (Name == GetCurrentResourceName()) Close(); });
