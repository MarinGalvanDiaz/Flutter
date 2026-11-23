# Documentación Técnica del Proyecto — UDI ESCOM (Estándar DAMN-20271)

**Unidad Académica:** Escuela Superior de Cómputo (ESCOM) — Instituto Politécnico Nacional (IPN)  
**Unidad de Negocio:** Unidad de Informática (UDI)  
**Marco de Evaluación:** Desarrollo de Aplicaciones Móviles Nativas (`DAMN - 20271`)  
**Plataforma Objetivo:** Móvil Nativo (Android / iOS) con Flutter + Backend Dart Shelf + PostgreSQL 16  

---

## 1. Especificación de Requerimientos Funcionales (RF)

### RF1: Usuarios, Roles y Autenticación Segura
| Sub-módulo | Especificación DAMN-20271 | Implementación en el Proyecto |
| :--- | :--- | :--- |
| **Registro e Ingreso** | Alta de nuevos usuarios y autenticación con credenciales institucionales. | Implementado en `lib/ui/features/auth/views/login_view.dart`, `register_view.dart` y `backend/lib/routes/api_router.dart`. Las contraseñas se cifran con **BCrypt** (`cost = 12`). |
| **4 Roles de Usuario UDI ESCOM** | Jerarquía operativa de la Unidad de Informática. | 1. **Jefe de la UDI (`jefe_udi`)**: Ve todos los tickets, asigna manualmente o con un botón los manda automáticamente a los elementos (balanceo por menor carga/Round-Robin), y controla el botón de **Falla General en Internet**.<br>2. **Trabajador de la UDI (`trabajador_udi`)**: Ve tickets asignados, los asigna a alumnos de servicio social y puede cerrarlos con foto de evidencia.<br>3. **Alumno de Servicio Social (`servicio_social`)**: Ve tickets asignados y los cierra añadiendo obligatoriamente una foto del trabajo terminado.<br>4. **Alumno de la ESCOM (`alumno`)**: Levanta reportes de **Mal funcionamiento de equipo** (descripción + foto opcional) o **Pérdida de correo institucional** (solicitud directa de correo). |
| **Gestión de Perfil** | Visualizar, actualizar y editar datos personales, teléfono, contraseña y preferencias (Modo Claro/Oscuro). | Implementado en `lib/ui/features/profile/views/profile_view.dart` y `PUT /api/v1/auth/profile`. |
| **Control de Sesión** | Mantenimiento de sesión activa mediante **JWT (HMAC-SHA256)** en almacenamiento cifrado (`FlutterSecureStorage`), cierre de sesión seguro y recuperación de contraseña vía **Mailtrap**. | Implementado en `lib/data/services/secure_storage_service.dart`, `backend/lib/security/jwt_service.dart` y `forgot_password_view.dart`. |

---

### RF2: Gestión de Datos (CRUD), Búsqueda, Filtros y Detalle
| Sub-módulo | Especificación DAMN-20271 | Implementación en el Proyecto |
| :--- | :--- | :--- |
| **Crear y Leer (Create & Read)** | Formularios con validación en tiempo real (`AutovalidateMode.onUserInteraction`) e interfaces tipo lista/tarjetas. | `lib/ui/features/tickets/views/create_report_view.dart` y `lib/ui/core/widgets/ticket_card_widget.dart`. |
| **Actualizar y Eliminar (Update & Delete)** | Modificación de registros existentes y borrado con diálogo de confirmación previa del usuario. | `lib/ui/features/tickets/views/ticket_detail_view.dart` (`_showEditDialog` y `_confirmAndDelete`). |
| **Búsqueda Directa** | Campo de búsqueda por palabras clave (folio, título, descripción, laboratorio, equipo o boleta) en tiempo real. | `TicketsViewModel.setSearchQuery` y `filteredTickets`. |
| **Filtrado, Orden y Detalle** | Clasificación por categoría (`mal_funcionamiento`, `perdida_correo`), estado y fecha descendente, más vista detallada individual. | `FilterChip` en `jefe_dashboard_view.dart` y vista `TicketDetailView`. |

---

### RF3: UI, Sensores, Persistencia Offline y Notificaciones (Mailtrap + Locales)
| Sub-módulo | Especificación DAMN-20271 | Implementación en el Proyecto |
| :--- | :--- | :--- |
| **Navegación Fluida** | Estructura mediante Menú Inferior (`NavigationBar` Material 3) y Menú Lateral (`Drawer`). | `lib/ui/features/dashboard/views/main_shell_view.dart`. |
| **Notificaciones por Correo (Mailtrap)** | 1. **Al levantar reporte**: Envía correo de recibido al **Alumno** y al **Jefe de la UDI**.<br>2. **Al cerrar reporte**: Envía correo a **quien cierra el reporte** (trabajador o servicio social), al **Jefe de la UDI** y al **Alumno que lo reportó**. | `backend/lib/services/mailtrap_service.dart` (`sendReportCreatedEmails` y `sendReportClosedEmails`). |
| **Notificaciones Locales en Dispositivo** | Alertas y avisos desencadenados por creación, sincronización offline, falla global o cierre. | `lib/data/services/local_notification_service.dart` (`flutter_local_notifications`). |
| **Integración con Hardware (Cámara y Galería)** | Captura de foto opcional del problema (`mal_funcionamiento`) y foto **obligatoria del trabajo terminado** al cerrar cualquier reporte. | `lib/data/services/hardware_photo_service.dart` (`image_picker`) y `close_ticket_modal.dart`. |
| **Persistencia Local (Offline SQLite)** | Guarda los reportes creados sin internet en SQLite (`pending_reports`) y los sube automáticamente en cuanto regresa la conexión a internet. | `lib/data/services/local_database_service.dart` (`sqflite`) + `lib/data/services/connectivity_sync_service.dart` (`connectivity_plus`). |

---

## 2. Especificación de Requerimientos No Funcionales (RNF)

### RNF1: Rendimiento y Experiencia de Usuario (UX)
- **Tiempo de Respuesta (< 2.0 s) y 60 FPS**: Renderizado perezoso con `ListView`, timeouts HTTP acotados con espejo local resiliente y skeletons animados (`lib/ui/core/widgets/skeleton_loader.dart`).
- **Diseño Adaptativo**: Uso de `LayoutBuilder`, `ConstrainedBox`, `Expanded` y `Wrap` para ajustarse a distintas resoluciones y densidades de pantalla móvil sin desbordamientos.
- **Usabilidad y Feedback (Máximo 3 toques)**: Acciones clave accesibles en 1 a 2 toques desde la tarjeta del ticket (`Mandar a elemento (Auto)`, `Asignar a Servicio Social`, `Cerrar con foto`) y botón de `Falla General en Internet` en el encabezado del Jefe de la UDI.

### RNF2: Seguridad, Estabilidad, Eficiencia y Mantenibilidad
- **Seguridad**:
  - **Cero secretos hardcoded**: Todas las credenciales residen en el archivo `../.env` ubicado **fuera del repositorio** (`c:\Users\chang\OneDrive\Documentos\.env`), excluido en `.gitignore`.
  - **Contraseñas con BCrypt**: Uso de `package:bcrypt` con factor de costo 12 y sal criptográfica aleatoria por usuario.
  - **Sesiones JWT + Almacenamiento Cifrado**: Tokens firmados con `HMAC-SHA256` almacenados en `FlutterSecureStorage` (`EncryptedSharedPreferences` / `Keychain`).
- **Confiabilidad (0% Crashes)**: Manejo global de excepciones con `runZonedGuarded`, `FlutterError.onError` y `PlatformDispatcher.instance.onError` en `lib/main.dart`, más middleware global de captura de errores en el backend Dart Shelf.
- **Eficiencia de Recursos (< 180 MB RAM)**: Compresión automática de fotografías de cámara/galería (`maxWidth: 1024, imageQuality: 75`) y liberación de `StreamSubscription` y `TextEditingController` en `dispose()`.
- **Mantenibilidad (MVVM + Git)**: Separación estricta en capas (`domain/`, `data/services/`, `data/repositories/`, `ui/core/`, `ui/features/*/view_models/`, `ui/features/*/views/`) con historial de commits modulares en Git.

---

## 3. Diagramas de Arquitectura y UML

### 3.1 Diagrama de Arquitectura Limpia (MVVM + Offline First + PostgreSQL + Mailtrap)
```mermaid
flowchart TB
    subgraph Mobile["Aplicación Móvil Flutter (MVVM)"]
        Views["Views (Jefe, Trabajador, Servicio Social, Alumno)"]
        VM["ViewModels (AuthViewModel, TicketsViewModel)"]
        Repo["Repositories (AuthRepository, TicketRepository)"]
        SQLite[("SQLite Local (sqflite)\npending_reports & cached_tickets")]
        Secure[("FlutterSecureStorage\nJWT & BCrypt Helper")]
        Camera["HardwarePhotoService\n(Cámara / Galería)"]
        Conn["ConnectivitySyncService\n(Auto-Sync al volver Internet)"]
    end

    subgraph Env["Secretos Fuera del Repo"]
        DotEnv[("../.env\nDB, JWT_SECRET, MAILTRAP")]
    end

    subgraph Server["Servidor Propio (Dominio Personalizado HTTPS)"]
        Shelf["Backend Dart Shelf REST API\n(JWT Auth + BCrypt + Auto-Assign)"]
        PG[("PostgreSQL 16 Principal\nusers, tickets, system_alerts, email_logs")]
    end

    Mailtrap["Mailtrap SMTP / API\nNotificaciones de Apertura y Cierre"]

    Views --> VM
    VM --> Repo
    Views --> Camera
    Repo --> SQLite
    Repo --> Secure
    Conn -->|"Detecta reconexión"| Repo
    Repo <-->|"HTTPS / TLS (JSON + JWT)"| Shelf
    DotEnv -.->|"Variables de entorno"| Shelf
    DotEnv -.->|"--dart-define-from-file"| Mobile
    Shelf <--> PG
    Shelf -->|"Acuse Recibido y Cierre"| Mailtrap
```

### 3.2 Diagrama Entidad-Relación (Base de Datos Principal en PostgreSQL)
```mermaid
erDiagram
    USERS ||--o{ TICKETS : "crea (created_by_id)"
    USERS ||--o{ TICKETS : "asignado_trabajador (assigned_worker_id)"
    USERS ||--o{ TICKETS : "asignado_servicio (assigned_social_service_id)"
    USERS ||--o{ TICKETS : "cierra (closed_by_id)"
    USERS ||--o{ SYSTEM_ALERTS : "actualiza (updated_by)"
    TICKETS ||--o{ TICKET_HISTORY : "registra"
    TICKETS ||--o{ EMAIL_LOGS : "dispara"

    USERS {
        varchar id PK
        varchar identifier UK "Boleta o No. Empleado"
        varchar full_name
        varchar email UK
        varchar password_hash "BCrypt $2a$12$..."
        varchar role "jefe_udi | trabajador_udi | servicio_social | alumno"
        boolean is_active
        timestamptz created_at
    }

    SYSTEM_ALERTS {
        int id PK "Fila única = 1"
        boolean internet_outage_active "Botón Falla General en Internet"
        text outage_message
        varchar updated_by FK
        timestamptz updated_at
    }

    TICKETS {
        varchar id PK
        varchar folio UK "UDI-2026-XXXX"
        varchar client_temp_id UK "Idempotencia Offline Sync"
        varchar type "mal_funcionamiento | perdida_correo"
        varchar status "abierto | asignado_trabajador | asignado_servicio | cerrado"
        varchar title
        text description
        varchar laboratory
        varchar equipment_code
        boolean institutional_email_requested
        text problem_photo_base64 "Opcional en mal_funcionamiento"
        text resolution_photo_base64 "Obligatoria al cerrar ticket"
        text resolution_notes
        varchar created_by_id FK
        varchar assigned_worker_id FK
        varchar assigned_social_service_id FK
        varchar closed_by_id FK
        boolean created_offline
        timestamptz created_at
        timestamptz closed_at
    }

    EMAIL_LOGS {
        serial id PK
        varchar ticket_id FK
        varchar event_type "REPORT_CREATED | REPORT_CLOSED"
        text recipients
        varchar subject
        varchar delivery_status
        timestamptz sent_at
    }
```

### 3.3 Diagrama de Secuencia: Reporte Offline (SQLite) -> Auto-Sync -> Mailtrap
```mermaid
sequenceDiagram
    actor Alumno as Alumno ESCOM
    participant App as Flutter App (TicketsViewModel)
    participant SQLite as LocalDatabaseService (SQLite)
    participant Conn as ConnectivitySyncService
    participant API as Backend Dart Shelf + Postgres
    participant MT as Mailtrap Service

    Alumno->>App: Levanta reporte (Sin Internet)
    App->>Conn: Verifica isOnline == false
    App->>SQLite: enqueueOfflineReport(pending_reports)
    SQLite-->>App: Guardado localmente (OFFLINE-XXXX)
    App-->>Alumno: Notificación local: "Guardado en SQLite, se subirá al tener red"

    Note over Conn,App: El dispositivo recupera conexión a Internet
    Conn->>App: onInternetRestored()
    App->>SQLite: getPendingOfflineReports()
    App->>API: POST /api/v1/tickets (con clientTempId)
    API->>API: INSERT INTO tickets (PostgreSQL)
    API->>MT: sendReportCreatedEmails(Alumno, Jefe UDI)
    MT-->>Alumno: Correo de Acuse de Recibido
    MT-->>API: Correo enviado al Jefe de la UDI
    API-->>App: 201 Created (Folio UDI-2026-XXXX)
    App->>SQLite: removePendingOfflineReport()
```

### 3.4 Diagrama de Secuencia: Auto-Asignación, Servicio Social y Cierre con Foto Obligatoria
```mermaid
sequenceDiagram
    actor Jefe as Jefe de la UDI
    actor Trab as Trabajador UDI
    actor SS as Alumno Servicio Social
    actor Alumno as Alumno Reportante
    participant API as Backend Dart + Postgres
    participant MT as Mailtrap Service

    Jefe->>API: Presiona botón "Mandar a elemento (Auto)"
    API->>API: Calcula trabajador_udi con menor carga activa (Round-Robin)
    API-->>Trab: Ticket asignado (status = asignado_trabajador)

    Trab->>API: Asigna ticket a Alumno de Servicio Social
    API-->>SS: Ticket asignado (status = asignado_servicio)

    SS->>API: Cierra ticket adjuntando Foto del Trabajo Terminado
    API->>API: Valida resolution_photo_base64 != null y actualiza status = cerrado
    API->>MT: sendReportClosedEmails(Quien cerró, Jefe UDI, Alumno)
    MT-->>SS: Correo de confirmación a quien cerró el reporte
    MT-->>Jefe: Correo de confirmación al Jefe de la UDI
    MT-->>Alumno: Correo de confirmación al Alumno que lo reportó
```

---

## 4. Guía de Despliegue en Servidor Propio con Dominio Personalizado

### 4.1 Ubicación del Archivo de Secretos (`../.env`)
Coloca tu archivo `.env` **un nivel arriba** de la carpeta del repositorio:
```text
/var/www/
├── .env                    <-- Archivo de secretos FUERA del repositorio
└── Fluttertutorial/        <-- Repositorio Git del proyecto
    ├── backend/
    │   ├── docker-compose.yml
    │   ├── Dockerfile
    │   └── sql/schema.sql
    └── lib/
```

### 4.2 Levantar PostgreSQL + Backend Dart en tu Servidor
```bash
cd Fluttertutorial/backend
docker compose up -d --build
```
Esto inicializa automáticamente:
1. **PostgreSQL 16** con el esquema completo `backend/sql/schema.sql` (incluyendo la restricción `chk_closed_requires_photo`).
2. **Servidor Dart compilado a código nativo (`udi_escom_server`)** en el puerto `8080`, leyendo las variables de `../../.env`.

### 4.3 Compilar la Aplicación Móvil Flutter leyendo `../.env`
```bash
flutter run --dart-define-from-file=../.env
# O para generar el APK de producción conectado a tu dominio personalizado:
flutter build apk --release --dart-define-from-file=../.env
```
