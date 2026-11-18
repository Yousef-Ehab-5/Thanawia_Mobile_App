import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/grade_span.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/number_format.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/core/route_paths.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/core/section_state.dart';

void main() {
  group('number formatting', () {
    test('groups thousands with commas', () {
      expect(groupThousands(0), '0');
      expect(groupThousands(999), '999');
      expect(groupThousands(1000), '1,000');
      expect(groupThousands(1250), '1,250');
      expect(groupThousands(1234567), '1,234,567');
    });

    test('prices have no decimals unless there are piasters', () {
      expect(formatPoundsAmount(Money.pounds(200)), '200');
      expect(formatPoundsAmount(Money.pounds(1250)), '1,250');
      expect(formatPoundsAmount(Money.piasters(20050)), '200.50');
      expect(formatPoundsAmount(Money.piasters(20005)), '200.05');
    });
  });

  group('GradeSpan', () {
    test('no grades', () => expect(GradeSpan.of(const []), isA<NoGrades>()));

    test('one grade', () {
      expect(
        GradeSpan.of([3, 3]),
        isA<OneGrade>().having((g) => g.level, 'level', 3),
      );
    });

    test('two grades, consecutive or not', () {
      expect(
        GradeSpan.of([3, 2]),
        isA<TwoGrades>()
            .having((g) => g.first, 'first', 2)
            .having((g) => g.second, 'second', 3),
      );
      expect(
        GradeSpan.of([1, 3]),
        isA<TwoGrades>()
            .having((g) => g.first, 'first', 1)
            .having((g) => g.second, 'second', 3),
      );
    });

    test('three consecutive grades are a range', () {
      expect(
        GradeSpan.of([3, 1, 2]),
        isA<GradeRange>()
            .having((g) => g.first, 'first', 1)
            .having((g) => g.last, 'last', 3),
      );
    });

    test('grades with gaps are listed', () {
      expect(
        GradeSpan.of([1, 3, 4]),
        isA<ManyGrades>().having((g) => g.levels, 'levels', [1, 3, 4]),
      );
    });
  });

  group('SectionState', () {
    test('a non-empty list is data, an empty list is empty', () {
      expect(
        SectionState.fromResult<List<int>>(const Ok([1, 2])),
        isA<SectionData<List<int>>>().having((s) => s.value, 'value', [1, 2]),
      );
      expect(
        SectionState.fromResult<List<int>>(const Ok([])),
        isA<SectionEmpty<List<int>>>(),
      );
    });

    test('a failure is an error, and offline is told apart', () {
      final error = SectionState.fromResult<List<int>>(
        const Err(OfflineFailure()),
      );
      expect(error, isA<SectionError<List<int>>>());
      expect((error as SectionError<List<int>>).isOffline, isTrue);
      expect(
        (SectionState.fromResult<List<int>>(const Err(NotFoundFailure()))
                as SectionError<List<int>>)
            .isOffline,
        isFalse,
      );
    });

    test('non-collection values use the given emptiness test', () {
      expect(
        SectionState.fromResult<String>(
          const Ok(''),
          isEmpty: (value) => value.isEmpty,
        ),
        isA<SectionEmpty<String>>(),
      );
      expect(
        SectionState.fromResult<String>(const Ok('x')),
        isA<SectionData<String>>(),
      );
    });
  });

  group('RoutePaths', () {
    test('teacher and center paths, with and without a selection', () {
      expect(RoutePaths.teacher('t1'), '/teachers/t1');
      expect(
        RoutePaths.teacher('t1', location: 'b1'),
        '/teachers/t1?location=b1',
      );
      expect(
        RoutePaths.teacher('t1', location: RoutePaths.onlineLocation),
        '/teachers/t1?location=online',
      );
      expect(RoutePaths.center('c1'), '/centers/c1');
      expect(RoutePaths.center('c1', branch: 'b2'), '/centers/c1?branch=b2');
    });

    test('IDs are encoded so they cannot change the path', () {
      expect(RoutePaths.teacher('a/b?c'), '/teachers/a%2Fb%3Fc');
      expect(
        RoutePaths.center('c', branch: 'x&y=z'),
        '/centers/c?branch=x%26y%3Dz',
      );
    });
  });

  group('ClockTime on a 12-hour clock', () {
    test('hour and period', () {
      expect(ClockTime(0).hour12, 12);
      expect(ClockTime(0).isPm, isFalse);
      expect(ClockTime(9).hour12, 9);
      expect(ClockTime(12).hour12, 12);
      expect(ClockTime(12).isPm, isTrue);
      expect(ClockTime(18, 30).hour12, 6);
      expect(ClockTime(23, 59).isPm, isTrue);
    });
  });
}
