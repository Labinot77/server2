# fw-apartments

Empty units in `np_4.0_housing_apartments_encrypted` (2 towers × 11 floors × 12 = 264 units, coordinates generated from the MLO in `config/sh_apartments.lua`), plus a moving elevator in each tower.

## Units
- A character that loads gets a **random free unit**. It's freed again when the player leaves or crashes (`playerDropped`), logs out (Sleep) or switches character. Which unit is free is only tracked in memory.
- Units are **empty shells**. While a unit is yours it's a fw-housing virtual house, so you can use **F1 > Decorate** (place props), the **tablet**, which you place yourself (Decorate > Storage, one per character; wall colour, keyholders, upgrades), and storage crates and wardrobes.
- Furniture is saved per character relative to the room (tables `apartment_furniture` and `apartment_profiles`, created on start), so it comes back in the same spots in whatever unit you get next.
- Each unit's door (fw-doors `APT_<unit>`) is locked when you get the unit. The owner and keyholders can open it.
- Each unit has a PolyZone. `exports['fw-apartments']:IsInApartment()` hides **Place Garage** in fw-menu while you're inside one.
- **Colours** (tablet: Walls, Floor, Ceiling, each on its own): the shell's concrete texture is shared with the hallways, so nothing is swapped. Each coloured surface is covered with tinted fw-walls plaster panels that follow the shell and leave the door and windows open (`client/cl_paint.lua`, measurements in `Config.Shell`). The panels are local props on the screens of the people in that unit only, so hallways and other units never change. There are 16 tint colours: the nearest one to the colour you pick is used.

## Elevator
- One per tower. The car is the MLO's own `3dp_apt_elevator` (the map doesn't place it). It moves up and down the shaft at `Config.Elevator.Speed`; the server owns where it is and its queue, so everyone sees the same car.
- **Doors:** the MLO's own landing door leaves, slid by the script: they open when the car is on that floor and you're within `DoorRange` (3 m), and close otherwise.
- **Riding:** the car is pushed with collision while it travels, so it carries you like a platform and you can walk around inside.
- **Screens (fw-dui, one page `html/panel.html`):**
  - inside the car, **Floor panel**: the camera zooms in, click a floor (ESC / right click leaves);
  - above the landing doors: the car's floor and direction;
  - beside the landing doors: the call button (**Call elevator**), lit while the car is coming.
- Landing screens only exist on your floor and the floors next to it, so fw-dui runs only a few pages.
- Calibrate any screen that sits off: stand at it, `/duieditor`, Save. The corners are in fw-dui `Config.Models` (`3dp_apt_elevator`, `3dp_apt_stairs_ele_doorframe`, `3dp_apt_stairs_ele_doorframe:call`).

## Commands
`/apartment` shows your unit, and `/aptstatus` (admin) shows total, occupied and available units.

## Check in-game (not tested in-game yet)
- **Car.** If the car sits a few centimetres off, tune `Config.Elevator.Car` (stairwell coordinates).

## Changed in other resources
- fw-housing: `server/sv_virtual.lua` (virtual houses) plus small hooks in `_sv_main.lua`, `sv_mlo.lua`, `sv_tablet.lua`, `client/cl_mlo.lua` and `config/sh_mlo.lua`.
- fw-characters: units aren't listed as house spawns.
- fw-phone: units aren't listed in the Housing app.
- fw-menu: no Place Garage inside a unit.
- fw-dui: elevator screens added to `Config.Models` (car panel, landing indicator, call button).

The originals are in `resources/[local]/_backup_fw-apartments_2026-12-14`.
