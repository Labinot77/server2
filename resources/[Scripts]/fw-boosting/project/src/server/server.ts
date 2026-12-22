import { exp } from "../shared/utils";
export const FW = exp["fw-core"].GetCoreObject();

import { InitDatabase } from "./handlers/db";
import InitContracts, { ExpireContracts } from "./handlers/contracts";
import InitMarket from "./handlers/market";
import InitBoost from "./handlers/boost";
import InitGarage from "./handlers/garage";
import { RegisterStateCallbacks } from "./handlers/state";

setImmediate(async () => {
    await InitDatabase();

    RegisterStateCallbacks();
    InitContracts();
    InitMarket();
    InitBoost();
    InitGarage();

    setInterval(ExpireContracts, 1000 * 60);
});
