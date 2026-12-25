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

To be completed in Task 3.

## Application Features

To be completed in Task 4.

## Deployment

To be completed in Task 5.
