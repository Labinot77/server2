import { VehicleClass } from "../server/types";
import { Vector3Format } from "./classes/math";

export interface Contract {
    Id: number;
    Class: VehicleClass;
    Vehicle: string;
    VehicleLabel: string;
    Contractor: string;
    BuyIn: number;
    Reward: [number, number];
    Xp: number;
    Trackers: number;
    MinCops: number;
    Expire: number;
    Started: boolean;
    ScratchAllowed: boolean;
    ScratchPrice: number;
    Listed: boolean;
    Price: number;
    Seller: string;
    IsMine: boolean;
}

export interface Step {
    Title: string;
    Progress: number;
    RequiredProgress: number;
}

// What the crew's clients know about the running contract.
export interface ClientRun {
    Id: number;
    Class: VehicleClass;
    VehicleLabel: string;
    Vin: boolean;
    Step: number;
    Steps: Step[];
    NetId: number;
    Plate: string;
    Area: Vector3Format;
    Dropoff: Vector3Format | false; // known from step 3
    Guards: Vector3Format[];
    ScratchPrice: number;
    IsLeader: boolean;
}
