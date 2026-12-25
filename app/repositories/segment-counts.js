const db = require('../db');

// Return every segment, including segments with zero computers.
async function getSegmentCounts(listId) {
    const [rows] = await db.execute(`
        SELECT
            s.segment_id,
            s.segment_name,
            COALESCE(c.computer_count, 0) AS computer_count
        FROM segments AS s
        LEFT JOIN (
            SELECT
                sl.segment_id,
                COUNT(*) AS computer_count
            FROM ranking_entries AS r
            JOIN site_observations AS so
                ON r.list_id = so.list_id
                AND r.site_id = so.site_id
            JOIN segment_labels AS sl
                ON so.segment_label_id = sl.segment_label_id
            WHERE r.list_id = ?
            GROUP BY sl.segment_id
        ) AS c
            ON s.segment_id = c.segment_id
        ORDER BY
            computer_count DESC,
            s.segment_name ASC
    `, [listId]);

    return rows;
}

module.exports = { getSegmentCounts };
