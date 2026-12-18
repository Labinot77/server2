import type { HospitalBed } from "../shared/types";
import type { InjuryRecord } from "../shared/injuries";
import { Delay, exp } from "../shared/utils"
import { _L } from "../shared/locale";
export const FW = exp['fw-core'].GetCoreObject();

import './zones';
import './handlers/wounds';
import './handlers/inspect';
import './handlers/testpeds';
import './handlers/interactions';
import './handlers/medic';
import './handlers/garage';

import { Dead, IsMinor, RevivePlayer, RestoreDown } from "./handlers/death";
import { LoadAnimDict } from "./utils";
import { Thread } from "../shared/classes/thread";
import { State } from "./state";

const HealthThread = new Thread("tick", 3000)

// Pull persisted injuries (and a persisted down state) from the server.
const LoadInjuries = async () => {
    const Record: InjuryRecord | null = await FW.SendCallback("fw-medical:Server:LoadInjuries");
    if (!Record) return;
    emit("fw-medical:Client:SyncInjuries", Record);
    RestoreDown(Record.state, Record.downEndsIn);
};

onNet("FW:Client:OnPlayerLoaded", LoadInjuries);

export let InBed = false;

export const SaveHealth = () => {
    const Health = GetEntityHealth(PlayerPedId());
    const Armor = GetPedArmour(PlayerPedId());
    FW.TriggerServer("fw-medical:Server:SaveHealth", Health, Armor)
}
HealthThread.addHook("active", SaveHealth);

let BedHeading = 0;

export const GetHospitalBed = async () => {
    const Result: HospitalBed | false = await FW.SendCallback("fw-medical:Server:GetHospitalBed")
    if (!Result) return FW.Functions.Notify(_L("respawn_no_bed"), "error");
    InBed = true;

    DoScreenFadeOut(100);
    while (!IsScreenFadedOut()) {
        await Delay(10);
    };

    RequestCollisionAtCoord(Result.Coords.x, Result.Coords.y, Result.Coords.z);
    while (!HasCollisionLoadedAroundEntity(PlayerPedId())) {
        SetEntityCoords(PlayerPedId(), Result.Coords.x, Result.Coords.y, Result.Coords.z - 20.0, false, false, false, false);
        await Delay(10);
    };

    SetEntityCoords(PlayerPedId(), Result.Coords.x, Result.Coords.y, Result.Coords.z, false, false, false, false);

    const BedObject = GetClosestObjectOfType(Result.Coords.x, Result.Coords.y, Result.Coords.z, 5.0, Result.Model, false, false, false);
    BedHeading = GetEntityHeading(BedObject);
    SetEntityHeading(PlayerPedId(), BedHeading);

    DoScreenFadeIn(100);

    if (!Dead) {
        await LoadAnimDict('dead');
        TaskPlayAnim(PlayerPedId(), 'dead', 'dead_c', 8, -8, -1, 1, 0, false, false, false);
    };
};

// The server heals the bed patient after Config.BedHealTime.
onNet("fw-medical:Client:BedHealed", async () => {
    await LoadAnimDict('switch@franklin@bed');
    InBed = false;
    await RevivePlayer(false, 200, true);
    StopAnimTask(PlayerPedId(), 'dead', 'dead_c', 99.0);

    SetEntityHeading(PlayerPedId(), BedHeading - 90.0);
    TaskPlayAnim(PlayerPedId(), 'switch@franklin@bed', 'sleep_getup_rubeyes', 100.0, 1.0, -1, 8, -1, false, false, false);
    await Delay(5000)
    StopAnimTask(PlayerPedId(), 'switch@franklin@bed', 'sleep_getup_rubeyes', 99.0)
});
onNet("fw-medical:Client:CheckIn", () => GetHospitalBed());

on("onResourceStart", (ResourceName: string) => {
    if (ResourceName != "fw-medical") return;
    console.info("medical initialized, resetting health and invincibility.")
    SetEntityInvincible(PlayerPedId(), false);
    if (State.down == 'alive') SetEntityHealth(PlayerPedId(), GetEntityMaxHealth(PlayerPedId()));
    if (FW.Functions.GetPlayerData()?.citizenid) LoadInjuries();
});

on("fw-medical:Client:LayBed", (Data: any, Entity: number) => {
    const [x, y, z] = GetEntityCoords(Entity, false);
    const Heading = GetEntityHeading(Entity) + (Data.Heading || 0);

    SetEntityCoordsNoOffset(PlayerPedId(), x, y, z + 1.0, false, false, false);
    SetEntityHeading(PlayerPedId(), (Dead && !IsMinor) ? Heading : Heading + 180);

    TriggerEvent("fw-emotes:Client:PlayEmote", "passout4")
});