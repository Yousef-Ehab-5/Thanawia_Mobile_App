/// How a set of grades is summarized (S07 §4.3): "Secondary 3", "Secondary 2
/// & 3", "Secondary 1–3". The words come from localization; this decides the
/// shape.
sealed class GradeSpan {
  const GradeSpan();

  /// Summarizes grade [levels] (1 = Secondary 1, …). Duplicates are ignored.
  factory GradeSpan.of(Iterable<int> levels) {
    final sorted = levels.toSet().toList()..sort();
    if (sorted.isEmpty) return const NoGrades();
    if (sorted.length == 1) return OneGrade(sorted.single);
    if (sorted.length == 2) return TwoGrades(sorted.first, sorted.last);
    final consecutive = sorted.last - sorted.first == sorted.length - 1;
    if (consecutive) return GradeRange(sorted.first, sorted.last);
    return ManyGrades(sorted);
  }
}

/// No grade is known: only the subject is shown.
final class NoGrades extends GradeSpan {
  const NoGrades();
}

final class OneGrade extends GradeSpan {
  const OneGrade(this.level);

  final int level;
}

final class TwoGrades extends GradeSpan {
  const TwoGrades(this.first, this.second);

  final int first;
  final int second;
}

/// Three or more consecutive grades.
final class GradeRange extends GradeSpan {
  const GradeRange(this.first, this.last);

  final int first;
  final int last;
}

/// Three or more grades with gaps.
final class ManyGrades extends GradeSpan {
  const ManyGrades(this.levels);

  final List<int> levels;
}
