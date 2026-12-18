-- fw-apartments: created automatically on resource start. Run by hand only if your database user can't CREATE TABLE.

-- Temporary physical assignment (lease). One row per occupied unit; a character can hold one unit at a time.
-- boot_id = the server run that made the lease: rows of an earlier run are recovered (player still online) or dropped.
CREATE TABLE IF NOT EXISTS `apartment_sessions` (
    `apartment_id` VARCHAR(16) NOT NULL,
    `citizenid` VARCHAR(50) NOT NULL,
    `source` INT NOT NULL,
    `boot_id` VARCHAR(32) NOT NULL,
    `assigned_at` INT NOT NULL,
    `last_seen` INT NOT NULL,
    PRIMARY KEY (`apartment_id`),
    UNIQUE KEY `citizenid` (`citizenid`)
);

-- Persistent per character, never touched when a unit is released.
CREATE TABLE IF NOT EXISTS `apartment_profiles` (
    `citizenid` VARCHAR(50) NOT NULL,
    `last_apartment` VARCHAR(16) NULL,
    `wall_color` VARCHAR(7) NULL,
    `floor_color` VARCHAR(7) NULL,
    `ceiling_color` VARCHAR(7) NULL,
    `door_locked` TINYINT(1) NOT NULL DEFAULT 1,
    `keyholders` LONGTEXT NULL,   -- JSON [citizenid], fw-housing keyholders
    `mlo_data` LONGTEXT NULL,     -- JSON fw-housing MloData without Surfaces (access per keyholder, upgrades, timecycle)
    `updated_at` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`citizenid`)
);

-- Furniture per character, relative to the unit (x right, y forward, z up from the room centre; rot.z relative heading).
CREATE TABLE IF NOT EXISTS `apartment_furniture` (
    `citizenid` VARCHAR(50) NOT NULL,
    `decor_id` INT NOT NULL,      -- fw-housing decoration Id, stable (crate stashes are named after it)
    `model` VARCHAR(64) NOT NULL,
    `type` VARCHAR(16) NOT NULL,
    `position` VARCHAR(96) NOT NULL,
    `rotation` VARCHAR(96) NOT NULL,
    `data` TEXT NULL,             -- JSON { Wall, Tint }
    `updated_at` INT NOT NULL,
    PRIMARY KEY (`citizenid`, `decor_id`)
);
