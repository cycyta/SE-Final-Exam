const express = require('express');
const {
    getSystemOptions,
    getRankHistory
} = require('../repositories/rank-history');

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

function filterSystems(systems, query) {
    if (!query) return systems;

    const keyword = query.toLowerCase();

    return systems.filter(system =>
        [
            system.system_id,
            system.computer_description,
            system.manufacturer,
            system.site_name
        ].some(value =>
            String(value ?? '').toLowerCase().includes(keyword)
        )
    );
}

function systemLabel(system) {
    const description = String(
        system.computer_description ?? ''
    ).trim();

    return `#${system.system_id} | ${system.site_name ?? ''} | ${description}`;
}

function buildOptions(systems, selectedId, query) {
    return {
        query,
        hasSystems: systems.length > 0,
        matchingCount: systems.length.toLocaleString('en-US'),
        systems: systems.map(system => ({
            id: system.system_id,
            label: systemLabel(system),
            selected: String(system.system_id) === String(selectedId)
        }))
    };
}

function invalidInput(res) {
    return res.status(400).render('error', {
        title: 'Invalid input',
        message: 'Enter a valid system ID or search term.'
    });
}

router.get('/options', async (req, res) => {
    const query = req.query.q ?? '';

    if (typeof query !== 'string' || query.length > 120) {
        return invalidInput(res);
    }

    const systems = await getSystemOptions();
    const matches = filterSystems(systems, query.trim());

    res.render('partials/rank-history-options', {
        layout: false,
        ...buildOptions(
            matches,
            matches[0]?.system_id,
            query.trim()
        )
    });
});

router.get('/', async (req, res) => {
    const query = req.query.q ?? '';
    const requestedId = req.query.system;

    if (
        typeof query !== 'string' ||
        query.length > 120 ||
        (
            requestedId !== undefined &&
            (
                typeof requestedId !== 'string' ||
                !/^[1-9]\d*$/.test(requestedId)
            )
        )
    ) {
        return invalidInput(res);
    }

    const systems = await getSystemOptions();
    const matches = filterSystems(systems, query.trim());

    const selected = requestedId === undefined
        ? matches[0]
        : matches.find(system =>
            String(system.system_id) === requestedId
        );

    if (requestedId !== undefined && !selected) {
        return invalidInput(res);
    }

    const history = selected
        ? await getRankHistory(selected.system_id)
        : [];

    const ranked = history.filter(
        row => row.rank_position !== null
    );

    const model = {
        title: 'Rank History',
        ...buildOptions(
            matches,
            selected?.system_id,
            query.trim()
        ),
        hasSelection: Boolean(selected),
        systemId: selected?.system_id,
        selectedLabel: selected ? systemLabel(selected) : '',
        publicationCount: history.length,
        rankedCount: ranked.length,
        notRankedCount: history.length - ranked.length,
        rows: history.map(row => ({
            listId: row.list_id,
            publication: publicationLabel(row),
            rankValue: row.rank_position ?? '',
            rankDisplay: row.rank_position ?? 'Not ranked',
            rmax: row.rmax_tflops === null
                ? '-'
                : Number(row.rmax_tflops).toLocaleString('en-US', {
                    minimumFractionDigits: 3,
                    maximumFractionDigits: 3
                }),
            siteName: row.site_name ?? '-'
        }))
    };

    res.vary('HX-Request');

    if (req.get('HX-Request') === 'true') {
        return res.render('partials/rank-history-results', {
            layout: false,
            ...model
        });
    }

    res.render('rank-history', model);
});

module.exports = router;
