-- fw-apartments: created automatically on resource start.

-- Per character: fw-housing keyholders + MloData (wall colour, access per keyholder, upgrades).
CREATE TABLE IF NOT EXISTS `apartment_profiles` (
    `citizenid` VARCHAR(50) NOT NULL,
    `keyholders` LONGTEXT NULL,
    `mlo_data` LONGTEXT NULL,
    PRIMARY KEY (`citizenid`)
);

-- Furniture per character, relative to the unit (x, y, z from the room centre; rot.z relative heading).
CREATE TABLE IF NOT EXISTS `apartment_furniture` (
    `citizenid` VARCHAR(50) NOT NULL,
    `decor_id` INT NOT NULL,
    `model` VARCHAR(64) NOT NULL,
    `type` VARCHAR(16) NOT NULL,
    `position` VARCHAR(96) NOT NULL,
    `rotation` VARCHAR(96) NOT NULL,
    `data` TEXT NULL,
    `updated_at` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`citizenid`, `decor_id`)
);
