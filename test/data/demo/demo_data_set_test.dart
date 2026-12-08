import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/clock.dart';
import 'package:thanawia/data/demo/approved_demo_data.dart';
import 'package:thanawia/data/demo/demo_data_set.dart';
import 'package:thanawia/data/demo/demo_guard.dart';
import 'package:thanawia/data/demo/demo_listings_repository.dart';
import 'package:thanawia/data/models/education_center.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/data/models/teacher.dart';

void main() {
  final data = approvedDemoData();

  group('approved demo data', () {
    test('contains exactly the records from the approved specs', () {
      expect(data.teachers.map((t) => t.name), [
        'Omar Nabil',
        'Mariam Adel',
        'Ahmed Hossam',
      ]);
      expect(data.centers.map((c) => c.name), ['Horizon Learning Center']);
      expect(data.branches.map((b) => b.name), [
        'Shoubra branch',
        'Ain Shams branch',
      ]);
      expect(data.offerings, hasLength(7));
      expect(data.subjects.map((s) => s.name), [
        'Physics',
        'Chemistry',
        'Math',
        'English',
        'Arabic',
        'Biology',
      ]);
    });

    test('Arabic and Biology are listed without any invented offerings', () {
      final used = {for (final o in data.offerings) o.subjectId};
      expect(used, isNot(contains(DemoIds.arabic)));
      expect(used, isNot(contains(DemoIds.biology)));
      expect(
        data.teachers.map((t) => t.mainSubjectId),
        isNot(anyOf(contains(DemoIds.arabic), contains(DemoIds.biology))),
      );
    });

    test('every subject has an icon key', () {
      final keys = data.subjects.map((s) => s.iconKey).toList();
      expect(keys, [
        'atom',
        'flask',
        'calculator',
        'book',
        'quill',
        'microscope',
      ]);
    });
  });

  group(
    'relationships (center → branches; teacher ↔ branch via offerings)',
    () {
      Set<Object> locationsOf(TeacherId id) => {
        for (final o in data.offerings)
          if (o.teacherId == id)
            switch (o.location) {
              BranchLocation(:final branchId) => branchId,
              PrivateGroupLocation(:final name) => name,
              OnlineLocation() => 'online',
            },
      };

      test('every branch belongs to the center', () {
        expect(
          data.branches.map((b) => b.centerId),
          everyElement(DemoIds.horizon),
        );
      });

      test('a teacher can teach at several branches and online', () {
        expect(locationsOf(DemoIds.ahmed), {
          DemoIds.horizonShoubra,
          DemoIds.horizonAinShams,
          'online',
        });
        expect(locationsOf(DemoIds.omar), {DemoIds.horizonShoubra, 'online'});
        expect(locationsOf(DemoIds.mariam), {DemoIds.horizonShoubra});
      });

      test('a branch hosts several teachers', () {
        final atShoubra = {
          for (final o in data.offerings)
            if (o.location == const BranchLocation(DemoIds.horizonShoubra))
              o.teacherId,
        };
        expect(atShoubra, {DemoIds.omar, DemoIds.mariam, DemoIds.ahmed});
      });

      test('each offering has its own location, mode, schedule, price and '
          'verification', () {
        for (final offering in data.offerings) {
          expect(offering.slots, isNotEmpty, reason: '${offering.id}');
          expect(offering.price, isNotNull, reason: '${offering.id}');
          expect(offering.verification, isNotNull, reason: '${offering.id}');
          expect(
            offering.mode,
            offering.location is OnlineLocation
                ? TeachingMode.online
                : TeachingMode.inPerson,
          );
        }
      });
    },
  );

  group('demo safety (DS-1…DS-9, FR-13)', () {
    test('every teacher, center and branch is marked as demo', () {
      expect(data.teachers.map((t) => t.isDemo), everyElement(isTrue));
      expect(data.centers.map((c) => c.isDemo), everyElement(isTrue));
      expect(data.branches.map((b) => b.isDemo), everyElement(isTrue));
    });

    test('no contact metadata, links or photos', () {
      final channels = [
        for (final t in data.teachers) ...t.contactChannels,
        for (final c in data.centers) ...c.contactChannels,
        for (final b in data.branches) ...b.contactChannels,
      ];
      expect(channels, isEmpty, reason: 'nothing implies a verified contact');
      expect(
        data.offerings.map((o) => o.centerHandlesInquiries),
        everyElement(isFalse),
      );
      expect(data.teachers.map((t) => t.photoUrl), everyElement(isNull));
      expect(data.centers.map((c) => c.coverUrl), everyElement(isNull));
    });

    test('the data set rejects contact authorizations', () {
      final authorizing = Offering(
        id: const OfferingId('demo-offering-test'),
        teacherId: DemoIds.omar,
        location: const BranchLocation(DemoIds.horizonShoubra),
        subjectId: DemoIds.physics,
        gradeIds: const [DemoIds.secondary3],
        centerHandlesInquiries: true,
      );
      expect(
        () => data.copyWith(offerings: [...data.offerings, authorizing]),
        throwsArgumentError,
      );
    });

    test('addresses are visibly fictional', () {
      expect(
        data.branches.map((b) => b.address),
        everyElement(startsWith('Demo address · ')),
      );
    });

    test('the data set rejects non-demo records', () {
      expect(
        () => data.copyWith(
          centers: [
            EducationCenter(
              id: const CenterId('real'),
              name: 'Real Center',
              isDemo: false,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('demo images must be bundled assets, never links', () {
      Teacher withPhoto(String path) => Teacher(
        id: DemoIds.omar,
        name: 'Omar Nabil',
        mainSubjectId: DemoIds.physics,
        isDemo: true,
        photoUrl: path,
      );
      final others = data.teachers.where((t) => t.id != DemoIds.omar);
      expect(
        () => data.copyWith(
          teachers: [withPhoto('https://example.com/a.jpg'), ...others],
        ),
        throwsArgumentError,
      );
      expect(
        data
            .copyWith(teachers: [withPhoto('assets/demo/omar.webp'), ...others])
            .teachers,
        hasLength(3),
      );
    });

    test('release builds refuse demo data (DS-9)', () {
      expect(
        () => ensureDemoDataAllowed(releaseBuild: true),
        throwsA(isA<DemoDataNotAllowedError>()),
      );
      expect(
        () => DemoListingsRepository(
          clock: const SystemClock(),
          releaseBuild: true,
        ),
        throwsA(isA<DemoDataNotAllowedError>()),
      );
      expect(isReleaseBuild, isFalse, reason: 'tests run in debug mode');
      expect(() => ensureDemoDataAllowed(releaseBuild: false), returnsNormally);
    });
  });

  group('integrity checks', () {
    test('reject duplicate IDs', () {
      expect(
        () => data.copyWith(teachers: [...data.teachers, data.teachers.first]),
        throwsArgumentError,
      );
    });

    test('reject references to missing records', () {
      expect(
        () => data.copyWith(
          branches: data.branches.where((b) => b.id != DemoIds.horizonAinShams),
        ),
        throwsArgumentError,
        reason: "Ahmed's Ain Shams offering points to the removed branch",
      );
      expect(
        () => data.copyWith(
          subjects: data.subjects.where((s) => s.id != DemoIds.english),
        ),
        throwsArgumentError,
      );
    });

    test('accept the approved data unchanged', () {
      expect(
        () => DemoDataSet(
          subjects: data.subjects,
          grades: data.grades,
          areas: data.areas,
          centers: data.centers,
          branches: data.branches,
          teachers: data.teachers,
          offerings: data.offerings,
        ),
        returnsNormally,
      );
    });
  });
}
