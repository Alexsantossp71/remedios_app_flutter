import 'package:sqflite/sqflite.dart';

import '../models/doctor.dart';
import 'database_service.dart';
import 'database_upsert.dart';

class DoctorStorageService {
  final DatabaseService _dbService;

  DoctorStorageService({DatabaseService? dbService})
    : _dbService = dbService ?? DatabaseService.instance;

  Future<List<Doctor>> loadDoctors() async {
    final db = await _dbService.database;
    final rows = await db.query('doctors', orderBy: 'name ASC');

    return rows.map((row) {
      return Doctor(
        id: row['id'] as String,
        name: row['name'] as String? ?? '',
        specialty: row['specialty'] as String? ?? '',
        crm: row['crm'] as String? ?? '',
        crmState: row['crm_state'] as String? ?? '',
        phone: row['phone'] as String? ?? '',
        email: row['email'] as String? ?? '',
        clinic: row['clinic'] as String? ?? '',
        street: row['street'] as String? ?? '',
        number: row['number'] as String? ?? '',
        complement: row['complement'] as String? ?? '',
        neighborhood: row['neighborhood'] as String? ?? '',
        city: row['city'] as String? ?? '',
        state: row['state'] as String? ?? '',
        postalCode: row['postal_code'] as String? ?? '',
        healthPlans: row['health_plans'] as String? ?? '',
        notes: row['notes'] as String? ?? '',
      );
    }).toList();
  }

  Future<void> saveDoctor(Doctor doctor) async {
    final db = await _dbService.database;
    await _upsertDoctor(db, doctor);
  }

  Future<void> saveDoctors(List<Doctor> doctors) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      for (final doctor in doctors) {
        await _upsertDoctor(txn, doctor);
      }
    });
  }

  /// Upsert SEM `ConflictAlgorithm.replace`: com a FK de cascata
  /// (consultations → doctors), o replace deletava a linha do médico e
  /// apagava TODAS as consultas dele a cada edição. Veja
  /// `database_upsert.dart`.
  Future<void> _upsertDoctor(DatabaseExecutor db, Doctor doctor) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await upsertPreservingChildren(
      db,
      'doctors',
      idColumn: 'id',
      id: doctor.id,
      values: {
        'id': doctor.id,
        'name': doctor.name,
        'specialty': doctor.specialty,
        'crm': doctor.crm,
        'crm_state': doctor.crmState,
        'phone': doctor.phone,
        'email': doctor.email,
        'clinic': doctor.clinic,
        'street': doctor.street,
        'number': doctor.number,
        'complement': doctor.complement,
        'neighborhood': doctor.neighborhood,
        'city': doctor.city,
        'state': doctor.state,
        'postal_code': doctor.postalCode,
        'health_plans': doctor.healthPlans,
        'notes': doctor.notes,
        'updated_at': nowIso,
      },
      createdAtColumn: 'created_at',
    );
  }

  Future<void> deleteDoctor(String id) async {
    final db = await _dbService.database;
    await db.delete('doctors', where: 'id = ?', whereArgs: [id]);
  }
}
