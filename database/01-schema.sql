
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
