# fw-apartments

Furnished units in `np_4.0_housing_apartments_encrypted` (2 towers × 11 floors × 12 = 264 units, coordinates generated from the MLO in `config/sh_apartments.lua`), plus a moving elevator in each tower.

## Units
- A character that loads gets a **random free unit**. It's freed again when the player leaves or crashes (`playerDropped`), logs out (Sleep) or switches character. Which unit is free is only tracked in memory.
- Units are **furnished**: the map's `3dp_apt_room_default` (kitchen, bathroom, carpet) is placed in every unit of your floor near you (`client/cl_rooms.lua`). While a unit is yours it's a fw-housing virtual house, so **F1 > Decorate** still works for extra props, wardrobes and **one safe** (`prop_ld_int_safe_01`, Decorate > Storage; the stash). Other storage models and a second safe are refused by the editor and the server.
- **Tablet** (`hei_prop_dlc_tablet`, `Config.Tablet`): furniture the owner moves (and rotates) with **F1 > Decorate**. A unit without one gets it upright on the wall by the door; it can't be placed from the catalogue, and if it's deleted it comes back there. **Use tablet** zooms in on a portrait page (`html/tablet.html`). The owner gives and removes keys and sets, per keyholder, **Keys** (door), **Stash** (safe) and **Wardrobe**, and picks the wall colour. It uses the fw-housing tablet callbacks, so everything is checked on the server (owner only) and saved with the apartment.
- Furniture is saved per character relative to the room (tables `apartment_furniture` and `apartment_profiles`, created on start), so it comes back in the same spots in whatever unit you get next.
- Each unit's door (fw-doors `APT_<unit>`) is locked when you get the unit. The owner and keyholders can open it.
- Each unit has a PolyZone. `exports['fw-apartments']:IsInApartment()` hides **Place Garage** in fw-menu while you're inside one.
- **Wall colour** (only the walls, 16 colours, `Config.WallColors`): the furnished room's plaster (`3dp_apt_plaster02_d`) and the unit walls of the shell are recoloured (fw-housing Surfaces). No props are placed. The shell's unit walls have their own texture `3dp_apt_unit_wall` (a copy of `3dp_concrete01_d`, added to the map's `3dp_apt_lobby_shell.ydr` and `3dp_apt_txd.ytd`), so hallways never change. Original map files: `[local]/_backup_fw-apartments_2026-12-14/map_originals`.
- **Bathroom**, beside the shower (`Config.Bathroom`): **Wardrobe** and **Log out**, for the owner and keyholders with the Wardrobe permission.

## Elevator
- One per tower. The car is the MLO's own `3dp_apt_elevator` (the map doesn't place it). It moves up and down the shaft at `Config.Elevator.Speed`; the server owns where it is and its queue, so everyone sees the same car.
- **Doors:** the MLO's own landing door leaves, slid by the script: they open when the car is on that floor and you're within `DoorRange` (3 m), and close otherwise.
- **Riding:** going up, the car pushes you with collision and you can walk around inside. Going down you're attached to its floor where you stand (`Config.Elevator.CarBox`) until it stops, so you don't float.
- **Floor panel** inside the car (fw-dui page `html/panel.html`): the camera zooms in, click a floor (ESC / right click leaves). If it sits off: stand at it, `/duieditor`, Save (fw-dui `Config.Models['3dp_apt_elevator']`).
- **Call elevator**: an interaction beside the landing doors on every floor of both towers (`Config.Elevator.Call`, stairwell coordinates).

## Commands
`/apartment` shows your unit, and `/aptstatus` (admin) shows total, occupied and available units.

## Check in-game (not tested in-game yet)
- **Car.** If the car sits a few centimetres off, tune `Config.Elevator.Car` (stairwell coordinates).
- **Tablet.** If its first spot is off the wall, tune `Config.Tablet.Wall` (or just move it in Decorate); if its screen sits off, `/duieditor` on it.
- **Bathroom point.** If it isn't right beside the shower, tune `Config.Bathroom`.
- **Partition wall colour.** If a hallway wall changes colour too, remove `Surfaces` from the def in `server/sv_main.lua`.

## Changed in other resources
- fw-housing: `server/sv_virtual.lua` (virtual houses) plus small hooks in `_sv_main.lua`, `sv_mlo.lua`, `sv_tablet.lua`, `client/cl_mlo.lua`, `client/cl_mlo_decorate.lua` and `config/sh_mlo.lua` (safe storage, Wardrobe permission).
- fw-characters: units aren't listed as house spawns.
- fw-phone: units aren't listed in the Housing app.
- fw-menu: no Place Garage inside a unit.
- fw-dui: the elevator panel and tablet screens in `Config.Models`, `Auto = 'top-portrait'` in `client/cl_geometry.lua`.
- interact + fw-menu: a point with more than one option shows one prompt; E opens its options in the fw-menu radial (`exports['fw-menu']:OpenCustom`).

The originals are in `resources/[local]/_backup_fw-apartments_2026-12-14`.
