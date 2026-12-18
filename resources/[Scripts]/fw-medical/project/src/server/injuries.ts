import { exp } from "../shared/utils";
import { Config } from "../shared/config";
import { _L } from "../shared/locale";
import {
    InjuryConfig as C, InjuryRecord, NewRecord, Parts, PartId, DamageTypes, DamageType,
    DownState, TreatKind, TreatItem, TreatmentFor, MaxLevel, MaxBleed, Clamp, ApplyDamage, ApplyTreatment, TreatBlocked,
} from "../shared/injuries";

const FW = exp['fw-core'].GetCoreObject();

interface Entry {
    cid: string;
    rec: InjuryRecord;
    incapEndsAt: number;
    respawnAt: number;
    lastBleedChange: number;
    alerted: boolean;
    dirty: boolean;
}

interface PendingTreat { target: number; key: string; kind: TreatKind; item: TreatItem; medic: boolean; at: number; }

const Cache = new Map<number, Entry>();
const Pending = new Map<number, PendingTreat>();
const Limits = new Map<string, number>();
const PendingRespawn = new Set<number>();

const Query = (Sql: string, Params: unknown[] = []) => new Promise<any>(Resolve => exp.oxmysql.query(Sql, Params, Resolve));

const Limited = (Src: number, Key: string, Ms = C.RateLimit) => {
    const Id = `${Src}:${Key}`, Now = Date.now();
    if ((Limits.get(Id) ?? 0) > Now) return true;
    Limits.set(Id, Now + Ms);
    return false;
};

const Coords = (Src: number) => GetEntityCoords(GetPlayerPed(String(Src)));
const Distance = (A: number, B: number) => {
    const [ax, ay, az] = Coords(A), [bx, by, bz] = Coords(B);
    return Math.hypot(ax - bx, ay - by, az - bz);
};

const GetPlayer = (Src: number) => FW.Functions.GetPlayer(Src);
export const IsMedic = (Player: any) => C.MedicalJobs.includes(Player.PlayerData.job.name) && Player.PlayerData.job.onduty;
const Notify = (Src: number, Key: string, Type = 'error', ...Args: Array<string | number>) => emitNet('FW:Notify', Src, _L(Key, ...Args), Type);

// What the client sees: the record plus how long its current down timer has left.
const View = (E: Entry): InjuryRecord => {
    const Now = Date.now();
    const EndsAt = E.rec.state == 'incapacitated' ? E.incapEndsAt : E.respawnAt;
    return { ...E.rec, downEndsIn: E.rec.state == 'alive' ? 0 : Math.max(0, EndsAt - Now) };
};

const Sync = (Src: number, E: Entry) => {
    E.dirty = true;
    emitNet('fw-medical:Client:SyncInjuries', Src, View(E));
};

// Accept only well-formed data coming back from the database.
const Sanitize = (Raw: any, State: string): InjuryRecord => {
    const Rec = NewRecord();
    for (const Part of Parts) {
        const P = Raw?.parts?.[Part];
        if (!P) continue;
        Rec.parts[Part] = { level: Clamp(Number(P.level) || 0, 0, MaxLevel), bleeding: !!P.bleeding, fracture: !!P.fracture };
    }
    Rec.bleed = Clamp(Number(Raw?.bleed) || 0, 0, MaxBleed);
    Rec.state = (['alive', 'incapacitated', 'dead'].includes(State) ? State : 'alive') as DownState;
    return Rec;
};

export const Load = async (Src: number): Promise<Entry | null> => {
    const Player = GetPlayer(Src);
    if (!Player) return null;

    const Cid: string = Player.PlayerData.citizenid;
    const Cached = Cache.get(Src);
    if (Cached && Cached.cid == Cid) return Cached;
    if (Cached) await Save(Cached); // character switched

    const [Row] = await Query('SELECT `injuries`, `state` FROM `fw_medical_injuries` WHERE `citizenid` = ?', [Cid]) || [];
    const Rec = Row ? Sanitize(JSON.parse(Row.injuries || '{}'), Row.state) : NewRecord();
    const Now = Date.now();

    const E: Entry = {
        cid: Cid, rec: Rec, lastBleedChange: Now, alerted: Rec.state != 'alive', dirty: false,
        incapEndsAt: Now + C.IncapacitatedTime * 1000,
        respawnAt: Now + (Rec.state == 'dead' ? C.DeadTime : C.IncapacitatedTime + C.DeadTime) * 1000,
    };
    Cache.set(Src, E);
    return E;
};

const Save = async (E: Entry) => {
    E.dirty = false;
    const { parts, bleed } = E.rec;
    await Query(
        'INSERT INTO `fw_medical_injuries` (`citizenid`, `injuries`, `state`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `injuries` = VALUES(`injuries`), `state` = VALUES(`state`)',
        [E.cid, JSON.stringify({ parts, bleed }), E.rec.state]
    );
};

const SetDeadMeta = (Src: number, Dead: boolean) => GetPlayer(Src)?.Functions.SetMetaData('isdead', Dead);

// ---------- Damage ----------

FW.RegisterServer('fw-medical:Server:ReportDamage', async (Src: number, Part: PartId, Type: DamageType, Amount: number) => {
    if (Limited(Src, 'damage', 150)) return;
    if (!Parts.includes(Part) || !DamageTypes.includes(Type)) return;
    Amount = Number(Amount);
    if (!isFinite(Amount) || Amount < C.MinDamage) return;

    const E = await Load(Src);
    if (!E || E.rec.state == 'dead') return;

    if (ApplyDamage(E.rec, Part, Type, Amount)) E.lastBleedChange = Date.now();
    Sync(Src, E);
});

// Untreated bleeding gets worse over time.
setInterval(() => {
    const Now = Date.now();
    for (const [Src, E] of Cache) {
        if (E.rec.state != 'alive' || E.rec.bleed <= 0 || E.rec.bleed >= MaxBleed) continue;
        if (Now - E.lastBleedChange < C.BleedEscalateEvery) continue;
        E.lastBleedChange = Now;
        if (Math.random() < C.BleedEscalateChance) {
            E.rec.bleed++;
            Sync(Src, E);
        }
    }
}, 10000);

// ---------- Down states ----------

const Dispatch = (Src: number, State: DownState, Street: string) => {
    const E = Cache.get(Src), Player = GetPlayer(Src);
    if (!E || !Player) return;

    const { job, charinfo, metadata } = Player.PlayerData;
    const Gov = job.onduty && (C.OfficerJobs.includes(job.name) || C.MedicalJobs.includes(job.name));
    if (Gov && E.alerted) return; // gov units get one alert per down

    const Type = Gov
        ? (C.MedicalJobs.includes(job.name) ? 'EmsDown' : 'OfficerDown')
        : (State == 'dead' ? 'CivilianDied' : 'CivilianDown');
    const Titles = { EmsDown: 'alert_ems_down', OfficerDown: 'alert_officer_down', CivilianDied: 'alert_civ_died', CivilianDown: 'alert_civ_down' };
    const D = C.Dispatch[Type];
    const [x, y, z] = Coords(Src);

    const Information: Array<{ Icon: string; Text: string }> = [{ Icon: 'fa-globe-europe', Text: Street }];
    if (Gov) Information.push({ Icon: 'fa-id-badge', Text: `${metadata.callsign ?? ''} ${charinfo.firstname} ${charinfo.lastname}`.trim() });

    E.alerted = true;
    emit('fw-mdw:Server:MedicalAlert', { Coords: { x, y, z }, Color: D.color, Code: D.code, Title: _L(Titles[Type]), Information }, D.high);
};

FW.RegisterServer('fw-medical:Server:SetDownState', async (Src: number, State: DownState, Opts: { street?: string; silent?: boolean } = {}) => {
    if (!['alive', 'incapacitated', 'dead'].includes(State)) return;
    if (Limited(Src, 'downstate', 250)) return;

    const E = await Load(Src);
    if (!E || E.rec.state == State) return;
    const Prev = E.rec.state, Now = Date.now();

    if (State == 'alive') {
        // Only local revives (arcade / server events) reach this; injuries stay.
        emit('fw-logs:Server:Log', 'ems', 'Local Revive', `User: [${Src}] - ${E.cid} revived locally from ${Prev}`);
        E.rec.state = 'alive';
        SetDeadMeta(Src, false);
        return Sync(Src, E);
    }

    if (State == 'incapacitated' && Prev != 'alive') return;

    if (State == 'incapacitated') {
        E.incapEndsAt = Now + C.IncapacitatedTime * 1000;
        E.respawnAt = E.incapEndsAt + C.DeadTime * 1000;
    } else {
        E.respawnAt = Now + C.DeadTime * 1000;
    }

    if (Prev == 'alive') E.alerted = false;
    E.rec.state = State;
    SetDeadMeta(Src, true);
    if (!Opts?.silent) Dispatch(Src, State, typeof Opts?.street == 'string' ? Opts.street.slice(0, 64) : '');
    Sync(Src, E);
});

export const Revive = async (Src: number, Medic: boolean, Full = false) => {
    const E = await Load(Src), Player = GetPlayer(Src);
    if (!E || !Player) return false;

    if (Full) E.rec = NewRecord();
    E.rec.state = 'alive';
    PendingRespawn.delete(Src);
    SetDeadMeta(Src, false);

    if (Player.PlayerData.metadata.hunger < 5) Player.Functions.SetMetaData('hunger', 5);
    if (Player.PlayerData.metadata.thirst < 5) Player.Functions.SetMetaData('thirst', 5);

    emitNet('fw-medical:Client:ServerRevive', Src, Medic || Full ? C.ReviveHealth.ems : C.ReviveHealth.civilian);
    Notify(Src, 'revived', 'success');
    Sync(Src, E);
    return true;
};

// ---------- Treatment ----------

FW.Functions.CreateCallback('fw-medical:Server:GetInjuries', async (Src: number, Cb: Function, Target: number) => {
    Target = Number(Target);
    if (Limited(Src, 'inspect', 500) || !GetPlayer(Target)) return Cb(null);
    if (Target != Src && Distance(Src, Target) > C.InspectRange) return Cb(null);
    const E = await Load(Target);
    Cb(E ? View(E) : null);
});

FW.Functions.CreateCallback('fw-medical:Server:LoadInjuries', async (Src: number, Cb: Function) => {
    const E = await Load(Src);
    Cb(E ? View(E) : null);
});

const PickItem = (Player: any, Items: TreatItem[], Medic: boolean) =>
    Items.find(I => (Medic || !I.emsOnly) && Player.Functions.HasEnoughOfItem(I.name, 1));

FW.Functions.CreateCallback('fw-medical:Server:BeginTreat', async (Src: number, Cb: Function, Target: number, Key: string) => {
    Target = Number(Target);
    const Player = GetPlayer(Src);
    if (!Player || Limited(Src, 'treat')) return Cb({ error: 'slow_down' });
    const Self = Target == Src;
    if (!GetPlayer(Target)) return Cb({ error: 'no_player' });
    if (IsDown(Src)) return Cb({ error: 'no_permission' });
    if (!Self && Distance(Src, Target) > C.TreatRange) return Cb({ error: 'too_far' });

    const TE = await Load(Target);
    const Kind = TE && TreatmentFor(TE.rec, String(Key));
    if (!TE || !Kind) return Cb({ error: 'no_wounds' });

    const Medic = IsMedic(Player), T = C.Treatments[Kind];
    const Blocked = TreatBlocked(Kind, Medic, Self);
    if (Blocked) return Cb({ error: Blocked });

    const Item = PickItem(Player, T.items, Medic);
    if (!Item) {
        const First = T.items.find(I => Medic || !I.emsOnly)!;
        return Cb({ error: 'need_item', arg: _L(`item_${First.name}`) });
    }

    Pending.set(Src, { target: Target, key: String(Key), kind: Kind, item: Item, medic: Medic, at: Date.now() });
    Cb({ ok: true, kind: Kind, duration: T.duration, label: _L(T.label), anim: Self ? C.SelfAnim : T.anim });
});

FW.Functions.CreateCallback('fw-medical:Server:FinishTreat', async (Src: number, Cb: Function) => {
    const P = Pending.get(Src), Player = GetPlayer(Src);
    Pending.delete(Src);
    if (!P || !Player) return Cb(null);

    // The progress bar must actually have run, and nothing may have changed meanwhile.
    if (Date.now() - P.at < C.Treatments[P.kind].duration * 0.9) return Cb(null);
    if (!GetPlayer(P.target) || (P.target != Src && Distance(Src, P.target) > C.TreatRange)) { Notify(Src, 'too_far'); return Cb(null); }

    const TE = await Load(P.target);
    if (!TE || TreatmentFor(TE.rec, P.key) != P.kind) return Cb(TE ? View(TE) : null);

    const Has = P.item.consume ? await Player.Functions.RemoveItemByName(P.item.name, 1, true) : Player.Functions.HasEnoughOfItem(P.item.name, 1);
    if (!Has) { Notify(Src, 'need_item', 'error', _L(`item_${P.item.name}`)); return Cb(View(TE)); }

    await Apply(P.target, TE, P.key, P.kind, P.medic);
    emit('fw-logs:Server:Log', 'ems', 'Treatment', `User: [${Src}] - ${Player.PlayerData.citizenid}\nTarget: [${P.target}] - ${TE.cid}\nTreatment: ${P.kind} (${P.key}) with ${P.item.name}`);
    if (P.target != Src) Notify(Src, 'treated_done', 'success');
    Cb(View(TE));
});

const Apply = async (Target: number, E: Entry, Key: string, Kind: TreatKind, Medic: boolean) => {
    if (Kind == 'revive') return Revive(Target, Medic);
    ApplyTreatment(E.rec, Key, Kind, Medic);
    if (Kind == 'bleeding') E.lastBleedChange = Date.now();

    emitNet('fw-medical:Client:Treated', Target, C.TreatHeal[Kind]);
    Notify(Target, 'treated_target', 'success');
    Sync(Target, E);
};

// Using a bandage / IFAK on yourself.
FW.Functions.CreateCallback('fw-medical:Server:SelfTreat', async (Src: number, Cb: Function, Item: string) => {
    if (Limited(Src, 'selftreat', 2500) || !['bandage', 'ifak'].includes(Item)) return Cb(false);
    const Player = GetPlayer(Src), E = await Load(Src);
    if (!Player || !E || E.rec.state != 'alive') return Cb(false);
    if (!(await Player.Functions.RemoveItemByName(Item, 1, true))) return Cb(false);

    // Non-EMS only get the HP regen from the item unless the config allows more.
    if (!IsMedic(Player) && !C.CivilianBandageStopsBleeding) return Cb(true);

    const R = E.rec;
    R.bleed = Item == 'ifak' ? 0 : Math.max(0, R.bleed - 1);
    if (R.bleed == 0) Parts.forEach(P => R.parts[P].bleeding = false);
    for (const P of Parts) {
        const S = R.parts[P];
        if (Item == 'ifak' && S.level > 0 && S.level <= 2) S.level--;
    }
    E.lastBleedChange = Date.now();
    Sync(Src, E);
    Cb(true);
});

// ---------- Respawn & hospital ----------

const ChargeFee = async (Player: any, Fee: number) => {
    const Account = Player.PlayerData.charinfo.account;
    if (await exp['fw-financials'].RemoveMoneyFromAccount("1001", "2", Account, Fee, 'BILL', 'Medical Care', true)) {
        exp['fw-financials'].AddMoneyToAccount(Player.PlayerData.citizenid, Account, "2", Fee, 'BILL', 'Medical Care');
        Player.Functions.Notify(_L('fee_paid', Fee), 'primary');
    }
};
export { ChargeFee };

FW.Functions.CreateCallback('fw-medical:Server:Respawn', async (Src: number, Cb: Function) => {
    const Player = GetPlayer(Src), E = await Load(Src);
    if (Limited(Src, 'respawn', 3000) || !Player || !E) return Cb(false);
    if (E.rec.state != 'dead' || Date.now() < E.respawnAt) { Notify(Src, 'cannot_respawn'); return Cb(false); }

    await ChargeFee(Player, C.RespawnFee);
    if (C.WipeInventoryOnRespawn) exp['fw-inventory'].ClearInventory(`ply-${Player.PlayerData.citizenid}`);
    PendingRespawn.add(Src);
    Cb(true);
});

export const ConsumeRespawn = (Src: number) => PendingRespawn.delete(Src);
export const IsDown = (Src: number) => (Cache.get(Src)?.rec.state ?? 'alive') != 'alive';

// Called by the bed flow once the player has been laid in a bed.
export const HealAtBed = (Src: number) => setTimeout(async () => {
    const E = await Load(Src);
    if (!E) return;
    E.rec = NewRecord();
    SetDeadMeta(Src, false);
    Sync(Src, E);
    emitNet('fw-medical:Client:BedHealed', Src);
}, Config.BedHealTime);

// ---------- Test peds ----------

FW.Commands.Add('medtest', 'Spawn injured test peds to try the medical system', [
    { name: 'amount', help: `1-${C.TestPeds.Max} (default 4)` },
], false, (Src: number, Args: string[]) => {
    emitNet('fw-medical:Client:SpawnTestPeds', Src, Clamp(Number(Args[0]) || 4, 1, C.TestPeds.Max));
}, C.TestPeds.Permission);

FW.Commands.Add('medtestclear', 'Remove your medical test peds', [], false, (Src: number) => {
    emitNet('fw-medical:Client:ClearTestPeds', Src);
}, C.TestPeds.Permission);

// ---------- Lifecycle & exports ----------

on('onResourceStart', (Name: string) => {
    if (Name != GetCurrentResourceName()) return;
    Query("CREATE TABLE IF NOT EXISTS `fw_medical_injuries` (`citizenid` VARCHAR(50) NOT NULL, `injuries` LONGTEXT NOT NULL, `state` VARCHAR(16) NOT NULL DEFAULT 'alive', `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, PRIMARY KEY (`citizenid`))");
});

setInterval(() => { for (const E of Cache.values()) if (E.dirty) Save(E); }, 5000);

on('playerDropped', () => {
    const Src = Number(source);
    const E = Cache.get(Src);
    if (E) Save(E);
    Cache.delete(Src);
    Pending.delete(Src);
    PendingRespawn.delete(Src);
});

on('onResourceStop', (Name: string) => {
    if (Name == GetCurrentResourceName()) for (const E of Cache.values()) Save(E);
});

exp('RevivePlayer', (Src: number) => Revive(Number(Src), true, true));
exp('ReviveRadius', (Src: number, Radius: number) => {
    for (const Id of getPlayers()) if (Distance(Number(Src), Number(Id)) <= Radius) Revive(Number(Id), true, true);
});
exp('GetInjuries', (Src: number) => { const E = Cache.get(Number(Src)); return E ? View(E) : null; });
exp('IsPlayerDown', (Src: number) => IsDown(Number(Src)));
