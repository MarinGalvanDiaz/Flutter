-- ============================================================================
-- UDI ESCOM - Sistema de Gestión de Incidencias (DAMN-20271)
-- Esquema Principal de Base de Datos en PostgreSQL 15+
-- ============================================================================

BEGIN;

-- Extensión para UUID si se requiere generación nativa
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. Tabla de Usuarios (Roles: jefe_udi, trabajador_udi, servicio_social, alumno)
-- Las contraseñas se almacenan exclusivamente con hash BCrypt (cost >= 12).
-- NOTA: El rol 'jefe_udi' se administra exclusivamente de forma directa en BD.
-- Los usuarios registrados por app requieren verificar correo (email_verified)
-- y los 'trabajador_udi' requieren además aprobación del Jefe UDI (is_approved).
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(64) PRIMARY KEY,
    identifier VARCHAR(32) UNIQUE NOT NULL, -- Boleta (alumnos/servicio) o No. Empleado (UDI)
    full_name VARCHAR(150) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(32) NOT NULL CHECK (
        role IN ('jefe_udi', 'trabajador_udi', 'servicio_social', 'alumno')
    ),
    avatar_url TEXT,
    phone VARCHAR(30),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    email_verified BOOLEAN NOT NULL DEFAULT TRUE,
    is_approved BOOLEAN NOT NULL DEFAULT TRUE,
    verification_code VARCHAR(16),
    verification_expires_at TIMESTAMPTZ,
    reset_token_hash VARCHAR(255),
    reset_token_expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_role ON users(role) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

-- ----------------------------------------------------------------------------
-- 2. Tabla de Estado Global del Sistema (Falla General en Internet)
-- Controlada por el Jefe de la UDI para alertar a todos los alumnos de la ESCOM
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS system_alerts (
    id INTEGER PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    internet_outage_active BOOLEAN NOT NULL DEFAULT FALSE,
    outage_message TEXT NOT NULL DEFAULT 'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.',
    designated_hours_worker_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    designated_hours_worker_name VARCHAR(150),
    updated_by VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 3. Tabla de Tickets / Reportes de Incidencias
-- Tipos permitidos:
--   - 'mal_funcionamiento': Incluye descripción y foto opcional del problema.
--   - 'perdida_correo': Solicitud directa del correo institucional.
-- Para cerrar cualquier ticket ('cerrado'), resolution_photo_base64 es obligatorio.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tickets (
    id VARCHAR(64) PRIMARY KEY,
    folio VARCHAR(32) UNIQUE NOT NULL,
    client_temp_id VARCHAR(64) UNIQUE, -- Evita duplicados al sincronizar reportes offline
    type VARCHAR(32) NOT NULL CHECK (
        type IN ('mal_funcionamiento', 'perdida_correo')
    ),
    status VARCHAR(32) NOT NULL DEFAULT 'abierto' CHECK (
        status IN (
            'abierto',
            'asignado_trabajador',
            'asignado_servicio',
            'en_proceso',
            'cerrado'
        )
    ),
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    laboratory VARCHAR(100),
    equipment_code VARCHAR(64),
    institutional_email_requested BOOLEAN NOT NULL DEFAULT FALSE,
    problem_photo_base64 TEXT,
    resolution_photo_base64 TEXT,
    resolution_notes TEXT,
    created_by_id VARCHAR(64) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_by_name VARCHAR(150) NOT NULL,
    created_by_email VARCHAR(150) NOT NULL,
    created_by_boleta VARCHAR(32) NOT NULL,
    assigned_worker_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    assigned_worker_name VARCHAR(150),
    assigned_social_service_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    assigned_social_service_name VARCHAR(150),
    closed_by_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    closed_by_name VARCHAR(150),
    closed_by_email VARCHAR(150),
    help_requested BOOLEAN NOT NULL DEFAULT FALSE,
    help_request_notes TEXT,
    help_requested_by_name VARCHAR(150),
    created_offline BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    assigned_at TIMESTAMPTZ,
    closed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- Regla de negocio en BD: Un ticket cerrado DEBE tener foto del trabajo terminado
    CONSTRAINT chk_closed_requires_photo CHECK (
        status <> 'cerrado' OR (resolution_photo_base64 IS NOT NULL AND length(trim(resolution_photo_base64)) > 0)
    )
);

CREATE INDEX IF NOT EXISTS idx_tickets_status ON tickets(status);
CREATE INDEX IF NOT EXISTS idx_tickets_type ON tickets(type);
CREATE INDEX IF NOT EXISTS idx_tickets_created_by ON tickets(created_by_id);
CREATE INDEX IF NOT EXISTS idx_tickets_worker ON tickets(assigned_worker_id);
CREATE INDEX IF NOT EXISTS idx_tickets_social_service ON tickets(assigned_social_service_id);
CREATE INDEX IF NOT EXISTS idx_tickets_created_at ON tickets(created_at DESC);

-- ----------------------------------------------------------------------------
-- 4. Historial de Movimientos del Ticket (Trazabilidad y Auditoría)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS ticket_history (
    id SERIAL PRIMARY KEY,
    ticket_id VARCHAR(64) NOT NULL REFERENCES tickets(id) ON DELETE CASCADE,
    actor_user_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    actor_name VARCHAR(150) NOT NULL,
    action VARCHAR(64) NOT NULL,
    details TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ticket_history_ticket ON ticket_history(ticket_id);

-- ----------------------------------------------------------------------------
-- 5. Bitácora de Correos Enviados vía Mailtrap
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS email_logs (
    id SERIAL PRIMARY KEY,
    ticket_id VARCHAR(64) REFERENCES tickets(id) ON DELETE SET NULL,
    event_type VARCHAR(64) NOT NULL, -- 'REPORT_CREATED', 'REPORT_CLOSED', 'PASSWORD_RESET'
    recipients TEXT NOT NULL,
    subject VARCHAR(255) NOT NULL,
    delivery_status VARCHAR(32) NOT NULL,
    error_message TEXT,
    sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. Registro de Horas de Alumnos de Servicio Social
-- Incluye fecha y hora de entrada y salida; solo Jefe UDI y 1 Trabajador designado registran
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS social_service_hours (
    id VARCHAR(64) PRIMARY KEY,
    student_id VARCHAR(64) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    student_name VARCHAR(150) NOT NULL,
    student_boleta VARCHAR(32) NOT NULL,
    recorded_by_id VARCHAR(64) REFERENCES users(id) ON DELETE SET NULL,
    recorded_by_name VARCHAR(150) NOT NULL,
    check_in TIMESTAMPTZ NOT NULL,
    check_out TIMESTAMPTZ NOT NULL,
    hours NUMERIC(6,2) NOT NULL CHECK (hours > 0 AND hours <= 24),
    activity_description TEXT NOT NULL DEFAULT '',
    work_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_valid_shift CHECK (check_out > check_in)
);

CREATE INDEX IF NOT EXISTS idx_ss_hours_student ON social_service_hours(student_id);

-- ----------------------------------------------------------------------------
-- 7. Ocupación Dicotómica de Laboratorios por Día y Hora ESCOM (12 Labs x 9 Bloques)
-- Solo almacena ocupado (TRUE/FALSE), sin información de clase
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS laboratory_hourly_occupancy (
    id VARCHAR(128) PRIMARY KEY,
    lab_code VARCHAR(16) NOT NULL,
    lab_name VARCHAR(120) NOT NULL,
    record_date VARCHAR(10) NOT NULL, -- YYYY-MM-DD
    hour_slot VARCHAR(32) NOT NULL,   -- Bloque de Hora ESCOM (ej. '07:00 - 08:30')
    is_occupied BOOLEAN NOT NULL DEFAULT FALSE,
    updated_by_name VARCHAR(150),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (lab_code, record_date, hour_slot)
);

CREATE INDEX IF NOT EXISTS idx_lab_occ_date ON laboratory_hourly_occupancy(record_date);

-- ----------------------------------------------------------------------------
-- 6. Trigger para actualizar updated_at automáticamente
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_users_updated_at ON users;
CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_updated_at_timestamp();

DROP TRIGGER IF EXISTS trg_tickets_updated_at ON tickets;
CREATE TRIGGER trg_tickets_updated_at
BEFORE UPDATE ON tickets
FOR EACH ROW EXECUTE FUNCTION set_updated_at_timestamp();

-- Inicializar fila única de alerta global de internet
INSERT INTO system_alerts (id, internet_outage_active, outage_message)
VALUES (
    1,
    FALSE,
    'Existe una falla global en el servicio de internet de la ESCOM. La Unidad de Informática ya trabaja en resolverla; por favor evita levantar reportes duplicados de red.'
)
ON CONFLICT (id) DO NOTHING;

COMMIT;
