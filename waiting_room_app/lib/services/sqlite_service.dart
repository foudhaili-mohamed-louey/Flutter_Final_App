import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/client.dart';
import '../models/waiting_room.dart';
import '../models/message.dart';
import '../models/medical_form.dart';

class SQLiteService {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'waiting_room.db');
    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onOpen: (db) async {
        // Ensure new tables exist when opening an older DB (safe migration)
        await _ensureTablesExist(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        print('🔄 Mise à jour DB: v$oldVersion → v$newVersion');
        // Supprimer les anciennes tables
        await db.execute('DROP TABLE IF EXISTS clients');
        await db.execute('DROP TABLE IF EXISTS waiting_rooms');
        await db.execute('DROP TABLE IF EXISTS messages');
        await db.execute('DROP TABLE IF EXISTS medical_forms');
        // Créer les nouvelles
        await _onCreate(db, newVersion);
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Table waiting_rooms
    await db.execute('''
      CREATE TABLE waiting_rooms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL
      )
    ''');

    // Table clients
    await db.execute('''
      CREATE TABLE clients (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        lng REAL NOT NULL,
        lat REAL NOT NULL,
        waiting_room_id TEXT NOT NULL,
        FOREIGN KEY (waiting_room_id) REFERENCES waiting_rooms (id)
      )
    ''');

    // Table messages
    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        created_at TEXT NOT NULL,
        waiting_room_id TEXT NOT NULL,
        client_id TEXT NOT NULL,
        message_text TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Table medical_forms (simple schema per rebuild request)
    await db.execute('''
      CREATE TABLE medical_forms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type_of_blood TEXT,
        allergie TEXT,
        date_de_naissance TEXT,
        client_id TEXT UNIQUE NOT NULL,
        created_at TEXT DEFAULT (CURRENT_TIMESTAMP),
        updated_at TEXT DEFAULT (CURRENT_TIMESTAMP)
      )
    ''');
  }

  // Ensure optional tables exist (safe for older DBs that lacked them)
  Future<void> _ensureTablesExist(Database db) async {
    // messages
    await db.execute('''
      CREATE TABLE IF NOT EXISTS messages (
        id TEXT PRIMARY KEY,
        created_at TEXT NOT NULL,
        waiting_room_id TEXT NOT NULL,
        client_id TEXT NOT NULL,
        message_text TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // medical_forms (ensure exists with simplified schema)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medical_forms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type_of_blood TEXT,
        allergie TEXT,
        date_de_naissance TEXT,
        client_id TEXT UNIQUE NOT NULL,
        created_at TEXT DEFAULT (CURRENT_TIMESTAMP),
        updated_at TEXT DEFAULT (CURRENT_TIMESTAMP)
      )
    ''');
  }

  // ========== WAITING ROOMS ==========

  Future<void> insertWaitingRoom(WaitingRoom room) async {
    final db = await database;
    await db.insert(
      'waiting_rooms',
      room.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<WaitingRoom>> getWaitingRooms() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('waiting_rooms');
    return List.generate(maps.length, (i) => WaitingRoom.fromMap(maps[i]));
  }

  Future<WaitingRoom?> getWaitingRoomById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'waiting_rooms',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) return null;
    return WaitingRoom.fromMap(maps.first);
  }

  // ========== CLIENTS ==========

  Future<void> insertClient(Client client) async {
    final db = await database;
    await db.insert(
      'clients',
      client.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Client>> getClients() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'clients',
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => Client.fromMap(maps[i]));
  }

  Future<void> updateClient(Client client) async {
    final db = await database;
    await db.update(
      'clients',
      client.toMap(),
      where: 'id = ?',
      whereArgs: [client.id],
    );
  }

  Future<void> deleteClient(String id) async {
    final db = await database;
    await db.delete(
      'clients',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Client?> getClientById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'clients',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) return null;
    return Client.fromMap(maps.first);
  }

  // ========== MESSAGES ==========

  Future<void> insertMessage(Message message) async {
    final db = await database;
    await db.insert(
      'messages',
      message.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Message>> getMessagesByWaitingRoom(String waitingRoomId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: 'waiting_room_id = ?',
      whereArgs: [waitingRoomId],
      orderBy: 'created_at ASC',
    );
    return List.generate(maps.length, (i) => Message.fromMap(maps[i]));
  }

  // ========== MEDICAL FORMS ==========

  Future<void> upsertMedicalForm(MedicalForm form) async {
    final db = await database;

    // Defensive: ensure medical_forms table exists before inserting.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS medical_forms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type_of_blood TEXT,
        allergie TEXT,
        date_de_naissance TEXT,
        client_id TEXT UNIQUE NOT NULL,
        created_at TEXT DEFAULT (CURRENT_TIMESTAMP),
        updated_at TEXT DEFAULT (CURRENT_TIMESTAMP)
      )
    ''');

    try {
      await db.insert(
        'medical_forms',
        form.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      // If insertion still fails, rethrow so caller can see error
      rethrow;
    }
  }

  Future<MedicalForm?> getMedicalFormByClientId(String clientId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'medical_forms',
      where: 'client_id = ?',
      whereArgs: [clientId],
    );
    if (maps.isEmpty) return null;
    return MedicalForm.fromMap(maps.first);
  }

  // Simple insert wrapper requested
  Future<void> insertMedicalForm(MedicalForm form) async {
    // Reuse upsert logic (which ensures table exists)
    await upsertMedicalForm(form);
  }

  Future<List<MedicalForm>> getMedicalForms() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'medical_forms',
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => MedicalForm.fromMap(maps[i]));
  }

  // Nettoyer toutes les données
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('clients');
    await db.delete('waiting_rooms');
    await db.delete('messages');
    await db.delete('medical_forms');
  }
}
