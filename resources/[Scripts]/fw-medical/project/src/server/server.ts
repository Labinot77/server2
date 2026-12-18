import { exp } from "../shared/utils";
import { Config } from "../shared/config";
import { Vector3 } from "../shared/classes/math";
export const FW = exp['fw-core'].GetCoreObject();
import './medic';
import { ChargeFee, ConsumeRespawn, HealAtBed, IsDown } from "./injuries";

let OccupiedBeds: Array<number> = [];

FW.RegisterServer("fw-medical:Server:SaveHealth", (Source: number, Health: number, Armor: number) => {
    const Player = FW.Functions.GetPlayer(Source);
    if (!Player) return;

    Player.Functions.SetMetaData("health", Math.max(0, Math.min(200, Number(Health) || 0)));
    Player.Functions.SetMetaData("armor", Math.max(0, Math.min(100, Number(Armor) || 0)));
});

const CanCheckIn = () => {
    let EMSCounter = 0;
    for (const Id of FW.Functions.GetPlayers()) {
        const Target = FW.Functions.GetPlayer(Id);
        if (Target && Target.PlayerData.job.name == 'ems' && Target.PlayerData.job.onduty) EMSCounter++;
    };
    return EMSCounter < 2;
};

const NearHospital = (Coords: Vector3) => Config.HospitalBeds.some((H: any) => H.Center.getDistance(Coords) <= Config.CheckInRange);

FW.Functions.CreateCallback("fw-medical:Server:GetHospitalBed", async (Source: number, Cb: Function) => {
    const Player = FW.Functions.GetPlayer(Source);
    if (!Player) return Cb(false);

    // @ts-ignore
    const Coords = new Vector3().setFromArray(GetEntityCoords(GetPlayerPed(Source)));

    // Either a validated respawn, or a check-in at a hospital while EMS is short-staffed.
    if (!ConsumeRespawn(Source)) {
        if (!NearHospital(Coords) || !CanCheckIn()) return Cb(false);
        const Dead = IsDown(Source);
        await ChargeFee(Player, Dead ? Config.MedicalFee * Config.FeeMultiplier : Config.MedicalFee);
    };

    const BedData = GetAvailableHospitalBed(Coords, Player.PlayerData.metadata.jailtime > 0 || Player.PlayerData.metadata.islifer);
    if (!BedData) return Cb(false);

    OccupiedBeds.push(BedData.BedId);
    setTimeout(() => {
        const Index = OccupiedBeds.indexOf(BedData.BedId);
        OccupiedBeds.splice(Index, 1);
    }, 15000);

    HealAtBed(Source);
    Cb(BedData);
});

FW.Functions.CreateCallback("fw-medical:Server:CanCheckIn", (Source: number, Cb: Function) => Cb(CanCheckIn()));

const GetAvailableHospitalBed = (Coords: Vector3, InPrison: boolean) => {
    let ClosestHospital: number = 0;
    let ClosestHospitalDist = Number.MAX_SAFE_INTEGER;

    for (let i = 0; i < Config.HospitalBeds.length; i++) {
        const Hospital = Config.HospitalBeds[i];
        const Dist = Hospital.Center.getDistance(Coords);
        if ((!Hospital.IsPrison || InPrison) && ClosestHospitalDist > Dist) {
            ClosestHospital = i;
            ClosestHospitalDist = Dist;
        };
    };

    for (let i = 0; i < Config.HospitalBeds[ClosestHospital].Beds.length; i++) {
        const Bed = Config.HospitalBeds[ClosestHospital].Beds[i];
        if (!OccupiedBeds.includes(Bed.BedId)) {
            return Bed;
        };
    };

    return false;
};

FW.Commands.Add("setemsvehicle", "Geef een ambulance voertuig aan een werknemer", [
    { name: "Id", help: "Werknemer Server ID" },
    { name: "Vehicle", help: "Speedo / Motor / Taurus / Flight / Water / Commander"},
    { name: "Status", help: "True / False"}
], true, (Source: number, Args: Array<string>) => {
    const Player = FW.Functions.GetPlayer(Source);
    const Target = FW.Functions.GetPlayer(Number(Args[0]));
    if (!Target || !Player) return;

    if (Player.PlayerData.job.name != 'ems' || !Player.PlayerData.metadata['ishighcommand']) return;

    if (Args[2].toLowerCase() == 'true') {
        Target.Functions.SetMetaDataTable("ems-vehicle", Args[1].toUpperCase(), true);
        Target.Functions.Notify(`Je hebt een voertuig specialisatie ontvangen! (${Args[1].toUpperCase()})`, 'success');
        Player.Functions.Notify(`Specialisatie ${Args[1].toUpperCase()} gegeven aan ${Target.PlayerData.citizenid}`, 'success');
    } else {
        Target.Functions.SetMetaDataTable("ems-vehicle", Args[1].toUpperCase(), false);
        Target.Functions.Notify(`Je specialisatie is afgenomen.. (${Args[1].toUpperCase()})`, 'error');
        Player.Functions.Notify(`Specialisatie ${Args[1].toUpperCase()} ontnomen van ${Target.PlayerData.citizenid}`, 'error');
    };
});

onNet("fw-hospital:Server:PurchaseVehicle", async (Data: any) => {
    const Source: number = source
    const Player = FW.Functions.GetPlayer(Source);
    if (!Player) return;
    if (Player.PlayerData.job.name != 'ems') return;

    const SharedData = FW.Shared.HashVehicles[GetHashKey(Data.Vehicle)];
    const Plate = await FW.Functions.GeneratePlate();
    const VehicleIdentiticationNumber = await FW.Functions.GenerateVin();
    const Account = Data.Shared ? "2" : Player.PlayerData.charinfo.account;
    const Price = FW.Shared.CalculateTax("Vehicle Registration Tax", SharedData.Price)

    const HasPaid = await exp['fw-financials'].RemoveMoneyFromAccount("1001", "1", Account, Price, "PURCHASE", `Voertuig aankoop ${SharedData.Name}`, false);
    if (HasPaid) {
        exp['ghmattimysql'].execute("INSERT INTO `player_vehicles` (`citizenid`, `vehicle`, `plate`, `garage`, `vinnumber`) VALUES (?, ?, ?, ?, ?)", [
            Data.Shared ? "gov_ems" : Player.PlayerData.citizenid,
            Data.Vehicle,
            Plate,
            "gov_crusade",
            VehicleIdentiticationNumber,
        ]);

        exp['ghmattimysql'].executeSync("INSERT INTO `vehicles_ownership` (seller, buyer, plate, price, timestamp) VALUES (?, ?, ?, ?, ?)", [
            "1001",
            Data.Shared ? "gov_ems" : Player.PlayerData.citizenid,
            Plate,
            Price,
            new Date().getTime()
        ])

        TriggerClientEvent('FW:Notify', Player.PlayerData.source, `Je hebt een ${SharedData.Name} gekocht..`, "success");
    } else {
        Player.Functions.Notify("Niet genoeg geld..", "error")
    };
});