const mysql = require('mysql2/promise');

if (!process.env.DB_PASSWORD) {
    throw new Error('DB_PASSWORD is required');
}

module.exports = mysql.createPool({
    host: process.env.DB_HOST || 'db',
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_USER || 'top500_reader',
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME || 'top500',
    waitForConnections: true,
    connectionLimit: 10,
    multipleStatements: false
});