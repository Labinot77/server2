import { InjuryConfig as C, DownState } from "../../shared/injuries";
import { _L } from "../../shared/locale";
import { Delay, exp } from "../../shared/utils";
import { FW, GetHospitalBed, InBed, SaveHealth } from "../client";
import { State, Nui, LoadDict } from "../state";
import { ResetLastHealth } from "./wounds";

export let Dead = false;     // true while incapacitated or dead (legacy name)
export let IsMinor = false;  // true while incapacitated (legacy name)

let Handling = false, IsEventActive = false, EndsAt = 0, DownTick = 0, BleedEvidence = 0;
const FullHealth = 200;

const CarAnim: [string, string] = ['random@crash_rescue@car_death@std_car', 'loop'];
const DeadAnim: [string, string] = ['dead', 'dead_d'];
const CrawlFwd: [string, string] = ['move_crawl', 'onfront_fwd'];
const CrawlBwd: [string, string] = ['move_crawl', 'onfront_bwd'];

const Playing = (Ped: number, [D, N]: [string, string]) => IsEntityPlayingAnim(Ped, D, N, 3);
const Play = async (Ped: number, [D, N]: [string, string], Flag = 1) => {
    await LoadDict(D);
    TaskPlayAnim(Ped, D, N, 8.0, -8.0, -1, Flag, 0, false, false, false);
};

// ---------- Going down ----------

const Resurrect = async () => {
    const Ped = PlayerPedId();
    await Delay(300);
    while (GetEntitySpeed(PlayerPedId()) > 0.5) await Delay(10);

    const Vehicle = GetVehiclePedIsIn(Ped, false);
    let Seat = -1;
    if (Vehicle) for (let i = -1; i < GetVehicleModelNumberOfSeats(GetEntityModel(Vehicle)); i++) if (GetPedInVehicleSeat(Vehicle, i) == Ped) Seat = i;

    const [x, y, z] = GetEntityCoords(Ped, true);
    NetworkResurrectLocalPlayer(x, y, z, GetEntityHeading(Ped), true, false);
    await Delay(100);
    if (Vehicle) TaskWarpPedIntoVehicle(PlayerPedId(), Vehicle, Seat);

    SetEntityHealth(PlayerPedId(), FullHealth);
    ResetLastHealth();
};

const Timer = (S: DownState) => (IsEventActive && S == 'dead' ? C.EventDeadTime : S == 'dead' ? C.DeadTime : C.IncapacitatedTime) * 1000;

const EnterState = async (S: DownState, Opts: { restore?: boolean; endsIn?: number; died?: boolean } = {}) => {
    const FirstDown = State.down == 'alive';
    State.down = S;
    Dead = true;
    IsMinor = S == 'incapacitated';
    EndsAt = GetGameTimer() + (Opts.endsIn ?? Timer(S));

    if (FirstDown) {
        emit('fw-inventory:Client:ResetWeapon');
        emit('fw-phone:Client:ClosePhone');
        emit('fw-inventory:Client:CloseInventory');
        emit('fw-menu:client:force:close');

        const Attacker = State.lastAttacker;
        const Killer = Attacker && IsPedAPlayer(Attacker) ? GetPlayerServerId(NetworkGetPlayerIndexFromPed(Attacker)) : 0;
        emit('fw-medical:Client:PlayerDied', Killer);
    }

    if (!Opts.restore) FW.TriggerServer('fw-medical:Server:SetDownState', S, { street: FW.Functions.GetStreetLabel(), silent: exp['fw-arcade'].IsInTDM() });

    if (Opts.died || Opts.restore) {
        Handling = true;
        await Resurrect();
        Handling = false;
    }

    SetEntityInvincible(PlayerPedId(), S == 'dead');
    SetPedCanRagdoll(PlayerPedId(), false);
    StartDownLoop();
};

// Watches for death, headshots and extra damage while incapacitated.
setInterval(() => {
    if (Handling || InBed) return;
    const Ped = PlayerPedId();

    if (!IsEntityDead(Ped)) {
        if (State.down == 'incapacitated' && GetEntityHealth(Ped) <= FullHealth - C.IncapDamageToDie) EnterState('dead');
        return;
    }

    const Hit = State.lastHit;
    const Headshot = C.HeadshotInstantDeath && Hit.part == 'HEAD' && Hit.type == 'bullet' && GetGameTimer() - Hit.at < 2000;
    if (State.down == 'alive') EnterState(Headshot ? 'dead' : 'incapacitated', { died: true });
    else EnterState('dead', { died: true });
}, 100);

// ---------- While down ----------

const CombatControls = [24, 25, 37, 44, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264, 21, 22, 23, 75, 36, 106];
const MoveControls = [30, 31, 32, 33, 34, 35];

const Pad = (N: number) => String(Math.floor(N)).padStart(2, '0');
const Clock = (Ms: number) => `${Pad(Ms / 60000)}:${Pad((Ms / 1000) % 60)}`;

const Banner = () => {
    const Left = Math.max(0, EndsAt - GetGameTimer());
    const IsDead = State.down == 'dead';
    Nui('banner', {
        visible: !InBed,
        dead: IsDead,
        title: _L(IsDead ? 'title_dead' : 'title_incapacitated'),
        sub: _L('banner_sub'),
        timer: Clock(Left),
        hint: IsDead && Left <= 0 ? (IsEventActive ? _L('respawn_hint_event') : _L('respawn_hint', C.RespawnFee)) : '',
    });
};

let Respawning = false;
const Respawn = async () => {
    if (Respawning) return;
    Respawning = true;
    if (IsEventActive) {
        await RevivePlayer(false, FullHealth);
        emit('fw-events:Client:RespawnAsZombie');
    } else if (await FW.SendCallback('fw-medical:Server:Respawn')) {
        await GetHospitalBed();
    }
    Respawning = false;
};

const Crawl = (Ped: number) => {
    const Fwd = IsDisabledControlPressed(0, 32), Bwd = IsDisabledControlPressed(0, 33);
    if (IsDisabledControlPressed(0, 34)) SetEntityHeading(Ped, GetEntityHeading(Ped) + 1.2);
    if (IsDisabledControlPressed(0, 35)) SetEntityHeading(Ped, GetEntityHeading(Ped) - 1.2);

    const Anim = Bwd && !Fwd ? CrawlBwd : CrawlFwd;
    if (!Playing(Ped, Anim)) Play(Ped, Anim);
    SetEntityAnimSpeed(Ped, Anim[0], Anim[1], Fwd || Bwd ? C.CrawlSpeed : 0.0);
};

const StartDownLoop = () => {
    if (DownTick) return;
    let NextBanner = 0, NextAnim = 0;

    DownTick = setTick(() => {
        const Ped = PlayerPedId(), Now = GetGameTimer();
        const Vehicle = GetVehiclePedIsIn(Ped, false);
        const Carried = exp['fw-misc'].IsCarried();

        for (const Ctrl of CombatControls) DisableControlAction(0, Ctrl, true);
        for (const Ctrl of MoveControls) DisableControlAction(0, Ctrl, true);
        DisableControlAction(0, 38, true);
        DisablePlayerFiring(PlayerId(), true);
        if (Vehicle && GetPedInVehicleSeat(Vehicle, -1) == Ped) SetVehicleUndriveable(Vehicle, true);

        // Incapacitated runs out -> dead
        if (State.down == 'incapacitated' && Now >= EndsAt) EnterState('dead');

        if (State.down == 'dead' && Now >= EndsAt && IsDisabledControlJustPressed(0, 38)) Respawn();

        if (State.down == 'incapacitated' && !Vehicle && !Carried && !IsPedRagdoll(Ped)) Crawl(Ped);

        if (Now >= NextAnim) {
            NextAnim = Now + 800;
            if (Vehicle && !Playing(Ped, CarAnim)) Play(Ped, CarAnim);
            else if (!Vehicle && !Carried && State.down == 'dead' && !Playing(Ped, DeadAnim) && !IsPedFalling(Ped)) Play(Ped, DeadAnim);
        }

        if (Now >= NextBanner) {
            NextBanner = Now + 250;
            Banner();
            if (++BleedEvidence >= 120) { // ~30s
                BleedEvidence = 0;
                if (!exp['fw-arcade'].IsInTDM()) emitNet('fw-police:Server:CreateEvidence', 'Blood');
            }
        }
    });
};

const StopDownLoop = () => {
    if (DownTick) clearTick(DownTick);
    DownTick = 0;
    Nui('banner', { visible: false });
};

// ---------- Revive ----------

export const RevivePlayer = async (PlayAnimation = false, Health = FullHealth, FromServer = false) => {
    const WasDown = State.down != 'alive';
    StopDownLoop();

    const Ped = PlayerPedId();
    SetEntityInvincible(Ped, false);
    SetPedCanRagdoll(Ped, true);
    DisablePlayerFiring(PlayerId(), false);
    SetEntityHealth(Ped, Math.min(GetEntityMaxHealth(Ped), Health));
    ClearPedBloodDamage(Ped);
    for (const A of [CarAnim, DeadAnim, CrawlFwd, CrawlBwd]) StopAnimTask(Ped, A[0], A[1], 99.0);
    ResetLastHealth();

    Dead = false;
    IsMinor = false;
    State.down = 'alive';

    // Local revives (arcade, events) tell the server; server revives already updated it.
    if (WasDown && !FromServer) FW.TriggerServer('fw-medical:Server:SetDownState', 'alive');
    emit('fw-medical:Client:PlayerRevived');

    if (PlayAnimation && !IsPedInAnyVehicle(Ped, false)) {
        await Play(Ped, ['random@crash_rescue@help_victim_up', 'helping_victim_to_feet_victim'], 49);
        await Delay(3000);
        StopAnimTask(Ped, 'random@crash_rescue@help_victim_up', 'helping_victim_to_feet_victim', 1.0);
    }
    SaveHealth();
};

// Restore a down state after relog / resource restart.
export const RestoreDown = (S: DownState, EndsIn: number) => {
    if (S == 'alive' || State.down == S) return;
    EnterState(S, { restore: true, endsIn: EndsIn });
};

onNet('fw-medical:Client:ServerRevive', (Health: number) => RevivePlayer(true, Health, true));
onNet('fw-medical:Client:Revive', () => RevivePlayer(false, FullHealth)); // legacy local revive (arcade)
on('fw-events:Client:OnEventStart', () => { IsEventActive = true; });

exp('GetDeathStatus', () => Dead);
exp('GetDownState', () => State.down);
