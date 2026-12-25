-- Grant the web application read-only access after schema creation and ETL.
-- The MySQL Docker image creates the account during initialization.

GRANT SELECT ON top500.* TO 'top500_reader'@'%';
