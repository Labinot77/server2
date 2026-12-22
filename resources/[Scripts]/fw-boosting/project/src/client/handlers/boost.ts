import { Vector3Format } from "../../shared/classes/math";
import { HackSpeed } from "../../shared/config";
import { ClientRun } from "../../shared/types";
import { GetRandom, exp } from "../../shared/utils";
import { FW } from "../client";

export let CurrentRun: false | ClientRun = false;

let Blip = 0;
let AlarmTriggered = false;
let NearbyCheck: NodeJS.Timeout | undefined;

const GetCar = () => CurrentRun && NetworkDoesEntityExistWithNetworkId(CurrentRun.NetId) ? NetworkGetEntityFromNetworkId(CurrentRun.NetId) : 0;

const ClearBlip = () => {
    if (Blip) RemoveBlip(Blip);
    Blip = 0;
};

// The first crew member who gets close gives the car its random parts.
const PrepareCar = () => {
    const Car = GetCar();
    if (!CurrentRun || CurrentRun.Step != 1 || !Car || !NetworkHasControlOfEntity(Car) || Entity(Car).state.BoostingReady) return;
    Entity(Car).state.set("BoostingReady", true, true);
    RandomizeVehicleMods(Car);
};

const StopNearbyCheck = () => {
    clearInterval(NearbyCheck);
    NearbyCheck = undefined;
};

onNet("fw-boosting:Client:SetRun", (Run: false | ClientRun) => {
    const LastStep = CurrentRun && Run && CurrentRun.Id == Run.Id ? CurrentRun.Step : 0;
    CurrentRun = Run;

    if (!Run) {
        ClearBlip();
        StopNearbyCheck();
        exp["fw-ui"].RemoveJobTracker("boosting");
        return;
    }

    exp["fw-ui"].SetJobTracker("boosting", { Title: `Boosting: ${Run.VehicleLabel}`, Tasks: Run.Steps });
    if (Run.Step == LastStep) return;

    if (Run.Step == 1) {
        AlarmTriggered = false;
        AddAreaBlip(Run.Area);
        NearbyCheck = NearbyCheck || setInterval(PrepareCar, 2000);
        return;
    }

    StopNearbyCheck();
    if (Run.Step == 2) ClearBlip();
    if (Run.Step == 3 && Run.Dropoff) AddDropoffBlip(Run.Dropoff);
});

onNet("FW:Client:OnPlayerUnload", () => {
    if (CurrentRun) emitNet("fw-boosting:Server:Leave");
});

on("fw-vehicles:Client:OnLockpickStart", (Entity: number) => {
    if (!CurrentRun || AlarmTriggered || CurrentRun.Step != 1 || Entity != GetCar()) return;
    AlarmTriggered = true;
    emitNet("fw-boosting:Server:StartTracker");
});

// The server lets only one crew member through.
onNet("fw-boosting:Client:AlarmTriggered", () => {
    const Car = GetCar();
    if (!CurrentRun || !Car) return;

    const [x, y, z] = GetEntityCoords(Car, false);
    emitNet("fw-mdw:Server:SendAlert:CarBoosting",
        { x, y, z },
        FW.Functions.GetStreetLabel(),
        FW.Functions.GetCardinalDirection(),
        CurrentRun.VehicleLabel,
        CurrentRun.Plate,
        FW.Functions.GetVehicleColorLabel(Car),
        CurrentRun.Class
    );
    SpawnAngryPeds(CurrentRun.Guards);
});

on("fw-vehicles:Client:OnLockpickSuccess", (Entity: number) => {
    if (CurrentRun && CurrentRun.Step == 1 && Entity == GetCar()) FW.TriggerServer("fw-boosting:Server:CarStolen");
});

onNet("fw-boosting:Client:CreateTrackerBlip", ([x, y, z]: number[]) => {
    const Job = FW.Functions.GetPlayerData()?.job;
    if (Job?.name != "police" || !Job.onduty) return;

    const Ping = AddBlipForCoord(x, y, z);
    SetBlipSprite(Ping, 225);
    SetBlipColour(Ping, 1);
    SetBlipScale(Ping, 1.5);
    SetBlipAsShortRange(Ping, false);
    SetBlipDisplay(Ping, 2);
    SetBlipFlashes(Ping, true);
    BeginTextCommandSetBlipName("STRING");
    AddTextComponentString("10-99A - GPS location");
    EndTextCommandSetBlipName(Ping);

    setTimeout(() => RemoveBlip(Ping), 10000);
});

onNet("fw-boosting:Client:TrackerSound", (NetId: number) => {
    if (!NetworkDoesEntityExistWithNetworkId(NetId)) return;

    const Vehicle = NetworkGetEntityFromNetworkId(NetId)
    if (DoesEntityExist(Vehicle)) PlaySoundFromEntity(-1, "MP_5_SECOND_TIMER", Vehicle, "HUD_FRONTEND_DEFAULT_SOUNDSET", false, 0);
});

onNet("fw-boosting:Client:UseHackingDevice", async () => {
    const Vehicle = GetVehiclePedIsIn(PlayerPedId(), false);
    if (!CurrentRun || !Vehicle) return;

    if (GetEntitySpeed(Vehicle) * 3.6 < HackSpeed) return FW.Functions.Notify("The car isn't going fast enough.", "error");

    const Driver = GetPedInVehicleSeat(Vehicle, -1);
    if (!Driver || Driver == PlayerPedId()) return FW.Functions.Notify("The driver can't hack.", "error");

    const Result = await FW.SendCallback("fw-boosting:Server:StartHack");
    if (!Result.Success) return FW.Functions.Notify(Result.Msg, "error");

    const Success = await exp["minigame-boostinghack"].StartHack(Result.HackTypes, Result.HackTime);
    if (!Success) FW.Functions.Notify("Hack failed!", "error");
    FW.TriggerServer("fw-boosting:Server:FinishHack", !!Success);
});

const LaptopAnim = ["anim@heists@prison_heiststation@cop_reactions", "cop_b_idle"];
const ScratchAnim = ["amb@medic@standing@kneel@idle_a", "idle_a"];

const Progress = async (Duration: number, Label: string, [animDict, anim]: string[]) => FW.Functions.CompactProgressbar(Duration, Label, false, false, {
    disableMovement: true,
    disableCarMovement: true,
    disableMouse: false,
    disableCombat: true
}, { animDict, anim, flags: 1 }, {}, {}, false);

const StopAnim = ([Dict, Name]: string[]) => StopAnimTask(PlayerPedId(), Dict, Name, 1.0);

onNet("fw-boosting:Client:PrepareVIN", async () => {
    if (!CurrentRun) return;
    if (!CurrentRun.IsLeader) return FW.Functions.Notify("Only the owner of the contract can scratch the VIN.", "error");
    if (!await Progress(3000, "Opening laptop..", LaptopAnim) || !CurrentRun) return;

    const Id = `boosting-vin-order-${CurrentRun.Id}`;
    emit("fw-phone:Client:Notification", Id, "fas fa-horse-head", ["white", "transparent"], "Wipe VIN registration", `Price: ${CurrentRun.ScratchPrice} GNE`,
        false, true, "fw-boosting:Server:ConfirmVINOrder", "fw-phone:Client:RemoveNotificationById", { HideOnAction: true, Id });
});

onNet("fw-boosting:Client:ConfirmOrder", async (Paid: boolean) => {
    if (Paid) {
        await Progress(5000, "Connecting to network..", LaptopAnim);
        await Progress(10000, "Wiping paperwork..", LaptopAnim);
        FW.TriggerServer("fw-boosting:Server:VinWiped");
    }
    StopAnim(LaptopAnim);
});

onNet("fw-boosting:Client:ScratchVin", async () => {
    if (!CurrentRun) return;
    if (!CurrentRun.IsLeader) return FW.Functions.Notify("Only the owner of the contract can scratch the VIN.", "error");

    const Finished = await Progress(20000, "Scratching VIN..", ScratchAnim);
    StopAnim(ScratchAnim);
    if (Finished) FW.TriggerServer("fw-boosting:Server:ScratchVin", FW.VSync.GetVehicleMods(GetCar()));
});

const AddAreaBlip = ({ x, y, z }: Vector3Format) => {
    ClearBlip();
    Blip = AddBlipForRadius(x, y, z, 250.0);
    SetBlipHighDetail(Blip, true);
    SetBlipColour(Blip, 68);
    SetBlipAsShortRange(Blip, true);
    SetBlipAlpha(Blip, 128);
};

const AddDropoffBlip = ({ x, y, z }: Vector3Format) => {
    ClearBlip();
    Blip = AddBlipForCoord(x, y, z);
    SetBlipSprite(Blip, 225);
    SetBlipColour(Blip, 43);
    SetBlipDisplay(Blip, 4);
    SetBlipAsShortRange(Blip, false);
    BeginTextCommandSetBlipName("STRING");
    AddTextComponentString("Drop-off");
    EndTextCommandSetBlipName(Blip);
};

const RandomizeVehicleMods = (Vehicle: number) => {
    SetVehicleModKit(Vehicle, 0);

    for (let i = 0; i <= 49; i++) {
        const NumOptions: number = GetNumVehicleMods(Vehicle, i);
        if (NumOptions > 0) {
            const RandomMod: number = Math.floor(Math.random() * NumOptions);
            SetVehicleMod(Vehicle, i, RandomMod, false);
        };
    };

    // Neon?
    if (Math.random() > 0.5) {
        const NeonColours: [number,number,number][] = [
            [ 222, 222, 255 ],
            [ 2, 21, 255 ],
            [ 3, 83, 255 ],
            [ 0, 255, 140 ],
            [ 94, 255, 1 ],
            [ 255, 255, 0 ],
            [ 255, 150, 0 ],
            [ 255, 62, 0 ],
            [ 255, 1, 1 ],
            [ 255, 50, 100 ],
            [ 255, 5, 190 ],
            [ 35, 1, 255 ],
            [ 15, 3, 255 ],
        ];

        const NeonColour = NeonColours[Math.floor(Math.random() * NeonColours.length)]
        SetVehicleNeonLightEnabled(Vehicle, 0, true);
        SetVehicleNeonLightEnabled(Vehicle, 1, true);
        SetVehicleNeonLightEnabled(Vehicle, 2, true);
        SetVehicleNeonLightEnabled(Vehicle, 3, true);
        SetVehicleNeonLightsColour(Vehicle, NeonColour[0], NeonColour[1], NeonColour[2]);
    };

    // Xenon?
    if (Math.random() > 0.5) {
        ToggleVehicleMod(Vehicle, 22, true);
        const LightColour = GetRandom(0, 13);
        SetVehicleXenonLightsColor(Vehicle, LightColour == 13 ? 255 : LightColour)
    } else {
        ToggleVehicleMod(Vehicle, 22, false);
    };

    // Turbo?
    ToggleVehicleMod(Vehicle, 18, Math.random() > 0.8);

    // Misc
    SetVehicleDoorsLocked(Vehicle, 2);
    if (CurrentRun) SetVehicleNumberPlateText(Vehicle, CurrentRun.Plate);
};

const SpawnAngryPeds = async (Locations: Vector3Format[]) => {
    const Models = [
        "a_m_m_beach_01",
        "a_m_m_og_boss_01",
        "a_m_m_soucent_01",
    ];

    for (let i = 0; i < Locations.length; i++) {
        const {x, y, z} = Locations[i];
        const Model = Models[Math.floor(Math.random() * Models.length)];
        await exp['fw-assets'].RequestModelHash(Model);

        const Ped = CreatePed(1, Model, x, y, z, 0.0, true, true)
        SetNetworkIdExistsOnAllMachines(NetworkGetNetworkIdFromEntity(Ped), true);
        SetPedAccuracy(Ped, 70);
        SetPedRelationshipGroupHash(Ped, `HATES_PLAYER`);
        SetPedKeepTask(Ped, true);
        SetCanAttackFriendly(Ped, false, true);
        TaskCombatPed(Ped, PlayerPedId(), 0, 16);
        SetPedCombatAttributes(Ped, 46, true);
        SetPedCombatAbility(Ped, 1);
        SetPedCombatAttributes(Ped, 0, true);
        GiveWeaponToPed(Ped, "weapon_pistol_mk2", -1, false, true);
        SetPedDropsWeaponsWhenDead(Ped, false);
        SetPedCombatRange(Ped, 2);
        SetPedFleeAttributes(Ped, 0, false);
        SetPedConfigFlag(Ped, 58, true);
        SetPedConfigFlag(Ped, 75, true);
        SetBlockingOfNonTemporaryEvents(Ped, true);
        SetEntityAsNoLongerNeeded(Ped);
        SetPedArmour(Ped, 100);
        SetEntityMaxHealth(Ped, 350);
        SetEntityHealth(Ped, 350);
    };
};

exp("IsVehicleScratchable", (Entity: number) => !!CurrentRun && CurrentRun.Vin && CurrentRun.Step == 5 && CurrentRun.IsLeader && Entity == GetCar());
