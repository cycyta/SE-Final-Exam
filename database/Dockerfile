FROM mysql:8.4

COPY --chown=mysql:mysql data/data.tsv /var/lib/mysql-files/data.tsv

COPY database/01-schema.sql database/02-etl.sql database/04-reader-access.sql /docker-entrypoint-initdb.d/
