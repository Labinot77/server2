import { GetRandom } from "../../shared/utils";
import { _L } from "../../shared/locale";
import { InjuryConfig } from "../../shared/injuries";
import { FW } from "../client";
import { Inspect, InspectPlayer, InspectSelf } from "./inspect";
import { ClosestTestPatient } from "./testpeds";

const GetClosestPlayer = async () => {
    const [Player, Distance] = await FW.Functions.GetClosestPlayer();
    if (!Player || Player < 0 || Distance > 2.0 || IsPedInAnyVehicle(GetPlayerPed(GetPlayerFromServerId(Player)), false)) {
        FW.Functions.Notify(_L("no_player"), "error")
        return [false, 0];
    };
    
    return [true, Player]
};

const IsMedic = () => {
    const { job } = FW.Functions.GetPlayerData();
    return InjuryConfig.MedicalJobs.includes(job.name) && job.onduty;
};

// Nearest player within 2m, else your nearest /medtest ped.
const InspectNearest = async () => {
    const [Player, Distance] = await FW.Functions.GetClosestPlayer();
    if (Player > 0 && Distance <= 2.0) return InspectPlayer(GetPlayerPed(GetPlayerFromServerId(Player)));

    const TestPed = ClosestTestPatient(2.0);
    if (TestPed) return Inspect(TestPed);

    FW.Functions.Notify(_L("no_player"), "error");
};

// EMS Actions
on("fw-medical:Client:Medic:Inspect", InspectNearest);
on("fw-medical:Client:Medic:InspectSelf", () => IsMedic() && InspectSelf());
// Legacy Heal / Revive menu entries (still used by DOC actions)
on("fw-medical:Client:Medic:Heal", InspectNearest);
on("fw-medical:Client:Medic:Revive", InspectNearest);

// Using a splint / first aid kit / defibrillator from the inventory.
// EMS treat whoever is next to them (else themselves); everyone else can only splint themselves.
onNet("fw-medical:Client:UsedMedicalItem", async (Item: string) => {
    if (!IsMedic()) return Item == "splint" ? InspectSelf() : FW.Functions.Notify(_L("no_permission"), "error");

    const [Player, Distance] = await FW.Functions.GetClosestPlayer();
    if (Player > 0 && Distance <= 2.0) return InspectPlayer(GetPlayerPed(GetPlayerFromServerId(Player)));

    const TestPed = ClosestTestPatient(2.0);
    if (TestPed) return Inspect(TestPed);

    if (Item == "defibrillator") return FW.Functions.Notify(_L("no_player"), "error");
    InspectSelf();
});

on("fw-medical:Client:Medic:TakeBlood", async () => {
    const [ NearPlayer, PlayerId ] = await GetClosestPlayer();
    if (!NearPlayer) return;

    TriggerEvent("fw-emotes:Client:PlayEmote", "phone2", false, true)

    const Finished = await FW.Functions.CompactProgressbar(GetRandom(8, 15) * 1000, "Bloed afnemen", false, true, {
        disableMovement: false, disableCarMovement: false, disableMouse: false, disableCombat: true
    }, {}, {}, {}, false)

    if (!Finished) return;
    FW.TriggerServer("fw-medical:Server:TakeBlood", PlayerId)

    TriggerEvent("fw-emotes:Client:CancelEmote", true)
});

on("fw-medical:Client:Medic:TakeDNA", async () => {
    const [ NearPlayer, PlayerId ] = await GetClosestPlayer();
    if (!NearPlayer) return;

    TriggerEvent("fw-emotes:Client:PlayEmote", "phone2", false, true)

    const Finished = await FW.Functions.CompactProgressbar(GetRandom(8, 15) * 1000, "Speeksel afnemen", false, true, {
        disableMovement: false, disableCarMovement: false, disableMouse: false, disableCombat: true
    }, {}, {}, {}, false)

    if (!Finished) return;
    FW.TriggerServer("fw-medical:Server:SwabDNA", PlayerId)

    TriggerEvent("fw-emotes:Client:CancelEmote", true)
});