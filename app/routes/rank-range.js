const express = require('express');

const {
    getPublicationLists
} = require('../repositories/country-sites');

const {
    getRankRange
} = require('../repositories/rank-range');

const router = express.Router();

function publicationLabel(row) {
    const month = new Date(
        Date.UTC(2000, Number(row.publication_month) - 1, 1)
    ).toLocaleString('en-US', {
        month: 'long',
        timeZone: 'UTC'
    });

    return `${month} ${row.publication_year}`;
}

function validPositiveInteger(value) {
    return typeof value === 'string' &&
        /^[1-9]\d*$/.test(value);
}

function validRank(value) {
    return validPositiveInteger(value) &&
        Number(value) >= 1 &&
        Number(value) <= 500;
}

function invalidInput(req, res, message) {
    if (req.get('HX-Request') === 'true') {
        return res.status(400).render(
            'partials/rank-range-results',
            {
                layout: false,
                validationError: message
            }
        );
    }

    return res.status(400).render('error', {
        title: 'Invalid rank range',
        message
    });
}

router.get('/', async (req, res) => {
    const requestedList = req.query.list;
    const minInput = req.query.min ?? '1';
    const maxInput = req.query.max ?? '10';

    res.vary('HX-Request');

    if (
        !validRank(minInput) ||
        !validRank(maxInput)
    ) {
        return invalidInput(
            req,
            res,
            'Starting and ending ranks must be integers from 1 to 500.'
        );
    }

    const minRank = Number(minInput);
    const maxRank = Number(maxInput);

    if (minRank > maxRank) {
        return invalidInput(
            req,
            res,
            'Starting rank must not exceed ending rank.'
        );
    }

    if (
        requestedList !== undefined &&
        !validPositiveInteger(requestedList)
    ) {
        return invalidInput(
            req,
            res,
            'Select a valid publication list.'
        );
    }

    const lists = await getPublicationLists();

    const selectedList = requestedList === undefined
        ? lists[0]
        : lists.find(list =>
            String(list.list_id) === requestedList
        );

    if (!selectedList) {
        return invalidInput(
            req,
            res,
            'Select a valid publication list.'
        );
    }

    const rows = await getRankRange(
        selectedList.list_id,
        minRank,
        maxRank
    );

    const model = {
        title: 'Rank Range',
        listId: selectedList.list_id,
        publication: publicationLabel(selectedList),
        minRank,
        maxRank,
        resultCount: rows.length,
        hasRows: rows.length > 0,

        lists: lists.map(list => ({
            id: list.list_id,
            label: publicationLabel(list),
            selected: String(list.list_id) ===
                String(selectedList.list_id)
        })),

        rows: rows.map(row => ({
            rank: row.rank_position,
            systemId: row.system_id,
            description: row.computer_description ?? '-',
            manufacturer: row.manufacturer ?? '-',
            siteName: row.site_name ?? '-',
            countryName: row.country_name ?? '-',
            rmax: row.rmax_tflops === null
                ? '-'
                : Number(row.rmax_tflops).toLocaleString('en-US', {
                    minimumFractionDigits: 3,
                    maximumFractionDigits: 3
                })
        }))
    };

    if (req.get('HX-Request') === 'true') {
        return res.render('partials/rank-range-results', {
            layout: false,
            ...model
        });
    }

    return res.render('rank-range', model);
});

module.exports = router;
