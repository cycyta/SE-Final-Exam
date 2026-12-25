const express = require('express');

const {
    getPublicationLists,
    getCountries,
    getDefaultCountry,
    getCountrySiteCounts
} = require('../repositories/country-sites');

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

function validId(value) {
    return value === undefined ||
        (
            typeof value === 'string' &&
            /^[1-9]\d*$/.test(value)
        );
}

function invalidInput(res) {
    return res.status(400).render('error', {
        title: 'Invalid input',
        message: 'Select a valid publication list and country.'
    });
}

router.get('/', async (req, res) => {
    const requestedList = req.query.list;
    const requestedCountry = req.query.country;

    if (
        !validId(requestedList) ||
        !validId(requestedCountry)
    ) {
        return invalidInput(res);
    }

    const [lists, countries] = await Promise.all([
        getPublicationLists(),
        getCountries()
    ]);

    const selectedList = requestedList === undefined
        ? lists[0]
        : lists.find(list =>
            String(list.list_id) === requestedList
        );

    if (!selectedList) {
        return invalidInput(res);
    }

    const defaultCountryId = requestedCountry === undefined
        ? await getDefaultCountry(selectedList.list_id)
        : null;

    const selectedCountry = requestedCountry === undefined
        ? (
            countries.find(country =>
                String(country.country_id) === String(defaultCountryId)
            ) ?? countries[0]
        )
        : countries.find(country =>
            String(country.country_id) === requestedCountry
        );

    if (!selectedCountry) {
        return invalidInput(res);
    }

    const rows = await getCountrySiteCounts(
        selectedList.list_id,
        selectedCountry.country_id
    );

    const total = rows.reduce(
        (sum, row) => sum + Number(row.computer_count),
        0
    );

    const model = {
        title: 'Country and Site Counts',
        listId: selectedList.list_id,
        countryId: selectedCountry.country_id,
        publication: publicationLabel(selectedList),
        countryName: selectedCountry.country_name,
        rankingCount: total,
        siteCount: rows.length,
        hasRows: rows.length > 0,

        lists: lists.map(list => ({
            id: list.list_id,
            label: publicationLabel(list),
            selected: String(list.list_id) ===
                String(selectedList.list_id)
        })),

        countries: countries.map(country => ({
            id: country.country_id,
            name: country.country_name,
            selected: String(country.country_id) ===
                String(selectedCountry.country_id)
        })),

        rows: rows.map(row => ({
            siteId: row.site_id,
            siteName: row.site_name,
            computerCount: Number(row.computer_count),
            percentage: total > 0
                ? (100 * Number(row.computer_count) / total).toFixed(1)
                : '0.0'
        }))
    };

    res.vary('HX-Request');

    if (req.get('HX-Request') === 'true') {
        return res.render('partials/country-sites-results', {
            layout: false,
            ...model
        });
    }

    return res.render('country-sites', model);
});

module.exports = router;
