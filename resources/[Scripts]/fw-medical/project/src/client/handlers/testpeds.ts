// /medtest: local injured peds (only visible to you) to try inspection, treatment and damage.
import {
    InjuryConfig as C, InjuryRecord, NewRecord, Parts, DamageTypes, BoneToPart, TreatKind,
    TreatmentFor, TreatBlocked, ApplyDamage, ApplyTreatment, Rand,
} from "../../shared/injuries";
import { _L } from "../../shared/locale";
import { exp } from "../../shared/utils";
import { FW } from "../client";
import { LoadDict } from "../state";
import { Patient } from "./inspect";
import { Classify, RandomLimb } from "./wounds";

interface TestPed { record: InjuryRecord; health: number; weapon: number; pending?: { key: string; kind: TreatKind; at: number }; }

const Peds = new Map<number, TestPed>();
const IncapAnim: [string, string] = ['combat@damage@writhe', 'writhe_loop'];
const DeadAnim: [string, string] = ['dead', 'dead_d'];
const FullHealth = 200;

const IsMedic = () => {
    const { job } = FW.Functions.GetPlayerData();
    return C.MedicalJobs.includes(job.name) && job.onduty;
};

const Pose = async (Ped: number, R: InjuryRecord) => {
    ClearPedTasksImmediately(Ped);
    if (R.state == 'alive') return TaskStandStill(Ped, -1);
    const [D, N] = R.state == 'dead' ? DeadAnim : IncapAnim;
    await LoadDict(D);
    TaskPlayAnim(Ped, D, N, 8.0, -8.0, -1, 1, 0, false, false, false);
};

const RandomRecord = (Index: number) => {
    const R = NewRecord();
    const Types = DamageTypes.filter(T => T != 'other');
    for (let i = Rand(1, 4); i > 0; i--) ApplyDamage(R, Parts[Rand(0, Parts.length - 1)], Types[Rand(0, Types.length - 1)], Rand(10, 60));
    R.state = (['alive', 'incapacitated', 'dead'] as const)[Index % 3];
    return R;
};

const Clear = () => {
    for (const Ped of Peds.keys()) if (DoesEntityExist(Ped)) DeleteEntity(Ped);
    Peds.clear();
};

const Spawn = async (Count: number) => {
    Clear();
    const Me = PlayerPedId();

    for (let i = 0; i < Count; i++) {
        const Model = GetHashKey(C.TestPeds.Models[i % C.TestPeds.Models.length]);
        RequestModel(Model);
        for (let t = 0; !HasModelLoaded(Model) && t < 100; t++) await new Promise(R => setTimeout(R, 50));
        if (!HasModelLoaded(Model)) continue;

        const [x, y, z] = GetOffsetFromEntityInWorldCoords(Me, (i - (Count - 1) / 2) * 1.6, 3.0, 0.0);
        const [Found, Ground] = GetGroundZFor_3dCoord(x, y, z + 1.0, false);
        const Ped = CreatePed(4, Model, x, y, Found ? Ground : z - 1.0, GetEntityHeading(Me) + 180.0, false, true);
        SetModelAsNoLongerNeeded(Model);

        SetEntityAsMissionEntity(Ped, true, true);
        SetBlockingOfNonTemporaryEvents(Ped, true);
        SetPedFleeAttributes(Ped, 0, false);
        SetPedKeepTask(Ped, true);
        SetPedDiesWhenInjured(Ped, false);
        SetEntityMaxHealth(Ped, FullHealth);
        SetEntityHealth(Ped, FullHealth);

        const Record = RandomRecord(i);
        Peds.set(Ped, { record: Record, health: FullHealth, weapon: 0 });
        Pose(Ped, Record);
    }

    FW.Functions.Notify(_L('testpeds_spawned', Peds.size), 'success');
};

// Remember which weapon last hit each test ped.
on('gameEventTriggered', (Name: string, Args: number[]) => {
    if (Name != 'CEventNetworkEntityDamage') return;
    const T = Peds.get(Args[0]);
    if (T) T.weapon = Args[6];
});

// Turn health loss into injuries and down states, with the same rules as players.
setInterval(() => {
    for (const [Ped, T] of Peds) {
        if (!DoesEntityExist(Ped)) { Peds.delete(Ped); continue; }

        const Died = IsPedDeadOrDying(Ped, true);
        const Health = Died ? 0 : GetEntityHealth(Ped);
        const Lost = T.health - Health;
        T.health = Health;
        if (Lost < C.MinDamage) continue;

        const Type = Classify(T.weapon || GetSelectedPedWeapon(PlayerPedId())) ?? 'other';
        const [Hit, Bone] = GetPedLastDamageBone(Ped);
        ClearPedLastDamageBone(Ped);
        const Part = (Hit && BoneToPart[Bone]) || RandomLimb(Type);
        ApplyDamage(T.record, Part, Type, Lost);

        const R = T.record, Before = R.state;
        if (Died || Health <= 110) {
            const Headshot = C.HeadshotInstantDeath && Part == 'HEAD' && Type == 'bullet';
            R.state = R.state == 'alive' && !Headshot ? 'incapacitated' : 'dead';
        } else if (R.state == 'incapacitated' && Lost >= C.IncapDamageToDie) {
            R.state = 'dead';
        }

        if (Died) ResurrectPed(Ped);
        if (Died || R.state != Before) {
            SetEntityHealth(Ped, FullHealth);
            T.health = FullHealth;
            Pose(Ped, R);
        }
    }
}, 250);

const HasItem = (Kind: TreatKind, Medic: boolean) => {
    if (!C.TestPeds.RequireItems) return null;
    const Items = C.Treatments[Kind].items.filter(I => Medic || !I.emsOnly);
    if (Items.some(I => exp['fw-inventory'].HasEnoughOfItem(I.name, 1))) return null;
    return { error: 'need_item', arg: _L(`item_${Items[0].name}`) };
};

const TestPatient = (Ped: number): Patient | null => {
    const T = Peds.get(Ped);
    if (!T) return null;

    return {
        ped: Ped,
        fetch: async () => T.record,
        begin: async (Key) => {
            const Kind = TreatmentFor(T.record, Key);
            if (!Kind) return { error: 'no_wounds', duration: 0, label: '', anim: ['', ''] };
            const Medic = IsMedic();
            const Blocked = TreatBlocked(Kind, Medic, false);
            const Missing = HasItem(Kind, Medic);
            if (Blocked || Missing) return { error: Blocked ?? Missing!.error, arg: Missing?.arg, duration: 0, label: '', anim: ['', ''] };

            const Tr = C.Treatments[Kind];
            T.pending = { key: Key, kind: Kind, at: GetGameTimer() };
            return { ok: true, duration: Tr.duration, label: _L(Tr.label), anim: Tr.anim };
        },
        finish: async () => {
            const P = T.pending;
            T.pending = undefined;
            if (!P || TreatmentFor(T.record, P.key) != P.kind) return T.record;

            if (P.kind == 'revive') {
                T.record.state = 'alive';
                Pose(Ped, T.record);
            } else {
                ApplyTreatment(T.record, P.key, P.kind, IsMedic());
            }
            FW.Functions.Notify(_L('treated_done'), 'success');
            return T.record;
        },
    };
};

export const ClosestTestPatient = (Range: number) => {
    const [x, y, z] = GetEntityCoords(PlayerPedId(), false);
    for (const Ped of Peds.keys()) {
        const [px, py, pz] = GetEntityCoords(Ped, false);
        if (Math.hypot(x - px, y - py, z - pz) <= Range) return TestPatient(Ped);
    }
    return null;
};

onNet('fw-medical:Client:SpawnTestPeds', (Count: number) => Spawn(Count));
onNet('fw-medical:Client:ClearTestPeds', () => { Clear(); FW.Functions.Notify(_L('testpeds_cleared'), 'success'); });
on('onResourceStop', (Name: string) => { if (Name == GetCurrentResourceName()) Clear(); });
