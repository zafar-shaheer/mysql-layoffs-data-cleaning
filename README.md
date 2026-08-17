# MySQL Project - Data Cleaning

Repository: `mysql-layoffs-data-cleaning`

## Overview

This project cleans a raw dataset of company layoffs using MySQL. The raw export has the usual problems you run into with scraped or manually compiled data — duplicate rows, inconsistent category names, a date stored as text, and missing values scattered across several columns. The goal was to turn that into a dataset that's actually usable for analysis, without changing what the data says, just how it's structured and labeled.

## Dataset

The raw file (`layoffs.csv`) has **2,361 rows** and 9 columns:

| Column | Description |
|---|---|
| `company` | Company name |
| `location` | City/region of the office affected |
| `industry` | Industry category |
| `total_laid_off` | Number of employees laid off |
| `percentage_laid_off` | Layoffs as a percentage of workforce |
| `date` | Date of the layoff announcement |
| `stage` | Company funding stage (e.g. Series B, Post-IPO) |
| `country` | Country |
| `funds_raised_millions` | Total funds raised, in millions |

A few things stood out in the raw data before cleaning:
- Some company names had leading/trailing whitespace (e.g. `" Included Health"`).
- The `industry` column had inconsistent crypto-related labels (`Crypto`, `CryptoCurrency`, `Crypto Currency`).
- One country value was recorded as `"United States."` with a trailing period.
- `date` was stored as text in `MM/DD/YYYY` format rather than a proper date type.
- `total_laid_off`, `percentage_laid_off`, and `funds_raised_millions` all had a meaningful number of NULLs, and `industry` had 4 blank/NULL rows.

The cleaned file (`layoffs_staging_2.csv`) has **1,995 rows**, same 9 columns.

## Objectives

- Remove duplicate records
- Standardize inconsistent category and text values
- Investigate and handle NULL/blank values, particularly in `industry`
- Convert `date` from text to a proper date type
- Drop helper columns that were only needed during cleaning
- Produce a cleaned table suitable for further analysis

## Tools & Technologies

- MySQL
- SQL: window functions (`ROW_NUMBER()`, `PARTITION BY`), CTEs, self-joins, `CREATE TABLE ... LIKE`, `TRIM()`, `STR_TO_DATE()`, `ALTER TABLE`

## Data Cleaning Process

### 1. Creating Staging Tables

The raw `layoffs` table was never modified directly. A copy, `layoffs_staging`, was created with `CREATE TABLE layoffs_staging LIKE layoffs`, then populated with `INSERT INTO layoffs_staging SELECT * FROM layoffs`. All cleaning happened on the copy, so the original import stays untouched if anything needs to be re-checked later.

### 2. Identifying and Removing Duplicates

To find duplicates, a row number was generated with `ROW_NUMBER() OVER (PARTITION BY ...)`, partitioned across all nine columns:

```sql
SELECT *, ROW_NUMBER() OVER (
    PARTITION BY company, location, industry, total_laid_off,
                 percentage_laid_off, `date`, stage, country,
                 funds_raised_millions
) AS row_num
FROM layoffs_staging;
```

Partitioning by every column means a row only counts as a duplicate if it's an exact match across the board — not just a same-company coincidence. Rows with `row_num > 1` are true repeats of an earlier row.

Since `DELETE` can't run against a CTE result directly, the row numbers were materialized into a second table, `layoffs_staging_2`, that includes an extra `Row_num` column. From there, the duplicates were removed with:

```sql
DELETE FROM layoffs_staging_2
WHERE Row_num > 1;
```

This removed 5 exact duplicate rows.

### 3. Standardizing Data

**Company names** — trimmed with `UPDATE layoffs_staging_2 SET company = TRIM(company);` to strip stray leading/trailing whitespace.

**Industry** — a `SELECT DISTINCT industry` scan turned up three variants of the same category (`Crypto`, `CryptoCurrency`, `Crypto Currency`). These were merged with:

```sql
UPDATE layoffs_staging_2
SET industry = 'Crypto'
WHERE industry LIKE 'Crypto%';
```

**Country** — a distinct scan of `country` turned up `"United States."` with a trailing period, fixed with:

```sql
UPDATE layoffs_staging_2
SET country = TRIM(TRAILING '.' FROM country);
```

A check for leading spaces in `country` (`LIKE ' %'`) came back empty, so no fix was needed there.

### 4. Date Formatting and Data Types

`date` came in as text in `MM/DD/YYYY` format. It was first reparsed with `STR_TO_DATE()`:

```sql
UPDATE layoffs_staging_2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');
```

Then the column itself was converted from text to an actual `DATE` type:

```sql
ALTER TABLE layoffs_staging_2
MODIFY COLUMN `date` DATE;
```

### 5. Handling NULL and Blank Values

The `industry` column had 4 rows with a blank or missing value: Airbnb, Bally's Interactive, Juul, and Carvana. Blank strings were first converted to real `NULL`s so they'd behave consistently in later queries:

```sql
UPDATE layoffs_staging_2
SET industry = NULL
WHERE industry = '';
```

For the other three companies, each one had multiple entries in the dataset, so a self-join was used to check whether any other row for the same company had a known industry — and then to copy that value over:

```sql
UPDATE layoffs_staging_2 t1
JOIN layoffs_staging_2 t2
    ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
AND t2.industry IS NOT NULL;
```

That backfilled Airbnb, Juul, and Carvana. Bally's Interactive was the one exception: it only has a single row in the entire dataset, so there was no other record of the same company to pull an industry value from. Filling it in would mean guessing rather than inferring from actual data, so it was left as `NULL`.

### 6. Removing Unnecessary Columns

`Row_num` was only needed to identify and remove duplicates. Once that was done, it was dropped:

```sql
ALTER TABLE layoffs_staging_2
DROP COLUMN row_num;
```

## Before vs After

| | Raw (`layoffs.csv`) | Cleaned (`layoffs_staging_2.csv`) |
|---|---|---|
| Row count | 2,361 | 1,995 |
| Duplicate rows | 5 exact duplicates present | Removed |
| Company names | Inconsistent whitespace | Trimmed |
| Industry labels | 3 crypto variants | Merged into `Crypto` |
| Country values | `"United States."` (trailing period) | `"United States"` |
| `date` column | Text, `MM/DD/YYYY` | `DATE` type |
| Blank/NULL industry | 4 rows | 1 row (Bally's Interactive, unresolvable) |
| Helper columns | — | `row_num` removed |

## Reproducibility Note

The row count drops from 2,361 to 1,995 — a difference of 366 rows. Of that, only 5 rows are accounted for by the duplicate-removal `DELETE` shown in the script.

Comparing the raw and cleaned files directly shows that the remaining 361-row gap comes from rows where **both** `total_laid_off` and `percentage_laid_off` were `NULL`. The script investigates this exact condition — there's a `SELECT` that checks for it, commented "Many rows found" — but there's no `DELETE` statement in the script that acts on it. Those rows are absent from the final cleaned file, so that removal happened, but it isn't captured in the provided SQL.

Separately, in the raw data, `total_laid_off` has NULLs beyond those 361 both-missing rows, and so does `funds_raised_millions`. In the cleaned file, neither column has any NULLs left — the remaining missing values were converted to `0`. There's no `UPDATE` statement in the script for either column, so this conversion also isn't reflected in the SQL provided.

By contrast, `percentage_laid_off` and `stage` still contain NULLs in the cleaned file at counts consistent with the raw data (after the row removal above), so those two columns don't show this discrepancy.

In short: the script documents the logic for finding duplicates and blank industries, and the `DELETE`/`UPDATE` statements for those are present. The row-removal based on missing `total_laid_off`/`percentage_laid_off`, and the NULL-to-zero conversion in `total_laid_off` and `funds_raised_millions`, are visible in the final output but not in the SQL script as provided.

## Key SQL Concepts Demonstrated

- `CREATE TABLE ... LIKE` for schema-only copies
- `INSERT INTO ... SELECT` for populating a staging table
- Window function: `ROW_NUMBER() OVER (PARTITION BY ...)`
- CTEs (`WITH ... AS`)
- `DELETE` and `UPDATE`
- Self-join `UPDATE` (`JOIN` within an `UPDATE` statement)
- `TRIM()` and `TRIM(TRAILING ... FROM ...)`
- `LIKE` pattern matching
- `STR_TO_DATE()`
- `ALTER TABLE ... MODIFY COLUMN` and `ALTER TABLE ... DROP COLUMN`

## Validation

Each cleaning step was followed by a check before moving on:

- After the duplicate `DELETE`, re-running `SELECT * FROM layoffs_staging_2 WHERE Row_num > 1` returned nothing.
- After the industry standardization, `SELECT * FROM layoffs_staging_2 WHERE industry LIKE 'Crypto%'` was checked to confirm every remaining crypto row read exactly `Crypto`.
- `SELECT DISTINCT country ORDER BY 1` was used both to spot the `"United States."` typo and to confirm it was gone afterward.
- `SELECT date, STR_TO_DATE(date, '%m/%d/%Y')` was run before applying the `UPDATE`, to check the conversion looked right first.
- After the industry backfill, `SELECT * FROM layoffs_staging_2 WHERE industry = '' OR industry IS NULL` was used to confirm only the single unresolvable row (Bally's Interactive) remained.

## Challenges & Decisions

**Defining a duplicate strictly.** Partitioning by all 9 columns means two rows only count as duplicates if every value matches. That's a conservative definition — it won't catch near-duplicates with a typo in one field — but it avoids accidentally deleting rows that just happen to share a company or date.

**Blanks vs NULLs.** Converting empty strings to `NULL` before running the backfill logic meant `IS NULL` checks worked consistently for the rest of the industry cleanup, instead of having to check for both `''` and `NULL` everywhere.

**Not filling in Bally's Interactive.** The self-join approach only works when a company has more than one row to compare against. Bally's Interactive has exactly one, so there's nothing to infer from — leaving it `NULL` reflects that the data genuinely doesn't support a guess, rather than papering over it.

**Two-step date conversion.** Reformatting the text with `STR_TO_DATE()` first, then changing the column type with `ALTER TABLE`, made it possible to check the reformatted values before committing to the schema change.

## Key Learnings

Working through this project reinforced a few things:

- Never clean data in place — working off a staging copy meant every step could be undone or re-checked against the original import.
- Window functions like `ROW_NUMBER()` are a much more reliable way to find duplicates than eyeballing the data, especially once you need to partition by several columns at once.
- A CTE makes it possible to filter on a calculated column (like `row_num`) that doesn't exist yet in the table — useful for inspecting duplicates before deciding how to remove them.
- Standardizing categorical values (like the crypto industry labels) matters more than it looks like it should — a handful of inconsistent strings can quietly split one category into three in any downstream analysis.
- NULLs need to be handled deliberately, not automatically. Backfilling `industry` only made sense because there was actual supporting data (another row for the same company) to draw from.
- Checking the result after every UPDATE/DELETE isn't optional — it's the only way to know a step did what it was supposed to.

## Project Structure

```
mysql-layoffs-data-cleaning/
├── Data Cleaning Project.sql
├── layoffs.csv
├── layoffs_staging_2.csv
└── README.md
```

## SQL Examples

Removing duplicates with a window function:

```sql
CREATE TABLE layoffs_staging_2 (
  company text,
  location text,
  industry text,
  total_laid_off int DEFAULT NULL,
  percentage_laid_off text,
  `date` text,
  stage text,
  country text,
  funds_raised_millions int DEFAULT NULL,
  Row_num INT
);

INSERT INTO layoffs_staging_2
SELECT *, ROW_NUMBER() OVER (
    PARTITION BY company, location, industry, total_laid_off,
                 percentage_laid_off, `date`, stage, country,
                 funds_raised_millions
) AS row_num
FROM layoffs_staging;

DELETE FROM layoffs_staging_2
WHERE Row_num > 1;
```

Backfilling missing industry values from matching companies:

```sql
UPDATE layoffs_staging_2 t1
JOIN layoffs_staging_2 t2
    ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
AND t2.industry IS NOT NULL;
```

Converting a text date to a proper `DATE` column:

```sql
UPDATE layoffs_staging_2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');

ALTER TABLE layoffs_staging_2
MODIFY COLUMN `date` DATE;
```
