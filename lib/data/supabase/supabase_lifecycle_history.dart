import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/history/lifecycle_history.dart';
import 'package:thanawia/data/supabase/supabase_student_records.dart';

/// The student's own history through `my_lifecycle_history` (Phase 7B). The
/// function checks the record belongs to the signed-in student; anything else
/// answers "not_found".
final class SupabaseLifecycleHistoryRepository
    implements LifecycleHistoryRepository {
  SupabaseLifecycleHistoryRepository(this.records);

  final StudentRecords records;

  @override
  Future<Result<LifecycleHistory>> history(HistoryEntity entity, String id) =>
      StudentRecords.guard(() async {
        records.requireStudent();
        final answer = await records.call('my_lifecycle_history', {
          'p_entity': entity.name,
          'p_id': id,
        });
        if (answer['outcome'] != 'history') throw const RecordNotFound();
        return lifecycleHistoryFromJson(answer);
      });
}
