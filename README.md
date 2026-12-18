# Manufacturing Downtime Analysis

In this project I looked at machine downtime and production data of a factory using MySQL and Power BI. The data has 10 machines, 3 production lines and 3 shifts, from June to August 2025. I wanted to find out where the factory is losing time and which machines need fixing first.

## What I wanted to find out
- Is each line and machine meeting its production target?
- What are the main reasons for downtime?
- Which machines break down the most?
- Which machines reject more products than normal?
- Which serious problems are still not solved?

## Data
I used two CSV files.

| Table | Rows | What it has |
|-------|------|-------------|
| `production_log` | 1,390 | Planned, produced and rejected units, run hours, line, product and operator for each machine, shift and day |
| `machine_downtime` | 964 | Every downtime event with machine, date, shift, reason, minutes lost, severity and status |

Both tables are joined using machine, date and shift, because one shift can have more than one downtime event.

Some values were missing in the data (15 in rejected units, 20 in operator name, 10 in severity and 8 in reported by). I kept them as NULL and handled them in my queries. I also checked for duplicates and found none.

## What I did
1. Created the database and both tables in MySQL
2. Loaded the CSV files
3. Checked the data for NULLs and duplicates
4. Wrote 20 queries to answer my questions
5. Made a view (`vw_shift_downtime_summary`) to use in Power BI
6. Built a 3 page dashboard in Power BI and matched its numbers with my SQL results

## Formulas I used
- **Plan achievement %** = produced units / planned units x 100
- **Downtime %** = downtime minutes / (run hours x 60 + downtime minutes) x 100
- **MTTR** (average repair time) = total downtime minutes / number of events
- **MTBF** (average time between breakdowns) = total run hours / number of events

## What I found
- The factory made 405,855 units against a plan of 461,637, so it reached **87.92%** of its target. Line C made the most (145,110 units).
- 11,767 units were rejected, which is **2.90%**. Machines M004, M008, M005 and M003 reject more than the average. Night shift has the highest reject rate.
- There were 964 downtime events and **35,361 minutes** were lost. Calibration is the biggest reason (4,283 minutes), then Operator Unavailable and PLC/Software Error.
- Critical events are only 12% of all events, but they cause almost 40% of the lost time.
- Machine M003 is the weakest. It has the highest downtime (6.57%) and the shortest time between breakdowns (8.8 hours).
- 364 events (about 38%) are still pending or in progress. 49 of them are critical.
- More than half of the shifts (53.2%) ran with no downtime at all. Interestingly, shifts with downtime reached 88.0% of the plan and shifts without downtime reached 87.8%, so downtime alone is not the reason for missing the target.

## What I suggest
- Do preventive maintenance on M003 first, and then on other machines with high downtime
- Look at the calibration process, since it loses the most time
- Close the 49 open critical events quickly
- Check M004, M008, M005 and M003 for tool or setting problems that cause rejects
- Fill the severity and reported by fields properly in future, because some are blank now

## How to run it
1. Open the SQL file in MySQL Workbench
2. Run `SET GLOBAL local_infile = 1;`
3. Change the file paths in the two `LOAD DATA LOCAL INFILE` lines to where your CSV files are
4. Run the file from top to bottom
5. Open the `.pbix` file in Power BI Desktop to see the dashboard

## Files
- `manufacturing_downtime_analysis.sql` has the table setup, data loading, checks and all 20 queries
- `production_log.csv` and `machine_downtime.csv` are the data files
- `manufacturing_downtime_dashboard.pbix` is the Power BI dashboard

## About me
Payal Bhosale | [LinkedIn](https://www.linkedin.com/in/payal-bhosale-1107a8418)
