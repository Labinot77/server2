# fw-dui

DUI screens on props. A **screen** is one named page (`atm`, `bennys_laptop`, ...). Pages are drawn as a
**world-space quad** over the prop's physical screen (`DrawSpritePoly`, two triangles), defined by four corners per
model. Nothing is swapped or replaced in the prop's textures, so any prop works, whatever its texture / UVs.

Start order: `fw-admin` → `fw-dui` → resources that use it (`fw-financials`, `fw-bennys`, `fw-heists`, `fw-housing`).

## How it works
| Part | File | What it does |
|---|---|---|
| Geometry | `client/cl_geometry.lua` | corners → quad fitted to the page's aspect (`Config.Fit`), cached per model; world quad from the entity matrix; automatic focus camera |
| Renderer | `client/cl_render.lua` | scan every `ScanInterval` ms (what to draw, world quads); frame loop only draws (front side only) |
| Pages | `client/cl_pages.lua` | DUI browsers: created when a screen needs one, reused as booted spares, idle pages |
| Sessions | `client/cl_sessions.lua`, `server/sv_sessions.lua` | who uses which prop, page per session on every client, sync |
| Editor | `client/cl_editor.lua`, `server/sv_calibration.lua`, `html/editor` | `/duieditor` calibration |

### Sessions + sync
`Show(Name, Entity)` asks the server for the prop (refused with `busy` when someone else uses it). Every client
gets the session list (also when joining) and runs a page for each session **wherever the player is** (up to
`Config.MaxPages`; with more sessions than that, the nearest get one). A client with a page subscribes: it gets the
history (page messages + clicks so far), then the user's live events. Cursor moves only go to subscribers within
`CursorSyncDistance`; clicks carry their position, so far copies still click the same spot. Only the session's
owner can send. Sessions end on `Release`, disconnect, or 10s away from the prop.

### Page lifecycle
- Session pages: created when the session starts, freed when it ends.
- Freed pages are reloaded fresh and kept as **spares** (`SparePages`): the next `Show` of that page is instant.
  A `Show` on a prop showing an idle page with the same URL takes that already-booted page.
- **Idle pages** (`Idle = true`): one per model, drawn on every prop of it nobody uses. Created the first time such
  a prop is drawn (or at register with `IdlePreload`), then kept: walking past doesn't create / destroy browsers.
- Spares and idle pages unused for `SpareTimeout` seconds are destroyed.

## Models (`config/sh_config.lua`)
```lua
['prop_atm_01'] = {
    Corners = Corners(-0.166, -0.123, 1.176,  0.058, -0.123, 1.176,  -0.166, -0.154, 0.996,  0.058, -0.154, 0.996),
    Resolution = { 1326, 1004 }, Idle = true,
},
['my_custom_prop'] = { Corners = Rect(0.0, -0.05, 0.4, 0.5, 0.3) }, -- centre x, y, z, width, height[, tilt]
```
Corners are in the prop's space (x right, y forward, z up), as seen from the front. Also: `Viewport`, `Camera`,
`Offset`, `Aliases` (see the comment in the config). Corners saved with the editor override the config.

### Faces (several screens on one prop)
A prop with a screen on more than one side (gas pumps) gets one entry per extra side, named `prop:face`, with
`Prop` = the prop model:
```lua
['prop_gas_pump_1d']      = { Corners = Rect(0.0, -0.30, 1.48, 0.40, 0.23) },
['prop_gas_pump_1d:rear'] = { Prop = 'prop_gas_pump_1d', Corners = Rect(0.0, 0.30, 1.48, 0.40, 0.23, 0.0, true) },
```
Every face is calibrated and saved on its own (`/duieditor` picks the face you stand in front of, or choose it in
the model list), all faces share the base model's idle page, and a surface can be put on any face
(`AddSurface(Id, { Entity, Model = 'prop_gas_pump_1d:rear', ... })`). `GetFaces(Entity)` gives each face's world
centre + normal; `SetModelIdle(Model, On)` switches a model's idle page (all faces) on / off.

## Calibration: `/duieditor` (admins: fw-core admin / god or `Config.EditorAce`)
Stand at the prop, look at it, run `/duieditor`.
1. **Quick fit**: aim the white dot at each corner of the screen's picture (top-left, top-right, bottom-left,
   bottom-right) and press **E**. It becomes a clean rectangle and the view switches to straight on.
2. **Adjust**: Left / Right / Up / Down, Out / In (if it floats in front of or sinks into the screen), Bigger /
   Smaller, Wider / Narrower, Taller / Shorter, Tilt, Turn, Square up. Small / Medium / Large step, Undo.
   Keys: arrows move, + / - size, Shift = small step, Ctrl+Z undo. Hold right mouse to look around.
   The box under the buttons says in plain words if something is off.
3. **Save for everyone**: live for all players at once, kept in `data/screens.json`.

The test pattern's yellow border should sit on the screen's edge and its circle should look round.
*Advanced*: another prop / model, one corner's numbers, page pixels, preview, Revert, Reset to config, Export as Lua.

## Surfaces (sticky notes, signs, any prop with text)
A surface is one page on one entity, with its own content: `AddSurface(Id, { Entity, Model?, Url?, Resolution?, Content? })`,
`SetSurfaceContent(Id, Content)` (sent to the page only when it changed), `RemoveSurface(Id)` (page freed). Same
renderer and corners as screens (the model must be in `Config.Models`), redrawn on the entity every frame, scale
included. Without `Url` the page is `html/text`: styled plain text, see `config/sh_text.lua`
(`text, align, size, bold, italic, font, color, background`).

`EditSurfaceText(Id, Title)` opens the text editor (live on the surface, only for you while typing) and yields:
`{ action = 'save', content }`, `{ action = 'reset' }` or nil (cancelled, old content back). Syncing is the owning
resource's job: send the id + content to the server, check who may change it (`exports['fw-dui']:IsEditor(source)`,
clean it with `exports['fw-dui']:CleanText(content)`), broadcast, call `SetSurfaceContent` on every client.
`ViewSurface(Id, Hint)` flies the camera in close to a surface (ESC / right click leaves, yields), e.g. reading a note.
Example: fw-heists' bank sticky notes (`fleeca:<bank>:<index>`, *Edit note* for admins).

## Use it from another resource (client)
```lua
local DUI = exports['fw-dui']

DUI:RegisterScreen('my_screen', {
    Url = ('nui://%s/html/page.html'):format(GetCurrentResourceName()),
    Models = { 'my_custom_prop' },
    Mirror = true, -- other players see what the user does
})

AddEventHandler('fw-dui:Client:Shown', function(Name, Entity, PropId)
    if Name == 'my_screen' then DUI:Send('my_screen', 'data', { ... }) end -- page gets { action, data }
end)

local Ok, Reason = DUI:Show('my_screen', Entity)  -- session on this prop (yields until the page is loaded)
DUI:Focus('my_screen', { Mouse = true })          -- camera + cursor; ESC / right click leaves
DUI:Release('my_screen')                          -- session over, the prop shows its idle page again
```
Every Show gets a fresh page: send the page's setup on `fw-dui:Client:Shown` every time.

Events: `Shown (Name, Entity, PropId)`, `Hidden (Name)`, `Closed (Name)`, `Idle (Name, Model)`, `Key (Name, Key)`,
`Focus (Focused)`, without `Mouse`: `Cursor (Name, X, Y)` / `Click (Name, X, Y)`.
Exports: `RegisterScreen`, `Show`, `Release`, `Send(Name, Action, Data, MirrorData)`, `Focus`, `StopFocus`, `IsFocused`,
`SetCloseable`, `SetApps`, `SendApp`, `OpenApp`, `CloseApp`, `SendIdle(Name, Model, Action, Data)`, `GetEntity`,
`GetScreenOf`, `GetPropId`, `GetBaseModel`, `GetViewport`, `IsInUse`, `GetFaces`, `SetModelIdle`, `FocusSurface`, `SendSurface`. `GetVariant(s)` / `RegisterSwapper` are kept
as no-ops for older callers.

Static map props (ymap / MLO, no object): `Static = { vector4(x, y, z, heading) }` keeps a transparent local copy
of the model there so interact and the renderer can find it (`/duiprop <model>` helps find the position).

## Debug
`/duidebug` screens, sessions, pages · `/duitrace` (`live` / `off`) every claim / release · `/duicam [model]` tune a
model's focus camera · `/duieditor` corners.
