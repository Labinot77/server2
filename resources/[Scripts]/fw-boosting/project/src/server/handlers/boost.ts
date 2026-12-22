import { Vector3Format } from "../../shared/classes/math";
import { HackCooldown, RepDeposit, RunTime, TierConfigs, TsunamiLimit, WeeklyLimit } from "../../shared/config";
import { BoostLocations, DropoffLocations, ScratchLocations } from "../../shared/locations";
import { ClientRun, Step } from "../../shared/types";
import { GetRandom, exp } from "../../shared/utils";
import { FW } from "../server";
import { VehicleClass } from "../types";
import { GetFreeContract } from "./contracts";
import { AddCrypto, AddHistory, GetBooster, SaveBooster, Sql } from "./db";
import { Fail, GetScratchedAmounts, Notify, Ok, ParseContract, RefreshLaptops, RegisterAction, Week } from "./state";

const DropoffDistance = 10.0; // the car counts as delivered
const LeaveDistance = 50.0; // the whole crew has to be this far away
const PingInterval = 10; // seconds between tracker pings

const Titles = {
    Dropoff: [
        "Find and steal the car.",
        "Hack the trackers while someone else drives.",
        "Lose the police and drive to the drop-off.",
        "Park the car at the drop-off and leave the area.",
    ],
    Vin: [
        "Find and steal the car.",
        "Hack the trackers while someone else drives.",
        "Lose the police and drive to the drop-off.",
        "Wipe the VIN registration on the workstation laptop.",
        "Scratch the VIN off the car.",
    ],
};

interface Member { Cid: string; Name: string; Source: number }

interface Run {
    Id: number;
    Class: VehicleClass;
    Vehicle: string;
    VehicleLabel: string;
    Vin: boolean;
    Xp: number;
    BuyIn: number;
    Deposit: number;
    ScratchPrice: number;
    Reward: number;
    GroupId: number; // 0 = solo
    Members: Member[]; // the first one owns the contract
    Step: number;
    EndsAt: number;
    Entity: number;
    NetId: number;
    Plate: string;
    Area: Vector3Format;
    Guards: Vector3Format[];
    Dropoff: Vector3Format;
    VinPaid: boolean;
    Tracker: { Active: boolean; Hacked: number; Hacker: number; Delay: number; Cooldown: number; Seconds: number };
}

type Outcome = "Completed" | "Scratched" | "Cancelled" | "Failed";

const Runs = new Map<number, Run>(); // by contract id
const StartsThisRestart: { [key: string]: number } = {};
let Ticker: NodeJS.Timeout | undefined;
let Cops = 0;

const GetRun = (Matches: (Run: Run) => boolean) => [...Runs.values()].find(Matches);
const GetRunBySource = (Source: number) => GetRun(Run => Run.Members.some(Val => Val.Source == Source));
export const GetRunByCid = (Cid: string) => GetRun(Run => Run.Members.some(Val => Val.Cid == Cid));

const GetSteps = (Run: Run): Step[] => Titles[Run.Vin ? "Vin" : "Dropoff"].map((Title, Index) => {
    const RequiredProgress = Index == 1 ? Math.max(TierConfigs[Run.Class].Trackers, 1) : 1;
    return { Title, RequiredProgress, Progress: Run.Step > Index + 1 ? RequiredProgress : Index == 1 ? Run.Tracker.Hacked : 0 };
});

export const GetRunState = (Run: Run | undefined, Cid: string) => Run ? {
    Id: Run.Id,
    Vehicle: Run.Vehicle,
    VehicleLabel: Run.VehicleLabel,
    Class: Run.Class,
    Vin: Run.Vin,
    Step: Run.Step,
    Steps: GetSteps(Run),
    EndsAt: Run.EndsAt,
    IsLeader: Run.Members[0].Cid == Cid,
    Members: Run.Members.map(({ Cid, Name }) => ({ Cid, Name })),
} : false;

const SetHud = (Source: number, Value: number) => emitNet("fw-hud:Client:SetHudValue", Source, exp["fw-hud"].GetHudId("Boosting"), Value);

const Sync = (Run: Run) => {
    const Steps = GetSteps(Run);
    Run.Members.forEach(({ Source }, Index) => {
        const Data: ClientRun = {
            Id: Run.Id,
            Class: Run.Class,
            VehicleLabel: Run.VehicleLabel,
            Vin: Run.Vin,
            Step: Run.Step,
            Steps,
            NetId: Run.NetId,
            Plate: Run.Plate,
            Area: Run.Area,
            Dropoff: Run.Step >= 3 && Run.Dropoff,
            Guards: Run.Guards,
            ScratchPrice: Run.ScratchPrice,
            IsLeader: Index == 0,
        };
        emitNet("fw-boosting:Client:SetRun", Source, Data);
        RefreshLaptops(Source);
    });
};

const SetStep = (Run: Run, Step: number) => {
    Run.Step = Step == 2 && TierConfigs[Run.Class].Trackers == 0 ? 3 : Step;
    Sync(Run);
};

const SetHacked = (Run: Run, Amount: number) => {
    const { Trackers } = TierConfigs[Run.Class];
    Run.Tracker.Hacker = 0;
    Run.Tracker.Cooldown = HackCooldown;
    Run.Tracker.Hacked = Math.max(0, Math.min(Trackers, Amount));
    for (const { Source } of Run.Members) SetHud(Source, Run.Tracker.Hacked / Trackers * 100);
    if (Run.Tracker.Hacked >= Trackers) SetStep(Run, 3); else Sync(Run);
};

// The build mixes the client and server types of these natives.
const GetPed = (Source: number): number => (GetPlayerPed as any)(String(Source));
const GetCoords = (Entity: number): number[] => (GetEntityCoords as any)(Entity);

const GetDistance = (Entity: number, { x, y, z }: Vector3Format) => {
    const [EntityX, EntityY, EntityZ] = GetCoords(Entity);
    return Math.hypot(EntityX - x, EntityY - y, EntityZ - z);
};

const IsNearCar = (Source: number, Run: Run) => {
    if (!DoesEntityExist(Run.Entity)) return false;
    const [x, y, z] = GetCoords(Run.Entity);
    return GetDistance(GetPed(Source), { x, y, z }) < 10.0;
};

const End = async (Run: Run, Status: Outcome, KeepVehicle = false) => {
    if (!Runs.delete(Run.Id)) return;
    if (Runs.size == 0 && Ticker) {
        clearInterval(Ticker);
        Ticker = undefined;
    }

    for (const { Source } of Run.Members) {
        emitNet("fw-boosting:Client:SetRun", Source, false);
        SetHud(Source, 0);
    }
    if (Status != "Scratched" && !KeepVehicle && DoesEntityExist(Run.Entity)) DeleteEntity(Run.Entity);
    await Sql("DELETE FROM `laptop_boosting` WHERE `id` = ?", [Run.Id]);

    // The crew shares half of the profit.
    const Share = Math.floor((Run.Reward - Run.BuyIn) / 2 / Math.max(Run.Members.length - 1, 1));

    for (const [Index, { Cid, Source }] of Run.Members.entries()) {
        const Booster = await GetBooster(Cid);
        const IsOwner = Index == 0;
        let Amount = 0, Xp = 0;

        if (Status == "Completed") {
            Amount = IsOwner ? Run.Reward : Share;
            Xp = IsOwner ? Run.Xp : Math.floor(Run.Xp / 2);
        } else if (Status == "Cancelled" && IsOwner) {
            Amount = Run.BuyIn;
        }

        Booster.Experience += Xp + (IsOwner && Status != "Failed" ? Run.Deposit : 0);
        if (IsOwner && (Status == "Completed" || Status == "Scratched")) Booster.ContractsDone++;
        if (IsOwner && Status == "Scratched") {
            Booster.WeekScratches = Date.now() - Booster.LastVinScratch >= Week ? 1 : Booster.WeekScratches + 1;
            Booster.LastVinScratch = Date.now();
        }

        await SaveBooster(Cid);
        await AddCrypto(Cid, Amount);
        await AddHistory(Cid, Status, Run.Class, Run.Vehicle, Amount, IsOwner && Status == "Failed" ? -Run.Deposit : Xp);

        Notify(Cid, "Boosting", {
            Completed: `Contract completed. You received ${Amount} GNE.`,
            Scratched: "VIN scratched. The car stays with the contract owner.",
            Cancelled: Amount > 0 ? `Contract cancelled. You got ${Amount} GNE back.` : "Contract cancelled.",
            Failed: "Contract failed.",
        }[Status]);
        RefreshLaptops(Source);
    }
};

// Members can leave, without its owner the contract is cancelled. The delay lets the core save a player
// who left the city first, that save would overwrite the refund.
const LeaveRun = (Run: Run, Member: Member) => {
    if (Run.Members[0] == Member) return setTimeout(() => End(Run, "Cancelled"), 5000);

    Run.Members = Run.Members.filter(Val => Val != Member);
    if (Run.Tracker.Hacker == Member.Source) Run.Tracker.Hacker = 0;
    emitNet("fw-boosting:Client:SetRun", Member.Source, false);
    SetHud(Member.Source, 0);
    Sync(Run);
};

const TickTracker = (Run: Run) => {
    const { Tracker } = Run;
    if (Tracker.Cooldown > 0) Tracker.Cooldown--;
    if (Tracker.Delay > 0 && --Tracker.Delay > 0) return;
    if (++Tracker.Seconds % PingInterval != 0) return;

    emitNet("fw-boosting:Client:CreateTrackerBlip", -1, GetCoords(Run.Entity));
    emitNet("fw-boosting:Client:TrackerSound", -1, Run.NetId);
};

const TickRun = (Run: Run) => {
    if (Date.now() > Run.EndsAt) return End(Run, "Failed");
    if (!DoesEntityExist(Run.Entity)) return;

    if (Run.Step <= 2) {
        if (Run.Tracker.Active) TickTracker(Run);
    } else if (Run.Step == 3) {
        if (GetDistance(Run.Entity, Run.Dropoff) < DropoffDistance) SetStep(Run, 4);
    } else if (Run.Step == 4 && !Run.Vin && GetDistance(Run.Entity, Run.Dropoff) < DropoffDistance) {
        const HasLeft = Run.Members.every(({ Source }) => GetDistance(GetPed(Source), Run.Dropoff) > LeaveDistance);
        if (HasLeft) End(Run, "Completed");
    }
};

const SpawnCar = async (Source: number, Vehicle: string, { x, y, z, w }: any) => {
    const Plate: string = await FW.Functions.GeneratePlate();
    const NetId: number = await FW.Functions.SpawnVehicle(Source, Vehicle, { x, y, z: z + 1.5, a: w }, false, Plate);
    const Entity = NetworkGetEntityFromNetworkId(NetId);
    SetVehicleDoorsLocked(Entity, 2);
    SetVehicleColours(Entity, GetRandom(0, 159), GetRandom(0, 159));
    return { Plate, NetId, Entity };
};

// The laptop group of the player, or just the player.
const GetCrew = (Player: any): { GroupId: number; Members: Member[] } => {
    const { source, citizenid, charinfo } = Player.PlayerData;
    const Group = exp["fw-laptop"].GetGroup(source);
    if (!Group) return { GroupId: 0, Members: [{ Cid: citizenid, Name: `${charinfo.firstname} ${charinfo.lastname}`, Source: source }] };

    const Members: Member[] = [];
    for (const { Cid, Name } of Group.Members) {
        const Target = FW.Functions.GetPlayerByCitizenId(Cid);
        if (Target) Members.push({ Cid, Name, Source: Target.PlayerData.source });
    }
    return { GroupId: Group.Id, Members };
};

const Starting = new Set<string>(); // members of a crew whose contract is being set up

const Start = async (Player: any, Cid: string, { Id, Vin }: { Id: number; Vin: boolean }, Source: number) => {
    const Crew = GetCrew(Player);
    if (Crew.Members[0].Cid != Cid) return Fail("Only the group leader can start a contract.");
    if (Crew.Members.some(Val => Starting.has(Val.Cid) || GetRunByCid(Val.Cid))) return Fail("Someone in your group is already working on a contract.");

    Crew.Members.forEach(Val => Starting.add(Val.Cid));
    try {
        const Row = await GetFreeContract(Id, Cid);
        if (!Row) return Fail("This contract isn't available anymore.");

        const Tier = TierConfigs[Row.class];
        if (Cops < Tier.MinCops) return Fail("This contract can't be started right now.");

        const Booster = await GetBooster(Cid);
        const Contract = ParseContract(Row, Cid, Booster, await GetScratchedAmounts());
        if (Vin && !Contract.ScratchAllowed) return Fail("This car can't be VIN scratched right now.");

        if (Date.now() - Booster.WeekStartTime >= Week) {
            Booster.WeekContracts = 0;
            Booster.WeekStartTime = Date.now();
        }
        if ((StartsThisRestart[Cid] || 0) >= TsunamiLimit || Booster.WeekContracts >= WeeklyLimit) return Fail("You reached your contract limit, try again later.");
        if (Contract.BuyIn > 0 && !await Player.Functions.RemoveCrypto("GNE", Contract.BuyIn)) return Fail(`You need ${Contract.BuyIn} GNE to start this contract.`);

        const Locations = BoostLocations.filter(Val => Val.Class == Row.class);
        const Location = Locations[GetRandom(0, Locations.length - 1)];
        let Car;
        try {
            Car = await SpawnCar(Source, Row.vehicle, Location.Vehicle);
        } catch (Err) {
            await AddCrypto(Cid, Contract.BuyIn);
            throw Err;
        }

        const Deposit = Booster.Experience >= RepDeposit ? RepDeposit : 0;
        Booster.Experience -= Deposit;
        Booster.WeekContracts++;
        StartsThisRestart[Cid] = (StartsThisRestart[Cid] || 0) + 1;

        const { x, y, z } = Location.Vehicle;
        const Run: Run = {
            ...Crew,
            ...Car,
            Id: Row.id,
            Class: Row.class,
            Vehicle: Row.vehicle,
            VehicleLabel: Contract.VehicleLabel,
            Vin: !!Vin,
            Xp: Row.xp,
            BuyIn: Contract.BuyIn,
            Deposit,
            ScratchPrice: Contract.ScratchPrice,
            Reward: GetRandom(...Tier.Reward),
            Step: 1,
            EndsAt: Date.now() + RunTime,
            Area: { x: x + GetRandom(-100, 100), y: y + GetRandom(-100, 100), z },
            Guards: Vin || Tier.AlwaysPeds ? Location.NPCs : [],
            Dropoff: Vin ? ScratchLocations[GetRandom(0, ScratchLocations.length - 1)].Coords : DropoffLocations[GetRandom(0, DropoffLocations.length - 1)],
            VinPaid: false,
            Tracker: { Active: false, Hacked: 0, Hacker: 0, Delay: 0, Cooldown: 0, Seconds: 0 },
        };
        Runs.set(Run.Id, Run);
        Ticker = Ticker || setInterval(() => Runs.forEach(TickRun), 1000);

        await Sql("UPDATE `laptop_boosting` SET `started` = 1 WHERE `id` = ?", [Run.Id]);
        await SaveBooster(Cid);
        Sync(Run);
        return Ok("Contract started. The search area is on your map.");
    } finally {
        Crew.Members.forEach(Val => Starting.delete(Val.Cid));
    }
};

export default () => {
    RegisterAction("Start", Start);

    RegisterAction("Cancel", async (_, Cid) => {
        const Run = GetRunByCid(Cid);
        if (!Run) return Fail("You're not working on a contract.");
        if (Run.Members[0].Cid != Cid) return Fail("Only the group leader can cancel the contract.");
        await End(Run, "Cancelled");
        return Ok();
    });

    FW.Functions.CreateCallback("fw-boosting:Server:StartHack", (Source: number, Cb: Function) => {
        const Run = GetRunBySource(Source);
        if (!Run || Run.Step != 2 || GetVehiclePedIsIn(GetPed(Source), false) != Run.Entity) return Cb({ Msg: "This car has no trackers." });
        if (Run.Tracker.Cooldown > 0) return Cb({ Msg: `Wait another ${Run.Tracker.Cooldown} seconds.` });
        if (Run.Tracker.Hacker) return Cb({ Msg: "Someone else is already hacking." });

        Run.Tracker.Hacker = Source;
        Cb({ Success: true, HackTypes: TierConfigs[Run.Class].HackTypes, HackTime: TierConfigs[Run.Class].HackTime });
    });

    FW.Functions.CreateUsableItem("hacking_device", async (Source: number, Item: any) => {
        const Player = FW.Functions.GetPlayer(Source);
        if (Player && await Player.Functions.GetItemBySlot(Item.Slot)) emitNet("fw-boosting:Client:UseHackingDevice", Source);
    });

    FW.RegisterServer("fw-boosting:Server:FinishHack", (Source: number, Success: boolean) => {
        const Run = GetRunBySource(Source);
        if (!Run || Run.Step != 2 || Run.Tracker.Hacker != Source) return;

        if (!Success) {
            Run.Tracker.Delay = 0;
            return SetHacked(Run, Run.Tracker.Hacked - TierConfigs[Run.Class].HackFail);
        }

        const Delay = GetRandom(2, 12);
        Run.Tracker.Delay += Delay;
        FW.Functions.GetPlayer(Source)?.Functions.Notify(`Tracker delayed by ${Delay} seconds.`);
        SetHacked(Run, Run.Tracker.Hacked + 1);
    });

    // The alarm goes off: from now on the car sends its location to the police.
    onNet("fw-boosting:Server:StartTracker", () => {
        const Run = GetRunBySource(source);
        if (!Run || Run.Tracker.Active || !IsNearCar(source, Run)) return;
        Run.Tracker.Active = true;
        Run.Tracker.Cooldown = HackCooldown + 30;
        emitNet("fw-boosting:Client:AlarmTriggered", source);
    });

    FW.RegisterServer("fw-boosting:Server:CarStolen", (Source: number) => {
        const Run = GetRunBySource(Source);
        if (Run && Run.Step == 1 && IsNearCar(Source, Run)) SetStep(Run, 2);
    });

    onNet("fw-boosting:Server:ConfirmVINOrder", async () => {
        const Source = source;
        const Run = GetRunBySource(Source);
        if (!Run || Run.Members[0].Source != Source || !Run.Vin || Run.Step != 4 || Run.VinPaid) return;

        Run.VinPaid = true;
        const Player = FW.Functions.GetPlayer(Source);
        if (!await Player.Functions.RemoveCrypto("GNE", Run.ScratchPrice)) {
            Run.VinPaid = false;
            Player.Functions.Notify("You don't have enough GNE.", "error");
        }
        emitNet("fw-boosting:Client:ConfirmOrder", Source, Run.VinPaid);
    });

    FW.RegisterServer("fw-boosting:Server:VinWiped", (Source: number) => {
        const Run = GetRunBySource(Source);
        if (Run && Run.Members[0].Source == Source && Run.Step == 4 && Run.VinPaid) SetStep(Run, 5);
    });

    FW.RegisterServer("fw-boosting:Server:ScratchVin", async (Source: number, Mods: any) => {
        const Run = GetRunBySource(Source);
        if (!Run || Run.Members[0].Source != Source || !Run.Vin || Run.Step != 5 || !IsNearCar(Source, Run)) return;

        Run.Step = 6; // once
        const { Cid } = Run.Members[0];
        await Sql("INSERT INTO `player_vehicles` (`citizenid`, `vehicle`, `plate`, `vinnumber`, `state`, `mods`, `vinscratched`) VALUES (?, ?, ?, ?, 'out', ?, 1)", [
            Cid, Run.Vehicle, Run.Plate, await FW.Functions.GenerateVin(), JSON.stringify(Mods)
        ]);
        await Sql("INSERT INTO `vehicles_ownership` (`seller`, `buyer`, `plate`, `price`, `timestamp`) VALUES (?, ?, ?, 0, ?)", ["Darell Hensbergen", Cid, Run.Plate, Date.now()]);
        await End(Run, "Scratched");
    });

    // Server events of other resources
    on("fw-police:SetCopCount", (Amount: number) => Cops = Amount);

    on("fw-boosting:Server:OnImpound", (Plate: string) => {
        const Run = GetRun(Val => Val.Plate == Plate?.trim());
        if (Run) End(Run, "Cancelled", true);
    });

    on("fw-laptop:Server:Groups:Left", (GroupId: number, Cid: string) => {
        const Run = GetRunByCid(Cid);
        if (Run && Run.GroupId == GroupId) LeaveRun(Run, Run.Members.find(Val => Val.Cid == Cid)!);
    });

    const OnLeave = () => {
        const Run = GetRunBySource(source);
        if (Run) LeaveRun(Run, Run.Members.find(Val => Val.Source == source)!);
    };
    on("playerDropped", OnLeave);
    onNet("fw-boosting:Server:Leave", OnLeave);

    on("onResourceStop", (Resource: string) => {
        if (Resource == GetCurrentResourceName()) Runs.forEach(Run => DoesEntityExist(Run.Entity) && DeleteEntity(Run.Entity));
    });
};

exp("IsBoostingVehicle", (Plate: string) => !!Plate && !!GetRun(Run => Run.Plate == Plate.trim()));
