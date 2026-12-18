export const FW = global.exports['fw-core'].GetCoreObject();
import './creation';
import './race';
import { CurrentRace } from './race';

// todo: remove this
on("onResourceStart", () => {
    global.exports['fw-ui'].SendUIMessage("Racing", "SetHud", {
        Visible: false
    });
});

global.exports("IsNitrousAllowed", () => {
    if (!CurrentRace) return true;
    return CurrentRace.Settings.AllowNitrous;
})