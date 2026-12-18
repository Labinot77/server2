Config = Config or {}

-- // Units \\ --
Config.Room = { HalfX = 2.5, HalfY = 2.45, Floor = -1.80, Ceiling = 1.80 } -- unit size around Origin (zone)
Config.VirtualHouseBase = 100000 -- fw-housing house id of a unit = base + its index in Config.Apartments
Config.MaxDecorations = 80       -- fw-housing furniture limit per character
Config.Stash = { Crates = 1, Model = 'prop_ld_int_safe_01', Slots = 40, Weight = 750 } -- one safe per character (Decorate > Storage)

-- Furnished interior: the MLO rooms are empty; this prop (kitchen, bathroom, carpet) is placed in every unit near you.
Config.RoomModel = '3dp_apt_room_default'
Config.RoomStreamDistance = 18.0

-- Wall colour (apartment tablet): the shell walls get tinted fw-walls plaster panels (only for the people in that
-- unit, hallways never change), the furnished room's partition wall its texture (fw-housing Surfaces, same colour).
-- 16 colours = fw-housing Config.CustomWalls.TintColors (the tablet only offers these).
Config.Paint = {
    Model = 'fw_cw_plaster_%s',
    Sizes = { 'xs', 's', 'm', 'l', 'xl' },
    Tints = { '#FFFFFF', '#EADDC4', '#CDB891', '#B5B5B5', '#6E6E6E', '#2B2B2B', '#9CAF88', '#2F4B37',
              '#9EC5E0', '#2E4A7D', '#B5583B', '#E3B5B0', '#D4A63A', '#8A6239', '#5A3D26', '#7A2633' },
}

-- Inside faces of a unit's shell in unit coordinates (measured from 3dp_apt_lobby_shell.ydr, the same in all 264 units).
Config.Shell = {
    MinX = -2.50, MaxX = 2.60, MinY = -2.53, MaxY = 2.53, Floor = -1.85, Ceiling = 1.85,
    Door = { Y0 = -2.00, Y1 = -0.60, Top = 0.53 },                         -- in the x = MinX wall
    Windows = { Bottom = -0.61, Top = 0.94, { -1.68, -0.78 }, { 0.18, 1.69 } }, -- in the x = MaxX wall
}

-- Management tablet (keys, stash, wardrobe, wall colour), upright on the wall between the door and the bathroom wall.
-- Wall = unit coordinates of the spot on the wall (x = MinX, the door wall); it faces into the room.
Config.Tablet = {
    Model = 'hei_prop_dlc_tablet',
    Wall = vec3(Config.Shell.MinX, -0.38, -0.30), -- 1.55 m above the floor
    Normal = 'x', Facing = 1,                     -- the wall's axis and which way is into the room
}

-- // Building: stairwell MLOs (v_3dp_apt_stairs_01a / 01b), points in stairwell coordinates \\ --
Config.Towers = {
    A = { Label = 'Tower A', Stairs = vec4(-659.556, -1106.457, 35.295, -25.0) },
    B = { Label = 'Tower B', Stairs = vec4(-676.116, -1126.197, 32.582, -115.0) },
}
Config.Floors = 11
Config.FloorHeight = 4.0
Config.Building = {
    Directory = vec4(-5.40, -3.55, -20.60, 180.0), -- in front of the mailboxes, ground floor
    Street = vec4(-8.60, -2.11, -20.60, 90.0),     -- outside the front door
}

-- // Elevator (one per tower; positions in stairwell coordinates, floor 1, + FloorHeight per floor) \\ --
Config.Elevator = {
    CarModel = '3dp_apt_elevator',          -- the MLO's car (the map doesn't place it): moves up and down the shaft
    Car = vec4(1.30, 2.15, -21.60, 0.0),     -- car origin = its floor, open side facing the landing doors
    CarBox = { MinX = 0.10, MaxX = 3.19, MinY = -1.30, MaxY = 1.29 }, -- inside of the car (its own coordinates): riders
    Doors = { vec4(1.23, 1.21, -20.38, 90.0), vec4(1.23, 3.09, -20.38, 270.0) }, -- the MLO's 2 landing door leaves (w = heading)
    DoorSlide = 0.95,                        -- metres each leaf slides open (along its own -x)
    DoorTime = 900,                          -- ms to open / close
    DoorRange = 3.0,                         -- doors open when you're this close and the car is on that floor
    DoorModel = '3dp_apt_stairs_ele_door',
    FrameModel = '3dp_apt_stairs_ele_doorframe', -- carries the landing DUIs (fw-dui corners: indicator + call button)
    Frame = vec3(1.16, 2.15, -20.40),
    Call = vec3(0.20, 1.00, -20.60),         -- where you stand to press the call button
    Panel = vec3(0.49, 1.20, 1.45),          -- floor panel inside the car (car coordinates)
    Speed = 1.6,                             -- metres per second
    OpenTime = 6000,                         -- ms the car waits at a floor before going to the next call
    StreamDistance = 45.0,
}
