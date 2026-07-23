-- =============================================================================
-- Transportation company schema  (MySQL 8.0)
--
-- Two tables, not one, because the data has two different lifespans. A person's
-- name, sex and age describe the passenger and stay the same no matter how many
-- times they travel, so they live in `passengers` and are stored once. Anything
-- that is true only of a single journey -- class, ticket, fare, cabin, family
-- aboard, embarkation point, and whether they survived -- lives in `trips`.
-- The foreign key `trips.passenger_id` links each journey back to the one person
-- who took it: one passenger can have many trips, so the key sits on the "many"
-- side. `survived` is recorded on `trips`, not `passengers`, because surviving is
-- an outcome of one particular journey (an accident on that trip), not a fixed
-- trait of the person.
--
-- Notes on enforcement:
--   * ENGINE=InnoDB is stated explicitly -- only InnoDB actually enforces the
--     foreign key; MyISAM would parse and ignore it.
--   * passenger_class uses a CHECK constraint. This server is MySQL 8.0.42, and
--     CHECK constraints are enforced from 8.0.16 onward, so the (1,2,3) rule is
--     genuinely applied. On an older server (< 8.0.16) CHECK is silently ignored
--     and one would use ENUM('1','2','3') instead.
-- =============================================================================

CREATE TABLE passengers (
    id        INT          NOT NULL AUTO_INCREMENT,
    full_name VARCHAR(120) NOT NULL,
    sex       VARCHAR(10)  NOT NULL,
    age       DECIMAL(5,2)     NULL,          -- nullable: some passengers do not share their age
    PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE trips (
    id                       INT           NOT NULL AUTO_INCREMENT,
    passenger_id             INT           NOT NULL,
    passenger_class          TINYINT UNSIGNED NOT NULL,           -- 1, 2 or 3 (see CHECK below)
    ticket_number            VARCHAR(30)   NOT NULL,              -- e.g. 'A/5 21171', 'STON/O2. 3101282'
    fare                     DECIMAL(10,4) NOT NULL,              -- four decimal places, e.g. 71.2833
    cabin                    VARCHAR(30)       NULL,              -- nullable: some passengers have no cabin assigned
    parents_children_aboard  TINYINT UNSIGNED NOT NULL,           -- small non-negative count
    siblings_spouses_aboard  TINYINT UNSIGNED NOT NULL,           -- small non-negative count
    embarkation              VARCHAR(30)   NOT NULL,              -- point of embarkation
    survived                 TINYINT(1)    NOT NULL,              -- boolean: 0 = did not survive, 1 = survived
    PRIMARY KEY (id),
    CONSTRAINT chk_passenger_class CHECK (passenger_class IN (1, 2, 3)),
    CONSTRAINT fk_trips_passenger
        FOREIGN KEY (passenger_id) REFERENCES passengers (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
