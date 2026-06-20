const { Client } = require('pg');
const fs = require('fs');
const path = require('path');
require('dotenv').config();

const dbConfig = {
  host: process.env.DB_HOST || '38.250.116.96',
  port: parseInt(process.env.DB_PORT || '5432'),
  user: process.env.DB_USER || 'oñosaurio',
  password: process.env.DB_PASSWORD || '1ooo125A',
};

async function init() {
  console.log('--- Iniciando inicialización de la Base de Datos ---');
  
  // 1. Conectar a base de datos por defecto 'postgres' para crear la base de datos sit_misti_rutas si no existe
  const clientPostgres = new Client({ ...dbConfig, database: 'postgres' });
  try {
    await clientPostgres.connect();
    console.log('Conectado a la base de datos "postgres" para validación.');
    
    const dbName = process.env.DB_NAME || 'sit_misti_rutas';
    const checkDb = await clientPostgres.query(
      `SELECT 1 FROM pg_database WHERE datname = $1`,
      [dbName]
    );
    
    if (checkDb.rows.length === 0) {
      console.log(`Base de datos "${dbName}" no existe. Creándola...`);
      // CREATE DATABASE no puede ser ejecutado en un bloque de transacciones, por eso se hace directamente
      await clientPostgres.query(`CREATE DATABASE ${dbName}`);
      console.log(`Base de datos "${dbName}" creada con éxito.`);
    } else {
      console.log(`Base de datos "${dbName}" ya existe.`);
    }
  } catch (err) {
    console.error('Error al verificar/crear base de datos:', err);
    process.exit(1);
  } finally {
    await clientPostgres.end();
  }

  // 2. Conectar a 'sit_misti_rutas' para crear el esquema e insertar datos semilla
  const clientSIT = new Client({ ...dbConfig, database: process.env.DB_NAME || 'sit_misti_rutas' });
  try {
    await clientSIT.connect();
    console.log(`Conectado a la base de datos "${process.env.DB_NAME || 'sit_misti_rutas'}" para aplicar scripts.`);

    // Leer y ejecutar schema.sql
    const schemaPath = path.join(__dirname, 'schema.sql');
    console.log(`Leyendo esquema DDL desde: ${schemaPath}`);
    const schemaSql = fs.readFileSync(schemaPath, 'utf8');
    
    console.log('Aplicando esquema DDL (tablas, procedimientos, funciones)...');
    await clientSIT.query(schemaSql);
    console.log('Esquema DDL aplicado con éxito.');

    // Leer y ejecutar seed.sql
    const seedPath = path.join(__dirname, 'seed.sql');
    console.log(`Leyendo datos semilla desde: ${seedPath}`);
    const seedSql = fs.readFileSync(seedPath, 'utf8');
    
    console.log('Cargando datos de prueba (seed)...');
    await clientSIT.query(seedSql);
    console.log('Datos de prueba cargados con éxito.');

    console.log('--- Inicialización Completada Correctamente ---');
  } catch (err) {
    console.error('Error durante la inicialización de tablas/funciones:', err);
    process.exit(1);
  } finally {
    await clientSIT.end();
  }
}

init();
