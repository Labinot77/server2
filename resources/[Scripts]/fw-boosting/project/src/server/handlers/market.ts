import { MaxContractsAllowed, MaxPrice } from "../../shared/config";
import { CountContracts, GetFreeContract } from "./contracts";
import { AddCrypto, AddHistory, Sql } from "./db";
import { Fail, GetVehicleLabel, Notify, Ok, RefreshLaptops, RegisterAction } from "./state";

export default () => {
    RegisterAction("Sell", async (Player, Cid, { Id, Price }) => {
        Price = Math.floor(Number(Price));
        if (!(Price >= 1 && Price <= MaxPrice)) return Fail(`The price must be between 1 and ${MaxPrice} GNE.`);

        const Row = await GetFreeContract(Id, Cid);
        if (!Row) return Fail("This contract isn't available anymore.");

        const { firstname, lastname } = Player.PlayerData.charinfo;
        await Sql("UPDATE `laptop_boosting` SET `auction` = 1, `start_bid` = ?, `seller` = ? WHERE `id` = ?", [Price, `${firstname} ${lastname}`, Row.id]);
        RefreshLaptops();
        return Ok("Your contract is on the market.");
    });

    RegisterAction("Unsell", async (_, Cid, { Id }) => {
        const { affectedRows } = await Sql("UPDATE `laptop_boosting` SET `auction` = 0 WHERE `id` = ? AND `cid` = ? AND `auction` = 1", [Number(Id) || 0, Cid]);
        if (!affectedRows) return Fail("This contract isn't on the market anymore.");
        RefreshLaptops();
        return Ok("Your contract is off the market.");
    });

    RegisterAction("Buy", async (Player, Cid, { Id, Price }) => {
        const [Row] = await Sql("SELECT * FROM `laptop_boosting` WHERE `id` = ? AND `auction` = 1 AND `expire` > ?", [Number(Id) || 0, Date.now()]);
        if (!Row) return Fail("Someone else was faster, or it was taken off the market.");
        if (Row.cid == Cid) return Fail("This is your own contract.");
        if (Row.start_bid != Price) return Fail("The price has changed.");
        if (await CountContracts(Cid) >= MaxContractsAllowed) return Fail(`You can't hold more than ${MaxContractsAllowed} contracts.`);
        if (!await Player.Functions.RemoveCrypto("GNE", Price)) return Fail("You don't have enough GNE.");

        // Only the first buyer gets it, at the price they saw.
        const { affectedRows } = await Sql("UPDATE `laptop_boosting` SET `cid` = ?, `auction` = 0 WHERE `id` = ? AND `cid` = ? AND `auction` = 1 AND `start_bid` = ?", [Cid, Row.id, Row.cid, Price]);
        if (!affectedRows) {
            await AddCrypto(Cid, Price);
            return Fail("Someone else was faster, or it was taken off the market.");
        }

        await AddCrypto(Row.cid, Price);
        await AddHistory(Cid, "Bought", Row.class, Row.vehicle, -Price);
        await AddHistory(Row.cid, "Sold", Row.class, Row.vehicle, Price);
        Notify(Row.cid, "Contract sold", `${GetVehicleLabel(Row.vehicle)} for ${Price} GNE.`);
        RefreshLaptops();
        return Ok("The contract is yours.");
    });
};
