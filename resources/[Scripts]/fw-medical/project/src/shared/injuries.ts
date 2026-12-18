export type PartId = 'HEAD' | 'BODY' | 'LARM' | 'RARM' | 'LLEG' | 'RLEG';
export type DamageType = 'bullet' | 'blade' | 'melee' | 'fall' | 'vehicle' | 'explosion' | 'other';
export type DownState = 'alive' | 'incapacitated' | 'dead';
export type TreatKind = 'bleeding' | 'light' | 'fracture' | 'critical' | 'revive';

// 0 HEALTHY, 1 LIGHT, 2 MODERATE (HALF), 3 CRITICAL, 4 DEAD
export const MaxLevel = 4;
export const MaxBleed = 4;

export interface PartState { level: number; bleeding: boolean; fracture: boolean; }

export interface InjuryRecord {
    parts: Record<PartId, PartState>;
    bleed: number;
    state: DownState;
    downEndsIn: number; // ms until the current down timer runs out (sent to client)
}

export interface TreatItem { name: string; consume: boolean; emsOnly?: boolean; }
export interface Treatment { items: TreatItem[]; duration: number; label: string; anim: [string, string]; }

export const Parts: PartId[] = ['HEAD', 'BODY', 'LARM', 'RARM', 'LLEG', 'RLEG'];
export const DamageTypes: DamageType[] = ['bullet', 'blade', 'melee', 'fall', 'vehicle', 'explosion', 'other'];

export const InjuryConfig = {
    Locale: 'en',
    IncapacitatedTime: 360,      // seconds of last stand (crawling)
    DeadTime: 300,               // seconds dead before respawn is allowed
    EventDeadTime: 60,           // respawn timer during server events
    HeadshotInstantDeath: true,  // bullet to the head skips incapacitated
    IncapDamageToDie: 10,        // HP lost while incapacitated that kills
    WipeInventoryOnRespawn: true,
    RespawnFee: 250,             // charged by the server on respawn
    MinDamage: 4,                // ignore hits smaller than this (HP)
    PainThreshold: 3,            // injured parts before "pain in many places"
    CrawlSpeed: 1.0,

    // Bleeding
    BleedTick: 10000,                    // ms between HP drains
    BleedDrain: [0, 2, 4, 7, 11],        // HP lost per tick per bleed level
    BleedEscalateEvery: 60000,           // server checks untreated bleeding
    BleedEscalateChance: 0.35,
    BleedReminderEvery: 60000,
    BloodDropEvery: 4000,                // ms between blood decals at bleed >= 2

    // Healing amounts applied to the patient after a treatment
    TreatHeal: { bleeding: 10, light: 10, fracture: 5, critical: 30, revive: 0 } as Record<TreatKind, number>,
    ReviveHealth: { civilian: 120, ems: 200 },
    TreatRange: 3.0,
    InspectRange: 3.0,

    // Jobs that get full treatment rights (all wounds, revive, full heal)
    MedicalJobs: ['ems'],
    // What everyone else may treat, on themselves and on others
    CivilianSelfTreatments: ['fracture'] as TreatKind[],
    CivilianOtherTreatments: [] as TreatKind[],
    CivilianBandageStopsBleeding: false, // using a bandage / IFAK from the inventory as non-EMS

    // Chance a hit causes bleeding / fracture and how many levels it adds
    DamageTypes: {
        bullet:    { bleed: 0.9,  fracture: 0.25, levels: [1, 2], bleedAdd: [1, 2] },
        blade:     { bleed: 0.85, fracture: 0.0,  levels: [1, 2], bleedAdd: [1, 2] },
        melee:     { bleed: 0.1,  fracture: 0.15, levels: [1, 1], bleedAdd: [1, 1] },
        fall:      { bleed: 0.1,  fracture: 0.5,  levels: [1, 2], bleedAdd: [1, 1] },
        vehicle:   { bleed: 0.3,  fracture: 0.35, levels: [1, 2], bleedAdd: [1, 1] },
        explosion: { bleed: 0.8,  fracture: 0.4,  levels: [2, 3], bleedAdd: [2, 3] },
        other:     { bleed: 0.0,  fracture: 0.0,  levels: [1, 1], bleedAdd: [0, 0] },
    } as Record<DamageType, { bleed: number; fracture: number; levels: [number, number]; bleedAdd: [number, number] }>,

    Treatments: {
        bleeding: { items: [{ name: 'bandage', consume: true }], duration: 5000, label: 'progress_healing', anim: ['amb@medic@standing@tendtodead@idle_a', 'idle_a'] },
        light:    { items: [{ name: 'bandage', consume: true }], duration: 4000, label: 'progress_healing', anim: ['amb@medic@standing@tendtodead@idle_a', 'idle_a'] },
        fracture: { items: [{ name: 'splint', consume: true }], duration: 7000, label: 'progress_healing', anim: ['amb@medic@standing@tendtodead@idle_a', 'idle_a'] },
        critical: { items: [{ name: 'medkit', consume: true }], duration: 8000, label: 'progress_healing', anim: ['amb@medic@standing@tendtodead@idle_a', 'idle_a'] },
        revive:   { items: [{ name: 'defibrillator', consume: false, emsOnly: true }, { name: 'medkit', consume: true }, { name: 'firstaid', consume: true }], duration: 10000, label: 'progress_reviving', anim: ['mini@cpr@char_a@cpr_str', 'cpr_pumpchest'] },
    } as Record<TreatKind, Treatment>,

    // Dispatch codes (fw-mdw)
    Dispatch: {
        CivilianDown: { code: '10-47', color: 'Blue', high: false },
        CivilianDied: { code: '10-79', color: 'Red', high: false },
        OfficerDown:  { code: '10-99', color: 'Red', high: true },
        EmsDown:      { code: '10-99B', color: 'Red', high: true },
    },
    OfficerJobs: ['police', 'doc'],

    RateLimit: 750, // ms between guarded events per player

    SelfAnim: ['amb@world_human_clipboard@male@idle_a', 'idle_c'] as [string, string], // treating your own wounds

    // /medtest spawns local injured peds for the spawner only
    TestPeds: {
        Permission: 'admin',
        Max: 8,
        Models: ['a_m_m_business_01', 'a_f_y_business_01', 'a_m_y_hipster_01', 'a_f_m_bevhills_01', 'a_m_y_skater_01', 's_m_m_paramedic_01'],
        RequireItems: false, // true = you need the items in your inventory (they are never consumed)
    },
};

// GTA bone id -> body part
const BoneGroups: Record<PartId, number[]> = {
    HEAD: [31085, 31086, 39317, 12844, 65068],
    BODY: [57597, 23553, 24816, 24817, 24818, 10706, 64729, 11816, 0],
    LARM: [45509, 61163, 18905, 4089, 4090, 4137, 4138, 4153, 4154, 4169, 4170, 4185, 4186, 26610, 26611, 26612, 26613, 26614],
    RARM: [40269, 28252, 57005, 58866, 58867, 58868, 58869, 58870, 64016, 64017, 64064, 64065, 64080, 64081, 64096, 64097, 64112, 64113],
    LLEG: [58271, 63931, 14201, 2108, 65245],
    RLEG: [51826, 36864, 52301, 20781, 35502],
};
export const BoneToPart: Record<number, PartId> = {};
for (const Part of Parts) for (const Bone of BoneGroups[Part]) BoneToPart[Bone] = Part;

// Bone used to anchor the inspection label of each part
export const PartAnchor: Record<PartId, number> = { HEAD: 31086, BODY: 24818, LARM: 61163, RARM: 28252, LLEG: 63931, RLEG: 36864 };

export const NewRecord = (): InjuryRecord => ({
    parts: Object.fromEntries(Parts.map(P => [P, { level: 0, bleeding: false, fracture: false }])) as Record<PartId, PartState>,
    bleed: 0,
    state: 'alive',
    downEndsIn: 0,
});

export const InjuredCount = (R: InjuryRecord) => Parts.filter(P => R.parts[P].level > 0 || R.parts[P].fracture).length;

// Which treatment a wound key needs, derived only from the current state (never from the client)
export const TreatmentFor = (R: InjuryRecord, Key: string): TreatKind | null => {
    if (Key == 'revive') return R.state != 'alive' ? 'revive' : null;
    if (Key == 'bleeding') return R.bleed > 0 ? 'bleeding' : null;
    const Part = R.parts[Key as PartId];
    if (!Part) return null;
    if (Part.fracture) return 'fracture';
    if (Part.level >= 3) return 'critical';
    if (Part.level >= 1) return 'light';
    return null;
};

// Shared damage rules (server for players, client for test peds).
export const ApplyDamage = (R: InjuryRecord, Part: PartId, Type: DamageType, Amount: number) => {
    const Cfg = InjuryConfig.DamageTypes[Type], P = R.parts[Part];
    let BleedChanged = false;
    P.level = Clamp(P.level + Rand(...Cfg.levels) + (Amount >= 40 ? 1 : 0), 0, MaxLevel);
    if (Math.random() < Cfg.bleed) {
        P.bleeding = true;
        R.bleed = Clamp(R.bleed + Rand(...Cfg.bleedAdd), 0, MaxBleed);
        BleedChanged = true;
    }
    if (Part != 'HEAD' && Math.random() < Cfg.fracture) P.fracture = true;
    return BleedChanged;
};

// Why someone may not give this treatment, or null when allowed.
export const TreatBlocked = (Kind: TreatKind, Medic: boolean, Self: boolean) => {
    if (Self && Kind == 'revive') return 'no_permission';
    if (Medic) return null;
    const Allowed = Self ? InjuryConfig.CivilianSelfTreatments : InjuryConfig.CivilianOtherTreatments;
    return Allowed.includes(Kind) ? null : 'no_permission';
};

// Applies every treatment except revive (revive needs the down-state flow).
export const ApplyTreatment = (R: InjuryRecord, Key: string, Kind: TreatKind, Medic: boolean) => {
    const Part = R.parts[Key as PartId];
    switch (Kind) {
        case 'bleeding':
            R.bleed = Medic ? 0 : Math.max(0, R.bleed - 2);
            if (R.bleed == 0) Parts.forEach(P => R.parts[P].bleeding = false);
            break;
        case 'light':
            Part.level = Medic ? 0 : Part.level - 1;
            if (Part.level == 0) Part.bleeding = false;
            break;
        case 'fracture':
            Part.fracture = false;
            Part.level = Math.max(0, Part.level - 1);
            break;
        case 'critical':
            Part.level = 1;
            break;
    }
};

export const Rand = (Min: number, Max: number) => Math.floor(Math.random() * (Max - Min + 1)) + Min;
export const Clamp = (V: number, Min: number, Max: number) => Math.max(Min, Math.min(Max, V));
