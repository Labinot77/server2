export type VehicleClass = "S+" | "S" | "A+" | "A" | "B" | "C" | "D" | "E"

export interface BoosterData {
    Experience: number; // Total experience
    WeekContracts: number; // Amount of contracts past 7 days
    WeekScratches: number; // Amount of vin scratches past 7 days
    WeekStartTime: number; // Time of the 7 days.
    ContractsDone: number;
    LastVinScratch: number;
    Cards?: any[]; // false (face down) or the contract that was in it
    NextAt?: number; // 0 = no card of this drop opened yet
}
