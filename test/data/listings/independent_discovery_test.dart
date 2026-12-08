import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/catalog_rows.dart';
import 'package:thanawia/data/listings/listing_query.dart';
import 'package:thanawia/data/listings/listing_read_models.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/price.dart';
import 'package:thanawia/data/models/teacher_link.dart';

import '../../helpers/independent_fixtures.dart';

Future<List<String>> _matching({
  String? area,
  Set<TeachingMode> modes = const {},
  String query = '',
}) async {
  final result = await independentListings(independentRows()).searchTeachers(
    TeacherSearch(
      filters: ListingFilters(
        areaId: area == null ? null : AreaId(area),
        query: query,
      ),
      modes: modes,
    ),
  );
  return [
    for (final t in (result as Ok<ListingPage<TeacherSummary>>).value.items)
      for (final o in t.matchingOfferings) o.id.value,
  ]..sort();
}

void main() {
  group('discovery of independent classes', () {
    test('a private group is found by its area; online everywhere', () async {
      expect(await _matching(area: 'north'), ['at-center', 'private', 'web']);
      // In person only: the hybrid group meets in the south.
      expect(await _matching(area: 'north', modes: {TeachingMode.inPerson}), [
        'at-center',
      ]);
      expect(await _matching(area: 'south', modes: {TeachingMode.inPerson}), [
        'private',
      ]);
    });

    test('a hybrid class counts as online too', () async {
      expect(await _matching(modes: {TeachingMode.online}), ['private', 'web']);
    });

    test('titles, group names and Arabic text are searched', () async {
      expect(await _matching(query: 'Evening group'), ['private']);
      expect(await _matching(query: 'مراجعة'), ['private']);
      expect(await _matching(query: 'Online physics'), ['web']);
    });
  });

  group('reading rows', () {
    test('private group, per-course price and teacher extras', () {
      final snapshot = snapshotFromRows(independentRows());
      final private = snapshot.offerings.singleWhere(
        (o) => o.id.value == 'private',
      );
      expect(
        private.location,
        const PrivateGroupLocation('Evening group', AreaId('south')),
      );
      expect(private.price!.unit, PriceUnit.perCourse);
      expect(private.modes, {TeachingMode.inPerson, TeachingMode.online});
      final teacher = snapshot.teachers.single;
      expect(teacher.verified, isTrue);
      expect(teacher.links.map((l) => l.kind), [
        TeacherLinkKind.lms,
        TeacherLinkKind.website,
      ]);
    });

    test('a database without the new tables reads as before', () {
      final snapshot = snapshotFromRows(independentRows(extras: false));
      expect(
        snapshot.offerings.where((o) => o.location == const OnlineLocation()),
        hasLength(2),
      );
      expect(snapshot.teachers.single.links, isEmpty);
      expect(snapshot.teachers.single.experience, isNull);
    });

    test('only a checked, real teacher is verified', () {
      for (final rows in [
        independentRows(verification: 'pending'),
        independentRows(demo: true),
      ]) {
        expect(snapshotFromRows(rows).teachers.single.verified, isFalse);
      }
    });

    test('unapproved, unknown and unsafe links are left out', () {
      final snapshot = snapshotFromRows(
        independentRows(
          links: [
            linkRow('1', 'website', 'http://sample.edu'),
            linkRow('2', 'other', 'javascript:alert(1)'),
            linkRow('3', 'facebook', 'https://facebook.evil.com/x'),
            linkRow('4', 'youtube', 'https://youtube.com/c', null, 'pending'),
            linkRow('5', 'carrier-pigeon', 'https://sample.edu'),
          ],
        ),
      );
      expect(snapshot.teachers.single.links, isEmpty);
    });
  });

  group('safe links', () {
    for (final bad in [
      'http://sample.edu',
      'file:///etc/passwd',
      'intent://scan',
      'https://user:pw@sample.edu',
      'https://192.168.0.1/',
      'https://localhost/',
      'https://router.local/',
      'https://sample.edu:8080/',
      'https://sample.edu/a b',
    ]) {
      test('refuses $bad', () {
        expect(TeacherLink.tryParse(TeacherLinkKind.website, bad), isNull);
      });
    }

    test('accepts an https address on the platform\'s own domain', () {
      final link = TeacherLink.tryParse(
        TeacherLinkKind.whatsapp,
        'https://wa.me/201000000000',
      );
      expect(link!.host, 'wa.me');
    });
  });
}
