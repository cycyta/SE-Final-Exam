const db = require('../db');

// Retrieve the dashboard summary from the normalized database.
async function getOverview() {
    const [rows] = await db.execute(`
        SELECT
            (SELECT COUNT(*) FROM ranking_entries) AS totalRankings,
            (SELECT COUNT(*) FROM supercomputers) AS uniqueSystems,
            (SELECT COUNT(*) FROM publication_lists) AS publicationLists,
            (SELECT COUNT(*) FROM countries) AS countries
    `);

    return rows[0];
}

module.exports = { getOverview };