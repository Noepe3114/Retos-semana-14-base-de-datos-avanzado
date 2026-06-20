const express = require('express');
const path = require('path');
const db = require('./db');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3017;

// Configuración de EJS
app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, '..', 'views'));

// Middlewares
app.use(express.urlencoded({ extended: true }));
app.use(express.json());
app.use(express.static(path.join(__dirname, '..', 'public')));

// Helper formatador de moneda
app.locals.formatMoney = (value) => {
  return new Intl.NumberFormat('es-PE', { style: 'currency', currency: 'PEN' }).format(value);
};

// Helper formatador de tiempo/fecha
app.locals.formatDateTime = (dateTimeStr) => {
  if (!dateTimeStr) return '-';
  const d = new Date(dateTimeStr);
  return d.toLocaleString('es-PE');
};

// ============================================================================
// VISTAS Y RUTAS WEB
// ============================================================================

// 1. DASHBOARD
app.get('/', async (req, res) => {
  try {
    // Consultas estadísticas rápidas
    const activeCombisRes = await db.query("SELECT COUNT(*) FROM despachos WHERE estado = 'En Curso'");
    const totalTripsTodayRes = await db.query("SELECT COUNT(*) FROM despachos WHERE fecha = CURRENT_DATE");
    const totalPenaltiesTodayRes = await db.query("SELECT COALESCE(SUM(monto), 0.00) as total FROM penalizaciones WHERE fecha::DATE = CURRENT_DATE AND estado != 'Anulado'");
    const totalCollectedTodayRes = await db.query("SELECT COALESCE(SUM(monto_neto), 0.00) as total FROM liquidaciones WHERE fecha_hora::DATE = CURRENT_DATE");

    // Listado de viajes recientes
    const recentTripsRes = await db.query(`
      SELECT d.id, c.placa, (co.nombres || ' ' || co.apellidos) as conductor, r.nombre as ruta, d.hora_salida_programada, d.estado
      FROM despachos d
      JOIN combis c ON d.combi_id = c.id
      JOIN conductores co ON d.conductor_id = co.id
      JOIN rutas r ON d.ruta_id = r.id
      ORDER BY d.fecha DESC, d.hora_salida_programada DESC
      LIMIT 5
    `);

    // Listado de penalizaciones recientes
    const recentPenaltiesRes = await db.query(`
      SELECT p.id, (co.nombres || ' ' || co.apellidos) as conductor, p.monto, p.motivo, p.estado, p.fecha
      FROM penalizaciones p
      JOIN conductores co ON p.conductor_id = co.id
      ORDER BY p.fecha DESC
      LIMIT 5
    `);

    res.render('dashboard', {
      stats: {
        activeCombis: activeCombisRes.rows[0].count,
        totalTripsToday: totalTripsTodayRes.rows[0].count,
        totalPenaltiesToday: totalPenaltiesTodayRes.rows[0].total,
        totalCollectedToday: totalCollectedTodayRes.rows[0].total,
      },
      recentTrips: recentTripsRes.rows,
      recentPenalties: recentPenaltiesRes.rows,
      error: req.query.error || null,
      success: req.query.success || null
    });
  } catch (err) {
    console.error('Error al cargar dashboard:', err);
    res.status(500).send('Error en el Servidor');
  }
});

// 2. CONTROL DE SALIDAS (DESPACHOS)
app.get('/despachos', async (req, res) => {
  try {
    // Combis disponibles
    const combisRes = await db.query("SELECT * FROM combis WHERE estado = 'Operativa' ORDER BY placa");
    // Conductores disponibles
    const conductoresRes = await db.query("SELECT * FROM conductores WHERE estado = 'Activo' ORDER BY apellidos");
    // Rutas
    const rutasRes = await db.query("SELECT * FROM rutas ORDER BY nombre");
    
    // Despachos actuales (Programados y En Curso)
    const activeDespachosRes = await db.query(`
      SELECT d.id, c.placa, c.modelo, (co.nombres || ' ' || co.apellidos) as conductor, r.nombre as ruta, 
             d.fecha, d.hora_salida_programada, d.hora_salida_real, d.estado
      FROM despachos d
      JOIN combis c ON d.combi_id = c.id
      JOIN conductores co ON d.conductor_id = co.id
      JOIN rutas r ON d.ruta_id = r.id
      WHERE d.estado IN ('Programado', 'En Curso')
      ORDER BY d.estado DESC, d.hora_salida_programada ASC
    `);

    res.render('despachos', {
      combis: combisRes.rows,
      conductores: conductoresRes.rows,
      rutas: rutasRes.rows,
      despachos: activeDespachosRes.rows,
      error: req.query.error || null,
      success: req.query.success || null
    });
  } catch (err) {
    console.error('Error en despachos:', err);
    res.status(500).send('Error en el servidor');
  }
});

// Registrar salida (procesar despacho)
app.post('/despachos', async (req, res) => {
  const { combi_id, conductor_id, ruta_id, hora_programada } = req.body;
  try {
    // LLAMADA AL PROCEDIMIENTO ALMACENADO
    await db.query(
      'CALL sp_registrar_despacho($1, $2, $3, $4)',
      [parseInt(combi_id), parseInt(conductor_id), parseInt(ruta_id), hora_programada]
    );
    res.redirect('/despachos?success=Despacho+programado+exitosamente.');
  } catch (err) {
    console.error('Error al registrar despacho:', err);
    res.redirect(`/despachos?error=${encodeURIComponent(err.message)}`);
  }
});

// 3. REGISTRO DE PASOS POR PUNTOS DE CONTROL
app.get('/pasos', async (req, res) => {
  try {
    // Despachos En Curso
    const activeDespachosRes = await db.query(`
      SELECT d.id, c.placa, (co.nombres || ' ' || co.apellidos) as conductor, r.nombre as ruta
      FROM despachos d
      JOIN combis c ON d.combi_id = c.id
      JOIN conductores co ON d.conductor_id = co.id
      JOIN rutas r ON d.ruta_id = r.id
      WHERE d.estado = 'En Curso'
      ORDER BY d.id DESC
    `);

    // Puntos de control registrados recientemente
    const recentPasosRes = await db.query(`
      SELECT rp.id, d.id as despacho_id, c.placa, pc.nombre as punto_control, rp.hora_paso, rp.retraso_minutos, rp.penalizacion_monto
      FROM registro_pasos rp
      JOIN despachos d ON rp.despacho_id = d.id
      JOIN combis c ON d.combi_id = c.id
      JOIN puntos_control pc ON rp.punto_control_id = pc.id
      ORDER BY rp.id DESC
      LIMIT 10
    `);

    res.render('pasos', {
      despachos: activeDespachosRes.rows,
      recentPasos: recentPasosRes.rows,
      error: req.query.error || null,
      success: req.query.success || null
    });
  } catch (err) {
    console.error('Error al cargar pasos:', err);
    res.status(500).send('Error en el servidor');
  }
});

// Obtener puntos de control para un despacho
app.get('/api/despachos/:id/puntos', async (req, res) => {
  const despachoId = req.params.id;
  try {
    // Obtener la ruta del despacho y listar sus puntos de control que AÚN NO se han registrado
    const puntosRes = await db.query(`
      SELECT pc.id, pc.nombre, pc.orden, pc.tiempo_estimado_minutos
      FROM puntos_control pc
      JOIN despachos d ON pc.ruta_id = d.ruta_id
      WHERE d.id = $1
      AND pc.id NOT IN (
        SELECT punto_control_id FROM registro_pasos WHERE despacho_id = $1
      )
      ORDER BY pc.orden ASC
    `, [parseInt(despachoId)]);
    
    res.json(puntosRes.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: err.message });
  }
});

// Registrar paso por punto de control
app.post('/pasos', async (req, res) => {
  const { despacho_id, punto_control_id, hora_paso } = req.body;
  try {
    // LLAMADA A LA FUNCIÓN ALMACENADA (devuelve un TABLE/SETOF)
    const result = await db.query(
      'SELECT * FROM fn_registrar_paso_punto($1, $2, $3)',
      [parseInt(despacho_id), parseInt(punto_control_id), hora_paso]
    );

    const info = result.rows[0];
    if (info.exceso_velocidad) {
      res.redirect(`/pasos?success=${encodeURIComponent(info.mensaje)}&warn=true`);
    } else {
      res.redirect(`/pasos?success=${encodeURIComponent(info.mensaje)}`);
    }
  } catch (err) {
    console.error('Error al registrar paso:', err);
    res.redirect(`/pasos?error=${encodeURIComponent(err.message)}`);
  }
});

// 4. RECAUDACIÓN Y LIQUIDACIONES (CIERRE DE CAJA)
app.get('/liquidaciones', async (req, res) => {
  try {
    // Despachos En Curso
    const activeDespachosRes = await db.query(`
      SELECT d.id, c.placa, (co.nombres || ' ' || co.apellidos) as conductor, r.nombre as ruta,
             d.hora_salida_real,
             (
               SELECT COALESCE(SUM(p.monto), 0.00) 
               FROM penalizaciones p 
               WHERE p.despacho_id = d.id AND p.estado = 'Pendiente'
             ) as penalizaciones_acumuladas
      FROM despachos d
      JOIN combis c ON d.combi_id = c.id
      JOIN conductores co ON d.conductor_id = co.id
      JOIN rutas r ON d.ruta_id = r.id
      WHERE d.estado = 'En Curso'
      ORDER BY d.id DESC
    `);

    // Historial de liquidaciones hechas
    const liquidacionesRes = await db.query(`
      SELECT l.id, d.id as despacho_id, c.placa, (co.nombres || ' ' || co.apellidos) as conductor, 
             l.monto_bruto, l.monto_penalizaciones, l.monto_neto, l.fecha_hora
      FROM liquidaciones l
      JOIN despachos d ON l.despacho_id = d.id
      JOIN combis c ON d.combi_id = c.id
      JOIN conductores co ON d.conductor_id = co.id
      ORDER BY l.fecha_hora DESC
      LIMIT 10
    `);

    res.render('liquidaciones', {
      despachos: activeDespachosRes.rows,
      liquidaciones: liquidacionesRes.rows,
      error: req.query.error || null,
      success: req.query.success || null
    });
  } catch (err) {
    console.error('Error al cargar liquidaciones:', err);
    res.status(500).send('Error en el servidor');
  }
});

// Registrar liquidación / Cierre de caja
app.post('/liquidaciones', async (req, res) => {
  const { despacho_id, monto_bruto } = req.body;
  try {
    // LLAMADA AL PROCEDIMIENTO ALMACENADO
    await db.query(
      'CALL sp_procesar_liquidacion($1, $2)',
      [parseInt(despacho_id), parseFloat(monto_bruto)]
    );
    res.redirect('/liquidaciones?success=Cierre+de+caja+procesado+exitosamente.+Se+descontaron+las+penalizaciones.');
  } catch (err) {
    console.error('Error al procesar liquidación:', err);
    res.redirect(`/liquidaciones?error=${encodeURIComponent(err.message)}`);
  }
});

// 5. REPORTES GERENCIALES
app.get('/reportes', async (req, res) => {
  const { conductor_id, fecha_inicio, fecha_fin } = req.query;
  try {
    // A. Listado de rutas más rentables (Desde función fn_reporte_rentabilidad_rutas)
    const rentabilidadRes = await db.query('SELECT * FROM fn_reporte_rentabilidad_rutas()');
    
    // B. Récord de faltas de conductores (Desde función fn_reporte_faltas_conductores)
    const faltasConductoresRes = await db.query('SELECT * FROM fn_reporte_faltas_conductores()');

    // Conductores para el filtro de cálculo de multas acumulativas
    const conductoresRes = await db.query('SELECT id, nombres, apellidos FROM conductores ORDER BY apellidos');

    // C. Si se solicita calcular la multa de un conductor
    let calculoMulta = null;
    if (conductor_id && fecha_inicio && fecha_fin) {
      const multaRes = await db.query(
        'SELECT fn_calcular_multa_conductor($1, $2, $3) as total_multa',
        [parseInt(conductor_id), fecha_inicio, fecha_fin]
      );
      
      const condInfo = await db.query('SELECT nombres, apellidos FROM conductores WHERE id = $1', [parseInt(conductor_id)]);
      
      calculoMulta = {
        conductor: condInfo.rows[0] ? `${condInfo.rows[0].nombres} ${condInfo.rows[0].apellidos}` : 'No encontrado',
        total: multaRes.rows[0].total_multa,
        inicio: fecha_inicio,
        fin: fecha_fin
      };
    }

    res.render('reportes', {
      rentabilidad: rentabilidadRes.rows,
      faltas: faltasConductoresRes.rows,
      conductores: conductoresRes.rows,
      calculoMulta,
      error: req.query.error || null,
      success: req.query.success || null
    });
  } catch (err) {
    console.error('Error al cargar reportes:', err);
    res.status(500).send('Error en el servidor');
  }
});

// 6. DOCUMENTACIÓN DEL PROYECTO (Para impresión a PDF)
app.get('/docs', async (req, res) => {
  try {
    res.render('docs');
  } catch (err) {
    console.error(err);
    res.status(500).send('Error al cargar la documentación.');
  }
});

// ============================================================================
// INICIO DEL SERVIDOR
// ============================================================================
app.listen(PORT, () => {
  console.log(`Servidor de SIT Misti Rutas iniciado correctamente en http://38.250.116.96:${PORT}`);
});
