# Industrial lab (fw-illegal)

Players place the machines from their inventory, plug them into a control unit and cook from the machine screens.

## Items
| Item | Model | Role |
|---|---|---|
| `lab_generator` | `fw_lab_generator` | Power. Fuel: a **full** `jerry_can` (used up, +100%) |
| `lab_controller` | `fw_lab_machine_05` | The hub. Screen: MAIN ON/OFF, PUMP > REFINER, DRAIN > STORAGE, lab overview |
| `lab_heater` | `fw_lab_machine_03` | Heats the reactor. Screen: ON/OFF, -50 / -10 / +10 / +50 °C |
| `lab_reactor` | `fw_lab_machine_01` | Stage 1. Screen: START / STOP / VENT / DUMP |
| `lab_refiner` | `fw_lab_machine_02` | Stage 2. Needs stirring (Interact) |
| `lab_collector` | `fw_lab_machine_04` | Holds 3 batches, collect `meth_paste` (Interact) |
| `lab_cable` | | One per machine |
| `meth_chemicals` x2, `meth_coolant` x1 / `meth_reagent` x1 | | Reactor / refiner ingredients |

## Cables
Generator -> the control unit's power input. Every other machine -> any free port on the control unit (8 ports).
*Attach a cable* at a socket, walk to the other end: only the socket(s) it can go into show *Plug in the cable*.
*Put the cable away* at the start socket, or walking more than 8 m away, drops it. *Unplug the cable* gives it back.

## Screens
The reactor, heater and control unit always show their state (fw-dui surface, everyone sees it).
*Use control panel* opens the same screen with buttons (mouse); leave it like any fw-dui screen.

## Files
`config/sh_lab.lua` (all numbers), `config/sh_labmodels.lua` (model points), `server/sv_lab_network.lua` (cables,
power), `server/sv_lab_process.lua` (simulation), `server/sv_lab_actions.lua` (actions), `client/cl_lab.lua`
(screens, panels, Interact), `client/cl_lab_cables.lua` (cables), `html/lab/display.html` (screens; open it with
`?reactor`, `?heater`, `?controller`, add `panel&` for the buttons).

Models: `fw_lab_*.ydr` + `.ytyp` in `stream/`, uncomment the `data_file` line in `fxmanifest.lua`.
