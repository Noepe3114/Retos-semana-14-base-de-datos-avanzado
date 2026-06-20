# RETO N° 1: Arquitectura del Negocio y Reglas de Control
**Estudio de Caso: Sistema del SIT (Combis Arequipa - Misti Rutas)**

---

## 1. Lógica del Negocio (Flujo de Procesos)

El sistema de transporte público de la empresa concesionaria **"Misti Rutas"** en el Sistema Integrado de Transportes (SIT) de Arequipa opera bajo el siguiente flujo de procesos:

### Paso 1: Control de Salidas (Despacho)
- **Inicio de Jornada**: El despachador de la estación de salida (por ejemplo, en Cayma o Paucarpata) programa la salida de una combi.
- **Asignación**: Se selecciona una unidad (`Combi`) operativa, un conductor (`Conductor`) con licencia vigente y una ruta específica (`Ruta`) con su horario de salida programado.
- **Validación de Disponibilidad**: El sistema verifica automáticamente en tiempo real que ni la combi ni el conductor tengan otro despacho "En Curso" para evitar duplicidad de turnos.
- **Registro**: Se crea el registro del `Despacho` con el estado inicial `En Curso`, registrando la hora de salida real de la unidad.

### Paso 2: Tránsito y Control de Frecuencias (Puntos de Control)
- **Monitoreo en Ruta**: Durante el trayecto hacia el Cercado de Arequipa, la combi debe pasar por una serie de paraderos clave ordenados, denominados `Puntos de Control`.
- **Registro de Paso**: Al llegar a cada punto de control, el despachador de paso o el sensor registra la hora exacta.
- **Cálculo de Tiempos**:
  - **Retraso**: El sistema calcula la hora estimada de llegada en base al tiempo programado de viaje acumulado desde el origen. Si el paso real supera esta hora más la tolerancia permitida (2 minutos), el sistema calcula la cantidad de minutos de retraso.
  - **Exceso de Velocidad**: El sistema evalúa el tiempo que le tomó al conductor viajar desde el punto de control anterior (o el punto de partida) hasta el punto actual. Si este tiempo transcurrido es menor al 70% del tiempo estimado de viaje, se infiere que la combi corrió a exceso de velocidad (correteos) en avenidas transitadas como la Av. Ejército o la Av. Venezuela.
- **Generación de Penalizaciones**:
  - Se genera automáticamente una penalización monetaria por retraso de S/. 1.00 por cada minuto tarde.
  - Se genera una penalización automática por exceso de velocidad de S/. 50.00 en caso de detectarse correteos.

### Paso 3: Cierre de Caja y Liquidación
- **Finalización de Ruta**: Al llegar al paradero final, la combi concluye su viaje.
- **Liquidación de Recaudación**: El conductor entrega al despachador el dinero bruto recaudado por la venta de pasajes del viaje.
- **Cálculo de Balance Neto**:
  - El sistema consulta todas las penalizaciones acumuladas y no pagadas durante este viaje específico.
  - Se calcula el monto neto: `Monto Neto = Recaudación Bruta - Total Penalizaciones`.
- **Registro del Cierre**: Se inserta un registro en la tabla `Liquidaciones` con el detalle del balance, el estado del despacho cambia a `Finalizado`, y las penalizaciones asociadas pasan a estado `Pagado` al haber sido descontadas directamente de los ingresos del día.

---

## 2. Reglas de Negocio Estrictas

Las reglas de negocio estructuran y protegen el funcionamiento del sistema, clasificadas en **Restricciones**, **Validaciones** y **Derivaciones**:

### A. Restricciones (Límites estructurales y operativos)
1. **R1: Exclusividad del Conductor (Restricción)**
   - *Descripción*: Un conductor no puede conducir dos combis a la vez. No se puede iniciar un despacho si el conductor tiene otra asignación con estado `En Curso`.
2. **R2: Exclusividad de la Unidad (Restricción)**
   - *Descripción*: Una combi no puede realizar dos viajes simultáneos. Se prohíbe registrar un despacho para una combi que se encuentre actualmente en tránsito (`En Curso`).

### B. Validaciones (Verificaciones antes de realizar acciones)
3. **R3: Operatividad de Combis (Validación)**
   - *Descripción*: Solo se permite despachar vehículos que cuenten con el estado de operatividad en `Operativa`. Si el estado es `En Mantenimiento` o `Inactiva`, la asignación debe ser rechazada.
4. **R4: Habilitación de Conductores (Validación)**
   - *Descripción*: Únicamente los conductores con el estado `Activo` (con licencia de conducir vigente y no suspendida) pueden ser asignados a un despacho. Aquellos en estado `Suspendido` o `Inactivo` son bloqueados por el sistema.
5. **R5: Integridad del Orden de Ruta (Validación)**
   - *Descripción*: No se puede registrar el paso de una combi por un punto de control si no se ha registrado previamente su paso por el punto de control anterior en la secuencia de la ruta.

### C. Derivaciones (Cálculos automáticos basados en reglas financieras)
6. **R6: Penalización por Incumplimiento de Horario (Derivación)**
   - *Descripción*: Si el tiempo de paso real es mayor al programado:
     - Si `Retraso <= 2 minutos`, la penalización es S/. 0.00 (Tolerancia).
     - Si `Retraso > 2 minutos`, la penalización monetaria es `S/. 1.00 * Minutos Totales de Retraso`.
7. **R7: Multa por Exceso de Velocidad (Derivación)**
   - *Descripción*: Si el tiempo real transcurrido entre dos paraderos consecutivos es menor al 70% del tiempo de viaje estimado del tramo, el sistema deriva automáticamente una infracción por exceso de velocidad con una multa fija de S/. 50.00.
8. **R8: Liquidación Neta (Derivación)**
   - *Descripción*: El monto neto a entregar a la administración de la concesionaria se deriva mediante la fórmula: `Monto Neto = Recaudación Bruta - Suma(Penalizaciones del Viaje)`.
