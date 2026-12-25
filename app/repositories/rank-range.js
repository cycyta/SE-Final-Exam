const db = require('../db');

async function getRankRange(listId, minRank, maxRank) {
    const [rows] = await db.execute(`
        SELECT
            r.rank_position,
            r.system_id,
            r.computer_description,
            r.manufacturer,
            so.site_name,
            c.country_name,
            ROUND(r.rmax_gflops / 1000, 3) AS rmax_tflops
        FROM ranking_entries AS r
        JOIN site_observations AS so
            ON r.list_id = so.list_id
            AND r.site_id = so.site_id
        JOIN country_labels AS cl
            ON so.country_label_id = cl.country_label_id
        JOIN countries AS c
            ON cl.country_id = c.country_id
        WHERE r.list_id = ?
            AND r.rank_position BETWEEN ? AND ?
        ORDER BY r.rank_position ASC
    `, [listId, minRank, maxRank]);

    return rows;
}

module.exports = { getRankRange };
