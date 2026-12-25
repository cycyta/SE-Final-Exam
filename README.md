# TOP500 Explorer

Software Engineering Take-Home Final Examination project: a three-tier
web application for exploring TOP500 supercomputer rankings and
performance history.

## Technology Stack

- Frontend: HTML, CSS, Handlebars, and HTMX
- Application: Node.js and Express.js
- Database client: `mysql2`
- Database: MySQL 8.4 with InnoDB
- Deployment: Docker and Docker Compose
- Version control: Git and GitHub

## Quick Start

### Prerequisites

- Git
- Docker Desktop, or Docker Engine with Docker Compose
- Docker running before deployment

### Run the application

```sh
git clone https://github.com/cycyta/SE-Final-Exam.git
cd SE-Final-Exam
docker compose up
```

The application is intended to be available at
<http://127.0.0.1:3035/>. Its readiness endpoint is
<http://127.0.0.1:3035/health>; when ready, it reports `status: "ok"`
and `rankings: 9000`.

This command builds and starts the web and database services. On the
first startup with a new database volume, MySQL initializes the schema,
loads the supplied TSV data, and configures the application's
read-only database account. Compose waits for the database health check
before starting the web application. See
[Docker Compose Deployment Configuration](#docker-compose-deployment-configuration)
for configuration, persistence, and shutdown details.

Optionally start in the background:

```sh
docker compose up -d
```

## Dataset Overview

The application uses the supplied TOP500 examination dataset at
`data/data.tsv`. It is a tab-separated file covering June 2018 through
November 2026. It contains 9,000 historical ranking records across 18
publication lists, with 500 records in each list.

| Measure | Dataset count |
|---|---:|
| Historical ranking records | 9,000 |
| Unique supercomputers | 1,516 |
| Publication lists | 18 |
| Countries | 49 |
| Segments | 6 |
| Sites | 522 |
| Historical site observations | 4,162 |

Ranking records are historical appearances, not unique systems. A
supercomputer may therefore appear in multiple publication lists.
Source values and unusual source observations are preserved; the
documented performance-unit conversion is explained under
[Database Design and Normalization](#database-design-and-normalization).

## Examination Requirements and Implemented Features

All five technical examination tasks have been implemented and verified.
The final fresh-clone deployment verification is recorded under
[Docker Compose verification](#docker-compose-verification).

The application implements the five required analyses and one additional
historical performance analysis. Each feature uses the supplied dataset
and updates results through HTMX while retaining standard form actions
for progressive enhancement.

### 1. Average Rmax — `/average-rmax`

Calculates average Rmax using SQL `AVG`, grouped by segment and
publication list. Users can view all lists or select one, and order
results by highest average first, lowest average first, or newest
publication first (with average performance as a tie-breaker).
Stored GFlop/s values are converted to TFlop/s by dividing by 1,000.

### 2. Segment Counts — `/segment-counts`

Users select a publication list and see the number of ranked
supercomputers in each canonical segment. Results are ordered by count
descending, then segment name; all six segments are represented,
including segments with zero systems in the selected list.

### 3. Rank History — `/rank-history`

Users search systems by system ID, computer description, manufacturer,
or site, then choose a supercomputer to inspect its rankings across all
publication lists in chronological order. Lists where it did not appear
are shown as “Not ranked.”

### 4. Country and Site Counts — `/country-sites`

Users select a country and publication list. The results group the
historical ranking records by site and order sites by computer count
descending, then site name and site ID. A clear empty state is shown if
the country has no systems in that list.

### 5. Rank Range — `/rank-range`

Users select a publication list and inclusive minimum and maximum ranks.
Valid values are integers from 1 through 500; reversed or otherwise
invalid ranges receive an HTTP 400 response with a validation message.
Results are ordered by rank.

### 6. Historical Performance Trends — `/performance-trends`

The additional feature presents maximum, average, and total Rmax for
each publication list, with a historical chart and corresponding data
table. Data is ordered chronologically, and users select the chart
metric through an HTMX update. This adds cross-list performance trend
analysis beyond the five required point-in-time and system-level
queries.

## Three-Tier Application Architecture

The application separates presentation, request handling, and database
access:

```mermaid
flowchart LR
    User[User] -->|HTML forms and HTMX| Views[Presentation layer<br/>Handlebars, HTML, CSS, HTMX]
    Views -->|HTTP requests| Routes[Application layer<br/>Node.js and Express routes]
    Routes -->|Repository calls| Repositories[Data access<br/>Repository modules and mysql2]
    Repositories -->|Parameterized SQL| MySQL[(MySQL normalized database)]
    MySQL --> Repositories --> Routes -->|HTML pages or fragments| Views
```

- **Presentation:** Handlebars layouts, views and partials render HTML,
  forms, tables, charts, and HTMX result fragments. CSS supplies the
  visual presentation.
- **Application:** Express routes validate request parameters, call
  repository functions, and select full-page or HTMX responses.
- **Data:** Repository modules use `mysql2` to execute parameterized SQL
  against the normalized MySQL schema.

## Software Engineering Principles

- **Separation of concerns and three-tier design:** routes, query
  repositories, templates, and styles have separate responsibilities.
- **Modularity:** features have dedicated route and repository modules.
- **Normalization and history:** identities are separated from
  publication-specific ranking and site observations.
- **Maintainability:** consistent project organization, shared
  Handlebars layouts and partials, and reusable CSS styles and variables.
- **Defensive programming:** routes validate user-supplied identifiers,
  sort options, metrics, and rank ranges before querying.
- **Security and least privilege:** queries are parameterized, the web
  account receives read-only database access, and database connection
  settings are supplied through environment variables.
- **Verification and regression checks:** SQL validation and reusable
  HTTP checks cover records, responses, HTMX fragments, invalid inputs,
  and rank-range boundaries.
- **Reproducibility:** Dockerfiles, Compose configuration, and the npm
  lock file support repeatable setup and deployment.
- **Version control:** the commit history records individual
  examination tasks and feature development; current Task 5 commit
  status is described under [Version Control](#version-control).

These practices support the examination requirements and project
quality; they are not additional grading requirements.

## UI/UX and Accessibility

The overview retains four dataset statistics and provides six clickable
feature cards. Navigation is consistent across pages and highlights the
current route. Responsive styles cover desktop, tablet, and narrow
mobile layouts, including compact two-column mobile navigation.

Forms and buttons use consistent styling; HTMX requests display loading
indicators. Result tables remain complete and can be scrolled
horizontally in their containers on narrow screens, with a mobile
scrolling instruction. Empty results and validation errors have visible
messages. Keyboard focus indicators, skip-to-content navigation,
associated form labels, and status/alert semantics support keyboard and
assistive-technology use.

Visual checks were made at desktop and representative mobile sizes,
including a 375 × 812 viewport. This is not a claim of full WCAG
conformance, comprehensive automated accessibility certification, or
testing on every browser and device.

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

The SQL validation procedure and recorded validation results
are documented under [Testing and Validation](#testing-and-validation).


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

### 4. Web reader permissions (04-reader-access.sql)

This initialization script grants the application account only
`SELECT` access to the `top500` database:

```sql
-- Grant the web application read-only access after schema creation and ETL.
-- The MySQL Docker image creates the account during initialization.

GRANT SELECT ON top500.* TO 'top500_reader'@'%';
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

## Testing and Validation

### SQL data validation

`database/03-validation.sql` independently reloads the original TSV
into a temporary validation table, reconstructs and compares normalized
records, checks ranking coverage and standardized mappings, reports
preserved source anomalies, and inspects schema constraints and
nullability. The script is separate from Docker's automatic
initialization; the database Dockerfile does not execute it.

With the Compose services running, it can be run from Windows
PowerShell from the repository root without putting a password in the
command line:

```powershell
$sql = Get-Content -Raw .\database\03-validation.sql
$sql | docker compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql --user=root top500'
```

The database image includes the source file in MySQL's permitted
`/var/lib/mysql-files/` directory. The temporary validation table is
dropped at the end of the script.

The recorded SQL validation results are:

| Check | Result |
|---|---:|
| Permanent tables / primary keys / foreign keys | 9 / 9 / 9 |
| Unique constraints / check constraints | 6 / 2 |
| Source / reconstructed records | 9,000 / 9,000 |
| Missing or changed / unexpected ranking records | 0 / 0 |
| Invalid publication lists | 0 |
| Incorrect country / segment mappings | 0 / 0 |
| Preserved source records with Rmax greater than Rpeak | 2 |
| Nullable permanent columns | 0 |

Five negative constraint checks were also recorded: duplicate rankings,
invalid ranks, invalid historical site references, duplicate
publication dates, and invalid publication months were rejected.

### Application and HTTP testing

Application feature testing covered SQL aggregation and results,
HTMX partial responses, invalid inputs, rank-range boundaries, and UI
regression checks. The reusable Windows PowerShell 5.1 integration
script is [`scripts/test-http.ps1`](scripts/test-http.ps1). It checks
health response values, the homepage, all six feature routes, CSS,
HTMX and favicon assets, representative HTMX fragments, range bounds
and invalid inputs. It prints a result per named test case and exits
nonzero if a test fails.

Run it against the default deployment:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-http.ps1 -BaseUrl "http://127.0.0.1:3035"
```

For an isolated test deployment on port 3036:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-http.ps1 -BaseUrl "http://127.0.0.1:3036"
```

The current script contains 23 named test cases. The verified
PowerShell run against port 3036 reported **23 PASS, 0 FAIL (100% pass
rate)**.

### Docker Compose verification

The recorded isolated Compose checks reported healthy database and web
services, a health response with 9,000 ranking records, 10 passing
integration checks, verified read-only reader permissions, and
database statistics matching the baseline. Persistence was reported
as verified after recreating the Compose containers while retaining
the named database volume; the expected ranking record count remained
available. Port 3036 was used for that isolated environment. It is not
the default examiner port.

On December 25, 2026, the final application and deployment commit
(`510758f`) was freshly cloned from GitHub into
`D:\SE-Final-Exam-final-check` and deployed with `docker compose up`.
The fresh clone succeeded; automatic database schema initialization
completed, and the automatic ETL imported all 9,000 ranking records.
The database and web services started successfully. The application
health endpoint returned `OK` with 9,000 rankings, all 23 automated
HTTP integration and regression tests passed with zero failures, and
the homepage loaded at <http://127.0.0.1:3035/>. The displayed dataset
statistics matched the expected values.

### Independent technical review

A read-only review with GitHub Copilot Agent identified no critical
data-integrity or application defects. This review is not a formal
security certification or a guarantee of correctness.

## Docker Compose Deployment Configuration

The intended examination workflow is `docker compose up` as shown in
[Quick Start](#quick-start). The Compose configuration builds two
services:

- `db` builds from `database/Dockerfile`, based on MySQL 8.4. The
  Dockerfile copies `data/data.tsv` into MySQL's import directory and
  copies `01-schema.sql`, `02-etl.sql`, and `04-reader-access.sql` into
  `/docker-entrypoint-initdb.d/`.
- `web` builds from `app/Dockerfile`, installs the locked production
  dependencies, and runs the Express application on container port
  3000. Its database host, port, database, reader name, and password are
  configured through environment variables.

MySQL runs the schema, ETL, and reader-permission scripts automatically
when it initializes an empty data directory. This initialization does
not rerun for a previously initialized volume. The database health
check verifies that the reader can query `ranking_entries` and receives
9,000 records. Compose waits for that check before starting the web
service. The web health check calls `/health` and verifies the ready
status and expected ranking count.

The named `mysql-data` volume preserves database files across container
recreation. The web service is published on the host loopback interface
at port 3035 by default. To choose another host port, set
`TOP500_WEB_PORT`.

### Supported environment variables

| Variable | Default behavior | Purpose |
|---|---|---|
| `TOP500_WEB_PORT` | `3035` | Host port bound to the web application |
| `TOP500_ROOT_PASSWORD` | Compose's local demonstration root credential | MySQL root credential for database initialization |
| `TOP500_DB_PASSWORD` | Compose's local demonstration reader credential | Password for the `top500_reader` account and web connection |

The Compose password defaults are for local examination
demonstration only and are not production credentials. For a new
database volume, configure any password overrides before the first
`docker compose up`. MySQL initialization does not change account
passwords in a volume that already exists when environment values are
changed. Do not commit private values; the repository's `.gitignore`
excludes local `.env` files.

### Stop and retain database data

```sh
docker compose down
```

This removes the Compose containers and network but retains the
`mysql-data` volume. Do not use `docker compose down -v` for normal
shutdown: `-v` also removes the database volume and its data.

For isolated verification, the local test environment used Compose
project name `se-final-compose-check` and host port 3036. The default
examiner workflow remains port 3035.

## Project Structure

```text
.
|-- app/
|   |-- repositories/       # Parameterized database queries
|   |-- routes/             # Express request validation and responses
|   |-- views/              # Handlebars pages, layouts, and partials
|   |-- public/              # CSS and static assets
|   |-- app.js
|   |-- db.js
|   |-- Dockerfile
|   |-- package.json
|   `-- package-lock.json
|-- database/
|   |-- 01-schema.sql
|   |-- 02-etl.sql
|   |-- 03-validation.sql
|   |-- 04-reader-access.sql
|   `-- Dockerfile
|-- data/
|   `-- data.tsv
|-- scripts/
|   `-- test-http.ps1
|-- compose.yaml
`-- README.md
```

## Version Control

The Git history includes task-specific commits for Tasks 1–3, the
Task 4 application foundation, and separate feature commits for
Features 1–6. It also includes commits for navigation/favicon work,
responsive UI and accessibility, and reusable HTTP integration tests.
Examples from the current history include:

| Work | Commit |
|---|---|
| Task 1 repository and dataset | `377df53` |
| Task 2 normalized database and ER model | `d108b26` |
| Task 3 schema, ETL, and validation | `9e4a754` |
| Task 4 application foundation | `6921216` |
| Feature 1 — Average Rmax | `87b9663` |
| Feature 2 — Segment Counts | `b2411e1` |
| Feature 3 — Rank History | `96f0439` |
| Feature 4 — Country and Site Counts | `beae32c` |
| Feature 5 — Rank Range | `85ad438` |
| Feature 6 — Performance Trends | `1c07bcc` |
| Responsive UI and accessibility | `5c1d95d` |
| HTTP integration and regression tests | `d612640` |
| Task 5 — deployment and fresh-clone verification | `510758f` |

## Known Limitations

- Segment-code mappings are inferred from the supplied dataset and are
  not presented as an official TOP500 code dictionary.
- The project is intended as a local examination demonstration.
  Production deployment would require production-grade secrets and
  operational security configuration.
