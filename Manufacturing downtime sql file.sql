-- ============================================================
-- Project     : Manufacturing Downtime Analysis
-- Author      : Payal Bhosale
-- LinkedIn    : https://www.linkedin.com/in/payal-bhosale-1107a8418
-- Tool        : MySQL
-- Description : SQL analysis of manufacturing production,
--               machine downtime, quality, reliability,
--               operational risks, and performance insights.
-- ============================================================

-- ---------------------------------------------------------------------
-- STEP 1: Create the database
-- ---------------------------------------------------------------------
DROP DATABASE IF EXISTS mfg_downtime_analytics;
CREATE DATABASE mfg_downtime_analytics;
USE mfg_downtime_analytics;
 
-- ---------------------------------------------------------------------
-- STEP 2: Table 1 - production_log
-- Stores one row per machine, per shift, per day that the machine ran
-- ---------------------------------------------------------------------
CREATE TABLE production_log (
    record_id          VARCHAR(12)     PRIMARY KEY,
    production_date    DATE            NOT NULL,
    shift              VARCHAR(15)     NOT NULL,   -- Morning / Afternoon / Night
    machine_id         VARCHAR(10)     NOT NULL,   -- M001 to M010
    line_id            VARCHAR(10),                -- Line A / Line B / Line C
    product_code       VARCHAR(15),                -- PRD-1001 to PRD-1005
    planned_units      INT,
    produced_units     INT,
    rejected_units     INT,                        -- some values are missing (NULL)
    run_hours          DECIMAL(4,1),
    operator_id        VARCHAR(10),
    operator_name      VARCHAR(50),                -- some values are missing (NULL)
    CONSTRAINT uq_machine_date_shift
        UNIQUE (machine_id, production_date, shift)
);
 
-- ---------------------------------------------------------------------
-- STEP 3: Table 2 - machine_downtime
-- Stores one row per downtime event, linked to production_log
-- by machine_id + date + shift (one shift can have several events)
-- ---------------------------------------------------------------------
CREATE TABLE machine_downtime (
    downtime_id        VARCHAR(12)     PRIMARY KEY,
    machine_id         VARCHAR(10)     NOT NULL,
    machine_name       VARCHAR(50),
    machine_type       VARCHAR(30),                -- CNC Lathe / CNC Mill / Injection Molding / Assembly Robot / Welding Robot / Press Machine / Conveyor System / Laser Cutter
    downtime_date      DATE            NOT NULL,
    shift              VARCHAR(15)     NOT NULL,   -- Morning / Afternoon / Night
    downtime_reason    VARCHAR(40),                -- 10 standard reasons (Calibration, Tool Changeover, Power Outage, etc.)
    downtime_minutes   INT,
    severity           VARCHAR(10),                -- Minor / Major / Critical (some values are missing)
    reported_by        VARCHAR(10),                -- operator id (some values are missing)
    resolved_status    VARCHAR(15),                -- Resolved / Pending / In Progress
    CONSTRAINT fk_production_shift
        FOREIGN KEY (machine_id, downtime_date, shift)
        REFERENCES production_log (machine_id, production_date, shift)
);
 
-- ---------------------------------------------------------------------
-- STEP 4: Helpful indexes for faster analysis queries
-- (primary keys, the unique key and the foreign key are indexed
--  automatically; these support the filters and group-bys used later)
-- ---------------------------------------------------------------------
CREATE INDEX idx_prod_date        ON production_log(production_date);
CREATE INDEX idx_prod_line        ON production_log(line_id);
CREATE INDEX idx_prod_product     ON production_log(product_code);
CREATE INDEX idx_dt_reason        ON machine_downtime(downtime_reason);
CREATE INDEX idx_dt_severity      ON machine_downtime(severity);
CREATE INDEX idx_dt_status        ON machine_downtime(resolved_status);
CREATE INDEX idx_dt_date          ON machine_downtime(downtime_date);

USE mfg_downtime_analytics;
SHOW TABLES;

SET GLOBAL local_infile = 1;
SHOW VARIABLES LIKE 'local_infile';

-- =================================================== for loading the production data===========================================
USE mfg_downtime_analytics;

LOAD DATA LOCAL INFILE 'D:/dataset/production_downtime_manufacturing/production_log.csv'
INTO TABLE production_log
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(record_id, production_date, shift, machine_id, line_id, product_code,
 planned_units, produced_units, @rejected_units, run_hours, operator_id, @operator_name)
SET rejected_units = ROUND(NULLIF(@rejected_units, '')),
    operator_name  = NULLIF(@operator_name, '');
    
    -- =================================================== for loading the machine data===========================================

USE mfg_downtime_analytics;

LOAD DATA LOCAL INFILE 'D:/dataset/production_downtime_manufacturing/machine_downtime.csv'
INTO TABLE machine_downtime
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(downtime_id, machine_id, machine_name, machine_type, downtime_date, shift,
 downtime_reason, downtime_minutes, @severity, @reported_by, resolved_status)
SET severity    = NULLIF(@severity, ''),
    reported_by = NULLIF(@reported_by, '');
    
-- ======================================================================================================

USE mfg_downtime_analytics;

SELECT (SELECT COUNT(*) FROM production_log)   AS production_rows,
       (SELECT COUNT(*) FROM machine_downtime) AS downtime_rows,
       (SELECT SUM(rejected_units IS NULL) FROM production_log)   AS null_rejected,
       (SELECT SUM(operator_name  IS NULL) FROM production_log)   AS null_operator,
       (SELECT SUM(severity       IS NULL) FROM machine_downtime) AS null_severity,
       (SELECT SUM(reported_by    IS NULL) FROM machine_downtime) AS null_reported_by;
       
SELECT record_id, COUNT(*) AS cnt
FROM production_log
GROUP BY record_id
HAVING COUNT(*) > 1;

SELECT machine_id, production_date, shift, COUNT(*) AS cnt
FROM production_log
GROUP BY machine_id, production_date, shift
HAVING COUNT(*) > 1;

SELECT downtime_id, COUNT(*) AS cnt
FROM machine_downtime
GROUP BY downtime_id
HAVING COUNT(*) > 1;

SELECT machine_id, downtime_date, shift, downtime_reason, downtime_minutes,
       severity, reported_by, resolved_status, COUNT(*) AS cnt
FROM machine_downtime
GROUP BY machine_id, downtime_date, shift, downtime_reason, downtime_minutes,
         severity, reported_by, resolved_status
HAVING COUNT(*) > 1;

SELECT 'production_log' AS tbl, shift, COUNT(*) AS cnt FROM production_log GROUP BY shift
UNION ALL
SELECT 'machine_downtime', shift, COUNT(*) FROM machine_downtime GROUP BY shift;

-- 2. How many distinct machines are in both tables, and what is the date range?
SELECT 'production_log' AS tbl, COUNT(DISTINCT machine_id) AS machines,
       MIN(production_date) AS first_date, MAX(production_date) AS last_date
FROM production_log
UNION ALL
SELECT 'machine_downtime', COUNT(DISTINCT machine_id), MIN(downtime_date), MAX(downtime_date)
FROM machine_downtime;
-- =================================================================================================
-- =====================================================================
-- SECTION A: PRODUCTION OVERVIEW (production_log)
-- =====================================================================
 
-- Q1. How many production shifts did each machine run, and which line does each machine belong to?
SELECT machine_id, line_id, COUNT(*) AS total_shifts
FROM production_log
GROUP BY machine_id, line_id
ORDER BY total_shifts DESC, machine_id;
 
-- Q2. How is total production split across Line A, Line B and Line C?
SELECT line_id,
       SUM(produced_units) AS total_produced_units,
       ROUND(SUM(produced_units) * 100.0 / (SELECT SUM(produced_units) FROM production_log), 1) AS pct_of_total
FROM production_log
GROUP BY line_id
ORDER BY total_produced_units DESC;
 
-- Q3. What is the plan achievement % (produced / planned) for each machine?
SELECT machine_id,
       SUM(planned_units)  AS total_planned,
       SUM(produced_units) AS total_produced,
       ROUND(SUM(produced_units) * 100.0 / SUM(planned_units), 1) AS achievement_pct
FROM production_log
GROUP BY machine_id
ORDER BY achievement_pct ASC;
 
-- Q4. What does the monthly production trend look like, planned vs produced?
SELECT DATE_FORMAT(production_date, '%Y-%m') AS production_month,
       COUNT(*)            AS total_shifts,
       SUM(planned_units)  AS total_planned,
       SUM(produced_units) AS total_produced,
       ROUND(SUM(produced_units) * 100.0 / SUM(planned_units), 1) AS achievement_pct
FROM production_log
GROUP BY DATE_FORMAT(production_date, '%Y-%m')
ORDER BY production_month;
 
-- Q5. Which products are manufactured the most?
SELECT product_code,
       COUNT(*)            AS total_shifts,
       SUM(produced_units) AS total_produced
FROM production_log
GROUP BY product_code
ORDER BY total_produced DESC;
 
 
-- =====================================================================
-- SECTION B: DOWNTIME OVERVIEW (machine_downtime)
-- =====================================================================
 
-- Q6. Which downtime reasons cost us the most minutes?
SELECT downtime_reason,
       COUNT(*)                         AS total_events,
       SUM(downtime_minutes)            AS total_minutes,
       ROUND(AVG(downtime_minutes), 1)  AS avg_minutes_per_event
FROM machine_downtime
GROUP BY downtime_reason
ORDER BY total_minutes DESC;
 
-- Q7. How is downtime split by severity? (% of events and % of total minutes)
SELECT COALESCE(severity, 'Not recorded') AS severity,
       COUNT(*) AS total_events,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM machine_downtime), 1) AS pct_of_events,
       SUM(downtime_minutes) AS total_minutes,
       ROUND(SUM(downtime_minutes) * 100.0 / (SELECT SUM(downtime_minutes) FROM machine_downtime), 1) AS pct_of_minutes,
       ROUND(AVG(downtime_minutes), 1) AS avg_minutes_per_event
FROM machine_downtime
GROUP BY COALESCE(severity, 'Not recorded')
ORDER BY total_minutes DESC;
 
-- Q8. Which machines have the most downtime events?
SELECT machine_id, machine_name, machine_type,
       COUNT(*)              AS total_events,
       SUM(downtime_minutes) AS total_minutes
FROM machine_downtime
GROUP BY machine_id, machine_name, machine_type
ORDER BY total_events DESC;
 
-- Q9. What does the monthly downtime trend look like?
SELECT DATE_FORMAT(downtime_date, '%Y-%m') AS downtime_month,
       COUNT(*)              AS total_events,
       SUM(downtime_minutes) AS total_minutes,
       ROUND(AVG(downtime_minutes), 1) AS avg_minutes_per_event
FROM machine_downtime
GROUP BY DATE_FORMAT(downtime_date, '%Y-%m')
ORDER BY downtime_month;
 
-- Q10. How many downtime events are still unresolved (Pending or In Progress)?
SELECT resolved_status,
       COUNT(*) AS total_events,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM machine_downtime), 1) AS pct_of_events,
       SUM(downtime_minutes) AS total_minutes
FROM machine_downtime
GROUP BY resolved_status
ORDER BY total_events DESC;
 
 
-- =====================================================================
-- SECTION C: MACHINE-LEVEL INSIGHTS (JOINS)
-- Downtime is summed per machine first and then joined, so run_hours
-- are never counted more than once.
-- =====================================================================
 
-- Q11. Which 5 machines lost the most downtime minutes? (with line and total run hours)
WITH dt AS (
    SELECT machine_id, COUNT(*) AS total_events, SUM(downtime_minutes) AS total_downtime_min
    FROM machine_downtime
    GROUP BY machine_id
),
pr AS (
    SELECT machine_id, line_id, SUM(run_hours) AS total_run_hours
    FROM production_log
    GROUP BY machine_id, line_id
)
SELECT pr.machine_id, pr.line_id, dt.total_events, dt.total_downtime_min, pr.total_run_hours
FROM pr
JOIN dt ON pr.machine_id = dt.machine_id
ORDER BY dt.total_downtime_min DESC
LIMIT 5;
 
-- Q12. What is the Downtime % for each machine? (downtime / (run hours x 60 + downtime))
WITH dt AS (
    SELECT machine_id, SUM(downtime_minutes) AS total_downtime_min
    FROM machine_downtime
    GROUP BY machine_id
),
pr AS (
    SELECT machine_id, line_id, SUM(run_hours) AS total_run_hours
    FROM production_log
    GROUP BY machine_id, line_id
)
SELECT pr.machine_id, pr.line_id, pr.total_run_hours, dt.total_downtime_min,
       ROUND(dt.total_downtime_min * 100.0 / (pr.total_run_hours * 60 + dt.total_downtime_min), 2) AS downtime_pct
FROM pr
JOIN dt ON pr.machine_id = dt.machine_id
ORDER BY downtime_pct DESC;
 
-- Q13. What are the MTTR and MTBF for each machine?
-- MTTR = total downtime minutes / number of events
-- MTBF = total run hours / number of events
WITH dt AS (
    SELECT machine_id, COUNT(*) AS total_events, SUM(downtime_minutes) AS total_downtime_min
    FROM machine_downtime
    GROUP BY machine_id
),
pr AS (
    SELECT machine_id, SUM(run_hours) AS total_run_hours
    FROM production_log
    GROUP BY machine_id
)
SELECT pr.machine_id, dt.total_events,
       ROUND(dt.total_downtime_min / dt.total_events, 1) AS mttr_minutes,
       ROUND(pr.total_run_hours / dt.total_events, 1)    AS mtbf_hours
FROM pr
JOIN dt ON pr.machine_id = dt.machine_id
ORDER BY mtbf_hours ASC;
 
-- Q14. How many production shifts ran with zero downtime? (LEFT JOIN + IS NULL)
SELECT COUNT(*) AS shifts_with_zero_downtime,
       (SELECT COUNT(*) FROM production_log) AS total_shifts,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM production_log), 1) AS pct_of_shifts
FROM production_log p
LEFT JOIN machine_downtime d
       ON p.machine_id      = d.machine_id
      AND p.production_date = d.downtime_date
      AND p.shift           = d.shift
WHERE d.downtime_id IS NULL;
 
-- Q15. Do shifts with downtime achieve a lower plan % than shifts without downtime?
WITH shift_dt AS (
    SELECT p.record_id, p.planned_units, p.produced_units,
           COALESCE(SUM(d.downtime_minutes), 0) AS downtime_min
    FROM production_log p
    LEFT JOIN machine_downtime d
           ON p.machine_id      = d.machine_id
          AND p.production_date = d.downtime_date
          AND p.shift           = d.shift
    GROUP BY p.record_id, p.planned_units, p.produced_units
)
SELECT CASE WHEN downtime_min = 0 THEN 'No downtime' ELSE 'Had downtime' END AS shift_type,
       COUNT(*)            AS total_shifts,
       SUM(planned_units)  AS total_planned,
       SUM(produced_units) AS total_produced,
       ROUND(SUM(produced_units) * 100.0 / SUM(planned_units), 1) AS achievement_pct
FROM shift_dt
GROUP BY CASE WHEN downtime_min = 0 THEN 'No downtime' ELSE 'Had downtime' END;
 
 
-- =====================================================================
-- SECTION D: RISK & OPERATIONAL QUALITY
-- =====================================================================
 
-- Q16. Which machines have a reject rate above the overall average? (HAVING with a subquery)
SELECT machine_id,
       SUM(rejected_units) AS total_rejected,
       SUM(produced_units) AS total_produced,
       ROUND(SUM(rejected_units) * 100.0 / SUM(produced_units), 2) AS reject_pct
FROM production_log
WHERE rejected_units IS NOT NULL
GROUP BY machine_id
HAVING SUM(rejected_units) * 100.0 / SUM(produced_units) >
       (SELECT SUM(rejected_units) * 100.0 / SUM(produced_units)
        FROM production_log
        WHERE rejected_units IS NOT NULL)
ORDER BY reject_pct DESC;
 
-- Q17. Flag shifts that missed plan by more than 20% for manual review (worst 15 shown)
SELECT machine_id, production_date, shift, planned_units, produced_units,
       ROUND((planned_units - produced_units) * 100.0 / planned_units, 1) AS shortfall_pct
FROM production_log
WHERE produced_units < planned_units * 0.8
ORDER BY shortfall_pct DESC
LIMIT 15;
 
-- Q18. Segment every shift into a performance band using CASE WHEN
SELECT CASE
           WHEN produced_units * 100.0 / planned_units < 80  THEN '1. Below 80%'
           WHEN produced_units * 100.0 / planned_units < 90  THEN '2. 80% to below 90%'
           WHEN produced_units * 100.0 / planned_units <= 100 THEN '3. 90% to 100%'
           ELSE '4. Above 100%'
       END AS performance_band,
       COUNT(*) AS total_shifts,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM production_log), 1) AS pct_of_shifts
FROM production_log
GROUP BY performance_band
ORDER BY performance_band;
 
-- Q19. Which Critical downtime events are still unresolved? (oldest 15 shown)
SELECT downtime_id, machine_id, machine_name, downtime_date, shift,
       downtime_reason, downtime_minutes, resolved_status
FROM machine_downtime
WHERE severity = 'Critical'
  AND resolved_status <> 'Resolved'
ORDER BY downtime_date ASC, downtime_minutes DESC
LIMIT 15;
 
 
-- =====================================================================
-- SECTION E: REUSABLE VIEW FOR REPORTING / BI TOOLS
-- =====================================================================
 
-- Q20. One row per shift with total downtime minutes and event count (0 when no downtime)
CREATE OR REPLACE VIEW vw_shift_downtime_summary AS
SELECT p.record_id, p.production_date, p.shift, p.machine_id, p.line_id, p.product_code,
       p.planned_units, p.produced_units, p.rejected_units, p.run_hours,
       COALESCE(SUM(d.downtime_minutes), 0) AS total_downtime_min,
       COUNT(d.downtime_id)                 AS downtime_events
FROM production_log p
LEFT JOIN machine_downtime d
       ON p.machine_id      = d.machine_id
      AND p.production_date = d.downtime_date
      AND p.shift           = d.shift
GROUP BY p.record_id, p.production_date, p.shift, p.machine_id, p.line_id, p.product_code,
         p.planned_units, p.produced_units, p.rejected_units, p.run_hours;
 
-- Example usage of the view: total downtime minutes per line
SELECT line_id,
       COUNT(*)                AS total_shifts,
       SUM(downtime_events)    AS total_events,
       SUM(total_downtime_min) AS total_downtime_min,
       ROUND(SUM(total_downtime_min) * 100.0 / (SUM(run_hours) * 60 + SUM(total_downtime_min)), 2) AS downtime_pct
FROM vw_shift_downtime_summary
GROUP BY line_id
ORDER BY total_downtime_min DESC;
