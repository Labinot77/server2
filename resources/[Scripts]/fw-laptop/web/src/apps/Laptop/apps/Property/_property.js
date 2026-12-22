import { HouseClasses, HouseTiersLabels } from "../../../../config";
import { Notify } from "../../../../utils/Utils";
import { Call } from "../components/AppHelpers";

export const Categories = [["All", "All"], ["housing", "Homes"], ["warehouse", "Warehouses"], ["store", "Stores"], ["office", "Offices"]];
const CategoryLabels = { housing: "Home", warehouse: "Warehouse", store: "Store", office: "Office" };

export const CategoryLabel = House => CategoryLabels[House.Category] || "Property";
export const ClassLabel = House => HouseClasses[House.Class] || "Unknown";
export const Interiors = House => HouseTiersLabels[House.Class] || [];

// Walk-in homes (Mlo) are real buildings, their tier means nothing.
export const InteriorLabel = House => House.Mlo ? "Walk-in home" : Interiors(House).find(([Tier]) => Tier == House.Tier)?.[1] || "Not set";

export const ZoneLabel = House => House.Zone && House.Zone != "NULL" ? House.Zone : "San Andreas";
export const DistanceLabel = House => House.Distance < 1000 ? `${Math.round(House.Distance)} m` : `${(House.Distance / 1000).toFixed(1)} km`;
export const PlaceLabel = House => `${ZoneLabel(House)} · ${DistanceLabel(House)}`;

export const SetGPS = async ({ x, y }) => {
    const Ok = await Call("Property/SetGPS", { x, y });
    if (!Ok) Notify("Property", "Couldn't set the GPS.");
    return !!Ok;
};
