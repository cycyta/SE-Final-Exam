const express = require('express');
const {
    getPublicationLists
} = require('../repositories/average-rmax');
const {
    getSegmentCounts
} = require('../repositories/segment-counts');

const router = express.Router();

const months = [
    'January', 'February', 'March', 'April',
    'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December'
];

function publicationLabel(row) {
    return `${months[row.publication_month - 1]} ${row.publication_year}`;
}

router.get('/', async (req, res) => {
    const lists = await getPublicationLists();

    if (lists.length === 0) {
        return res.status(503).render('error', {
            title: 'Data unavailable',
            message: 'No publication lists are available.'
        });
    }

    const rawList = req.query.list ?? String(lists[0].list_id);

    if (
        typeof rawList !== 'string' ||
        !/^[1-9]\d*$/.test(rawList)
    ) {
        return res.status(400).render('error', {
            title: 'Invalid selection',
            message: 'Please select a valid publication list.'
        });
    }

    const listId = Number(rawList);

    const selectedList = lists.find(
        row => Number(row.list_id) === listId
    );

    if (!selectedList) {
        return res.status(400).render('error', {
            title: 'Invalid publication list',
            message: 'The selected publication list does not exist.'
        });
    }

    const results = await getSegmentCounts(listId);

    const rankingCount = results.reduce(
        (sum, row) => sum + Number(row.computer_count),
        0
    );

    const rows = results.map(row => {
        const count = Number(row.computer_count);

        return {
            segmentName: row.segment_name,
            count,
            countFormatted: count.toLocaleString('en-US'),
            percentage: rankingCount > 0
                ? (100 * count / rankingCount).toFixed(1)
                : '0.0'
        };
    });

    const model = {
        title: 'Supercomputers by Segment',
        listId,
        selectedListLabel: publicationLabel(selectedList),
        lists: lists.map(row => ({
            id: row.list_id,
            label: publicationLabel(row),
            selected: Number(row.list_id) === listId
        })),
        rows,
        segmentCount: rows.length,
        rankingCount,
        rankingCountFormatted: rankingCount.toLocaleString('en-US'),
        meterMax: Math.max(1, rankingCount)
    };

    res.vary('HX-Request');

    if (req.get('HX-Request') === 'true') {
        return res.render('partials/segment-counts-results', {
            layout: false,
            ...model
        });
    }

    res.render('segment-counts', model);
});

module.exports = router;
