import 'package:sqflite/sqflite.dart';

/// Upsert que substitui `ConflictAlgorithm.replace` nas tabelas PAI.
///
/// `INSERT OR REPLACE` com PK colidente DELETA a linha antes de
/// reinseri-la — e, com `PRAGMA foreign_keys = ON` + `ON DELETE CASCADE`
/// (dose_events e treatment_prescriptions → treatments; consultations →
/// doctors), o delete apaga em cascata TODO o histórico ligado ao
/// cadastro: doses tomadas, receitas e consultas desapareciam a cada
/// edição/arquivamento. Aqui o id existente vira UPDATE — preservando o
/// `created_at` original, que o replace também destruiria — e o id novo
/// vira INSERT. A cascata nunca é tocada.
///
/// Filhos diretos sem filhos próprios (dose_events) também usam este
/// caminho para não perder o `created_at` no delete+insert do replace.
///
/// Para listas, rode dentro de `db.transaction((txn) => …)` — este
/// helper aceita [DatabaseExecutor] (banco ou transação).
Future<void> upsertPreservingChildren(
  DatabaseExecutor db,
  String table, {
  required String idColumn,
  required String id,
  required Map<String, Object?> values,

  /// Coluna de criação: injetada aqui — `now` quando novo, o valor
  /// original quando update. NÃO venha preenchida em [values].
  required String createdAtColumn,
}) async {
  assert(
    !values.containsKey(createdAtColumn),
    'created_at é gerido pelo upsertPreservingChildren',
  );
  assert(
    values[idColumn] != null && values[idColumn] == id,
    'values deve conter a coluna de id com o mesmo valor de `id`',
  );
  final existing = await db.query(
    table,
    columns: [createdAtColumn],
    where: '$idColumn = ?',
    whereArgs: [id],
    limit: 1,
  );
  if (existing.isEmpty) {
    await db.insert(table, {
      ...values,
      createdAtColumn: DateTime.now().toUtc().toIso8601String(),
    });
    return;
  }
  await db.update(
    table,
    {...values, createdAtColumn: existing.single[createdAtColumn] as String},
    where: '$idColumn = ?',
    whereArgs: [id],
  );
}
