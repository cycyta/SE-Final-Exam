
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
