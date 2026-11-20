import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/profile/device_profile_repository.dart';
import 'package:thanawia/data/profile/profile_repository.dart';
import 'package:thanawia/data/profile/study_record_codec.dart';

import '../../helpers/study_fixtures.dart';

// The device-stored study record (S03 §9, S3-18): the four situations a read can
// find, the rule that reading never writes, validation before every write, and
// persistence across an app restart (a second repository over the same storage).

const _valid =
    '{"v":1,"gradeId":"secondary-3","systemStatus":"decided",'
    '"systemId":"thanaweya-amma","trackId":"ta-science","areaId":"shoubra"}';

DeviceProfileRepository _repository(FakeStudyStorage storage) =>
    DeviceProfileRepository(storage: storage);

String _record(Map<String, Object?> fields) => jsonEncode({'v': 1, ...fields});

void main() {
  group('1. no record: a genuine first run', () {
    test('empty details, no warning, and nothing written', () async {
      final storage = FakeStudyStorage();
      final load = await _repository(storage).load();
      expect(load.preferences, const StudentPreferences());
      expect(load.firstRun, isTrue);
      expect(load.recovery, StudyRecovery.none);
      expect(storage.writes, isEmpty);
    });
  });

  group('4. a valid record', () {
    test('loads exactly what it says, with no notice', () async {
      final storage = FakeStudyStorage(_valid);
      final load = await _repository(storage).load();
      expect(load.preferences, studentFixture());
      expect(load.recovery, StudyRecovery.none);
      expect(load.firstRun, isFalse);
    });

    test('a Secondary 1 record with undecided, no system ID and no track '
        'remains valid', () async {
      final storage = FakeStudyStorage(
        _record({
          'gradeId': 'secondary-1',
          'systemStatus': 'undecided',
          'areaId': 'ain-shams',
        }),
      );
      final load = await _repository(storage).load();
      expect(
        load.preferences,
        const StudentPreferences(
          gradeId: secondary1,
          systemChoice: UndecidedSystem(),
          areaId: ainShamsArea,
        ),
      );
      expect(load.recovery, StudyRecovery.none);
    });

    test('Secondary 1 with a decided system and no track is valid', () async {
      final storage = FakeStudyStorage(
        _record({
          'gradeId': 'secondary-1',
          'systemStatus': 'decided',
          'systemId': 'egyptian-baccalaureate',
          'areaId': 'shoubra',
        }),
      );
      expect((await _repository(storage).load()).recovery, StudyRecovery.none);
    });

    test(
      'unknown extra keys in a version 1 record are ignored, not read',
      () async {
        final storage = FakeStudyStorage(
          '${_valid.substring(0, _valid.length - 1)},"future":"x"}',
        );
        final load = await _repository(storage).load();
        expect(load.preferences, studentFixture());
        expect(load.recovery, StudyRecovery.none);
      },
    );
  });

  group('2. a recognizable version 1 record with invalid fields', () {
    Future<StudyLoad> loadOf(Map<String, Object?> fields) =>
        _repository(FakeStudyStorage(_record(fields))).load();

    test('an unknown area is dropped; the other selections are kept, with a '
        'notice', () async {
      final load = await loadOf({
        'gradeId': 'secondary-3',
        'systemStatus': 'decided',
        'systemId': 'thanaweya-amma',
        'trackId': 'ta-science',
        'areaId': 'mars',
      });
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.areaId, isNull);
      expect(load.preferences.gradeId, secondary3);
      expect(load.preferences.trackId, taScience);
      expect(load.firstRun, isFalse);
    });

    test('an unknown grade is dropped, and the track that depended on it is '
        'dropped too', () async {
      final load = await loadOf({
        'gradeId': 'secondary-9',
        'systemStatus': 'decided',
        'systemId': 'thanaweya-amma',
        'trackId': 'ta-science',
        'areaId': 'shoubra',
      });
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.gradeId, isNull);
      expect(load.preferences.trackId, isNull);
      expect(load.preferences.systemChoice, const DecidedSystem(thanaweyaAmma));
      expect(load.preferences.areaId, shoubraArea);
    });

    test('an unknown system is dropped, and its track with it', () async {
      final load = await loadOf({
        'gradeId': 'secondary-3',
        'systemStatus': 'decided',
        'systemId': 'other-system',
        'trackId': 'ta-science',
        'areaId': 'shoubra',
      });
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.systemChoice, isNull);
      expect(load.preferences.trackId, isNull);
      expect(load.preferences.gradeId, secondary3);
    });

    test('a track not valid for the pair is dropped, never replaced', () async {
      final load = await loadOf({
        'gradeId': 'secondary-3',
        'systemStatus': 'decided',
        'systemId': 'thanaweya-amma',
        'trackId': 'ta-scientific',
        'areaId': 'shoubra',
      });
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.trackId, isNull);
      expect(load.preferences.systemChoice, const DecidedSystem(thanaweyaAmma));
    });

    test(
      'undecided with Secondary 2 is dropped (valid in Secondary 1 only)',
      () async {
        final load = await loadOf({
          'gradeId': 'secondary-2',
          'systemStatus': 'undecided',
          'areaId': 'shoubra',
        });
        expect(load.recovery, StudyRecovery.partlyInvalid);
        expect(load.preferences.systemChoice, isNull);
        expect(load.preferences.gradeId, secondary2);
        expect(load.preferences.trackId, isNull);
      },
    );

    test(
      'a track with undecided is dropped; the undecided status stays',
      () async {
        final load = await loadOf({
          'gradeId': 'secondary-1',
          'systemStatus': 'undecided',
          'trackId': 'ta-science',
          'areaId': 'shoubra',
        });
        expect(load.recovery, StudyRecovery.partlyInvalid);
        expect(load.preferences.trackId, isNull);
        expect(load.preferences.systemChoice, const UndecidedSystem());
      },
    );

    test(
      'undecided WITH a system ID is contradictory: no system is guessed',
      () async {
        final load = await loadOf({
          'gradeId': 'secondary-1',
          'systemStatus': 'undecided',
          'systemId': 'thanaweya-amma',
          'areaId': 'shoubra',
        });
        expect(load.recovery, StudyRecovery.partlyInvalid);
        expect(load.preferences.systemChoice, isNull);
      },
    );

    test(
      'decided WITHOUT a system ID, or an unknown status: nothing guessed',
      () async {
        for (final fields in [
          {'systemStatus': 'decided'},
          {'systemStatus': 'maybe'},
          {'systemId': 'thanaweya-amma'},
        ]) {
          final load = await loadOf({
            'gradeId': 'secondary-3',
            'areaId': 'shoubra',
            ...fields,
          });
          expect(load.recovery, StudyRecovery.partlyInvalid, reason: '$fields');
          expect(load.preferences.systemChoice, isNull, reason: '$fields');
        }
      },
    );

    test('missing required fields leave those selections empty', () async {
      final load = await loadOf({'areaId': 'shoubra'});
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences, const StudentPreferences(areaId: shoubraArea));
    });

    test('a required track missing is not filled in', () async {
      final load = await loadOf({
        'gradeId': 'secondary-2',
        'systemStatus': 'decided',
        'systemId': 'egyptian-baccalaureate',
        'areaId': 'shoubra',
      });
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.trackId, isNull);
    });

    test('reading never changes the stored record', () async {
      final stored = _record({'gradeId': 'secondary-9', 'areaId': 'mars'});
      final storage = FakeStudyStorage(stored);
      await _repository(storage).load();
      await _repository(storage).load();
      expect(storage.stored, stored);
      expect(storage.writes, isEmpty);
    });
  });

  group('3. corrupt, unreadable, wrong-type or unsupported-version record', () {
    final badRecords = <String, String>{
      'not JSON': 'this is not json',
      'an empty string': '',
      'truncated JSON': '{"v":1,"gradeId":"secondary-3"',
      'a JSON array': '[1,2,3]',
      'a JSON string': '"secondary-3"',
      'null': 'null',
      'an empty object': '{}',
      'no version': '{"gradeId":"secondary-3","areaId":"shoubra"}',
      'a version that is a string': '{"v":"1","areaId":"shoubra"}',
      'a version that is a double': '{"v":1.5,"areaId":"shoubra"}',
      'an unsupported version 2': '{"v":2,"areaId":"shoubra"}',
      'version 0': '{"v":0,"areaId":"shoubra"}',
      'a grade of the wrong type': '{"v":1,"gradeId":3,"areaId":"shoubra"}',
      'an area that is null': '{"v":1,"gradeId":"secondary-3","areaId":null}',
      'a status that is a list': '{"v":1,"systemStatus":["decided"]}',
      'a track that is a number': '{"v":1,"trackId":7}',
    };

    for (final entry in badRecords.entries) {
      test('${entry.key}: nothing is interpreted, notice raised, value '
          'preserved', () async {
        final storage = FakeStudyStorage(entry.value);
        final load = await _repository(storage).load();
        expect(load.recovery, StudyRecovery.unreadable);
        expect(load.preferences, const StudentPreferences());
        expect(load.firstRun, isFalse);
        expect(storage.stored, entry.value, reason: 'not deleted or repaired');
        expect(storage.writes, isEmpty);
      });
    }

    test(
      'a version 2 record is not read even when its fields look valid',
      () async {
        final storage = FakeStudyStorage(_valid.replaceFirst('"v":1', '"v":2'));
        final load = await _repository(storage).load();
        expect(load.preferences, const StudentPreferences());
        expect(load.recovery, StudyRecovery.unreadable);
      },
    );

    test('a storage read failure is unreadable too: nothing guessed, nothing '
        'written', () async {
      final storage = FakeStudyStorage(_valid)..failReads = true;
      final load = await _repository(storage).load();
      expect(load.recovery, StudyRecovery.unreadable);
      expect(load.preferences, const StudentPreferences());
      expect(storage.stored, _valid);
      expect(storage.writes, isEmpty);
    });

    test('the unreadable value stays until a complete, valid save replaces '
        'it', () async {
      final storage = FakeStudyStorage('garbage');
      final repository = _repository(storage);
      await repository.load();
      expect(storage.stored, 'garbage');
      // An invalid save does not replace it either.
      expect(
        await repository.save(const StudentPreferences()),
        isA<Err<StudentPreferences>>(),
      );
      expect(storage.stored, 'garbage');
      // A complete, valid save does.
      expect(
        await repository.save(studentFixture()),
        isA<Ok<StudentPreferences>>(),
      );
      expect(storage.stored, isNot('garbage'));
      expect((await _repository(storage).load()).preferences, studentFixture());
    });
  });

  group('saving validates before writing', () {
    test('a draft is never stored (incomplete details are refused)', () async {
      final storage = FakeStudyStorage();
      final repository = _repository(storage);
      for (final draft in const [
        StudentPreferences(),
        StudentPreferences(gradeId: secondary3),
        StudentPreferences(
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          areaId: shoubraArea,
        ), // the track is missing
        StudentPreferences(
          gradeId: secondary3,
          systemChoice: DecidedSystem(thanaweyaAmma),
          trackId: taScience,
        ), // the area is missing
      ]) {
        expect(
          await repository.save(draft),
          isA<Err<StudentPreferences>>(),
          reason: '$draft',
        );
      }
      expect(storage.writes, isEmpty);
      expect(storage.stored, isNull);
    });

    test('values the catalog does not know are refused', () async {
      final storage = FakeStudyStorage();
      final repository = _repository(storage);
      expect(
        await repository.save(studentFixture(area: const AreaId('mars'))),
        isA<Err<StudentPreferences>>(),
      );
      expect(
        await repository.save(
          const StudentPreferences(
            gradeId: secondary3,
            systemChoice: UndecidedSystem(),
            areaId: shoubraArea,
          ),
        ),
        isA<Err<StudentPreferences>>(),
        reason: 'undecided is not valid in Secondary 3',
      );
      expect(storage.writes, isEmpty);
    });

    test('a complete profile is written as ONE versioned record under one '
        'write', () async {
      final storage = FakeStudyStorage();
      final result = await _repository(storage).save(studentFixture());
      expect(result, Ok(studentFixture()));
      expect(storage.writes, hasLength(1));
      final json = jsonDecode(storage.writes.single) as Map<String, dynamic>;
      expect(json, {
        'v': 1,
        'gradeId': 'secondary-3',
        'systemStatus': 'decided',
        'systemId': 'thanaweya-amma',
        'trackId': 'ta-science',
        'areaId': 'shoubra',
      });
    });

    test('an undecided Secondary 1 profile is stored as a status, with no '
        'system ID and no track', () async {
      final storage = FakeStudyStorage();
      const details = StudentPreferences(
        gradeId: secondary1,
        systemChoice: UndecidedSystem(),
        areaId: shoubraElKheimaArea,
      );
      expect(await _repository(storage).save(details), const Ok(details));
      final json = jsonDecode(storage.writes.single) as Map<String, dynamic>;
      expect(json['systemStatus'], 'undecided');
      expect(json.containsKey('systemId'), isFalse);
      expect(json.containsKey('trackId'), isFalse);
    });

    test(
      'a Secondary 1 profile with a decided system stores no track',
      () async {
        final storage = FakeStudyStorage();
        final details = studentFixture(grade: secondary1);
        expect(details.trackId, isNull);
        await _repository(storage).save(details);
        final json = jsonDecode(storage.writes.single) as Map<String, dynamic>;
        expect(json.containsKey('trackId'), isFalse);
      },
    );

    test(
      'a failed write is an error, and the earlier value is untouched',
      () async {
        final storage = FakeStudyStorage(_valid)..failWrites = true;
        final result = await _repository(
          storage,
        ).save(studentFixture(area: ainShamsArea));
        expect(result, isA<Err<StudentPreferences>>());
        expect(storage.stored, _valid);
      },
    );

    test(
      'every storable profile encodes to something that reads back exactly',
      () {
        final catalog = bundledStudyCatalog;
        var count = 0;
        for (final grade in catalog.grades) {
          for (final area in catalog.areas) {
            final options = <SystemChoice>[
              for (final s in catalog.systems) DecidedSystem(s.id),
              if (catalog.allowsUndecided(grade.id)) const UndecidedSystem(),
            ];
            for (final choice in options) {
              final tracks = choice is DecidedSystem
                  ? catalog.tracksFor(choice.id, grade.id)
                  : const <AcademicTrack>[];
              for (final track in tracks.isEmpty ? [null] : tracks) {
                final details = StudentPreferences(
                  gradeId: grade.id,
                  systemChoice: choice,
                  trackId: track?.id,
                  areaId: area.id,
                );
                final read = readStudyRecord(encodeStudyRecord(details));
                expect(read, isA<RecognizedStudyRecord>());
                expect((read as RecognizedStudyRecord).details, details);
                expect(read.malformed, isFalse);
                count++;
              }
            }
          }
        }
        expect(count, greaterThan(40));
      },
    );
  });

  group('persistence across an app restart', () {
    test('what was saved is there after a restart (a second repository over '
        'the same storage)', () async {
      final storage = FakeStudyStorage();
      await _repository(storage).save(studentFixture(area: ainShamsArea));

      final afterRestart = await _repository(storage).load();
      expect(afterRestart.preferences, studentFixture(area: ainShamsArea));
      expect(afterRestart.recovery, StudyRecovery.none);
      expect(afterRestart.firstRun, isFalse);
    });

    test('it is validated again after the restart: a value that went bad in '
        'between is not trusted', () async {
      final storage = FakeStudyStorage();
      await _repository(storage).save(studentFixture());
      storage.stored = storage.stored!.replaceFirst('shoubra', 'mars');
      final load = await _repository(storage).load();
      expect(load.recovery, StudyRecovery.partlyInvalid);
      expect(load.preferences.areaId, isNull);
    });

    test('a write that "succeeded" but is gone or damaged after the restart '
        'is handled like any other read', () async {
      final storage = FakeStudyStorage();
      await _repository(storage).save(studentFixture());
      storage.stored = null; // never reached the disk
      expect((await _repository(storage).load()).firstRun, isTrue);
      storage.stored = '{"v":1,'; // half written
      expect(
        (await _repository(storage).load()).recovery,
        StudyRecovery.unreadable,
      );
    });

    test('through the providers: save, restart the app, load', () async {
      final storage = FakeStudyStorage();

      ProviderContainer start() {
        final container = ProviderContainer(
          overrides: [
            profileRepositoryProvider.overrideWithValue(
              DeviceProfileRepository(storage: storage),
            ),
          ],
        );
        addTearDown(container.dispose);
        return container;
      }

      final first = start();
      expect(
        await first.read(studentPreferencesProvider.future),
        const StudentPreferences(),
      );
      expect(first.read(studentPreferencesProvider.notifier).firstRun, isTrue);
      expect(
        await first
            .read(studentPreferencesProvider.notifier)
            .saveAll(studentFixture()),
        isNull,
      );
      first.dispose();

      final second = start();
      expect(
        await second.read(studentPreferencesProvider.future),
        studentFixture(),
      );
      expect(
        second.read(studentPreferencesProvider.notifier).firstRun,
        isFalse,
      );
      expect(
        second.read(studentPreferencesProvider.notifier).recovery,
        StudyRecovery.none,
      );
      // The Home area picker changes the area only, and that survives too.
      await second
          .read(studentPreferencesProvider.notifier)
          .changeArea(ainShamsArea);
      second.dispose();

      final third = start();
      final restored = await third.read(studentPreferencesProvider.future);
      expect(restored.areaId, ainShamsArea);
      expect(restored.trackId, taScience);
    });
  });

  group('privacy', () {
    test('no stored detail is ever logged or printed by the profile code', () {
      for (final directory in ['lib/data/profile', 'lib/data/catalog']) {
        for (final entity in Directory(directory).listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final code = entity
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .join(' ');
          for (final forbidden in [
            RegExp(r'\bprint\('),
            RegExp(r'\bdebugPrint\b'),
            RegExp(r'\blog\('),
            RegExp(r'\bdeveloper\.'),
          ]) {
            expect(forbidden.hasMatch(code), isFalse, reason: entity.path);
          }
        }
      }
    });

    test('the only key the storage knows is the one record key', () {
      expect(
        File('lib/data/profile/study_storage.dart').readAsStringSync(),
        contains("const studyRecordKey = 'study_preferences';"),
      );
    });
  });
}
