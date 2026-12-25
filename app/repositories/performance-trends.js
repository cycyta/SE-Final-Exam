const db = require('../db');

async function getPerformanceTrends() {
    const [rows] = await db.execute(`
        SELECT
            p.list_id,
            p.publication_year,
            p.publication_month,
            COUNT(*) AS computer_count,
            ROUND(MAX(r.rmax_gflops) / 1000, 3)
                AS max_rmax_tflops,
            ROUND(AVG(r.rmax_gflops) / 1000, 3)
                AS avg_rmax_tflops,
            ROUND(SUM(r.rmax_gflops) / 1000, 3)
                AS total_rmax_tflops
        FROM ranking_entries AS r
        JOIN publication_lists AS p
            ON r.list_id = p.list_id
        GROUP BY
            p.list_id,
            p.publication_year,
            p.publication_month
        ORDER BY
            p.publication_year ASC,
            p.publication_month ASC
    `);

    return rows;
}

module.exports = { getPerformanceTrends };
