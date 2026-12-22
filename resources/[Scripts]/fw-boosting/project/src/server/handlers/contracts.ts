import { ClassChances, ContractLifetime, DropCooldown, ExperienceClasses, MaxContractsAllowed, SpecialClasses } from "../../shared/config";
import { ContractNames } from "../../shared/contractNames";
import { BoostVehicles } from "../../shared/vehicleClasses";
import { FW } from "../server";
import { VehicleClass } from "../types";
import { AddHistory, GetBooster, SaveBooster, Sql } from "./db";
import { Fail, GetScratchedAmounts, Notify, Ok, ParseContract, RefreshCards, RefreshLaptops, RegisterAction } from "./state";

const Pick = <T>(List: T[]): T => List[Math.floor(Math.random() * List.length)];

// Your own class or the one below. Special classes never come from cards: those players get the highest normal ones.
const GetRandomClass = (Experience: number): { Class: VehicleClass; Xp: number } => {
    const Classes = ExperienceClasses.filter((Val, Index) => (Index == 0 || Experience >= Val.Experience) && !SpecialClasses.includes(Val.Class));
    const Current = Classes[Classes.length - 1].Class, Previous = (Classes[Classes.length - 2] || Classes[0]).Class;
    const Class = Math.random() * (ClassChances[Current] + ClassChances[Previous]) < ClassChances[Current] ? Current : Previous;
    return { Class, Xp: Class == Current ? 4 : 1 };
};

const GetRandomVehicle = (Class: VehicleClass): string => {
    const Vehicles = BoostVehicles.filter(Val => Val.Class == Class && FW.Shared.HashVehicles[GetHashKey(Val.Vehicle)]);
    return Vehicles.length > 0 ? Pick(Vehicles).Vehicle : "dloader";
};

export const CountContracts = async (Cid: string): Promise<number> =>
    (await Sql("SELECT COUNT(*) AS `amount` FROM `laptop_boosting` WHERE `cid` = ?", [Cid]))[0].amount;

// A contract that isn't running or for sale.
export const GetFreeContract = async (Id: number, Cid: string) =>
    (await Sql("SELECT * FROM `laptop_boosting` WHERE `id` = ? AND `cid` = ? AND `started` = 0 AND `auction` = 0 AND `expire` > ?", [Number(Id) || 0, Cid, Date.now()]))[0];

export const ExpireContracts = async () => {
    const Now = Date.now();
    const Expired = await Sql("SELECT `cid`, `class`, `vehicle` FROM `laptop_boosting` WHERE `started` = 0 AND `expire` < ?", [Now]);
    if (Expired.length == 0) return;

    await Sql("DELETE FROM `laptop_boosting` WHERE `started` = 0 AND `expire` < ?", [Now]);
    for (const Row of Expired) await AddHistory(Row.cid, "Expired", Row.class, Row.vehicle);
    RefreshLaptops();
};

export default () => {
    RegisterAction("OpenCard", async (_, Cid, { Index }) => {
        const Booster = await GetBooster(Cid);
        RefreshCards(Booster);

        if (Booster.Cards![Index] !== false) return Fail("This card is already open.");
        if (await CountContracts(Cid) >= MaxContractsAllowed) return Fail(`You can't hold more than ${MaxContractsAllowed} contracts.`);

        const { Class, Xp } = GetRandomClass(Booster.Experience);
        const Row = {
            cid: Cid,
            class: Class,
            contractor: Pick(ContractNames),
            vehicle: GetRandomVehicle(Class),
            xp: Xp,
            expire: Date.now() + ContractLifetime,
        };
        const { insertId } = await Sql("INSERT INTO `laptop_boosting` (`cid`, `class`, `contractor`, `vehicle`, `xp`, `expire`) VALUES (?, ?, ?, ?, ?, ?)", Object.values(Row));

        Booster.Cards![Index] = ParseContract({ ...Row, id: insertId }, Cid, Booster, await GetScratchedAmounts());
        Booster.NextAt = Booster.NextAt || Date.now() + DropCooldown;
        await SaveBooster(Cid);
        return Ok();
    });

    RegisterAction("Decline", async (_, Cid, { Id }) => {
        const Row = await GetFreeContract(Id, Cid);
        if (!Row) return Fail("This contract isn't available anymore.");

        await Sql("DELETE FROM `laptop_boosting` WHERE `id` = ?", [Row.id]);
        await AddHistory(Cid, "Declined", Row.class, Row.vehicle);
        return Ok("Contract declined.");
    });

    RegisterAction("Transfer", async (_, Cid, Data) => {
        const Target = FW.Functions.GetPlayerByCitizenId(String(Data.Cid || "").trim());
        if (!Target) return Fail("Nobody with that citizen ID is in the city.");

        const TargetCid = Target.PlayerData.citizenid;
        if (TargetCid == Cid) return Fail("This contract is already yours.");
        if (await CountContracts(TargetCid) >= MaxContractsAllowed) return Fail("They can't hold any more contracts.");

        const Row = await GetFreeContract(Data.Id, Cid);
        if (!Row) return Fail("This contract isn't available anymore.");

        await Sql("UPDATE `laptop_boosting` SET `cid` = ? WHERE `id` = ?", [TargetCid, Row.id]);
        await AddHistory(Cid, "Transferred", Row.class, Row.vehicle);
        await AddHistory(TargetCid, "Received", Row.class, Row.vehicle);
        Notify(TargetCid, "Boosting", `You received a class ${Row.class} contract.`);
        RefreshLaptops(Target.PlayerData.source);
        return Ok("Contract given away.");
    });
};
