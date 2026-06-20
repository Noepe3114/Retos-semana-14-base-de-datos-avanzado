-- ============================================================================
-- SCRIPT DML: CARGA DE DATOS DE PRUEBA (SEED)
-- Autor: Ingenieros de Datos
-- ============================================================================

-- Limpiar tablas antes de insertar (opcional)
TRUNCATE liquidaciones, penalizaciones, registro_pasos, despachos, puntos_control, rutas, combis, conductores RESTART IDENTITY CASCADE;

-- A. INSERTAR CONDUCTORES
INSERT INTO conductores (nombres, apellidos, dni, licencia, telefono, estado) VALUES
('Juan Carlos', 'Mamani Quispe', '45896321', 'Q45896321', '958632145', 'Activo'),
('Percy Alberto', 'Chavez Polar', '29658741', 'P29658741', '941258963', 'Activo'),
('Luis Miguel', 'Pinto Flores', '70258963', 'L70258963', '963258741', 'Activo'),
('Diego Alejandro', 'Vargas Delgado', '48569852', 'D48569852', '985471236', 'Activo'),
('Gaston Eduardo', 'Llerena Rivas', '10258745', 'G10258745', '954789621', 'Activo'),
('Carlos Manuel', 'Medina Diaz', '30256874', 'C30256874', '958476214', 'Suspendido'), -- Conductor suspendido para probar regla de negocio
('Ramiro Adolfo', 'Caceres Huaman', '41258963', 'R41258963', '968574123', 'Inactivo'); -- Conductor inactivo

-- B. INSERTAR COMBIS
INSERT INTO combis (placa, modelo, capacidad, anio, estado) VALUES
('V4H-586', 'Toyota HiAce', 15, 2018, 'Operativa'),
('V5C-741', 'Nissan Caravan', 15, 2017, 'Operativa'),
('V8K-963', 'Hyundai H1', 12, 2019, 'Operativa'),
('V6M-258', 'Toyota HiAce', 15, 2021, 'Operativa'),
('V9T-102', 'Foton View', 16, 2020, 'En Mantenimiento'), -- Combi en mantenimiento para probar regla de negocio
('V1P-305', 'Mercedes Benz Sprinter', 19, 2016, 'Inactiva');

-- C. INSERTAR RUTAS
INSERT INTO rutas (nombre, origen, destino, tarifa_base) VALUES
('Cayma - Cercado (Ruta 101)', 'Cayma (Plaza)', 'Cercado (Calle Filtro)', 1.50),
('Paucarpata - Cercado (Ruta 205)', 'Paucarpata (El Pueblo)', 'Cercado (Parque Duhamel)', 1.50),
('Bustamante - Cercado (Ruta 302)', 'José Luis Bustamante (3 de Octubre)', 'Cercado (Mercado Central)', 1.50);

-- D. INSERTAR PUNTOS DE CONTROL (Con orden y tiempo acumulado en minutos desde el origen)
-- Ruta 101: Cayma - Cercado
INSERT INTO puntos_control (ruta_id, nombre, orden, tiempo_estimado_minutos, distancia_km) VALUES
(1, 'Cayma (Paradero Inicial)', 1, 0, 0.00),
(1, 'Av. Ejercito (Mall Plaza Cayma)', 2, 10, 2.50),
(1, 'Av. Ejercito (Clinica Arequipa)', 3, 18, 4.10),
(1, 'Cercado (Calle Filtro - Final)', 4, 30, 6.20);

-- Ruta 205: Paucarpata - Cercado
INSERT INTO puntos_control (ruta_id, nombre, orden, tiempo_estimado_minutos, distancia_km) VALUES
(2, 'Paucarpata (Inicial)', 1, 0, 0.00),
(2, 'Av. Jesus (La Isla)', 2, 12, 3.20),
(2, 'Av. Venezuela (Parque Lambramani)', 3, 22, 5.80),
(2, 'Cercado (Duhamel - Final)', 4, 35, 7.50);

-- Ruta 302: Bustamante - Cercado
INSERT INTO puntos_control (ruta_id, nombre, orden, tiempo_estimado_minutos, distancia_km) VALUES
(3, 'Bustamante (Inicial)', 1, 0, 0.00),
(3, 'Av. Dolores (Pizarro)', 2, 8, 2.10),
(3, 'Av. Venezuela (U.N.S.A.)', 3, 15, 4.00),
(3, 'Cercado (Mercado Central - Final)', 4, 25, 5.90);

-- E. ALGUNOS DESPACHOS FINALIZADOS DE DIAS ANTERIORES PARA HISTORIAL Y REPORTES
-- Despacho 1 (Sin retrasos)
INSERT INTO despachos (combi_id, conductor_id, ruta_id, fecha, hora_salida_programada, hora_salida_real, hora_llegada_real, estado)
VALUES (1, 1, 1, CURRENT_DATE - INTERVAL '1 day', '08:00:00', '08:02:00', '08:31:00', 'Finalizado');
INSERT INTO registro_pasos (despacho_id, punto_control_id, hora_paso, retraso_minutos, penalizacion_monto) VALUES
(1, 1, '08:02:00', 0, 0.00),
(1, 2, '08:12:00', 0, 0.00),
(1, 3, '08:19:00', 0, 0.00),
(1, 4, '08:31:00', 0, 0.00);
INSERT INTO liquidaciones (despacho_id, monto_bruto, monto_penalizaciones, monto_neto, fecha_hora, estado)
VALUES (1, 120.00, 0.00, 120.00, (CURRENT_DATE - INTERVAL '1 day' + INTERVAL '9 hours'), 'Liquidado');

-- Despacho 2 (Con retrasos y multas)
INSERT INTO despachos (combi_id, conductor_id, ruta_id, fecha, hora_salida_programada, hora_salida_real, hora_llegada_real, estado)
VALUES (2, 2, 1, CURRENT_DATE - INTERVAL '1 day', '09:00:00', '09:05:00', '09:44:00', 'Finalizado');
INSERT INTO registro_pasos (despacho_id, punto_control_id, hora_paso, retraso_minutos, penalizacion_monto) VALUES
(2, 1, '09:05:00', 0, 0.00),
(2, 2, '09:18:00', 3, 3.00), -- Llegó programada 09:15. Retraso de 3 min. Penalizado con S/. 3.00 (Supera 2 min gracia)
(2, 3, '09:29:00', 6, 6.00), -- Llegó programada 09:23. Retraso de 6 min. Penalizado con S/. 6.00
(2, 4, '09:44:00', 9, 9.00); -- Llegó programada 09:35. Retraso de 9 min. Penalizado con S/. 9.00
INSERT INTO penalizaciones (conductor_id, despacho_id, registro_paso_id, monto, motivo, estado, fecha) VALUES
(2, 2, 2, 3.00, 'Retraso de frecuencia en Punto Control: Av. Ejercito (Mall Plaza Cayma)', 'Pagado', CURRENT_DATE - INTERVAL '1 day' + INTERVAL '10 hours'),
(2, 2, 3, 6.00, 'Retraso de frecuencia en Punto Control: Av. Ejercito (Clinica Arequipa)', 'Pagado', CURRENT_DATE - INTERVAL '1 day' + INTERVAL '10 hours'),
(2, 2, 4, 9.00, 'Retraso de frecuencia en Punto Control: Cercado (Calle Filtro - Final)', 'Pagado', CURRENT_DATE - INTERVAL '1 day' + INTERVAL '10 hours');
INSERT INTO liquidaciones (despacho_id, monto_bruto, monto_penalizaciones, monto_neto, fecha_hora, estado)
VALUES (2, 150.00, 18.00, 132.00, (CURRENT_DATE - INTERVAL '1 day' + INTERVAL '10 hours'), 'Liquidado');

-- Despacho 3 (Con multa por correteo / exceso de velocidad)
INSERT INTO despachos (combi_id, conductor_id, ruta_id, fecha, hora_salida_programada, hora_salida_real, hora_llegada_real, estado)
VALUES (3, 3, 2, CURRENT_DATE - INTERVAL '1 day', '08:30:00', '08:30:00', '09:02:00', 'Finalizado');
INSERT INTO registro_pasos (despacho_id, punto_control_id, hora_paso, retraso_minutos, penalizacion_monto) VALUES
(3, 5, '08:30:00', 0, 0.00),
(3, 6, '08:37:00', 0, 0.00), -- Estimado era 12 min. Hizo 7 min (58% de 12). Alerta Exceso Velocidad.
(3, 7, '08:52:00', 0, 0.00),
(3, 8, '09:02:00', 0, 0.00);
INSERT INTO penalizaciones (conductor_id, despacho_id, registro_paso_id, monto, motivo, estado, fecha) VALUES
(3, 3, 6, 50.00, 'Exceso de velocidad entre puntos de control (Correteo)', 'Pagado', CURRENT_DATE - INTERVAL '1 day' + INTERVAL '9 hours 30 minutes');
INSERT INTO liquidaciones (despacho_id, monto_bruto, monto_penalizaciones, monto_neto, fecha_hora, estado)
VALUES (3, 110.00, 50.00, 60.00, (CURRENT_DATE - INTERVAL '1 day' + INTERVAL '9 hours 30 minutes'), 'Liquidado');

-- F. UN DESPACHO "EN CURSO" ACTUAL PARA PRUEBAS DEL SISTEMA
INSERT INTO despachos (combi_id, conductor_id, ruta_id, fecha, hora_salida_programada, hora_salida_real, estado)
VALUES (4, 4, 3, CURRENT_DATE, '10:00:00', '10:00:00', 'En Curso');
INSERT INTO registro_pasos (despacho_id, punto_control_id, hora_paso, retraso_minutos, penalizacion_monto) VALUES
(4, 9, '10:00:00', 0, 0.00); -- Paso por el punto inicial registrado
