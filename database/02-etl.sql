
-- Select the normalized database.
USE top500;

-- EXTRACT: Create a temporary staging table for all source attributes
-- and two additional fields for standardized labels.
CREATE TEMPORARY TABLE etl_stage (
    list_id SMALLINT NOT NULL,
    publication_year SMALLINT NOT NULL,
    publication_month TINYINT NOT NULL,
    rank_position SMALLINT NOT NULL,
    system_id INT NOT NULL,
    manufacturer VARCHAR(100) NOT NULL,
    computer_description VARCHAR(255) NOT NULL,
    rmax_gflops DECIMAL(18,1) NOT NULL,
    rpeak_gflops DECIMAL(18,1) NOT NULL,
    source_country_label VARCHAR(100) NOT NULL,
    year_appear SMALLINT NOT NULL,
    total_cores INT NOT NULL,
    source_segment_label VARCHAR(50) NOT NULL,
    site_id INT NOT NULL,
    site_name VARCHAR(255) NOT NULL,
    region VARCHAR(100) NOT NULL,
    continent VARCHAR(50) NOT NULL,
    standard_country_name VARCHAR(100),
    standard_segment_name VARCHAR(50),

    PRIMARY KEY (list_id, system_id),
    UNIQUE (list_id, rank_position)
) ENGINE=InnoDB;

-- EXTRACT: Import the TSV file and skip its header row.
-- Preserve literal quotation marks and original text values.
-- Handle either LF or CRLF line endings.
LOAD DATA INFILE '/var/lib/mysql-files/data.tsv'
INTO TABLE etl_stage
CHARACTER SET utf8mb4
FIELDS TERMINATED BY '\t'
ENCLOSED BY ''
ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    list_id,
    publication_year,
    publication_month,
    rank_position,
    system_id,
    manufacturer,
    computer_description,
    rmax_gflops,
    rpeak_gflops,
    source_country_label,
    year_appear,
    total_cores,
    source_segment_label,
    site_id,
    site_name,
    region,
    @raw_continent
)
SET continent = TRIM(TRAILING '\r' FROM @raw_continent);

-- Check for warnings produced during extraction.
SHOW WARNINGS;

-- Verify the number of extracted source records.
SELECT COUNT(*) AS extracted_records
FROM etl_stage;

-- TRANSFORM: Standardize country aliases and historical segment codes
-- while preserving the original source labels.
UPDATE etl_stage
SET
    standard_country_name = CASE source_country_label
        WHEN 'Korea, South' THEN 'South Korea'
        WHEN 'Czech Republic' THEN 'Czechia'
        ELSE source_country_label
    END,
    standard_segment_name = CASE source_segment_label
        WHEN '1' THEN 'Academic'
        WHEN '3' THEN 'Government'
        WHEN '4' THEN 'Industry'
        WHEN '5' THEN 'Others'
        WHEN '6' THEN 'Research'
        WHEN '7' THEN 'Vendor'
        ELSE source_segment_label
    END;

-- Begin a transaction for loading the normalized database.
START TRANSACTION;

-- LOAD 1: Insert distinct publication lists.
INSERT INTO publication_lists (
    list_id, publication_year, publication_month
)
SELECT DISTINCT
    list_id, publication_year, publication_month
FROM etl_stage;

-- LOAD 2: Insert distinct supercomputer identities.
INSERT INTO supercomputers (system_id)
SELECT DISTINCT system_id
FROM etl_stage;

-- LOAD 3: Insert standardized countries and geographical information.
INSERT INTO countries (
    country_name, region, continent
)
SELECT DISTINCT
    standard_country_name, region, continent
FROM etl_stage
ORDER BY standard_country_name;

-- LOAD 4: Map original country labels to standardized country identities.
INSERT INTO country_labels (
    source_country_label, country_id
)
SELECT DISTINCT
    s.source_country_label,
    c.country_id
FROM etl_stage s
JOIN countries c
    ON c.country_name = s.standard_country_name
ORDER BY s.source_country_label;

-- LOAD 5: Insert standardized usage segments.
INSERT INTO segments (segment_name)
SELECT DISTINCT standard_segment_name
FROM etl_stage
ORDER BY standard_segment_name;

-- LOAD 6: Map original segment labels to standardized segment identities.
INSERT INTO segment_labels (
    source_segment_label, segment_id
)
SELECT DISTINCT
    s.source_segment_label,
    sg.segment_id
FROM etl_stage s
JOIN segments sg
    ON sg.segment_name = s.standard_segment_name
ORDER BY s.source_segment_label;

-- LOAD 7: Insert distinct site identities.
INSERT INTO sites (site_id)
SELECT DISTINCT site_id
FROM etl_stage;

-- LOAD 8: Insert historical site observations with their original labels.
INSERT INTO site_observations (
    list_id,
    site_id,
    site_name,
    country_label_id,
    segment_label_id
)
SELECT DISTINCT
    s.list_id,
    s.site_id,
    s.site_name,
    cl.country_label_id,
    sl.segment_label_id
FROM etl_stage s
JOIN country_labels cl
    ON cl.source_country_label = s.source_country_label
JOIN segment_labels sl
    ON sl.source_segment_label = s.source_segment_label;

-- LOAD 9: Insert all historical ranking entries.
-- Preserve the original numerical performance values.
INSERT INTO ranking_entries (
    list_id,
    system_id,
    rank_position,
    manufacturer,
    computer_description,
    rmax_gflops,
    rpeak_gflops,
    year_appear,
    total_cores,
    site_id
)
SELECT
    list_id,
    system_id,
    rank_position,
    manufacturer,
    computer_description,
    rmax_gflops,
    rpeak_gflops,
    year_appear,
    total_cores,
    site_id
FROM etl_stage;

-- Commit the successfully loaded normalized data.
COMMIT;

-- Verify the number of records in every permanent table.
SELECT 'publication_lists' AS table_name,
       18 AS expected_records, COUNT(*) AS actual_records
FROM publication_lists

UNION ALL
SELECT 'supercomputers', 1516, COUNT(*)
FROM supercomputers

UNION ALL
SELECT 'countries', 49, COUNT(*)
FROM countries

UNION ALL
SELECT 'country_labels', 51, COUNT(*)
FROM country_labels

UNION ALL
SELECT 'segments', 6, COUNT(*)
FROM segments

UNION ALL
SELECT 'segment_labels', 12, COUNT(*)
FROM segment_labels

UNION ALL
SELECT 'sites', 522, COUNT(*)
FROM sites

UNION ALL
SELECT 'site_observations', 4162, COUNT(*)
FROM site_observations

UNION ALL
SELECT 'ranking_entries', 9000, COUNT(*)
FROM ranking_entries;
