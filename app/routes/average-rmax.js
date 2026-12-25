const express = require('express');
const {
    getPublicationLists,
    getAverageRmax
} = require('../repositories/average-rmax');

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
    const rawList = req.query.list ?? '';
    const sort = req.query.sort ?? 'desc';

    const validSorts = ['desc', 'asc', 'list'];

    if (
        typeof rawList !== 'string' ||
        (rawList !== '' && !/^[1-9]\d*$/.test(rawList)) ||
        !validSorts.includes(sort)
    ) {
        return res.status(400).render('error', {
            title: 'Invalid selection',
            message: 'Please select a valid publication list and ordering.'
        });
    }

    const publicationLists = await getPublicationLists();
    const listId = rawList === '' ? null : Number(rawList);

    if (
        listId !== null &&
        !publicationLists.some(row => Number(row.list_id) === listId)
    ) {
        return res.status(400).render('error', {
            title: 'Invalid publication list',
            message: 'The selected publication list does not exist.'
        });
    }

    const results = await getAverageRmax(listId, sort);

    const rows = results.map(row => ({
        listId: row.list_id,
        listLabel: publicationLabel(row),
        segmentName: row.segment_name,
        computerCount: Number(row.computer_count).toLocaleString('en-US'),
        averageRmax: Number(row.average_rmax_tflops).toLocaleString(
            'en-US',
            { minimumFractionDigits: 3, maximumFractionDigits: 3 }
        )
    }));

    const rankingCount = results.reduce(
        (sum, row) => sum + Number(row.computer_count),
        0
    );

    const model = {
        title: 'Average Rmax',
        allLists: listId === null,
        lists: publicationLists.map(row => ({
            id: row.list_id,
            label: publicationLabel(row),
            selected: Number(row.list_id) === listId
        })),
        sortOptions: [
            { value: 'desc', label: 'Average Rmax: highest first' },
            { value: 'asc', label: 'Average Rmax: lowest first' },
            { value: 'list', label: 'Newest publication list first' }
        ].map(option => ({
            ...option,
            selected: option.value === sort
        })),
        rows,
        resultCount: rows.length,
        rankingCount,
        rankingCountFormatted: rankingCount.toLocaleString('en-US')
    };

    res.vary('HX-Request');

    if (req.get('HX-Request') === 'true') {
        return res.render('partials/average-rmax-results', {
            layout: false,
            ...model
        });
    }

    res.render('average-rmax', model);
});

module.exports = router;
