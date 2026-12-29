-- Universal Dealership: manual install (optional).
-- The resource creates this table automatically on first start; run this file only
-- if you prefer to set it up yourself. Table name must match Config.Database.table.

CREATE TABLE IF NOT EXISTS `udealer_vehicles` (
    `id`       INT AUTO_INCREMENT PRIMARY KEY,
    `model`    VARCHAR(60) NOT NULL UNIQUE,
    `label`    VARCHAR(60) NOT NULL,
    `category` VARCHAR(32) NOT NULL,
    `price`    INT NOT NULL
);

-- Starter vehicles (skip this block to start with an empty shop and add cars with /dealeradmin).
-- Note: if the table is empty on first start, the resource imports its own starter list instead.
INSERT IGNORE INTO `udealer_vehicles` (`model`, `label`, `category`, `price`) VALUES
    ('blista',    'Dinka Blista',        'Compacts', 15000),
    ('schafter2', 'Benefactor Schafter', 'Sedans',   45000),
    ('jester',    'Dinka Jester',        'Sports',   120000),
    ('adder',     'Truffade Adder',      'Super',    1000000),
    ('baller',    'Gallivanter Baller',  'SUVs',     90000),
    ('dominator', 'Vapid Dominator',     'Muscle',   65000),
    ('bati',      'Pegassi Bati 801',    'Bikes',    25000);
