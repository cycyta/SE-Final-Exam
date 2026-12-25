const db = require('../db');

async function getSystemOptions() {
    const [rows] = await db.execute(`
        WITH observations AS (
            SELECT
                r.system_id,
                r.computer_description,
                r.manufacturer,
                so.site_name,
                COUNT(*) OVER (
                    PARTITION BY r.system_id
                ) AS appearance_count,
                MAX(r.rank_position) OVER (
                    PARTITION BY r.system_id
                ) - MIN(r.rank_position) OVER (
                    PARTITION BY r.system_id
                ) AS rank_spread,
                ROW_NUMBER() OVER (
                    PARTITION BY r.system_id
                    ORDER BY
                        p.publication_year DESC,
                        p.publication_month DESC
                ) AS latest_row
            FROM ranking_entries AS r
            JOIN publication_lists AS p
                ON r.list_id = p.list_id
            JOIN site_observations AS so
                ON r.list_id = so.list_id
                AND r.site_id = so.site_id
        )
        SELECT
            system_id,
            computer_description,
            manufacturer,
            site_name,
            appearance_count
        FROM observations
        WHERE latest_row = 1
        ORDER BY
            appearance_count DESC,
            rank_spread DESC,
            system_id ASC
    `);

    return rows;
}

async function getRankHistory(systemId) {
    const [rows] = await db.execute(`
        SELECT
            p.list_id,
            p.publication_year,
            p.publication_month,
            r.rank_position,
            ROUND(r.rmax_gflops / 1000, 3) AS rmax_tflops,
            so.site_name
        FROM publication_lists AS p
        LEFT JOIN ranking_entries AS r
            ON p.list_id = r.list_id
            AND r.system_id = ?
        LEFT JOIN site_observations AS so
            ON r.list_id = so.list_id
            AND r.site_id = so.site_id
        ORDER BY
            p.publication_year ASC,
            p.publication_month ASC
    `, [systemId]);

    return rows;
}

module.exports = {
    getSystemOptions,
    getRankHistory
};
