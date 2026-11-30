import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/teacher.dart';

// Arabic and English search (pre-launch refinement, Part 11): names are found
// in either language, the way people type Arabic (with or without hamza,
// short vowels or tatweel; ta marbuta and alef maqsura either way).

bool _found(String? name, String query) =>
    name != null &&
    normalizeSearchText(name).contains(normalizeSearchText(query));

void main() {
  test('English is matched ignoring case and spaces', () {
    expect(normalizeSearchText('  Omar   NABIL '), 'omar nabil');
  });

  test('Arabic spelling variants match each other', () {
    const name = 'أحمد سمير';
    expect(_found(name, 'احمد'), isTrue);
    expect(_found(name, 'إحمد سمير'), isTrue);
    expect(_found('مُحَمَّد', 'محمد'), isTrue); // short vowels
    expect(_found('مـحـمد', 'محمد'), isTrue); // tatweel
    expect(_found('مدرسة النور', 'مدرسه'), isTrue); // ta marbuta
    expect(_found('مصطفى', 'مصطفي'), isTrue); // alef maqsura
    expect(_found(name, 'محمود'), isFalse);
  });

  test('models keep the optional Arabic name', () {
    final teacher = Teacher(
      id: const TeacherId('t'),
      name: 'Ahmed Samir',
      nameAr: 'أحمد سمير',
      mainSubjectId: const SubjectId('physics'),
      isDemo: true,
    );
    final center = EducationCenter(
      id: const CenterId('c'),
      name: 'Horizon',
      nameAr: 'مركز الأفق',
      isDemo: true,
    );
    expect(teacher.nameAr, 'أحمد سمير');
    expect(center.nameAr, 'مركز الأفق');
    expect(
      teacher,
      isNot(
        Teacher(
          id: const TeacherId('t'),
          name: 'Ahmed Samir',
          mainSubjectId: const SubjectId('physics'),
          isDemo: true,
        ),
      ),
    );
  });
}
