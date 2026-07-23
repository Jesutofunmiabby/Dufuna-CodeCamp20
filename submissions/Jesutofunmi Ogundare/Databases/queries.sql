-- ============================================================================
-- Transportation database -- data import and query answers  (MySQL 8.0)
-- Dufuna Sprint 3, Task 2.  Runs against the `transportation` database, whose
-- two tables (`passengers`, `trips`) are defined by the Task 1 schema.sql.
--
-- Port of embarkation is stored as the raw letters the source provides. The
-- Definition sheet documents the mapping, which we expand only in query OUTPUT:
--     S = Southampton     C = Cherbourg     Q = Queenstown
-- ============================================================================

USE transportation;

-- ============================================================================
-- SECTION 0 -- DATA IMPORT  (how the data got into the two-table schema)
--
-- This entire section is COMMENTED OUT and kept for reference only. It was run
-- ONCE, by hand, against an empty schema (passengers/trips freshly created by
-- schema.sql) to load the data. It is disabled here on purpose: if a reviewer
-- ran queries.sql top to bottom, live import statements would re-insert all 891
-- passengers, and because the trips insert joins on full_name, the now-duplicated
-- names would fan the join out and blow trips far past 891. Kept as documentation
-- of the method; not meant to execute again.
--
-- The source workbook has three sheets (Passenger, TravelDetail, Survival); the
-- schema has two tables. Each sheet was exported to a quoted CSV and loaded via
-- a staging table, then reshaped into `passengers` and `trips`. LOAD DATA read
-- server-side from this MySQL server's secure_file_priv Uploads directory
-- (forward slashes -- a lone backslash is a MySQL escape character).
-- ----------------------------------------------------------------------------

-- -- staging tables: permissive text columns, source PassengerId preserved
-- DROP TABLE IF EXISTS stg_passenger;
-- DROP TABLE IF EXISTS stg_travel;
-- DROP TABLE IF EXISTS stg_survival;
--
-- CREATE TABLE stg_passenger (
--     PassengerId INT, Name VARCHAR(255), Sex VARCHAR(16), Age VARCHAR(16)
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
--
-- CREATE TABLE stg_travel (
--     PassengerId INT, Ticket VARCHAR(64), Fare VARCHAR(32), Cabin VARCHAR(64),
--     Embarked VARCHAR(8), Pclass VARCHAR(8), SibSp VARCHAR(8), Parch VARCHAR(8)
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
--
-- CREATE TABLE stg_survival (
--     PassengerId INT, Survived VARCHAR(8)
-- ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
--
-- -- load the three CSVs (RFC-4180: comma-separated, quoted where needed, CRLF)
-- LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/passenger.csv'
-- INTO TABLE stg_passenger
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n' IGNORE 1 LINES
-- (PassengerId, Name, Sex, Age);
--
-- LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/travel_detail.csv'
-- INTO TABLE stg_travel
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n' IGNORE 1 LINES
-- (PassengerId, Ticket, Fare, Cabin, Embarked, Pclass, SibSp, Parch);
--
-- LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/survival.csv'
-- INTO TABLE stg_survival
-- FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\r\n' IGNORE 1 LINES
-- (PassengerId, Survived);
--
-- -- passengers: one row per person, ordered by PassengerId. Empty Age -> NULL.
-- INSERT INTO passengers (full_name, sex, age)
-- SELECT Name, Sex, NULLIF(Age, '')
-- FROM stg_passenger
-- ORDER BY PassengerId;
--
-- -- trips: join travel + survival on PassengerId, then join to passengers by
-- -- full_name to fetch the generated id. This name join is safe ONLY because
-- -- all 891 names were verified UNIQUE and `passengers` was EMPTY at load time,
-- -- so each name matches exactly one row and the join cannot fan out -- verified,
-- -- not assumed. (On a populated or duplicate-name table it would multiply rows,
-- -- which is the other reason this section is disabled.) Empty Cabin -> NULL;
-- -- Embarked kept as raw letters.
-- INSERT INTO trips (passenger_id, passenger_class, ticket_number, fare, cabin,
--                    parents_children_aboard, siblings_spouses_aboard, embarkation, survived)
-- SELECT p.id, t.Pclass, t.Ticket, t.Fare, NULLIF(t.Cabin, ''),
--        t.Parch, t.SibSp, t.Embarked, s.Survived
-- FROM stg_travel    t
-- JOIN stg_survival  s  ON s.PassengerId  = t.PassengerId
-- JOIN stg_passenger sp ON sp.PassengerId = t.PassengerId
-- JOIN passengers    p  ON p.full_name    = sp.Name
-- ORDER BY t.PassengerId;
--
-- DROP TABLE stg_passenger;
-- DROP TABLE stg_travel;
-- DROP TABLE stg_survival;


-- ============================================================================
-- SECTION 1 -- Q1: total number of passengers who survived
-- survived is recorded per trip (1 = survived); one trip per passenger here.
-- ============================================================================
SELECT COUNT(*) AS total_survived
FROM trips
WHERE survived = 1;
-- Result: 342


-- ============================================================================
-- SECTION 2 -- Q2: total number of passengers who did NOT survive
-- ============================================================================
SELECT COUNT(*) AS total_not_survived
FROM trips
WHERE survived = 0;
-- Result: 549


-- ============================================================================
-- SECTION 3 -- Q3: name and sex of passengers under 27 who embarked at
--                  Queenstown and Cherbourg
--
-- "Queenstown AND Cherbourg" is read as embarkation IN ('Q','C'): a passenger
-- boards at exactly one port, so a literal AND on one column returns zero rows.
-- name and sex are the requested columns; the port is shown via CASE for
-- context. NOTE: the 177 passengers with NULL age are excluded by "age < 27"
-- (NULL fails the comparison) -- correct, but worth stating explicitly.
-- ============================================================================
SELECT p.full_name,
       p.sex,
       CASE t.embarkation
           WHEN 'Q' THEN 'Queenstown'
           WHEN 'C' THEN 'Cherbourg'
           WHEN 'S' THEN 'Southampton'
       END AS embarked_port
FROM passengers p
JOIN trips t ON t.passenger_id = p.id
WHERE p.age < 27
  AND t.embarkation IN ('Q', 'C')
ORDER BY p.full_name;


-- ============================================================================
-- SECTION 4 -- Q4: how many passengers that embarked at Southampton survived
-- ============================================================================
SELECT COUNT(*) AS southampton_survivors
FROM trips
WHERE embarkation = 'S'
  AND survived = 1;
-- Result: 218


-- ============================================================================
-- SECTION 5 -- Q5: "Get the id, name and the total number of passengers who
--                   paid a fare greater than $100 and above the age of 35 had
--                   siblings or spouses on board"
--
-- AMBIGUOUS: the sentence asks for row-level columns (id, name) AND an
-- aggregate ("total number") in one breath. Both are provided below.
-- Filters used, all combined with AND:
--     fare  > 100   ("fare greater than $100", strict)
--     age   > 35    ("above the age of 35", strict; excludes NULL ages)
--     siblings_spouses_aboard > 0   ("had siblings or spouses on board")
-- ----------------------------------------------------------------------------

-- 5a) row-level: the passengers who match
SELECT p.id,
       p.full_name,
       t.fare,
       p.age,
       t.siblings_spouses_aboard
FROM passengers p
JOIN trips t ON t.passenger_id = p.id
WHERE t.fare > 100
  AND p.age > 35
  AND t.siblings_spouses_aboard > 0
ORDER BY p.id;

-- 5b) the aggregate: how many such passengers
SELECT COUNT(*) AS total_passengers
FROM passengers p
JOIN trips t ON t.passenger_id = p.id
WHERE t.fare > 100
  AND p.age > 35
  AND t.siblings_spouses_aboard > 0;
