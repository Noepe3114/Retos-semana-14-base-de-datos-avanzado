# RETO N° 2: Modelado Estructurado y Arquitectura UML
**Estudio de Caso: Sistema del SIT (Combis Arequipa - Misti Rutas)**

---

## 1. Diagramas UML (Implementación en Sintaxis Mermaid)

Los siguientes diagramas técnicos describen la estructura y comportamiento del sistema.

### A. Diagrama de Clases / Modelo de Dominio
Representa las entidades del sistema de transporte, sus atributos, tipos de datos y relaciones de multiplicidad.

```mermaid
classDiagram
    direction TB
    class Conductor {
        +int id
        +string nombres
        +string apellidos
        +string dni
        +string licencia
        +string telefono
        +string estado
        +obtenerMultasAcumuladas(fechaInicio, fechaFin)
    }
    class Combi {
        +int id
        +string placa
        +string modelo
        +int capacidad
        +int anio
        +string estado
    }
    class Ruta {
        +int id
        +string nombre
        +string origen
        +string destino
        +double tarifaBase
    }
    class PuntoControl {
        +int id
        +int ruta_id
        +string nombre
        +int orden
        +int tiempoEstimadoMinutos
        +double distanciaKm
    }
    class Despacho {
        +int id
        +int combi_id
        +int conductor_id
        +int ruta_id
        +date fecha
        +time horaSalidaProgramada
        +time horaSalidaReal
        +time horaLlegadaReal
        +string estado
        +registrarSalida()
    }
    class RegistroPaso {
        +int id
        +int despacho_id
        +int puntoControl_id
        +time horaPaso
        +int retrasoMinutos
        +double penalizacionMonto
    }
    class Penalizacion {
        +int id
        +int conductor_id
        +int despacho_id
        +int registroPaso_id
        +double monto
        +string motivo
        +string estado
        +timestamp fecha
    }
    class Liquidacion {
        +int id
        +int despacho_id
        +double montoBruto
        +double montoPenalizaciones
        +double montoNeto
        +timestamp fechaHora
        +string estado
        +procesarCierre()
    }

    Conductor "1" --* "0..*" Despacho : maneja
    Combi "1" --* "0..*" Despacho : asignada
    Ruta "1" --* "0..*" Despacho : recorrida
    Ruta "1" --* "1..*" PuntoControl : contiene
    Despacho "1" --* "0..*" RegistroPaso : registra
    PuntoControl "1" --* "0..*" RegistroPaso : evaluado
    RegistroPaso "0..1" --* "0..*" Penalizacion : genera
    Conductor "1" --* "0..*" Penalizacion : sancionado
    Despacho "1" --* "0..1" Liquidacion : liquida
```

### B. Diagrama de Casos de Uso
Enfocado en las interacciones entre los roles del sistema (Administrador/Despachador y Conductor).

```mermaid
flowchart LR
    Admin(["Despachador / Administrador"])
    Conductor(["Conductor"])

    subgraph Sistema ["Sistema de Gestión SIT - Misti Rutas"]
        UC1(["Programar Despacho"])
        UC2(["Registrar Paso por Punto Control"])
        UC3(["Consultar Multas de Conductor"])
        UC4(["Procesar Cierre de Caja"])
        UC5(["Ver Reporte de Rentabilidad"])
        UC6(["Ver Récord de Faltas"])
    end

    Admin --> UC1
    Admin --> UC2
    Admin --> UC3
    Admin --> UC4
    Admin --> UC5
    Admin --> UC6
    Conductor --> UC3

    style Admin fill:#f59e0b,stroke:#d97706,color:#000
    style Conductor fill:#3b82f6,stroke:#2563eb,color:#fff
```

### C. Diagrama de Secuencia
Proceso crítico: **"Registrar Paso por Punto de Control y Verificar Retraso"**
Muestra el paso exacto en que la interfaz web moderna, el backend en Node.js y la función almacenada en PostgreSQL (`fn_registrar_paso_punto`) interactúan para procesar retrasos y aplicar penalizaciones de forma atómica.

```mermaid
sequenceDiagram
    autonumber
    actor Despachador as Despachador/Sensor
    participant Vista as Interfaz Web (Frontend EJS)
    participant Servidor as Servidor Backend (Express)
    participant DB as Base de Datos (PostgreSQL)

    Despachador->>Vista: Ingresa Despacho ID, Punto Control ID y Hora de Paso
    Despachador->>Vista: Presiona "Registrar Paso"
    Vista->>Servidor: POST /api/pasos { despachoId, puntoId, horaPaso }
    Note over Servidor: Valida formato de datos recibidos
    Servidor->>DB: SELECT * FROM fn_registrar_paso_punto(despachoId, puntoId, horaPaso)
    
    activate DB
    Note over DB: Ejecuta fn_registrar_paso_punto en PL/pgSQL
    Note over DB: 1. Calcula hora esperada según salida real y orden del punto
    Note over DB: 2. Si horaPaso > expected_time, determina retraso (minutos)
    Note over DB: 3. Evalúa si hay correteo (tiempo < 70% del estimado)
    Note over DB: 4. Inserta registro en 'registro_pasos'
    Note over DB: 5. Genera multas correspondientes en 'penalizaciones'
    DB-->>Servidor: Retorna { registro_id, retraso_min, monto_penalizacion, exceso_velocidad, mensaje }
    deactivate DB

    alt Éxito
        Servidor-->>Vista: JSON { status: "success", data: resultado }
        Vista-->>Despachador: Muestra alerta de éxito y detalle de la penalización/alerta velocidad
    else Error (Excepción en PL/pgSQL)
        DB-->>Servidor: Lanza Error (RAISE EXCEPTION)
        Servidor-->>Vista: JSON { status: "error", message: "Error al registrar..." }
        Vista-->>Despachador: Muestra modal de error (Ej: Conductor no activo)
    end
```

### D. Diagrama Entidad-Relación (Modelo Físico de Base de Datos)
Representación de las llaves primarias, foráneas y relaciones en PostgreSQL.

```mermaid
erDiagram
    conductores {
        int id PK
        string nombres
        string apellidos
        char DNI
        string licencia
        string telefono
        string estado
    }
    combis {
        int id PK
        char placa
        string modelo
        int capacidad
        int anio
        string estado
    }
    rutas {
        int id PK
        string nombre
        string origen
        string destino
        numeric tarifa_base
    }
    puntos_control {
        int id PK
        int ruta_id FK
        string nombre
        int orden
        int tiempo_estimado_minutos
        numeric distancia_km
    }
    despachos {
        int id PK
        int combi_id FK
        int conductor_id FK
        int ruta_id FK
        date fecha
        time hora_salida_programada
        time hora_salida_real
        time hora_llegada_real
        string estado
    }
    registro_pasos {
        int id PK
        int despacho_id FK
        int punto_control_id FK
        time hora_paso
        int retraso_minutos
        numeric penalizacion_monto
    }
    penalizaciones {
        int id PK
        int conductor_id FK
        int despacho_id FK
        int registro_paso_id FK
        numeric monto
        string motivo
        string estado
        timestamp fecha
    }
    liquidaciones {
        int id PK
        int despacho_id FK
        numeric monto_bruto
        numeric monto_penalizaciones
        numeric monto_neto
        timestamp fecha_hora
        string estado
    }

    conductores ||--o{ despachos : "tiene asignados"
    combis ||--o{ despachos : "utilizada en"
    rutas ||--o{ despachos : "asignada a"
    rutas ||--|{ puntos_control : "compuesta por"
    despachos ||--o{ registro_pasos : "registra pasos"
    puntos_control ||--o{ registro_pasos : "evaluado en"
    despachos ||--o? liquidaciones : "liquida caja"
    conductores ||--o{ penalizaciones : "sancionado con"
    despachos ||--o{ penalizaciones : "acumula multas en"
    registro_pasos ||--o| penalizaciones : "genera multa"
```

---

## 2. Diccionario de Datos del Sistema

### Tabla: `conductores`
Almacena los datos personales e identificadores del personal de conducción de las combis.
- `id` (SERIAL, PK): Identificador único autoincremental del conductor.
- `nombres` (VARCHAR(100), NOT NULL): Nombres del conductor.
- `apellidos` (VARCHAR(100), NOT NULL): Apellidos del conductor.
- `dni` (CHAR(8), UNIQUE, NOT NULL): Documento Nacional de Identidad (exactamente 8 dígitos numéricos).
- `licencia` (VARCHAR(20), UNIQUE, NOT NULL): Número de licencia de conducir.
- `telefono` (VARCHAR(15), NULL): Teléfono de contacto.
- `estado` (VARCHAR(20), DEFAULT 'Activo'): Estado operativo del conductor (`Activo`, `Inactivo`, `Suspendido`).

### Tabla: `combis`
Almacena las unidades vehiculares de la empresa concesionaria.
- `id` (SERIAL, PK): Identificador único de la combi.
- `placa` (CHAR(7), UNIQUE, NOT NULL): Placa vehicular en formato Arequipa `ABC-123`.
- `modelo` (VARCHAR(50), NOT NULL): Marca y modelo del vehículo (ej. Toyota HiAce).
- `capacidad` (INT, NOT NULL): Capacidad máxima de pasajeros.
- `anio` (INT, NOT NULL): Año de fabricación.
- `estado` (VARCHAR(20), DEFAULT 'Operativa'): Estado operativo del vehículo (`Operativa`, `En Mantenimiento`, `Inactiva`).

### Tabla: `rutas`
Define las líneas de transporte autorizadas dentro del SIT.
- `id` (SERIAL, PK): Identificador único de la ruta.
- `nombre` (VARCHAR(100), UNIQUE, NOT NULL): Nombre descriptivo de la ruta (ej. Cayma - Cercado).
- `origen` (VARCHAR(100), NOT NULL): Punto de partida geográfico.
- `destino` (VARCHAR(100), NOT NULL): Punto de llegada final.
- `tarifa_base` (NUMERIC(5,2), NOT NULL): Precio base del pasaje en soles.

### Tabla: `puntos_control`
Define los paraderos intermedios obligatorios para el control de frecuencias de cada ruta.
- `id` (SERIAL, PK): Identificador único del punto de control.
- `ruta_id` (INT, FK): Relación con la tabla `rutas`.
- `nombre` (VARCHAR(100), NOT NULL): Nombre del paradero.
- `orden` (INT, NOT NULL): Posición secuencial del paradero en la ruta (ej. 1, 2, 3...).
- `tiempo_estimado_minutos` (INT, NOT NULL): Tiempo programado acumulado en minutos desde la salida.
- `distancia_km` (NUMERIC(4,2), NULL): Distancia en kilómetros acumulada desde la salida.

### Tabla: `despachos`
Registra la programación y ejecución en tiempo real de las salidas de combis.
- `id` (SERIAL, PK): Identificador único del despacho.
- `combi_id` (INT, FK): Unidad asignada.
- `conductor_id` (INT, FK): Conductor asignado.
- `ruta_id` (INT, FK): Ruta asignada.
- `fecha` (DATE, DEFAULT CURRENT_DATE): Fecha del viaje.
- `hora_salida_programada` (TIME, NOT NULL): Hora programada de salida.
- `hora_salida_real` (TIME, NULL): Hora exacta en la que inició el viaje físicamente.
- `hora_llegada_real` (TIME, NULL): Hora exacta de finalización y llegada al destino.
- `estado` (VARCHAR(20), DEFAULT 'Programado'): Estado del despacho (`Programado`, `En Curso`, `Finalizado`, `Cancelado`).

### Tabla: `registro_pasos`
Historial de pasos de las combis por los puntos de control del despacho en curso.
- `id` (SERIAL, PK): Identificador único del paso.
- `despacho_id` (INT, FK): Relación con el despacho activo.
- `punto_control_id` (INT, FK): Relación con el punto de control verificado.
- `hora_paso` (TIME, NOT NULL): Hora real en la que el vehículo pasó por el paradero.
- `retraso_minutos` (INT, DEFAULT 0): Minutos de retraso respecto al tiempo planificado.
- `penalizacion_monto` (NUMERIC(6,2), DEFAULT 0.00): Monto de penalización derivado de la tardanza.

### Tabla: `penalizaciones`
Registro contable e infracciones aplicadas a los conductores por incumplimiento de frecuencia o velocidad.
- `id` (SERIAL, PK): Identificador único de la penalización.
- `conductor_id` (INT, FK): Conductor responsable sancionado.
- `despacho_id` (INT, FK): Despacho durante el cual ocurrió la falta.
- `registro_paso_id` (INT, FK, NULL): Relación con el punto de control donde ocurrió el retraso.
- `monto` (NUMERIC(6,2), NOT NULL): Monto monetario de la multa en soles.
- `motivo` (VARCHAR(255), NOT NULL): Razón de la sanción (retraso, exceso de velocidad, etc.).
- `estado` (VARCHAR(20), DEFAULT 'Pendiente'): Estado de pago (`Pendiente`, `Pagado`, `Anulado`).
- `fecha` (TIMESTAMP, DEFAULT CURRENT_TIMESTAMP): Fecha y hora del registro de la falta.

### Tabla: `liquidaciones`
Registro de cierre de caja e ingresos del día por despacho.
- `id` (SERIAL, PK): Identificador único de la liquidación.
- `despacho_id` (INT, FK, UNIQUE): Despacho liquidado.
- `monto_bruto` (NUMERIC(8,2), NOT NULL): Recaudación total de pasajes declarada por el conductor.
- `monto_penalizaciones` (NUMERIC(8,2), NOT NULL): Descuento total aplicado por penalizaciones del viaje.
- `monto_neto` (NUMERIC(8,2), NOT NULL): Saldo final entregado a la empresa (`Monto Bruto - Penalizaciones`).
- `fecha_hora` (TIMESTAMP, DEFAULT CURRENT_TIMESTAMP): Momento del arqueo de caja.
- `estado` (VARCHAR(20), DEFAULT 'Liquidado'): Estado contable (`Liquidado`, `Pendiente`).
