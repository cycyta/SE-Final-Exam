const express = require('express');

const {
    getPerformanceTrends
} = require('../repositories/performance-trends');

const router = express.Router();

const METRICS = {
    max: {
        label: 'Maximum Rmax',
        field: 'max_rmax_tflops',
        description: 'Highest measured Rmax in each publication list.'
    },
    avg: {
        label: 'Average Rmax',
        field: 'avg_rmax_tflops',
        description: 'Mean measured Rmax across computers in each list.'
    },
    total: {
        label: 'Total Rmax',
        field: 'total_rmax_tflops',
        description: 'Sum of individual measured Rmax values in each list.'
    }
};

const formatNumber = new Intl.NumberFormat('en-US', {
    minimumFractionDigits: 3,
    maximumFractionDigits: 3
});

const formatInteger = new Intl.NumberFormat('en-US');

router.get('/', async (req, res) => {
    res.vary('HX-Request');

    const metric = req.query.metric ?? 'max';

    if (
        typeof metric !== 'string' ||
        !Object.hasOwn(METRICS, metric)
    ) {
        return res.status(400).type('text/plain')
            .send('Invalid performance metric.');
    }

    const selectedMetric = METRICS[metric];
    const records = await getPerformanceTrends();

    const chartMaximum = Math.max(
        0,
        ...records.map(row =>
            Number(row[selectedMetric.field])
        )
    );

    const rows = records.map(row => {
        const month = Number(row.publication_month) === 6
            ? 'June'
            : 'November';

        const selectedValue = Number(
            row[selectedMetric.field]
        );

        return {
            listId: Number(row.list_id),
            publication: `${month} ${row.publication_year}`,
            computerCount: Number(row.computer_count),

            maxRaw: Number(row.max_rmax_tflops).toFixed(3),
            avgRaw: Number(row.avg_rmax_tflops).toFixed(3),
            totalRaw: Number(row.total_rmax_tflops).toFixed(3),

            maxRmax: formatNumber.format(row.max_rmax_tflops),
            avgRmax: formatNumber.format(row.avg_rmax_tflops),
            totalRmax: formatNumber.format(row.total_rmax_tflops),

            metricRaw: selectedValue.toFixed(3),
            metricValue: formatNumber.format(selectedValue),

            barPercent: chartMaximum > 0
                ? ((selectedValue / chartMaximum) * 100).toFixed(6)
                : '0'
        };
    });

    const rankingCount = rows.reduce(
        (sum, row) => sum + row.computerCount,
        0
    );

    const viewData = {
        title: 'Performance Trends',
        metric,
        metricLabel: selectedMetric.label,
        metricDescription: selectedMetric.description,
        chartMaximum: formatNumber.format(chartMaximum),
        publicationCount: rows.length,
        rankingCount,
        formattedRankingCount: formatInteger.format(rankingCount),
        rows,
        metricOptions: Object.entries(METRICS).map(
            ([value, item]) => ({
                value,
                label: item.label,
                selected: value === metric
            })
        )
    };

    if (req.get('HX-Request') === 'true') {
        return res.render(
            'partials/performance-trends-results',
            { ...viewData, layout: false }
        );
    }

    return res.render('performance-trends', viewData);
});

module.exports = router;
