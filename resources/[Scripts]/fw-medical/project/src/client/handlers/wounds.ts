import { InjuryConfig as C, InjuryRecord, Parts, PartId, BoneToPart, DamageType, InjuredCount } from "../../shared/injuries";
import { Config } from "../../shared/config";
import { _L } from "../../shared/locale";
import { GetRandom, exp } from "../../shared/utils";
import { FW } from "../client";
import { State } from "../state";
import { OnOxy } from "./painkillers";

// ---------- Damage classification ----------

const U = (Hash: number) => Hash >>> 0;
const Hashes = (Names: string[]) => new Set(Names.map(N => U(GetHashKey(N))));

const NoInjury = Hashes(['WEAPON_STUNGUN', 'WEAPON_TASER', 'WEAPON_PAINTBALL', 'WEAPON_SHOE', 'WEAPON_BANANA', 'WEAPON_SNOWBALL', 'WEAPON_BZGAS', 'WEAPON_SMOKEGRENADE', 'WEAPON_DROWNING', 'WEAPON_DROWNING_IN_VEHICLE', 'WEAPON_EXHAUSTION', 'WEAPON_BLEEDING', 'WEAPON_RUBBERSLUG']);
const Blades = Hashes(['WEAPON_KNIFE', 'WEAPON_SWITCHBLADE', 'WEAPON_MACHETE', 'WEAPON_DAGGER', 'WEAPON_BOTTLE', 'WEAPON_HATCHET', 'WEAPON_BATTLEAXE', 'WEAPON_STONE_HATCHET', 'WEAPON_SHIV', 'WEAPON_KATANA', 'WEAPON_BATS', 'WEAPON_BARBED_WIRE', 'WEAPON_ANIMAL', 'WEAPON_COUGAR']);
const Explosions = Hashes(['WEAPON_EXPLOSION', 'WEAPON_GRENADE', 'WEAPON_STICKYBOMB', 'WEAPON_PROXMINE', 'WEAPON_PIPEBOMB', 'WEAPON_RPG', 'WEAPON_GRENADELAUNCHER', 'WEAPON_HOMINGLAUNCHER', 'WEAPON_COMPACTLAUNCHER', 'WEAPON_MOLOTOV', 'WEAPON_FIRE']);
const Vehicles = Hashes(['WEAPON_RAMMED_BY_CAR', 'WEAPON_RUN_OVER_BY_CAR', 'WEAPON_HELI_CRASH']);
const Fall = U(GetHashKey('WEAPON_FALL'));
const MeleeGroups = new Set([0xD49321D4, 0xA00FC1E4]);
const ExplosiveGroups = new Set([0xA27A4F9F, 0x5C4C5883]);
const BulletGroups = new Set([0x18D5FA97, 0xC6E9A5C5, 0x39D5C192, 0x451B04BC, 0x33431399, 0xB7BBD827]);

export const Classify = (Weapon: number): DamageType | null => {
    const W = U(Weapon);
    if (NoInjury.has(W)) return null;
    if (W == Fall) return 'fall';
    if (Vehicles.has(W)) return 'vehicle';
    if (Explosions.has(W)) return 'explosion';
    if (Blades.has(W)) return 'blade';

    const Group = U(GetWeapontypeGroup(Weapon));
    if (MeleeGroups.has(Group)) return 'melee';
    if (ExplosiveGroups.has(Group)) return 'explosion';
    if (BulletGroups.has(Group)) return 'bullet';
    return 'other';
};

export const RandomLimb = (Type: DamageType): PartId => {
    const Pool: PartId[] = Type == 'fall' ? ['LLEG', 'RLEG'] : ['BODY', 'LLEG', 'RLEG', 'LARM', 'RARM'];
    return Pool[GetRandom(0, Pool.length - 1)];
};

// ---------- Damage detection ----------

let LastWeapon = 0, LastWeaponAt = 0, LastHealth = 200;

on('DamageEvents:EntityDamaged', (Victim: number, Attacker: number, Weapon: number) => {
    if (Victim != PlayerPedId()) return;
    LastWeapon = Weapon;
    LastWeaponAt = GetGameTimer();
    State.lastAttacker = Attacker;
});

export const ReportDamage = (Part: PartId, Type: DamageType, Amount: number) => {
    State.lastHit = { part: Part, type: Type, at: GetGameTimer() };
    FW.TriggerServer('fw-medical:Server:ReportDamage', Part, Type, Amount);
};

setInterval(() => {
    const Ped = PlayerPedId();
    const Health = GetEntityHealth(Ped);
    const Lost = LastHealth - Health;
    LastHealth = Health;
    if (Lost < C.MinDamage || State.down == 'dead' || exp['fw-arcade'].IsInTDM()) return;

    const Recent = GetGameTimer() - LastWeaponAt < 1000;
    const Type = Recent ? Classify(LastWeapon) : (IsPedInAnyVehicle(Ped, false) ? 'vehicle' : null);
    if (!Type) return;

    const [Hit, Bone] = GetPedLastDamageBone(Ped);
    ClearPedLastDamageBone(Ped);
    const Part = (Hit && BoneToPart[Bone]) || RandomLimb(Type);

    ReportDamage(Part, Type, Lost);
}, 100);

// ---------- Effects driven by the synced record ----------

const Legs: PartId[] = ['LLEG', 'RLEG'], Arms: PartId[] = ['LARM', 'RARM'];
const Hurt = (P: PartId, Level: number) => State.injuries.parts[P].level >= Level || State.injuries.parts[P].fracture;
const LegsHurt = () => Legs.some(P => Hurt(P, 2));
const LegBroken = () => Legs.some(P => State.injuries.parts[P].fracture || State.injuries.parts[P].level >= 3);
const ArmsHurt = () => Arms.some(P => Hurt(P, 2));
const PainMasked = () => GetGameTimer() < State.painMaskedUntil;
const Alive = () => State.down == 'alive';

let Limping = false, Shaking = false;

setTick(() => {
    if (!Alive()) return;

    if (LegBroken()) {
        DisableControlAction(0, 21, true); // sprint
        DisableControlAction(0, 22, true); // jump
    }

    const Aiming = ArmsHurt() && !PainMasked() && IsPlayerFreeAiming(PlayerId());
    if (Aiming != Shaking) {
        Shaking = Aiming;
        if (Aiming) ShakeGameplayCam('HAND_SHAKE', Arms.some(P => Hurt(P, 3)) ? 1.6 : 0.8);
        else StopGameplayCamShaking(true);
    }
});

setInterval(async () => {
    const Ped = PlayerPedId();
    const Want = Alive() && LegsHurt() && !IsPedInAnyVehicle(Ped, false);

    if (Want && !Limping) {
        RequestAnimSet('move_m@injured');
        while (!HasAnimSetLoaded('move_m@injured')) await new Promise(R => setTimeout(R, 50));
        SetPedMovementClipset(Ped, 'move_m@injured', 1.0);
        Limping = true;
    } else if (!Want && Limping) {
        ResetPedMovementClipset(Ped, 1.0);
        Limping = false;
    }

    // Random stumble on a badly hurt leg
    if (Want && LegBroken() && GetEntitySpeed(Ped) > 1.4 && Math.random() < 0.15) {
        SetPedToRagdoll(Ped, 1200, 1600, 0, false, false, false);
    }
}, 5000);

// Bleeding drains HP and leaves evidence
setInterval(() => {
    const Bleed = State.injuries.bleed;
    if (!Alive() || Bleed <= 0) return;
    if (OnOxy && GetRandom(1, 100) > Config.OxyBloodThreshold) return;

    const Ped = PlayerPedId();
    SetEntityHealth(Ped, Math.max(0, GetEntityHealth(Ped) - C.BleedDrain[Bleed]));
    LastHealth = GetEntityHealth(Ped); // our own drain is not new damage

    if (Bleed >= 3) {
        TriggerScreenblurFadeIn(400);
        ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.04);
        setTimeout(() => TriggerScreenblurFadeOut(800), 600);
    }
    if (!exp['fw-arcade'].IsInTDM()) emitNet('fw-police:Server:CreateEvidence', 'Blood');
}, C.BleedTick);

// Blood drips on the ground
setInterval(() => {
    if (State.injuries.bleed < 2 || State.down == 'dead') return;
    const [x, y, z] = GetEntityCoords(PlayerPedId(), false);
    const Size = 0.15 + State.injuries.bleed * 0.08;
    AddDecal(1010, x + (Math.random() - 0.5) * 0.4, y + (Math.random() - 0.5) * 0.4, z - 0.95, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, Size, Size, 0.25, 0.0, 0.0, 1.0, 90.0, false, false, false);
}, C.BloodDropEvery);

// ---------- Notifications & HUD ----------

const Notify = (Key: string) => FW.Functions.Notify(_L(Key), 'error');

const Remind = () => {
    if (!Alive()) return;
    if (State.injuries.bleed > 0) Notify(`bleeding_${State.injuries.bleed}`);
    if (!PainMasked() && InjuredCount(State.injuries) >= C.PainThreshold) Notify('pain_many');
};
setInterval(Remind, C.BleedReminderEvery);

const UpdateHud = () => {
    if (GetResourceState('fw-hud') != 'started') return;
    const Hud = exp['fw-hud'];
    const Fracture = Parts.some(P => State.injuries.parts[P].fracture);
    Hud.SetHudValue(Hud.GetHudId('Bleeding'), State.injuries.bleed * 25);
    Hud.SetHudValue(Hud.GetHudId('Fracture'), Fracture ? 100 : 0);
};

onNet('fw-medical:Client:SyncInjuries', (Record: InjuryRecord) => {
    const Prev = State.injuries;
    State.injuries = Record;

    if (Alive()) {
        if (Record.bleed > Prev.bleed) Notify(`bleeding_${Record.bleed}`);
        else if (Record.bleed == 0 && Prev.bleed > 0) FW.Functions.Notify(_L('bleeding_stopped'), 'success');

        const Count = InjuredCount(Record);
        if (Count >= C.PainThreshold && InjuredCount(Prev) < C.PainThreshold && !PainMasked()) Notify('pain_many');

        for (const P of Parts) {
            const N = Record.parts[P], O = Prev.parts[P];
            if (N.fracture && !O.fracture) FW.Functions.Notify(_L('fracture_hurt', _L(`part_${P}`).toLowerCase()), 'error');
            else if (N.level > O.level && !PainMasked()) FW.Functions.Notify(_L('part_hurt', _L(`part_${P}`).toLowerCase()), 'error');
        }
    }

    UpdateHud();
    emit('fw-medical:Client:InjuriesUpdated', Record);
});

onNet('fw-medical:Client:Treated', (Heal: number) => {
    const Ped = PlayerPedId();
    SetEntityHealth(Ped, Math.min(GetEntityMaxHealth(Ped), GetEntityHealth(Ped) + Number(Heal || 0)));
    LastHealth = GetEntityHealth(Ped);
});

export const ResetLastHealth = () => { LastHealth = GetEntityHealth(PlayerPedId()); };

// ---------- Painkillers mask pain (they do not fix injuries) ----------

export const HealBoneDamage = () => { State.painMaskedUntil = Math.max(State.painMaskedUntil, GetGameTimer() + 60000); };
export const ClearBoneDamage = () => { State.painMaskedUntil = Math.max(State.painMaskedUntil, GetGameTimer() + 120000); };

// ---------- Exports ----------

const Status = () => {
    const Fracture = Parts.some(P => State.injuries.parts[P].fracture);
    return {
        status: State.injuries.bleed > 0 ? 'bleeding' : Fracture ? 'fracture' : 'ok',
        bleeding: State.injuries.bleed,
        fracture: Fracture,
        injured: InjuredCount(State.injuries),
    };
};

exp('GetInjuryStatus', Status);
exp('GetInjuries', () => State.injuries);
exp('IsBleeding', () => State.injuries.bleed > 0);
exp('HealBoneDamage', HealBoneDamage);
exp('ClearBoneDamage', ClearBoneDamage);
exp('ApplyBoneDamage', (Bone: number) => ReportDamage(BoneToPart[Bone] ?? 'BODY', 'melee', 10));
