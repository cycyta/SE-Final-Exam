const express = require('express');
const path = require('path');
const { engine } = require('express-handlebars');
const { getOverview } = require('./repositories/top500');

const app = express();

app.disable('x-powered-by');

app.engine('handlebars', engine({
    defaultLayout: 'main',
    layoutsDir: path.join(__dirname, 'views', 'layouts'),
    partialsDir: path.join(__dirname, 'views', 'partials'),
    helpers: {
        formatNumber: value => Number(value).toLocaleString('en-US')
    }
}));

app.set('view engine', 'handlebars');
app.set('views', path.join(__dirname, 'views'));

app.use('/assets', express.static(
    path.join(__dirname, 'public')
));

// Serve HTMX locally without relying on an external CDN.
app.get('/assets/htmx.min.js', (req, res) => {
    res.sendFile(path.join(
        __dirname,
        'node_modules',
        'htmx.org',
        'dist',
        'htmx.min.js'
    ));
});

// Render the full homepage.
app.get('/', async (req, res) => {
    const overview = await getOverview();

    res.render('home', {
        title: 'Overview',
        overview
    });
});

// Return an HTML fragment for HTMX requests.
app.get('/overview/metrics', async (req, res) => {
    const overview = await getOverview();

    res.render('partials/overview-metrics', {
        layout: false,
        ...overview
    });
});

// Verify database connectivity and application readiness.
app.use('/average-rmax', require('./routes/average-rmax'));

app.use('/segment-counts', require('./routes/segment-counts'));

app.use('/rank-history', require('./routes/rank-history'));

app.use('/country-sites', require('./routes/country-sites'));

app.use('/rank-range', require('./routes/rank-range'));

app.use('/performance-trends', require('./routes/performance-trends'));

app.get('/health', async (req, res) => {
    const overview = await getOverview();

    res.json({
        status: 'ok',
        rankings: Number(overview.totalRankings)
    });
});

// Handle unknown routes.
app.use((req, res) => {
    res.status(404).render('error', {
        title: 'Page not found',
        message: 'The requested page could not be found.'
    });
});

// Handle unexpected errors without exposing database details.
app.use((err, req, res, next) => {
    console.error(err.code || 'Application error');

    if (res.headersSent) {
        return next(err);
    }

    if (req.path === '/health') {
        return res.status(503).json({ status: 'unavailable' });
    }

    res.status(500).render('error', {
        title: 'Service unavailable',
        message: 'Unable to retrieve the requested information.'
    });
});

if (require.main === module) {
    const port = Number(process.env.PORT || 3000);

    app.listen(port, '0.0.0.0', () => {
        console.log(`TOP500 Explorer listening on port ${port}`);
    });
}

module.exports = app;
