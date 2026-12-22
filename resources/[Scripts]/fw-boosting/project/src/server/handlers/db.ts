import { exp } from "../../shared/utils";
import { FW } from "../server";
import { BoosterData, VehicleClass } from "../types";

export const Sql = async (Query: string, Params: any[] = []): Promise<any> => await exp["ghmattimysql"].executeSync(Query, Params);

export const InitDatabase = async () => {
    await Sql(`CREATE TABLE IF NOT EXISTS \`laptop_boosting_history\` (
        \`id\` int(11) NOT NULL AUTO_INCREMENT,
        \`cid\` varchar(50) NOT NULL,
        \`kind\` varchar(16) NOT NULL,
        \`status\` varchar(16) NOT NULL,
        \`class\` varchar(4) NOT NULL,
        \`vehicle\` varchar(64) NOT NULL,
        \`amount\` int(11) NOT NULL DEFAULT 0,
        \`xp\` int(11) NOT NULL DEFAULT 0,
        \`time\` bigint(20) NOT NULL,
        PRIMARY KEY (\`id\`),
        KEY \`cid\` (\`cid\`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);

    // Contracts that were running when the server stopped can be started again.
    await Sql("UPDATE `laptop_boosting` SET `started` = 0 WHERE `started` = 1");

    // Bids of the old auctions go back, those contracts are for sale at their start bid now.
    const Bids = await Sql("SELECT `bidder`, `bid` FROM `laptop_boosting` WHERE `auction` = 1 AND `bid` > 0");
    await Sql("UPDATE `laptop_boosting` SET `bid` = 0, `bidder` = '1001' WHERE `bid` > 0");
    for (const { bidder, bid } of Bids) await AddCrypto(bidder, bid);
};

// Every booster is loaded once and kept in memory: changes are instant, so two requests can't overwrite each other.
const Boosters: { [key: string]: Promise<BoosterData> } = {};

const LoadBooster = async (Cid: string): Promise<BoosterData> => {
    const Result = await Sql("SELECT `boosting` FROM `laptop_data` WHERE `cid` = ?", [Cid]);
    if (!Result[0]) await Sql("INSERT INTO `laptop_data` (`cid`) VALUES (?)", [Cid]);

    return {
        Experience: 0,
        ContractsDone: 0,
        WeekContracts: 0,
        WeekScratches: 0,
        WeekStartTime: Date.now(),
        LastVinScratch: 0,
        ...JSON.parse(Result[0]?.boosting || "{}"),
    };
};

export const GetBooster = (Cid: string) => Boosters[Cid] = Boosters[Cid] || LoadBooster(Cid);

export const SaveBooster = async (Cid: string) =>
    Sql("UPDATE `laptop_data` SET `boosting` = ? WHERE `cid` = ?", [JSON.stringify(await GetBooster(Cid)), Cid]);

export const AddCrypto = async (Cid: string, Amount: number) => {
    if (Amount <= 0) return;

    const Player = FW.Functions.GetPlayerByCitizenId(Cid);
    if (Player) return Player.Functions.AddCrypto("GNE", Amount);

    const Result = await Sql("SELECT `money` FROM `players` WHERE `citizenid` = ?", [Cid]);
    if (!Result[0]) return;

    const Money = JSON.parse(Result[0].money);
    Money.crypto.GNE = (Money.crypto.GNE || 0) + Amount;
    await Sql("UPDATE `players` SET `money` = ? WHERE `citizenid` = ?", [JSON.stringify(Money), Cid]);
};

type HistoryStatus = "Completed" | "Scratched" | "Failed" | "Cancelled" | "Declined" | "Expired" | "Transferred" | "Received" | "Sold" | "Bought";

export const AddHistory = (Cid: string, Status: HistoryStatus, Class: VehicleClass, Vehicle: string, Amount = 0, Xp = 0) =>
    Sql("INSERT INTO `laptop_boosting_history` (`cid`, `kind`, `status`, `class`, `vehicle`, `amount`, `xp`, `time`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)", [
        Cid, Status == "Sold" || Status == "Bought" ? "market" : "contract", Status, Class, Vehicle, Amount, Xp, Date.now()
    ]);
