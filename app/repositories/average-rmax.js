const db = require('../db');

// Retrieve available publication lists in chronological order.
async function getPublicationLists() {
    const [rows] = await db.execute(`
        SELECT list_id, publication_year, publication_month
        FROM publication_lists
        ORDER BY publication_year DESC, publication_month DESC
    `);
    return rows;
}

// Calculate average Rmax by canonical segment and publication list.
async function getAverageRmax(listId, sort = 'desc') {
    const orderings = {
        desc: 'AVG(r.rmax_gflops) DESC',
        asc: 'AVG(r.rmax_gflops) ASC',
        list: `p.publication_year DESC,
               p.publication_month DESC,
               AVG(r.rmax_gflops) DESC`
    };

    if (!Object.hasOwn(orderings, sort)) {
        throw new Error('Invalid ordering');
    }

    const filtered = listId !== null;
    const where = filtered ? 'WHERE p.list_id = ?' : '';
    const params = filtered ? [listId] : [];

    const [rows] = await db.execute(`
        SELECT
            p.list_id,
            p.publication_year,
            p.publication_month,
            s.segment_name,
            COUNT(*) AS computer_count,
            ROUND(AVG(r.rmax_gflops) / 1000, 3)
                AS average_rmax_tflops
        FROM ranking_entries AS r
        JOIN publication_lists AS p
            ON r.list_id = p.list_id
        JOIN site_observations AS so
            ON r.list_id = so.list_id
            AND r.site_id = so.site_id
        JOIN segment_labels AS sl
            ON so.segment_label_id = sl.segment_label_id
        JOIN segments AS s
            ON sl.segment_id = s.segment_id
        ${where}
        GROUP BY
            p.list_id,
            p.publication_year,
            p.publication_month,
            s.segment_id,
            s.segment_name
        ORDER BY
            ${orderings[sort]},
            p.publication_year DESC,
            p.publication_month DESC,
            s.segment_name ASC
    `, params);

    return rows;
}

module.exports = { getPublicationLists, getAverageRmax };
