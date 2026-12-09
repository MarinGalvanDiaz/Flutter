import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/pending_report_model.dart';
import '../../domain/models/ticket_model.dart';

/// Provee persistencia local sin conexión mediante SQLite (`sqflite`) para:
/// 1. Reportes creados sin conexión a internet (tabla `pending_reports`),
///    encolados para carga automática al recuperar la conectividad.
/// 2. Caché local de tickets (tabla `cached_tickets`) para consulta offline (RF3).
class LocalDatabaseService {
  Database? _db;

  // Respaldo en memoria usado durante pruebas de widgets o antes de inicializar SQLite.
  final Map<String, PendingReportModel> _memoryPending =
      <String, PendingReportModel>{};
  final Map<String, TicketModel> _memoryCachedTickets = <String, TicketModel>{};

  /// Inicializa la base de datos SQLite local y crea las tablas si aún no existen.
  Future<void> initialize() async {
    if (_db != null) return;
    try {
      final dbDir = await getDatabasesPath();
      final dbPath = p.join(dbDir, 'udi_escom_offline_v1.db');
      _db = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE pending_reports (
              clientTempId TEXT PRIMARY KEY,
              type TEXT NOT NULL,
              title TEXT NOT NULL,
              description TEXT NOT NULL,
              laboratory TEXT,
              equipmentCode TEXT,
              problemPhotoBase64 TEXT,
              createdById TEXT NOT NULL,
              createdByName TEXT NOT NULL,
              createdByEmail TEXT NOT NULL,
              createdByBoleta TEXT NOT NULL,
              createdAt TEXT NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE cached_tickets (
              id TEXT PRIMARY KEY,
              payloadJson TEXT NOT NULL,
              updatedAt TEXT NOT NULL
            )
          ''');
        },
      );
    } on Object {
      // Respaldo con mapas en memoria al ejecutarse en escritorio o pruebas de widgets.
      _db = null;
    }
  }

  /// Guarda un [report] creado sin conexión dentro de la cola `pending_reports` en SQLite.
  Future<void> enqueueOfflineReport(PendingReportModel report) async {
    _memoryPending[report.clientTempId] = report;
    final database = _db;
    if (database == null) return;
    try {
      await database.insert(
        'pending_reports',
        report.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on Object {
      // Respaldo gestionado mediante _memoryPending.
    }
  }

  /// Devuelve todos los reportes en espera dentro de la cola offline, ordenados del más antiguo al más reciente.
  Future<List<PendingReportModel>> getPendingOfflineReports() async {
    final database = _db;
    if (database != null) {
      try {
        final rows = await database.query(
          'pending_reports',
          orderBy: 'createdAt ASC',
        );
        return rows.map(PendingReportModel.fromMap).toList();
      } on Object {
        // Respaldo a _memoryPending más abajo.
      }
    }
    final list = _memoryPending.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// Elimina un reporte identificado por [clientTempId] de la cola local offline una vez subido a PostgreSQL.
  Future<void> removePendingOfflineReport(String clientTempId) async {
    _memoryPending.remove(clientTempId);
    final database = _db;
    if (database == null) return;
    try {
      await database.delete(
        'pending_reports',
        where: 'clientTempId = ?',
        whereArgs: <Object>[clientTempId],
      );
    } on Object {
      // Gestionado mediante _memoryPending.
    }
  }

  /// Almacena en caché local de SQLite la lista [tickets] para permitir su consulta sin conexión (RF3).
  Future<void> cacheTickets(List<TicketModel> tickets) async {
    for (final t in tickets) {
      _memoryCachedTickets[t.id] = t;
    }
    final database = _db;
    if (database == null) return;
    try {
      final batch = database.batch();
      for (final ticket in tickets) {
        batch.insert(
          'cached_tickets',
          <String, Object?>{
            'id': ticket.id,
            'payloadJson': jsonEncode(ticket.toJson()),
            'updatedAt': ticket.updatedAt.toUtc().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } on Object {
      // Gestionado mediante _memoryCachedTickets.
    }
  }

  /// Elimina un ticket borrado ([ticketId]) de la caché local de SQLite.
  Future<void> removeCachedTicket(String ticketId) async {
    _memoryCachedTickets.remove(ticketId);
    final database = _db;
    if (database == null) return;
    try {
      await database.delete(
        'cached_tickets',
        where: 'id = ?',
        whereArgs: <Object>[ticketId],
      );
    } on Object {
      // Ignorar errores si la base de datos aún no está disponible.
    }
  }

  /// Lee todos los tickets almacenados en la caché local de SQLite para acceso sin conexión.
  Future<List<TicketModel>> getCachedTickets() async {
    final database = _db;
    if (database != null) {
      try {
        final rows = await database.query(
          'cached_tickets',
          orderBy: 'updatedAt DESC',
        );
        if (rows.isNotEmpty) {
          return rows.map((row) {
            final map =
                jsonDecode(row['payloadJson'] as String) as Map<String, dynamic>;
            return TicketModel.fromJson(map);
          }).toList();
        }
      } on Object {
        // Respaldo a la caché en memoria más abajo.
      }
    }
    final list = _memoryCachedTickets.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}
