-- Temp line ==> Youtube 1737


-- Data Cleaning

SELECT *
FROM layoffs;

-- Objectives
-- 1. Remove Duplicates
-- 2. Standardize the Data
-- 3. Null Values or Blank Values
-- 4. Remove any columns 
-- ------------------------------------------------------------------------
-- ------------------------------------------------------------------------


-- 1. Remove Duplicates
-- ALWAYS MAKE A COPY OF THE TABLE YOU ARE WORKING ON
CREATE TABLE layoffs_staging
LIKE layoffs;
-- 'LIKE' makes the same columns in the new table as the one we are copying
-- ------------------------------------------------------------------------
-- Copying data to the new table
INSERT INTO layoffs_staging
SELECT *
FROM layoffs;
-- ------------------------------------------------------------------------
-- Check the New table created
SELECT *
FROM layoffs_staging;
-- ------------------------------------------------------------------------
-- To check duplicates, table must have unique row numbers
-- Adding ROW_NUMBER() to the table, PARTITON BY every column to make it a visible duplicate 
SELECT *, ROW_NUMBER() OVER (PARTITION BY company, location, industry, 
											total_laid_off, percentage_laid_off,
                                            `date`, stage, country, funds_raised_millions) as row_num
FROM layoffs_staging;
-- ------------------------------------------------------------------------
-- Cant use WHERE in this query, because the data is being being created in the same SELECT statement
-- Creating a CTE
WITH duplicate_CTE AS
(
SELECT *, ROW_NUMBER() OVER (PARTITION BY company, location, industry, 
											total_laid_off, percentage_laid_off,
                                            `date`, stage, country, funds_raised_millions) as row_num
FROM layoffs_staging
)
SELECT *
FROM duplicate_CTE
WHERE row_num > 1;
-- ------------------------------------------------------------------------
-- DELETE can not be done in the CTEs
-- Creating another table to delete the duplicate rows (schema copy method)
CREATE TABLE `layoffs_staging_2` (
  `company` text,
  `location` text,
  `industry` text,
  `total_laid_off` int DEFAULT NULL,
  `percentage_laid_off` text,
  `date` text,
  `stage` text,
  `country` text,
  `funds_raised_millions` int DEFAULT NULL,
  `Row_num` INT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- ------------------------------------------------------------------------
-- Checking the new table
SELECT *
FROM layoffs_staging_2;
-- ------------------------------------------------------------------------
-- Adding Data to 'layoffs_staging_2'
INSERT INTO layoffs_staging_2
SELECT *, ROW_NUMBER() OVER (PARTITION BY company, location, industry, 
											total_laid_off, percentage_laid_off,
                                            `date`, stage, country, funds_raised_millions) as row_num
FROM layoffs_staging;
-- ------------------------------------------------------------------------
-- Checking the table 'layoffs_staging_2
SELECT *
FROM layoffs_staging_2;
-- ------------------------------------------------------------------------
-- Checking the duplicates
SELECT *
FROM layoffs_staging_2
WHERE Row_num > 1;
-- ------------------------------------------------------------------------
-- DELETE the duplicate rows
DELETE 
FROM layoffs_staging_2
WHERE Row_num > 1;
-- ------------------------------------------------------------------------
-- Checking the duplicates again
SELECT *
FROM layoffs_staging_2
WHERE Row_num > 1;
-- None found (duplicates deleted)
-- ------------------------------------------------------------------------
-- Checking the table again
SELECT *
FROM layoffs_staging_2;


-- ------------------------------------------------------------------------
-- ------------------------------------------------------------------------


-- 2. Standardizing Data
-- Working on table 'layoffs_staging_2'
-- Checking the table 'layoffs_staging_2
SELECT *
FROM layoffs_staging_2;
-- ------------------------------------------------------------------------
-- Checking blank spaces in Company Column
SELECT company, TRIM(company)
FROM layoffs_staging_2;
-- ------------------------------------------------------------------------
-- UPDATE the table 
UPDATE layoffs_staging_2
SET company = TRIM(company);
-- ------------------------------------------------------------------------
-- Checking the table 'layoffs_staging_2' again
SELECT *
FROM layoffs_staging_2;
-- ------------------------------------------------------------------------

-- Check for similar 'industry'
SELECT DISTINCT industry
FROM layoffs_staging_2
ORDER BY industry;

-- Crypto, CrytoCurrency, Crypto Currency => 3 similar industry to made same
UPDATE layoffs_staging_2
SET industry = 'Crypto'
WHERE industry LIKE 'Crypto%';

-- Checking the table 'layoffs_staging_2' for anyrow other than 'Crypto'
SELECT *
FROM layoffs_staging_2
WHERE industry LIKE 'Crypto%';
-- No rows found
-- ------------------------------------------------------------------------
-- Now checking for location
-- Blank Spaces
SELECT *
FROM layoffs_staging_2
WHERE country LIKE ' %';
-- No rows Found

-- Distinct Country
SELECT DISTINCT country
FROM layoffs_staging_2
ORDER BY 1;
-- 1 country name found with error
-- Updating country column
UPDATE layoffs_staging_2
SET country = TRIM(TRAILING '.' FROM country);

-- ------------------------------------------------------------------------
-- Getting the date in the right format and then changing it to 'date' format
-- Check the date
SELECT date, STR_TO_DATE(`date`, '%m/%d/%Y')
FROM layoffs_staging_2;


-- Update the date
UPDATE layoffs_staging_2
SET date = STR_TO_DATE(`date`, '%m/%d/%Y');

-- Changing the 'date' from text to date format
ALTER TABLE layoffs_staging_2
MODIFY COLUMN `date` DATE;

-- ------------------------------------------------------------------------
-- Dropping row_num column
ALTER TABLE layoffs_staging_2
DROP COLUMN row_num;

-- ------------------------------------------------------------------------
-- ------------------------------------------------------------------------


-- 3. NULL & Blank Values
-- Checking Null Values in total_laid_off
SELECT *
FROM layoffs_staging_2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;
-- Many rows found
-- ------------------------------------------------------------------------
-- Now checking in Industry for Blank Values
SELECT *
FROM layoffs_staging_2
WHERE industry = '';
-- 3 rows found / now checking for each company
-- Airbnb
SELECT *
FROM layoffs_staging_2
WHERE company = 'Airbnb';
-- Carvana
SELECT *
FROM layoffs_staging_2
WHERE company = 'Carvana';
-- Juul
SELECT *
FROM layoffs_staging_2
WHERE company = 'Juul';

-- Confirming the hypothesis by JOIN table
SELECT *
FROM layoffs_staging_2 t1
JOIN layoffs_staging_2 t2
	ON t1.company = t2.company
WHERE (t1.industry IS NULL OR t1.industry = '')
AND t2.industry IS NOT NULL;

-- Making all blanks to NULL for easy completion
UPDATE layoffs_staging_2
SET industry = NULL 
WHERE industry ='';

-- Now updating industry column
UPDATE layoffs_staging_2 t1
JOIN layoffs_staging_2 t2
	ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE (t1.industry IS NULL)
AND t2.industry IS NOT NULL;

-- Checking for any blank industry
SELECT *
FROM layoffs_staging_2
WHERE industry = '' OR industry IS NULL;
-- 1 row found
SELECT *
FROM layoffs_staging_2
WHERE industry IS NULL;
-- 1 row found
-- Checking the industry for the company
SELECT *
FROM layoffs_staging_2
WHERE company LIKE '%Interactive'; # Ballyes interactive has only one entry 
-- Industry not available, only one entry with the company



























