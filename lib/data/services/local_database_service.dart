import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/pending_report_model.dart';
import '../../domain/models/ticket_model.dart';

/// Provides SQLite (`sqflite`) offline persistence for:
/// 1. Reports created without internet connection (`pending_reports` table),
///    queued for automatic upload when connectivity returns.
/// 2. Local cache of tickets (`cached_tickets` table) for offline viewing (RF3).
class LocalDatabaseService {
  Database? _db;

  // In-memory fallback used during widget tests or before SQLite initializes.
  final Map<String, PendingReportModel> _memoryPending =
      <String, PendingReportModel>{};
  final Map<String, TicketModel> _memoryCachedTickets = <String, TicketModel>{};

  /// Initializes the local SQLite database and creates tables if absent.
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
      // Fallback to in-memory maps when running in desktop/widget tests.
      _db = null;
    }
  }

  /// Saves a report created while offline into the SQLite `pending_reports` queue.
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
      // Handled via _memoryPending fallback.
    }
  }

  /// Returns all reports currently waiting in the offline queue, ordered oldest first.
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
        // Fallback to _memoryPending below.
      }
    }
    final list = _memoryPending.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// Removes a report from the local offline queue once it has been uploaded to PostgreSQL.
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
      // Handled by _memoryPending.
    }
  }

  /// Caches fetched tickets locally in SQLite so users can browse them offline (RF3).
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
      // Handled via _memoryCachedTickets.
    }
  }

  /// Removes a deleted ticket from the local SQLite cache.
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
      // Ignore.
    }
  }

  /// Reads all cached tickets from local SQLite storage for offline access.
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
        // Fallback below.
      }
    }
    final list = _memoryCachedTickets.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}
