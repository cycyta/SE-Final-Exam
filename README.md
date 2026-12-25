# SE-Final-Exam

# Software Engineering Final Examination

## Project Overview

A three-tier web application for analyzing TOP500 supercomputer
data from 2018 to 2026.

## Technology Stack

- Frontend: HTML, CSS, and HTMX
- Backend: Node.js and Express.js
- Database: MySQL
- Deployment: Docker and Docker Compose
- Version Control: Git and GitHub

## Dataset

- Source: TOP500 Supercomputers
- File: data/data.tsv
- Format: TSV
- Total records: 9,000
- Publication lists: 18

## Database Design

## Database Design and Normalization

### Dataset Overview

The dataset contains 9,000 records, 17 source attributes,
18 publication lists, 1,516 unique supercomputers,
and 522 unique site IDs.

### Candidate Keys

- (List, SystemID)
- (List, Rank)

Both candidate keys were verified against all 9,000 records.

### Functional Dependencies

- List -> Year, Month
- (Year, Month) -> List
- Country -> Region, Continent
- (List, SiteID) -> Site, Country, Segment
- (List, SystemID) -> Rank, Manufacturer, Computer,
  Rmax, Rpeak, YearAppear, TotalCores, SiteID
- (List, Rank) -> SystemID

### First Normal Form (1NF)

Each attribute contains a single value, with no repeating groups.
Each record represents one supercomputer in one publication list.
The computer configuration is treated as one descriptive attribute.

### Second Normal Form (2NF)

Publication year and month depend only on List, which is
part of the composite candidate keys. These attributes
are separated into the publication_lists table.

Historical system attributes remain in ranking_entries
because they may change across publication lists.

### Third Normal Form (3NF)

Transitive dependencies are eliminated by separating
historical site information, countries, and segments.

Country and segment mapping tables preserve original
source labels while referencing standardized identities.

Every non-key attribute depends on a candidate key
without remaining partial or transitive dependencies
under the documented domain assumptions.

### Physical Entity-Relationship Model

```mermaid
erDiagram
    publication_lists ||--o{ ranking_entries : contains
    supercomputers ||--o{ ranking_entries : appears_in
    publication_lists ||--o{ site_observations : records
    sites ||--o{ site_observations : identifies
    countries ||..o{ country_labels : has
    segments ||..o{ segment_labels : has
    country_labels ||..o{ site_observations : locates
    segment_labels ||..o{ site_observations : classifies
    site_observations ||..o{ ranking_entries : hosts

    publication_lists {
        smallint list_id PK
        smallint publication_year "Unique with publication_month"
        tinyint publication_month "Unique with publication_year"
    }

    supercomputers {
        int system_id PK
    }

    countries {
        int country_id PK
        varchar(100) country_name UK
        varchar(100) region
        varchar(50) continent
    }

    country_labels {
        int country_label_id PK
        varchar(100) source_country_label UK
        int country_id FK
    }

    segments {
        int segment_id PK
        varchar(50) segment_name UK
    }

    segment_labels {
        int segment_label_id PK
        varchar(50) source_segment_label UK
        int segment_id FK
    }

    sites {
        int site_id PK
    }

    site_observations {
        smallint list_id PK, FK
        int site_id PK, FK
        varchar(255) site_name
        int country_label_id FK
        int segment_label_id FK
    }

    ranking_entries {
        smallint list_id PK, FK "Composite FK with site_id"
        int system_id PK, FK
        smallint rank_position "Unique with list_id"
        varchar(100) manufacturer
        varchar(255) computer_description
        decimal rmax_gflops "DECIMAL(18,1)"
        decimal rpeak_gflops "DECIMAL(18,1)"
        smallint year_appear
        int total_cores
        int site_id FK "Composite FK with list_id"
    }
```

### Database Constraints

- All attributes are NOT NULL.
- UNIQUE (publication_year, publication_month)
  in publication_lists.
- UNIQUE (list_id, rank_position) in ranking_entries.
- FOREIGN KEY (list_id, site_id) in ranking_entries
  references site_observations (list_id, site_id).
- Rank must be between 1 and 500.
- Publication month must be 6 or 11.
- All many-to-many relationships are resolved
  through associative tables.

### Data Standardization

#### Country Mapping

| Source Label | Standardized Country |
|---|---|
| Korea, South | South Korea |
| South Korea | South Korea |
| Czech Republic | Czechia |
| Czechia | Czechia |

Original labels remain in country_labels.

#### Segment Mapping

| Source Code | Standardized Segment |
|---|---|
| 1 | Academic |
| 3 | Government |
| 4 | Industry |
| 5 | Others |
| 6 | Research |
| 7 | Vendor |

The segment mappings are supported by comparisons
of 187 matching sites across the November 2019
and June 2020 publication lists.

Original segment labels remain in segment_labels.
The mappings are inferred from the dataset rather
than an official code dictionary.

#### Performance Units

Comparison of representative records with official
TOP500 publications indicates that the numerical
source values correspond to GFlop/s, despite the
TSV header indicating TFlop/s.

Original numerical values are preserved in
rmax_gflops and rpeak_gflops.

Conversion for display:

TFlop/s = GFlop/s / 1000

Reference:
https://www.top500.org/lists/top500/list/2018/06/

### Expected Database Records

| Table | Expected Records |
|---|---:|
| publication_lists | 18 |
| supercomputers | 1516 |
| countries | 49 |
| country_labels | 51 |
| segments | 6 |
| segment_labels | 12 |
| sites | 522 |
| site_observations | 4162 |
| ranking_entries | 9000 |

### Design Validation

Dataset-level verification reconstructed all 9,000
source records and all 17 original attributes
without losing any values.

SQL-based validation will be performed in Task 3.


## SQL and ETL

The database is implemented using MySQL 8.4 and InnoDB.
All data extraction, transformation, and loading are performed
using SQL statements.

The following scripts contain the complete implementation
and explanatory comments.

### 1. Database Schema (01-schema.sql)

```sql

-- Create the database with Unicode support and exact text comparisons.
CREATE DATABASE IF NOT EXISTS top500
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_bin;

-- Select the database for table creation.
USE top500;

-- Create the publication list table and ensure each date is unique.
CREATE TABLE publication_lists (
    list_id SMALLINT NOT NULL,
    publication_year SMALLINT NOT NULL,
    publication_month TINYINT NOT NULL,

    PRIMARY KEY (list_id),

    CONSTRAINT uq_publication_date
        UNIQUE (publication_year, publication_month),

    CONSTRAINT chk_publication_month
        CHECK (publication_month IN (6, 11))
) ENGINE=InnoDB;

-- Store the permanent identity of each supercomputer.
CREATE TABLE supercomputers (
    system_id INT NOT NULL,

    PRIMARY KEY (system_id)
) ENGINE=InnoDB;

-- Store standardized countries and geographical classifications.
CREATE TABLE countries (
    country_id INT NOT NULL AUTO_INCREMENT,
    country_name VARCHAR(100) NOT NULL,
    region VARCHAR(100) NOT NULL,
    continent VARCHAR(50) NOT NULL,

    PRIMARY KEY (country_id),

    CONSTRAINT uq_country_name
        UNIQUE (country_name)
) ENGINE=InnoDB;

-- Preserve original country labels and link them to standardized countries.
CREATE TABLE country_labels (
    country_label_id INT NOT NULL AUTO_INCREMENT,
    source_country_label VARCHAR(100) NOT NULL,
    country_id INT NOT NULL,

    PRIMARY KEY (country_label_id),

    CONSTRAINT uq_source_country_label
        UNIQUE (source_country_label),

    CONSTRAINT fk_country_labels_country
        FOREIGN KEY (country_id)
        REFERENCES countries (country_id)
) ENGINE=InnoDB;

-- Store standardized usage segments.
CREATE TABLE segments (
    segment_id INT NOT NULL AUTO_INCREMENT,
    segment_name VARCHAR(50) NOT NULL,

    PRIMARY KEY (segment_id),

    CONSTRAINT uq_segment_name
        UNIQUE (segment_name)
) ENGINE=InnoDB;

-- Preserve original segment labels and map them to standardized segments.
CREATE TABLE segment_labels (
    segment_label_id INT NOT NULL AUTO_INCREMENT,
    source_segment_label VARCHAR(50) NOT NULL,
    segment_id INT NOT NULL,

    PRIMARY KEY (segment_label_id),

    CONSTRAINT uq_source_segment_label
        UNIQUE (source_segment_label),

    CONSTRAINT fk_segment_labels_segment
        FOREIGN KEY (segment_id)
        REFERENCES segments (segment_id)
) ENGINE=InnoDB;

-- Store the permanent identity of each site.
CREATE TABLE sites (
    site_id INT NOT NULL,

    PRIMARY KEY (site_id)
) ENGINE=InnoDB;

-- Store historical site information for each publication list.
CREATE TABLE site_observations (
    list_id SMALLINT NOT NULL,
    site_id INT NOT NULL,
    site_name VARCHAR(255) NOT NULL,
    country_label_id INT NOT NULL,
    segment_label_id INT NOT NULL,

    PRIMARY KEY (list_id, site_id),

    CONSTRAINT fk_site_observations_list
        FOREIGN KEY (list_id)
        REFERENCES publication_lists (list_id),

    CONSTRAINT fk_site_observations_site
        FOREIGN KEY (site_id)
        REFERENCES sites (site_id),

    CONSTRAINT fk_site_observations_country_label
        FOREIGN KEY (country_label_id)
        REFERENCES country_labels (country_label_id),

    CONSTRAINT fk_site_observations_segment_label
        FOREIGN KEY (segment_label_id)
        REFERENCES segment_labels (segment_label_id)
) ENGINE=InnoDB;

-- Store historical rankings, configurations and performance values.
CREATE TABLE ranking_entries (
    list_id SMALLINT NOT NULL,
    system_id INT NOT NULL,
    rank_position SMALLINT NOT NULL,
    manufacturer VARCHAR(100) NOT NULL,
    computer_description VARCHAR(255) NOT NULL,
    rmax_gflops DECIMAL(18,1) NOT NULL,
    rpeak_gflops DECIMAL(18,1) NOT NULL,
    year_appear SMALLINT NOT NULL,
    total_cores INT NOT NULL,
    site_id INT NOT NULL,

    PRIMARY KEY (list_id, system_id),

    CONSTRAINT uq_list_rank
        UNIQUE (list_id, rank_position),

    CONSTRAINT chk_rank_position
        CHECK (rank_position BETWEEN 1 AND 500),

    CONSTRAINT fk_ranking_entries_list
        FOREIGN KEY (list_id)
        REFERENCES publication_lists (list_id),

    CONSTRAINT fk_ranking_entries_system
        FOREIGN KEY (system_id)
        REFERENCES supercomputers (system_id),

    CONSTRAINT fk_ranking_entries_site_observation
        FOREIGN KEY (list_id, site_id)
        REFERENCES site_observations (list_id, site_id),

    INDEX idx_ranking_system (system_id, list_id),
    INDEX idx_ranking_site (list_id, site_id)
) ENGINE=InnoDB;
```

### 2. Extraction, Transformation and Loading (02-etl.sql)

```sql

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
```

### 3. Database Validation (03-validation.sql)

```sql

-- Select the normalized database.
USE top500;

-- Create an independent temporary table for source data verification.
CREATE TEMPORARY TABLE validation_source (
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

    PRIMARY KEY (list_id, system_id),
    UNIQUE (list_id, rank_position)
) ENGINE=InnoDB;

-- Reload the original dataset independently for comparison.
LOAD DATA INFILE '/var/lib/mysql-files/data.tsv'
INTO TABLE validation_source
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

-- Verify that source extraction generates no data warnings.
SHOW WARNINGS;

-- V1: Count the original source records.
SELECT COUNT(*) AS source_records
FROM validation_source;

-- V2: Reconstruct records through the normalized tables.
SELECT COUNT(*) AS reconstructed_records
FROM ranking_entries r
JOIN publication_lists p
    ON p.list_id = r.list_id
JOIN supercomputers sc
    ON sc.system_id = r.system_id
JOIN site_observations so
    ON so.list_id = r.list_id
    AND so.site_id = r.site_id
JOIN sites si
    ON si.site_id = so.site_id
JOIN country_labels cl
    ON cl.country_label_id = so.country_label_id
JOIN countries c
    ON c.country_id = cl.country_id
JOIN segment_labels sl
    ON sl.segment_label_id = so.segment_label_id
JOIN segments sg
    ON sg.segment_id = sl.segment_id;

-- V3: Compare all 17 source attributes with the normalized records.
SELECT COUNT(*) AS missing_or_changed_records
FROM validation_source s
LEFT JOIN ranking_entries r
    ON r.list_id = s.list_id
    AND r.system_id = s.system_id
LEFT JOIN publication_lists p
    ON p.list_id = r.list_id
LEFT JOIN site_observations so
    ON so.list_id = r.list_id
    AND so.site_id = r.site_id
LEFT JOIN country_labels cl
    ON cl.country_label_id = so.country_label_id
LEFT JOIN countries c
    ON c.country_id = cl.country_id
LEFT JOIN segment_labels sl
    ON sl.segment_label_id = so.segment_label_id
WHERE NOT (
    s.list_id <=> r.list_id
    AND s.publication_year <=> p.publication_year
    AND s.publication_month <=> p.publication_month
    AND s.rank_position <=> r.rank_position
    AND s.system_id <=> r.system_id
    AND s.manufacturer <=> r.manufacturer
    AND s.computer_description <=> r.computer_description
    AND s.rmax_gflops <=> r.rmax_gflops
    AND s.rpeak_gflops <=> r.rpeak_gflops
    AND s.source_country_label <=> cl.source_country_label
    AND s.year_appear <=> r.year_appear
    AND s.total_cores <=> r.total_cores
    AND s.source_segment_label <=> sl.source_segment_label
    AND s.site_id <=> r.site_id
    AND s.site_name <=> so.site_name
    AND s.region <=> c.region
    AND s.continent <=> c.continent
);

-- V4: Check for unexpected ranking records not present in the source.
SELECT COUNT(*) AS unexpected_records
FROM ranking_entries r
LEFT JOIN validation_source s
    ON s.list_id = r.list_id
    AND s.system_id = r.system_id
WHERE s.system_id IS NULL;

-- V5: Verify that every publication list contains ranks 1 to 500.
SELECT COUNT(*) AS invalid_publication_lists
FROM (
    SELECT p.list_id
    FROM publication_lists p
    LEFT JOIN ranking_entries r
        ON r.list_id = p.list_id
    GROUP BY p.list_id
    HAVING COUNT(r.system_id) <> 500
        OR COUNT(DISTINCT r.rank_position) <> 500
        OR COALESCE(MIN(r.rank_position), 0) <> 1
        OR COALESCE(MAX(r.rank_position), 0) <> 500
) AS invalid_lists;

-- V6: Verify country standardization.
SELECT COUNT(*) AS incorrect_country_mappings
FROM country_labels cl
JOIN countries c
    ON c.country_id = cl.country_id
WHERE c.country_name <> CASE cl.source_country_label
    WHEN 'Korea, South' THEN 'South Korea'
    WHEN 'Czech Republic' THEN 'Czechia'
    ELSE cl.source_country_label
END;

-- V7: Verify segment standardization.
SELECT COUNT(*) AS incorrect_segment_mappings
FROM segment_labels sl
JOIN segments sg
    ON sg.segment_id = sl.segment_id
WHERE sg.segment_name <> CASE sl.source_segment_label
    WHEN '1' THEN 'Academic'
    WHEN '3' THEN 'Government'
    WHEN '4' THEN 'Industry'
    WHEN '5' THEN 'Others'
    WHEN '6' THEN 'Research'
    WHEN '7' THEN 'Vendor'
    ELSE sl.source_segment_label
END;

-- V8: Display the historical country alias mappings.
SELECT
    cl.source_country_label,
    c.country_name
FROM country_labels cl
JOIN countries c
    ON c.country_id = cl.country_id
WHERE cl.source_country_label IN (
    'Korea, South',
    'South Korea',
    'Czech Republic',
    'Czechia'
)
ORDER BY cl.source_country_label;

-- V9: Display all historical segment mappings.
SELECT
    sl.source_segment_label,
    sg.segment_name
FROM segment_labels sl
JOIN segments sg
    ON sg.segment_id = sl.segment_id
ORDER BY sl.source_segment_label;

-- V10: Confirm that known source performance anomalies are preserved.
SELECT COUNT(*) AS retained_rmax_above_rpeak
FROM ranking_entries
WHERE rmax_gflops > rpeak_gflops;

-- V11: Verify that the permanent database contains nine tables.
SELECT COUNT(*) AS permanent_table_count
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'top500'
    AND TABLE_TYPE = 'BASE TABLE';

-- V12: Check that every permanent database attribute is NOT NULL.
SELECT COUNT(*) AS nullable_permanent_columns
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'top500'
    AND IS_NULLABLE = 'YES';

-- Remove the temporary validation table.
DROP TEMPORARY TABLE validation_source;
```

### Verification Results

| Verification | Result |
|---|---|
| Permanent tables | 9 |
| Primary key constraints | 9 |
| Foreign key constraints | 9 |
| Unique constraints | 6 |
| Check constraints | 2 |
| Source records | 9000 |
| Reconstructed records | 9000 |
| Missing or changed records | 0 |
| Unexpected records | 0 |
| Invalid publication lists | 0 |
| Incorrect country mappings | 0 |
| Incorrect segment mappings | 0 |
| Preserved source performance anomalies | 2 |
| Nullable permanent columns | 0 |

Five negative constraint tests were performed.
MySQL correctly rejected duplicate rankings, invalid ranks,
invalid historical site references, duplicate publication dates,
and invalid publication months.

All five tests passed.

## Application Features

To be completed in Task 4.

## Deployment

To be completed in Task 5.
