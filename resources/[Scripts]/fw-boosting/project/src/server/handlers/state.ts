import { DropSize, ExperienceClasses, MaxContractsAllowed, MaxPrice, SpecialClasses, TierConfigs, VinLimit } from "../../shared/config";
import { Contract } from "../../shared/types";
import { BoostVehicles, UnscratchableVehicles } from "../../shared/vehicleClasses";
import { exp } from "../../shared/utils";
import { FW } from "../server";
import { BoosterData } from "../types";
import { GetRunByCid, GetRunState } from "./boost";
import { GetBooster, Sql } from "./db";

export const Week = 1000 * 60 * 60 * 24 * 7;

type Reply = { Success: boolean; Msg?: string };
export const Fail = (Msg: string): Reply => ({ Success: false, Msg });
export const Ok = (Msg?: string): Reply => ({ Success: true, Msg });

// Vehicles by model, plus how many of them may be VIN scratched.
const VehicleConfigs = new Map(BoostVehicles.map(Val => [Val.Vehicle, Val]));

export const GetVehicleLabel = (Vehicle: string): string => FW.Shared.HashVehicles[GetHashKey(Vehicle)]?.Name || Vehicle;

export const IsScratchable = (Booster: BoosterData, Vehicle: string, Scratched: number) => {
    if (Booster.ContractsDone == 0 || UnscratchableVehicles.includes(Vehicle)) return false;
    if (Booster.WeekScratches >= VinLimit && Date.now() - Booster.LastVinScratch < Week) return false;

    const Config = VehicleConfigs.get(Vehicle);
    return !!Config && Config.Class != "D" && Scratched < Config.TotalScratchesAvailable;
};

export const GetScratchedAmounts = async (): Promise<{ [key: string]: number }> => {
    const Result = await Sql("SELECT `vehicle`, COUNT(*) AS `amount` FROM `player_vehicles` WHERE `vinscratched` = 1 GROUP BY `vehicle`");
    return Object.fromEntries(Result.map((Row: any) => [Row.vehicle, Row.amount]));
};

export const ParseContract = (Row: any, Cid: string, Booster: BoosterData, Scratched: { [key: string]: number }): Contract => {
    const Tier = TierConfigs[Row.class];
    const Price = Math.floor((FW.Shared.HashVehicles[GetHashKey(Row.vehicle)]?.Price || 0) / 1800);

    return {
        Id: Row.id,
        Class: Row.class,
        Vehicle: Row.vehicle,
        VehicleLabel: GetVehicleLabel(Row.vehicle),
        Contractor: Row.contractor,
        BuyIn: Booster.ContractsDone > 0 ? Tier.BuyIn : 0, // the first contract is free
        Reward: Tier.Reward,
        Xp: Row.xp,
        Trackers: Tier.Trackers,
        MinCops: Tier.MinCops,
        Expire: Row.expire,
        Started: Row.started == 1,
        ScratchAllowed: IsScratchable(Booster, Row.vehicle, Scratched[Row.vehicle] || 0),
        ScratchPrice: Math.max(Price - Price % 5, 5),
        Listed: Row.auction == 1,
        Price: Row.start_bid,
        Seller: Row.auction == 1 ? Row.seller : "",
        IsMine: Row.cid == Cid,
    };
};

// New face-down cards when the timer of the last drop has passed.
export const RefreshCards = (Booster: BoosterData) => {
    if (Booster.Cards && (!Booster.NextAt || Date.now() < Booster.NextAt)) return;
    Booster.Cards = new Array(DropSize).fill(false);
    Booster.NextAt = 0;
};

const Levels = ExperienceClasses.map(({ Class, Experience }) => ({
    Class,
    Xp: Experience,
    BuyIn: TierConfigs[Class].BuyIn,
    Reward: TierConfigs[Class].Reward,
    Trackers: TierConfigs[Class].Trackers,
    MinCops: TierConfigs[Class].MinCops,
    Special: SpecialClasses.includes(Class),
}));

const GetLevel = (Xp: number) => {
    const Index = Math.max(ExperienceClasses.filter(Val => Xp >= Val.Experience).length - 1, 0);
    const Current = ExperienceClasses[Index], Next = ExperienceClasses[Index + 1];
    return { Class: Current.Class, Next: Next ? Next.Class : false, Xp, From: Current.Experience, To: (Next || Current).Experience };
};

export const GetState = async (Source: number, Player: any) => {
    const Cid = Player.PlayerData.citizenid;
    const Booster = await GetBooster(Cid);
    const [Rows, Scratched] = await Promise.all([
        Sql("SELECT * FROM `laptop_boosting` WHERE (`cid` = ? OR `auction` = 1) AND (`expire` > ? OR `started` = 1) ORDER BY `expire` ASC", [Cid, Date.now()]),
        GetScratchedAmounts(),
    ]);
    const Contracts: Contract[] = Rows.map((Row: any) => ParseContract(Row, Cid, Booster, Scratched));
    const Group = exp["fw-laptop"].GetGroup(Source);
    RefreshCards(Booster);

    return {
        Now: Date.now(),
        Cid,
        Balance: Player.PlayerData.money.crypto.GNE || 0,
        ContractsDone: Booster.ContractsDone,
        Level: GetLevel(Booster.Experience),
        Levels,
        Cards: Booster.Cards,
        NextAt: Booster.NextAt,
        Contracts: Contracts.filter(Val => Val.IsMine),
        Market: Contracts.filter(Val => Val.Listed),
        Group: Group && { Members: Group.Members, IsLeader: Group.Members[0].Cid == Cid },
        Run: GetRunState(GetRunByCid(Cid), Cid),
        MaxContracts: MaxContractsAllowed,
        MaxPrice,
    };
};

type Handler = (Player: any, Cid: string, Data: any, Source: number) => Promise<Reply> | Reply;

// One action per player at a time: a double click can't start, buy or open anything twice.
const Busy = new Set<string>();

export const RegisterAction = (Name: string, Run: Handler) => {
    FW.Functions.CreateCallback(`fw-boosting:Server:${Name}`, async (Source: number, Cb: Function, Data: any) => {
        const Player = FW.Functions.GetPlayer(Source);
        if (!Player || !exp["fw-laptop"].HasVPN(Source)) return Cb(Fail("You need a working VPN."));

        const Cid = Player.PlayerData.citizenid;
        if (Busy.has(Cid)) return Cb(Fail("One moment, still busy."));
        Busy.add(Cid);

        let Result: Reply;
        try {
            Result = await Run(Player, Cid, Data || {}, Source);
        } catch (Err) {
            console.error(`[Boosting]: ${Name} failed`, Err);
            Result = Fail("Something went wrong, try again.");
        }
        Busy.delete(Cid);

        Cb({ ...Result, State: await GetState(Source, FW.Functions.GetPlayer(Source) || Player) });
    });
};

// Laptops that are open reload the app.
export const RefreshLaptops = (Target: number = -1) => emitNet("fw-boosting:Client:Update", Target);

export const Notify = (Cid: string, Title: string, Text: string) => {
    const Player = FW.Functions.GetPlayerByCitizenId(Cid);
    if (Player) emitNet("fw-phone:Client:Notification", Player.PlayerData.source, `boosting-${Date.now()}`, "fas fa-car", ["white", "#0f766e"], Title, Text);
};

export const RegisterStateCallbacks = () => {
    FW.Functions.CreateCallback("fw-boosting:Server:GetState", async (Source: number, Cb: Function) => {
        const Player = FW.Functions.GetPlayer(Source);
        Cb(Player ? await GetState(Source, Player) : false);
    });

    FW.Functions.CreateCallback("fw-boosting:Server:GetHistory", async (Source: number, Cb: Function) => {
        const Player = FW.Functions.GetPlayer(Source);
        if (!Player) return Cb([]);

        const Rows = await Sql("SELECT * FROM `laptop_boosting_history` WHERE `cid` = ? ORDER BY `id` DESC LIMIT 100", [Player.PlayerData.citizenid]);
        Cb(Rows.map((Row: any) => ({
            Id: Row.id,
            Kind: Row.kind,
            Status: Row.status,
            Class: Row.class,
            Vehicle: Row.vehicle,
            VehicleLabel: GetVehicleLabel(Row.vehicle),
            Amount: Row.amount,
            Xp: Row.xp,
            Time: Row.time,
        })));
    });
};
