# UDI ESCOM — Sistema Móvil de Gestión de Incidencias (DAMN-20271)

Aplicación móvil nativa en **Flutter** y servidor backend en **Dart Shelf + PostgreSQL**, diseñada para la **Unidad de Informática (UDI) de la ESCOM - IPN** cumpliendo al 100% los lineamientos académicos del marco **DAMN-20271**.

---

## Características Principales Implementadas

1. **Cuatro Roles Institucionales con Flujo Completo**:
   - **Jefe de la UDI (`jefe_udi`)**: Visualiza todos los tickets, asigna manualmente o utiliza el **botón de auto-asignación ("Mandar a los elementos")** con balanceo por menor carga activa / Round-Robin, y controla el **botón de Falla General en Internet** que despliega un aviso global a todos los alumnos.
   - **Trabajadores de la UDI (`trabajador_udi`)**: Visualizan sus tickets asignados, pueden delegarlos a los alumnos de Servicio Social o cerrarlos directamente adjuntando foto del trabajo terminado.
   - **Alumnos de Servicio Social (`servicio_social`)**: Visualizan los tickets que se les asignaron y los cierran adjuntando **obligatoriamente una fotografía del trabajo terminado**.
   - **Alumnos de la ESCOM (`alumno`)**: Levantan reportes de **2 tipos**:
     1. **Mal funcionamiento del equipo**: Descripción obligatoria y fotografía opcional del problema (cámara o galería).
     2. **Pérdida del correo institucional**: Solicitud directa del correo institucional solamente.

2. **Notificaciones Transaccionales con Mailtrap**:
   - **Al levantar un reporte**: Envía correo de acuse de recibido al **Alumno** y al **Jefe de la UDI**.
   - **Al cerrar un reporte**: Envía correo con confirmación de cierre a **la persona que cerró el reporte** (trabajador o servicio social), al **Jefe de la UDI** y al **Alumno que lo reportó**.

3. **Persistencia Local Offline (SQLite) y Sincronización Automática**:
   - Si un alumno levanta un reporte sin conexión a internet, se guarda en la tabla `pending_reports` de **SQLite (`sqflite`)** y se sube automáticamente al servidor PostgreSQL en cuanto el dispositivo recupera conexión (`ConnectivitySyncService`), disparando en ese momento los correos de Mailtrap.

4. **Seguridad y Variables de Entorno Fuera del Repositorio**:
   - Contraseñas cifradas con **BCrypt** (`package:bcrypt`, factor de costo 12).
   - Autenticación mediante **JWT (`HMAC-SHA256`)** almacenado en el llavero cifrado del dispositivo (`FlutterSecureStorage`).
   - Todos los secretos se cargan desde `../.env` (**fuera del repositorio**) y están protegidos en `.gitignore`.

---

## Estructura del Proyecto

- [`lib/`](file:///c:/Users/chang/OneDrive/Documentos/Fluttertutorial/lib) — Aplicación móvil Flutter con arquitectura limpia **MVVM** (`domain/`, `data/services/`, `data/repositories/`, `ui/core/`, `ui/features/`).
- [`backend/`](file:///c:/Users/chang/OneDrive/Documentos/Fluttertutorial/backend) — API REST en Dart Shelf + PostgreSQL + BCrypt + JWT + Mailtrap.
- [`backend/sql/schema.sql`](file:///c:/Users/chang/OneDrive/Documentos/Fluttertutorial/backend/sql/schema.sql) — Esquema relacional completo de PostgreSQL.
- [`docs/DOCUMENTACION_TECNICA_DAMN_20271.md`](file:///c:/Users/chang/OneDrive/Documentos/Fluttertutorial/docs/DOCUMENTACION_TECNICA_DAMN_20271.md) — Documentación técnica completa (RF, RNF, Diagramas UML/Mermaid y Guía de Despliegue).
- [`.env.example`](file:///c:/Users/chang/OneDrive/Documentos/Fluttertutorial/.env.example) — Plantilla del archivo de secretos que se ubica fuera del repositorio en `../.env`.
