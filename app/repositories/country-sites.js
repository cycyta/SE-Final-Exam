const db = require('../db');

async function getPublicationLists() {
    const [rows] = await db.execute(`
        SELECT
            list_id,
            publication_year,
            publication_month
        FROM publication_lists
        ORDER BY
            publication_year DESC,
            publication_month DESC
    `);

    return rows;
}

async function getCountries() {
    const [rows] = await db.execute(`
        SELECT
            country_id,
            country_name
        FROM countries
        ORDER BY country_name ASC, country_id ASC
    `);

    return rows;
}

async function getDefaultCountry(listId) {
    const [rows] = await db.execute(`
        SELECT
            cl.country_id,
            COUNT(*) AS computer_count
        FROM ranking_entries AS r
        JOIN site_observations AS so
            ON r.list_id = so.list_id
            AND r.site_id = so.site_id
        JOIN country_labels AS cl
            ON so.country_label_id = cl.country_label_id
        WHERE r.list_id = ?
        GROUP BY cl.country_id
        ORDER BY computer_count DESC, cl.country_id ASC
        LIMIT 1
    `, [listId]);

    return rows[0]?.country_id ?? null;
}

async function getCountrySiteCounts(listId, countryId) {
    const [rows] = await db.execute(`
        SELECT
            so.site_id,
            so.site_name,
            COUNT(*) AS computer_count
        FROM ranking_entries AS r
        JOIN site_observations AS so
            ON r.list_id = so.list_id
            AND r.site_id = so.site_id
        JOIN country_labels AS cl
            ON so.country_label_id = cl.country_label_id
        WHERE r.list_id = ?
            AND cl.country_id = ?
        GROUP BY
            so.site_id,
            so.site_name
        ORDER BY
            computer_count DESC,
            so.site_name ASC,
            so.site_id ASC
    `, [listId, countryId]);

    return rows;
}

module.exports = {
    getPublicationLists,
    getCountries,
    getDefaultCountry,
    getCountrySiteCounts
};
