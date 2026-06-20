-- ============================================================================
-- SCRIPT DDL: SISTEMA DEL SIT (COMBIS AREQUIPA - MISTI RUTAS)
-- Autor: Ingenieros de Datos
-- Base de Datos: sit_misti_rutas
-- ============================================================================

-- 1. TABLA CONDUCTORES
CREATE TABLE IF NOT EXISTS conductores (
    id SERIAL PRIMARY KEY,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    dni CHAR(8) UNIQUE NOT NULL CONSTRAINT chk_dni CHECK (dni ~ '^[0-9]{8}$'),
    licencia VARCHAR(20) UNIQUE NOT NULL,
    telefono VARCHAR(15),
    estado VARCHAR(20) DEFAULT 'Activo' CONSTRAINT chk_conductor_estado CHECK (estado IN ('Activo', 'Inactivo', 'Suspendido'))
);

-- 2. TABLA COMBIS
CREATE TABLE IF NOT EXISTS combis (
    id SERIAL PRIMARY KEY,
    placa CHAR(7) UNIQUE NOT NULL CONSTRAINT chk_placa CHECK (placa ~ '^[A-Z0-9]{3}-[A-Z0-9]{3}$'),
    modelo VARCHAR(50) NOT NULL,
    capacidad INT NOT NULL CONSTRAINT chk_capacidad CHECK (capacidad > 0),
    anio INT CONSTRAINT chk_anio CHECK (anio >= 1990 AND anio <= EXTRACT(YEAR FROM CURRENT_DATE) + 1),
    estado VARCHAR(20) DEFAULT 'Operativa' CONSTRAINT chk_combi_estado CHECK (estado IN ('Operativa', 'En Mantenimiento', 'Inactiva'))
);

-- 3. TABLA RUTAS
CREATE TABLE IF NOT EXISTS rutas (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(100) UNIQUE NOT NULL,
    origen VARCHAR(100) NOT NULL,
    destino VARCHAR(100) NOT NULL,
    tarifa_base NUMERIC(5,2) NOT NULL CONSTRAINT chk_tarifa CHECK (tarifa_base >= 0.00)
);

-- 4. TABLA PUNTOS DE CONTROL
CREATE TABLE IF NOT EXISTS puntos_control (
    id SERIAL PRIMARY KEY,
    ruta_id INT REFERENCES rutas(id) ON DELETE CASCADE,
    nombre VARCHAR(100) NOT NULL,
    orden INT NOT NULL,
    tiempo_estimado_minutos INT NOT NULL CONSTRAINT chk_tiempo_est CHECK (tiempo_estimado_minutos >= 0),
    distancia_km NUMERIC(4,2) CONSTRAINT chk_distancia CHECK (distancia_km >= 0.00),
    CONSTRAINT uq_ruta_orden UNIQUE (ruta_id, orden)
);

-- 5. TABLA DESPACHOS (ASIGNACIONES)
CREATE TABLE IF NOT EXISTS despachos (
    id SERIAL PRIMARY KEY,
    combi_id INT REFERENCES combis(id),
    conductor_id INT REFERENCES conductores(id),
    ruta_id INT REFERENCES rutas(id),
    fecha DATE DEFAULT CURRENT_DATE,
    hora_salida_programada TIME NOT NULL,
    hora_salida_real TIME,
    hora_llegada_real TIME,
    estado VARCHAR(20) DEFAULT 'Programado' CONSTRAINT chk_despacho_estado CHECK (estado IN ('Programado', 'En Curso', 'Finalizado', 'Cancelado'))
);

-- 6. TABLA REGISTRO PASOS
CREATE TABLE IF NOT EXISTS registro_pasos (
    id SERIAL PRIMARY KEY,
    despacho_id INT REFERENCES despachos(id) ON DELETE CASCADE,
    punto_control_id INT REFERENCES puntos_control(id),
    hora_paso TIME NOT NULL,
    retraso_minutos INT DEFAULT 0 CONSTRAINT chk_retraso CHECK (retraso_minutos >= 0),
    penalizacion_monto NUMERIC(6,2) DEFAULT 0.00 CONSTRAINT chk_penalizacion CHECK (penalizacion_monto >= 0.00),
    CONSTRAINT uq_despacho_punto UNIQUE (despacho_id, punto_control_id)
);

-- 7. TABLA PENALIZACIONES
CREATE TABLE IF NOT EXISTS penalizaciones (
    id SERIAL PRIMARY KEY,
    conductor_id INT REFERENCES conductores(id),
    despacho_id INT REFERENCES despachos(id),
    registro_paso_id INT REFERENCES registro_pasos(id) ON DELETE SET NULL,
    monto NUMERIC(6,2) NOT NULL CONSTRAINT chk_monto CHECK (monto >= 0.00),
    motivo VARCHAR(255) NOT NULL,
    estado VARCHAR(20) DEFAULT 'Pendiente' CONSTRAINT chk_penalizacion_estado CHECK (estado IN ('Pendiente', 'Pagado', 'Anulado')),
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8. TABLA LIQUIDACIONES (CIERRE DE CAJA)
CREATE TABLE IF NOT EXISTS liquidaciones (
    id SERIAL PRIMARY KEY,
    despacho_id INT UNIQUE REFERENCES despachos(id),
    monto_bruto NUMERIC(8,2) NOT NULL CONSTRAINT chk_bruto CHECK (monto_bruto >= 0.00),
    monto_penalizaciones NUMERIC(8,2) NOT NULL CONSTRAINT chk_penalizaciones CHECK (monto_penalizaciones >= 0.00),
    monto_neto NUMERIC(8,2) NOT NULL,
    fecha_hora TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    estado VARCHAR(20) DEFAULT 'Liquidado' CONSTRAINT chk_liquidacion_estado CHECK (estado IN ('Liquidado', 'Pendiente'))
);

-- ============================================================================
-- PROCEDIMIENTOS ALMACENADOS (Stored Procedures)
-- Para transacciones complejas con control explícito
-- ============================================================================

-- A. Registrar nuevo despacho de combi
CREATE OR REPLACE PROCEDURE sp_registrar_despacho(
    p_combi_id INT,
    p_conductor_id INT,
    p_ruta_id INT,
    p_hora_programada TIME
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_conductor_estado VARCHAR(20);
    v_combi_estado VARCHAR(20);
    v_conductor_activo INT;
    v_combi_activa INT;
BEGIN
    -- Validar si existe y estado del conductor
    SELECT estado INTO v_conductor_estado FROM conductores WHERE id = p_conductor_id;
    IF v_conductor_estado IS NULL THEN
        RAISE EXCEPTION 'El conductor con ID % no existe.', p_conductor_id;
    ELSIF v_conductor_estado != 'Activo' THEN
        RAISE EXCEPTION 'El conductor no está activo (Estado actual: %).', v_conductor_estado;
    END IF;

    -- Validar si existe y estado de la combi
    SELECT estado INTO v_combi_estado FROM combis WHERE id = p_combi_id;
    IF v_combi_estado IS NULL THEN
        RAISE EXCEPTION 'La combi con ID % no existe.', p_combi_id;
    ELSIF v_combi_estado != 'Operativa' THEN
        RAISE EXCEPTION 'La combi no está operativa (Estado actual: %).', v_combi_estado;
    END IF;

    -- Validar que el conductor no tenga un despacho activo (En Curso)
    SELECT COUNT(*) INTO v_conductor_activo FROM despachos 
    WHERE conductor_id = p_conductor_id AND estado = 'En Curso';
    IF v_conductor_activo > 0 THEN
        RAISE EXCEPTION 'El conductor ya tiene una asignación de viaje en curso.';
    END IF;

    -- Validar que la combi no esté en uso activo
    SELECT COUNT(*) INTO v_combi_activa FROM despachos 
    WHERE combi_id = p_combi_id AND estado = 'En Curso';
    IF v_combi_activa > 0 THEN
        RAISE EXCEPTION 'La combi ya está asignada a un viaje en curso.';
    END IF;

    -- Insertar despacho
    INSERT INTO despachos (combi_id, conductor_id, ruta_id, fecha, hora_salida_programada, hora_salida_real, estado)
    VALUES (p_combi_id, p_conductor_id, p_ruta_id, CURRENT_DATE, p_hora_programada, CURRENT_TIME, 'En Curso');
    
    RAISE NOTICE 'Despacho registrado correctamente para combi % y conductor %.', p_combi_id, p_conductor_id;
END;
$$;


-- B. Procesar Cierre de Caja / Liquidación de un viaje
CREATE OR REPLACE PROCEDURE sp_procesar_liquidacion(
    p_despacho_id INT,
    p_monto_bruto NUMERIC(8,2)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado VARCHAR(20);
    v_monto_penalizaciones NUMERIC(8,2) := 0.00;
    v_monto_neto NUMERIC(8,2) := 0.00;
BEGIN
    -- Validar estado del despacho
    SELECT estado INTO v_estado FROM despachos WHERE id = p_despacho_id;
    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'El despacho con ID % no existe.', p_despacho_id;
    ELSIF v_estado != 'En Curso' THEN
        RAISE EXCEPTION 'El despacho no está en curso (Estado actual: %). Solo se pueden liquidar viajes en curso.', v_estado;
    END IF;

    -- Sumar penalizaciones pendientes del despacho
    SELECT COALESCE(SUM(monto), 0.00) INTO v_monto_penalizaciones 
    FROM penalizaciones 
    WHERE despacho_id = p_despacho_id AND estado = 'Pendiente';

    -- Calcular neto
    v_monto_neto := p_monto_bruto - v_monto_penalizaciones;

    -- Registrar liquidación
    INSERT INTO liquidaciones (despacho_id, monto_bruto, monto_penalizaciones, monto_neto, fecha_hora, estado)
    VALUES (p_despacho_id, p_monto_bruto, v_monto_penalizaciones, v_monto_neto, CURRENT_TIMESTAMP, 'Liquidado');

    -- Cambiar estado de despacho a Finalizado
    UPDATE despachos 
    SET estado = 'Finalizado', hora_llegada_real = CURRENT_TIME
    WHERE id = p_despacho_id;

    -- Cambiar estado de penalizaciones a Pagado (descontadas en caja)
    UPDATE penalizaciones 
    SET estado = 'Pagado'
    WHERE despacho_id = p_despacho_id AND estado = 'Pendiente';

    RAISE NOTICE 'Liquidación registrada con éxito. Recaudación bruta: S/. %, Penalizaciones: S/. %, Neto: S/. %', 
        p_monto_bruto, v_monto_penalizaciones, v_monto_neto;
END;
$$;


-- ============================================================================
-- FUNCIONES ALMACENADAS (Stored Functions)
-- Para cálculos y consultas avanzadas
-- ============================================================================

-- A. Registrar paso por punto de control y calcular retraso y exceso de velocidad
CREATE OR REPLACE FUNCTION fn_registrar_paso_punto(
    p_despacho_id INT,
    p_punto_control_id INT,
    p_hora_paso TIME
)
RETURNS TABLE (
    registro_id INT,
    retraso_min INT,
    monto_penalizacion NUMERIC(6,2),
    exceso_velocidad BOOLEAN,
    mensaje VARCHAR(255)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_hora_salida TIME;
    v_tiempo_estimado INT;
    v_expected_time TIME;
    v_retraso_minutos INT := 0;
    v_penalizacion_monto NUMERIC(6,2) := 0.00;
    v_exceso_velocidad BOOLEAN := FALSE;
    v_msg VARCHAR(255) := 'Paso registrado sin novedades.';
    v_curr_orden INT;
    v_curr_tiempo INT;
    v_prev_tiempo INT;
    v_prev_hora TIME;
    v_tiempo_transcurrido DOUBLE PRECISION;
    v_min_tiempo_permitido DOUBLE PRECISION;
    v_registro_id INT;
    v_conductor_id INT;
BEGIN
    -- Obtener datos del despacho
    SELECT hora_salida_real, conductor_id INTO v_hora_salida, v_conductor_id 
    FROM despachos WHERE id = p_despacho_id AND estado = 'En Curso';
    
    IF v_hora_salida IS NULL THEN
        RAISE EXCEPTION 'El despacho con ID % no existe o no está activo.', p_despacho_id;
    END IF;

    -- Obtener orden y tiempo acumulado estimado del punto de control
    SELECT orden, tiempo_estimado_minutos INTO v_curr_orden, v_curr_tiempo 
    FROM puntos_control WHERE id = p_punto_control_id;

    IF v_curr_orden IS NULL THEN
        RAISE EXCEPTION 'El punto de control con ID % no existe.', p_punto_control_id;
    END IF;

    -- Calcular hora programada para este punto
    v_expected_time := v_hora_salida + (v_curr_tiempo * INTERVAL '1 minute');

    -- Verificar retraso
    IF p_hora_paso > v_expected_time THEN
        v_retraso_minutos := EXTRACT(EPOCH FROM (p_hora_paso - v_expected_time))::INT / 60;
        
        -- Penalización a partir del minuto 3 (2 min gracia)
        IF v_retraso_minutos > 2 THEN
            v_penalizacion_monto := v_retraso_minutos * 1.00; -- S/. 1.00 por minuto
            v_msg := 'Retraso de ' || v_retraso_minutos || ' minutos. Penalización: S/. ' || v_penalizacion_monto;
        ELSE
            v_retraso_minutos := 0; -- Se considera en tiempo
        END IF;
    END IF;

    -- Verificar exceso de velocidad (correteo)
    IF v_curr_orden = 1 THEN
        -- Comparar con hora de salida real
        v_tiempo_transcurrido := EXTRACT(EPOCH FROM (p_hora_paso - v_hora_salida))::INT / 60;
        v_min_tiempo_permitido := v_curr_tiempo * 0.70; -- 70% del tiempo estimado
        IF v_tiempo_transcurrido < v_min_tiempo_permitido THEN
            v_exceso_velocidad := TRUE;
        END IF;
    ELSE
        -- Comparar con el paso por el punto anterior
        SELECT pc.tiempo_estimado_minutos, rp.hora_paso INTO v_prev_tiempo, v_prev_hora
        FROM registro_pasos rp
        JOIN puntos_control pc ON rp.punto_control_id = pc.id
        WHERE rp.despacho_id = p_despacho_id AND pc.orden = v_curr_orden - 1;

        IF v_prev_hora IS NOT NULL THEN
            v_tiempo_transcurrido := EXTRACT(EPOCH FROM (p_hora_paso - v_prev_hora))::INT / 60;
            v_min_tiempo_permitido := (v_curr_tiempo - v_prev_tiempo) * 0.70;
            IF v_tiempo_transcurrido < v_min_tiempo_permitido THEN
                v_exceso_velocidad := TRUE;
            END IF;
        END IF;
    END IF;

    -- Registrar el paso
    INSERT INTO registro_pasos (despacho_id, punto_control_id, hora_paso, retraso_minutos, penalizacion_monto)
    VALUES (p_despacho_id, p_punto_control_id, p_hora_paso, v_retraso_minutos, v_penalizacion_monto)
    RETURNING id INTO v_registro_id;

    -- Si hay penalización monetaria por retraso, registrarla
    IF v_penalizacion_monto > 0 THEN
        INSERT INTO penalizaciones (conductor_id, despacho_id, registro_paso_id, monto, motivo, estado)
        VALUES (v_conductor_id, p_despacho_id, v_registro_id, v_penalizacion_monto, 'Retraso de frecuencia en Punto Control: ' || (SELECT nombre FROM puntos_control WHERE id = p_punto_control_id), 'Pendiente');
    END IF;

    -- Si hay exceso de velocidad, registrar multa fija de S/. 50.00
    IF v_exceso_velocidad THEN
        INSERT INTO penalizaciones (conductor_id, despacho_id, registro_paso_id, monto, motivo, estado)
        VALUES (v_conductor_id, p_despacho_id, v_registro_id, 50.00, 'Exceso de velocidad entre puntos de control (Correteo)', 'Pendiente');
        v_msg := v_msg || ' | ALERTA: Exceso de velocidad. Multa S/. 50.00.';
    END IF;

    RETURN QUERY SELECT v_registro_id, v_retraso_minutos, v_penalizacion_monto, v_exceso_velocidad, v_msg::VARCHAR(255);
END;
$$;


-- B. Calcular multa total acumulada de un conductor en un periodo
CREATE OR REPLACE FUNCTION fn_calcular_multa_conductor(
    p_conductor_id INT,
    p_fecha_inicio DATE,
    p_fecha_fin DATE
)
RETURNS NUMERIC(8,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(8,2) := 0.00;
BEGIN
    SELECT COALESCE(SUM(monto), 0.00) INTO v_total
    FROM penalizaciones
    WHERE conductor_id = p_conductor_id 
      AND fecha::DATE BETWEEN p_fecha_inicio AND p_fecha_fin
      AND estado != 'Anulado';

    RETURN v_total;
END;
$$;


-- C. Listar combis y conductores activos en una ruta específica
CREATE OR REPLACE FUNCTION fn_obtener_combis_activas_ruta(
    p_ruta_id INT
)
RETURNS TABLE (
    despacho_id INT,
    combi_placa CHAR(7),
    combi_modelo VARCHAR(50),
    conductor_nombre VARCHAR(200),
    hora_salida_programada TIME,
    hora_salida_real TIME,
    ruta_nombre VARCHAR(100)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        d.id as despacho_id,
        c.placa as combi_placa,
        c.modelo as combi_modelo,
        (co.nombres || ' ' || co.apellidos)::VARCHAR(200) as conductor_nombre,
        d.hora_salida_programada,
        d.hora_salida_real,
        r.nombre as ruta_nombre
    FROM despachos d
    JOIN combis c ON d.combi_id = c.id
    JOIN conductores co ON d.conductor_id = co.id
    JOIN rutas r ON d.ruta_id = r.id
    WHERE d.ruta_id = p_ruta_id AND d.estado = 'En Curso';
END;
$$;


-- D. Reporte Gerencial de Rentabilidad por Ruta
CREATE OR REPLACE FUNCTION fn_reporte_rentabilidad_rutas()
RETURNS TABLE (
    ruta_id INT,
    ruta_nombre VARCHAR(100),
    total_viajes INT,
    total_recaudado_bruto NUMERIC(10,2),
    total_penalizaciones NUMERIC(10,2),
    total_recaudado_neto NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        r.id as ruta_id,
        r.nombre as ruta_nombre,
        COUNT(d.id)::INT as total_viajes,
        COALESCE(SUM(l.monto_bruto), 0.00)::NUMERIC(10,2) as total_recaudado_bruto,
        COALESCE(SUM(l.monto_penalizaciones), 0.00)::NUMERIC(10,2) as total_penalizaciones,
        COALESCE(SUM(l.monto_neto), 0.00)::NUMERIC(10,2) as total_recaudado_neto
    FROM rutas r
    LEFT JOIN despachos d ON r.id = d.ruta_id
    LEFT JOIN liquidaciones l ON d.id = l.despacho_id
    GROUP BY r.id, r.nombre
    ORDER BY total_recaudado_neto DESC;
END;
$$;


-- E. Reporte Récord de Faltas y Multas de los Conductores
CREATE OR REPLACE FUNCTION fn_reporte_faltas_conductores()
RETURNS TABLE (
    conductor_id INT,
    conductor_nombre VARCHAR(200),
    dni CHAR(8),
    licencia VARCHAR(20),
    total_faltas INT,
    total_penalizado NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        c.id as conductor_id,
        (c.nombres || ' ' || c.apellidos)::VARCHAR(200) as conductor_nombre,
        c.dni,
        c.licencia,
        COUNT(p.id)::INT as total_faltas,
        COALESCE(SUM(p.monto), 0.00)::NUMERIC(10,2) as total_penalizado
    FROM conductores c
    LEFT JOIN penalizaciones p ON c.id = p.conductor_id AND p.estado != 'Anulado'
    GROUP BY c.id, c.nombres, c.apellidos, c.dni, c.licencia
    ORDER BY total_faltas DESC;
END;
$$;
