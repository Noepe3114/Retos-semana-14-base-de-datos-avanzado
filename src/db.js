const { Pool } = require('pg');
require('dotenv').config();

// Configuración del pool de conexión
const pool = new Pool({
  host: process.env.DB_HOST || '38.250.116.9',
  port: parseInt(process.env.DB_PORT || '5432'),
  user: process.env.DB_USER || 'oñosaurio',
  password: process.env.DB_PASSWORD || '1ooo125A',
  database: process.env.DB_NAME || 'sit_misti_rutas',
  max: 20, // Conexiones máximas en el pool
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 2000,
});

pool.on('connect', () => {
  console.log('Conexión establecida con la base de datos PostgreSQL.');
});

pool.on('error', (err) => {
  console.error('Error inesperado en el pool de base de datos:', err);
});

module.exports = {
  /**
   * Ejecuta una consulta SQL genérica
   * @param {string} text - Consulta SQL (ej: 'SELECT * FROM tabla WHERE id = $1')
   * @param {Array} params - Parámetros de la consulta
   */
  query: (text, params) => pool.query(text, params),
  
  /**
   * Obtiene una conexión del pool para transacciones complejas manuales
   */
  getClient: () => pool.connect(),
  
  pool
};
