part of 'book_dao.dart';

mixin _AudioPositionStore on _DatabaseAccess {
  Future<int?> getAudioPosition(String partId, int recordingVersion) async {
    final rows = await _db.query(
      DbTables.audioProgress,
      columns: ['position_ms'],
      where: 'part_id = ? AND recording_version = ?',
      whereArgs: [partId, recordingVersion],
      limit: 1,
    );
    return rows.isEmpty ? null : (rows.first['position_ms'] as num).toInt();
  }

  Future<Map<String, int>> getAudioPositions(List<String> partIds) async {
    final result = <String, int>{};
    final ids = partIds.toSet().toList();
    for (var start = 0; start < ids.length; start += 400) {
      final end = start + 400 < ids.length ? start + 400 : ids.length;
      final batch = ids.sublist(start, end);
      final rows = await _db.query(
        DbTables.audioProgress,
        columns: ['part_id', 'recording_version', 'position_ms'],
        where: 'part_id IN (${List.filled(batch.length, '?').join(',')})',
        whereArgs: batch,
      );
      for (final row in rows) {
        result['${row['part_id']}:${row['recording_version']}'] =
            (row['position_ms'] as num).toInt();
      }
    }
    return result;
  }

  /// Returns the most recently saved position for the requested recording
  /// versions, including a zero position when a part was just opened.
  Future<({String partId, int recordingVersion, int positionMs})?>
  getLatestAudioPosition(
    List<({String partId, int recordingVersion})> parts,
  ) async {
    final wanted = {
      for (final part in parts) (part.partId, part.recordingVersion),
    };
    final ids = parts.map((part) => part.partId).toSet().toList();
    DateTime? latestAt;
    ({String partId, int recordingVersion, int positionMs})? latest;
    for (var start = 0; start < ids.length; start += 400) {
      final batch = ids.sublist(
        start,
        start + 400 < ids.length ? start + 400 : ids.length,
      );
      final rows = await _db.query(
        DbTables.audioProgress,
        columns: ['part_id', 'recording_version', 'position_ms', 'updated_at'],
        where: 'part_id IN (${List.filled(batch.length, '?').join(',')})',
        whereArgs: batch,
      );
      for (final row in rows) {
        final id = row['part_id'] as String;
        final version = (row['recording_version'] as num).toInt();
        final updated = DateTime.tryParse(row['updated_at'] as String? ?? '');
        if (!wanted.contains((id, version)) ||
            updated == null ||
            (latestAt != null && !updated.isAfter(latestAt))) {
          continue;
        }
        latestAt = updated;
        latest = (
          partId: id,
          recordingVersion: version,
          positionMs: (row['position_ms'] as num).toInt(),
        );
      }
    }
    return latest;
  }

  Future<void> saveAudioPosition(
    String partId,
    int recordingVersion,
    int positionMs,
  ) async {
    await _db.insert(DbTables.audioProgress, {
      'part_id': partId,
      'recording_version': recordingVersion,
      'position_ms': positionMs < 0 ? 0 : positionMs,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
