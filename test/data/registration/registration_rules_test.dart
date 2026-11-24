import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/money.dart';
import 'package:thanawia/core/schedule_time.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/education_system.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/data/registration/registration_rules.dart';

import '../../helpers/booking_fixtures.dart';

// Registration rules (R3, plan §4.1): the form, duplicates and the submission
// limit with its staff-assisted retry, versions and corrections, decisions on
// the version reviewed, the fee kept apart from the status.

void main() {
  final catalog = bundledStudyCatalog;
  final now = fixtureNow;

  RegistrationAccepted accepted(RegistrationOutcome o) =>
      o as RegistrationAccepted;
  RegistrationRefusal refusal(RegistrationOutcome o) =>
      (o as RegistrationRefused).reason;

  group('Egyptian mobile numbers', () {
    test('formats are normalized to 01XXXXXXXXX', () {
      for (final raw in [
        '01012345678',
        '010 1234 5678',
        '010-1234-5678',
        '+201012345678',
        '+20 10 1234 5678',
        '00201012345678',
      ]) {
        expect(normalizeEgyptianMobile(raw), '01012345678', reason: raw);
      }
      expect(normalizeEgyptianMobile('01512345678'), '01512345678');
    });

    test('anything else is not a mobile number', () {
      for (final raw in [
        '',
        '123',
        '01312345678',
        '0101234567',
        '010123456789',
        'abc',
        '+2210123456',
      ]) {
        expect(normalizeEgyptianMobile(raw), isNull, reason: raw);
      }
    });
  });

  group('the form', () {
    List<FormField> fields(RegistrationForm form) => [
      for (final i in validateRegistrationForm(form, catalog)) i.field,
    ];

    test('a complete form has no issues', () {
      expect(validateRegistrationForm(formFixture(), catalog), isEmpty);
      expect(
        validateRegistrationForm(
          formFixture(
            studentPhone: '01112345678',
            school: 'A school',
            note: 'Hello',
          ),
          catalog,
        ),
        isEmpty,
      );
    });

    test('the name and the guardian are required', () {
      expect(fields(formFixture(name: ' ')), [FormField.studentName]);
      expect(fields(formFixture(guardianName: '')), [FormField.guardianName]);
      expect(fields(formFixture(guardianPhone: '')), [FormField.guardianPhone]);
    });

    test(
      'a guardian phone must be an Egyptian mobile; the student phone only if given',
      () {
        expect(fields(formFixture(guardianPhone: '12345')), [
          FormField.guardianPhone,
        ]);
        expect(fields(formFixture(studentPhone: '12345')), [
          FormField.studentPhone,
        ]);
        expect(fields(formFixture(studentPhone: '')), isEmpty);
      },
    );

    test(
      'study details follow the onboarding rules: a track is required where it applies',
      () {
        expect(fields(formFixture(track: null)), [FormField.study]);
        // Secondary 3 with an Egyptian Baccalaureate track while the system is Thanaweya Amma.
        expect(fields(formFixture(track: ebBusiness)), [FormField.study]);
      },
    );

    test('"Not decided yet" is valid only in Secondary 1, with no track', () {
      expect(
        fields(
          formFixture(
            grade: secondary1,
            system: const UndecidedSystem(),
            track: null,
          ),
        ),
        isEmpty,
      );
      expect(
        fields(
          formFixture(
            grade: secondary2,
            system: const UndecidedSystem(),
            track: null,
          ),
        ),
        [FormField.study],
      );
    });

    test('an unknown area is invalid', () {
      expect(
        fields(formFixture(area: const AreaId('nowhere'))),
        contains(FormField.area),
      );
    });

    test('lengths are bounded', () {
      expect(fields(formFixture(note: 'x' * 301)), [FormField.note]);
      expect(fields(formFixture(school: 'x' * 81)), [FormField.school]);
      expect(fields(formFixture(name: 'x' * 81)), [FormField.studentName]);
    });

    test('cleanedForm trims, normalizes phones and drops blank optionals', () {
      final cleaned = cleanedForm(
        formFixture(
          name: '  Demo Student ',
          guardianPhone: '+20 100 000 0000',
          studentPhone: ' ',
          school: '  ',
          note: ' Hi ',
        ),
      );
      expect(cleaned.studentName, 'Demo Student');
      expect(cleaned.guardianPhone, '01000000000');
      expect(cleaned.studentPhone, isNull);
      expect(cleaned.school, isNull);
      expect(cleaned.note, 'Hi');
    });

    test('the form carries no national ID, photo or address field', () {
      // RB-9: the minimum data. The value lists exactly the approved fields.
      expect(formFixture().props, hasLength(10));
    });
  });

  group('submitting', () {
    SubmissionAllowance allowance({
      int used = 0,
      int limit = 3,
      int granted = 0,
    }) => SubmissionAllowance(used: used, limit: limit, granted: granted);

    RegistrationRefusal? check({
      RegistrationPolicy? policy,
      CalendarDate? today,
      Registration? active,
      SubmissionAllowance? allow,
    }) => checkSubmission(
      policy: policy ?? policyFixture(),
      today: today ?? fixtureToday,
      active: active,
      allowance: allow ?? allowance(),
    );

    test('allowed inside the window for an enabled center', () {
      expect(check(), isNull);
    });

    test('a center that is not enabled takes no registrations (RB-16)', () {
      expect(
        check(policy: policyFixture(enabled: false)),
        RegistrationRefusal.centerNotEnabled,
      );
    });

    test('the window: before it opens and after it closes', () {
      expect(
        check(today: CalendarDate(2026, 8, 31)),
        RegistrationRefusal.windowClosed,
      );
      expect(
        check(today: CalendarDate(2027, 1, 1)),
        RegistrationRefusal.windowClosed,
      );
      expect(check(today: CalendarDate(2026, 12, 31)), isNull);
    });

    test('a pending or confirmed registration blocks a second one', () {
      for (final status in [
        RegistrationStatus.pending,
        RegistrationStatus.confirmed,
      ]) {
        expect(
          check(active: registrationFixture(status: status)),
          RegistrationRefusal.alreadyActive,
        );
      }
    });

    test(
      'the limit is configurable and a staff grant adds submissions (never a permanent block)',
      () {
        expect(
          check(allow: allowance(used: 3)),
          RegistrationRefusal.submissionLimitReached,
        );
        expect(check(allow: allowance(used: 3, granted: 1)), isNull);
        expect(
          check(allow: allowance(used: 4, granted: 1)),
          RegistrationRefusal.submissionLimitReached,
        );
        expect(
          check(allow: allowance(used: 1, limit: 1)),
          RegistrationRefusal.submissionLimitReached,
        );
        expect(check(allow: allowance(used: 1, limit: 2)), isNull);
      },
    );

    test(
      'the allowance counts every submission of this student, center and year',
      () {
        final regs = [
          registrationFixture(id: '1', status: RegistrationStatus.rejected),
          registrationFixture(id: '2', status: RegistrationStatus.canceled),
          registrationFixture(
            id: '3',
            student: const StudentId('someone-else'),
          ),
        ];
        final a = submissionAllowance(
          registrations: regs,
          studentId: fixtureStudent,
          centerId: fixtureCenterId,
          yearId: fixtureYear.id,
          limit: 3,
          granted: 0,
        );
        expect(a.used, 2);
        expect(a.remaining, 1);
        expect(a.exhausted, isFalse);
      },
    );

    test('the active registration is found among several', () {
      final regs = [
        registrationFixture(id: '1', status: RegistrationStatus.rejected),
        registrationFixture(id: '2'),
      ];
      expect(
        activeRegistration(
          regs,
          studentId: fixtureStudent,
          centerId: fixtureCenterId,
          yearId: fixtureYear.id,
        )?.id.value,
        '2',
      );
      expect(
        activeRegistration(
          [regs.first],
          studentId: fixtureStudent,
          centerId: fixtureCenterId,
          yearId: fixtureYear.id,
        ),
        isNull,
      );
    });

    test(
      'a new registration is pending, version 1, with its fee information',
      () {
        final reg = newRegistration(
          id: const RegistrationId('r'),
          studentId: fixtureStudent,
          submission: submissionFixture(
            form: formFixture(name: ' Demo Student '),
          ),
          policy: policyFixture(fee: Money.pounds(150)),
          now: now,
        );
        expect(reg.status, RegistrationStatus.pending);
        expect(reg.versionNumber, 1);
        expect(reg.form.studentName, 'Demo Student');
        expect(reg.feeStatus, FeeStatus.due);
        expect(reg.feeAmount, Money.pounds(150));
        expect(reg.correctionRequested, isFalse);
        expect(
          newRegistration(
            id: const RegistrationId('r'),
            studentId: fixtureStudent,
            submission: submissionFixture(),
            policy: policyFixture(),
            now: now,
          ).feeStatus,
          FeeStatus.notApplicable,
        );
      },
    );
  });

  group('viewing and correcting a pending application (R3 §6)', () {
    test('every save is a new version and the status stays pending', () {
      final v1 = registrationFixture();
      final v2 = accepted(
        editPending(v1, formFixture(school: 'New school'), catalog, now),
      ).registration;
      expect(v2.versionNumber, 2);
      expect(v2.status, RegistrationStatus.pending);
      expect(v2.form.school, 'New school');
      expect(
        v2.versions.first.form.school,
        isNull,
        reason: 'the history keeps v1',
      );
      final v3 = accepted(
        editPending(v2, formFixture(note: 'Again'), catalog, now),
      ).registration;
      expect(v3.versionNumber, 3);
      expect(v3.versions, hasLength(3));
    });

    test('an invalid edit saves nothing', () {
      final out = editPending(
        registrationFixture(),
        formFixture(guardianPhone: 'x'),
        catalog,
        now,
      );
      expect(refusal(out), RegistrationRefusal.invalidForm);
      expect(
        (out as RegistrationRefused).issues.single.field,
        FormField.guardianPhone,
      );
    });

    test('only a pending application can be edited this way', () {
      for (final status in [
        RegistrationStatus.confirmed,
        RegistrationStatus.rejected,
        RegistrationStatus.canceled,
      ]) {
        expect(
          refusal(
            editPending(
              registrationFixture(status: status),
              formFixture(),
              catalog,
              now,
            ),
          ),
          RegistrationRefusal.notPending,
        );
      }
    });

    test(
      'staff can return it for correction; the student resubmits for review',
      () {
        final returned = accepted(
          returnForCorrection(
            registrationFixture(),
            version: 1,
            message: ' Fix the phone ',
          ),
        ).registration;
        expect(returned.status, RegistrationStatus.pending);
        expect(returned.correctionRequested, isTrue);
        expect(returned.correctionMessage, 'Fix the phone');

        final resubmitted = accepted(
          resubmitForReview(
            returned,
            formFixture(guardianPhone: '01112345678'),
            catalog,
            now,
          ),
        ).registration;
        expect(resubmitted.versionNumber, 2);
        expect(resubmitted.correctionRequested, isFalse);
        expect(resubmitted.status, RegistrationStatus.pending);
      },
    );

    test('a correction needs a message and the version staff reviewed', () {
      expect(
        refusal(
          returnForCorrection(registrationFixture(), version: 1, message: ' '),
        ),
        RegistrationRefusal.reasonRequired,
      );
      final v2 = accepted(
        editPending(
          registrationFixture(),
          formFixture(note: 'x'),
          catalog,
          now,
        ),
      ).registration;
      expect(
        refusal(returnForCorrection(v2, version: 1, message: 'Fix it')),
        RegistrationRefusal.versionConflict,
      );
    });
  });

  group('staff decisions name the version (stale data is never decided)', () {
    test('confirm records the version decided', () {
      final reg = accepted(
        confirmRegistration(registrationFixture(), version: 1, now: now),
      ).registration;
      expect(reg.status, RegistrationStatus.confirmed);
      expect(reg.decidedVersion, 1);
      expect(reg.decidedAt, now);
    });

    test('a student edit between review and decision refuses the decision', () {
      final v2 = accepted(
        editPending(
          registrationFixture(),
          formFixture(note: 'x'),
          catalog,
          now,
        ),
      ).registration;
      expect(
        refusal(confirmRegistration(v2, version: 1, now: now)),
        RegistrationRefusal.versionConflict,
      );
      expect(
        refusal(rejectRegistration(v2, version: 1, reason: 'No', now: now)),
        RegistrationRefusal.versionConflict,
      );
      expect(
        accepted(
          confirmRegistration(v2, version: 2, now: now),
        ).registration.decidedVersion,
        2,
      );
    });

    test(
      'confirmation is blocked while a correction is pending, not rejection',
      () {
        final flagged = registrationFixture(correction: 'Fix it');
        expect(
          refusal(confirmRegistration(flagged, version: 1, now: now)),
          RegistrationRefusal.correctionPending,
        );
        expect(
          accepted(
            rejectRegistration(
              flagged,
              version: 1,
              reason: 'Incomplete',
              now: now,
            ),
          ).registration.status,
          RegistrationStatus.rejected,
        );
      },
    );

    test('rejection needs a reason the student sees', () {
      expect(
        refusal(
          rejectRegistration(
            registrationFixture(),
            version: 1,
            reason: '  ',
            now: now,
          ),
        ),
        RegistrationRefusal.reasonRequired,
      );
      final reg = accepted(
        rejectRegistration(
          registrationFixture(),
          version: 1,
          reason: ' Not at this center ',
          now: now,
        ),
      ).registration;
      expect(reg.decisionReason, 'Not at this center');
      expect(reg.endedBy, EndedBy.center);
    });

    test('only a pending registration can be decided', () {
      expect(
        refusal(
          confirmRegistration(
            registrationFixture(status: RegistrationStatus.confirmed),
            version: 1,
            now: now,
          ),
        ),
        RegistrationRefusal.notPending,
      );
      expect(
        refusal(
          rejectRegistration(
            registrationFixture(status: RegistrationStatus.canceled),
            version: 1,
            reason: 'x',
            now: now,
          ),
        ),
        RegistrationRefusal.notPending,
      );
    });

    test('the fee never changes the status or blocks a decision (RB-5)', () {
      final withFee = registrationFixture(fee: Money.pounds(150));
      expect(withFee.feeStatus, FeeStatus.due);
      expect(
        accepted(
          confirmRegistration(withFee, version: 1, now: now),
        ).registration.feeStatus,
        FeeStatus.due,
      );
      final received = markFeeReceived(withFee, CalendarDate(2026, 11, 25));
      expect(received.feeStatus, FeeStatus.received);
      expect(received.feeReceivedOn, CalendarDate(2026, 11, 25));
      expect(
        received.status,
        RegistrationStatus.pending,
        reason: 'payment is not confirmation',
      );
    });
  });

  group('canceling and the active record', () {
    test('the student can cancel a pending or confirmed registration', () {
      for (final status in [
        RegistrationStatus.pending,
        RegistrationStatus.confirmed,
      ]) {
        final reg = accepted(
          cancelRegistration(
            registrationFixture(status: status),
            by: EndedBy.student,
            now: now,
          ),
        ).registration;
        expect(reg.status, RegistrationStatus.canceled);
        expect(reg.endedBy, EndedBy.student);
        expect(reg.isActive, isFalse);
      }
    });

    test(
      'a center must give a reason; rejected or canceled cannot be canceled again',
      () {
        expect(
          refusal(
            cancelRegistration(
              registrationFixture(),
              by: EndedBy.center,
              now: now,
            ),
          ),
          RegistrationRefusal.reasonRequired,
        );
        expect(
          refusal(
            cancelRegistration(
              registrationFixture(status: RegistrationStatus.rejected),
              by: EndedBy.student,
              now: now,
            ),
          ),
          RegistrationRefusal.notPending,
        );
      },
    );

    test(
      'a rejected or canceled registration is not active, so a new one is allowed',
      () {
        expect(
          registrationFixture(status: RegistrationStatus.rejected).isActive,
          isFalse,
        );
        expect(
          registrationFixture(status: RegistrationStatus.canceled).isActive,
          isFalse,
        );
        expect(registrationFixture().isActive, isTrue);
      },
    );
  });

  group('after confirmation (R3 §6.5)', () {
    final confirmed = registrationFixture(status: RegistrationStatus.confirmed);

    test(
      'contact details can be edited directly: a new version, only those fields',
      () {
        final reg = accepted(
          updateContactDetails(
            confirmed,
            now: now,
            guardianPhone: '01112345678',
            school: 'Other school',
          ),
        ).registration;
        expect(reg.versionNumber, 2);
        expect(reg.status, RegistrationStatus.confirmed);
        expect(reg.form.guardianPhone, '01112345678');
        expect(reg.form.school, 'Other school');
        expect(reg.form.studentName, confirmed.form.studentName);
        expect(reg.form.gradeId, confirmed.form.gradeId);
      },
    );

    test(
      'an invalid phone is refused; a non-confirmed registration is refused',
      () {
        expect(
          refusal(
            updateContactDetails(confirmed, now: now, guardianPhone: '12'),
          ),
          RegistrationRefusal.invalidForm,
        );
        expect(
          refusal(
            updateContactDetails(registrationFixture(), now: now, school: 'x'),
          ),
          RegistrationRefusal.notConfirmed,
        );
      },
    );

    test('staff apply a requested correction of the name or study details', () {
      final reg = accepted(
        applyRequestedCorrection(
          confirmed,
          formFixture(
            name: 'Corrected Name',
            grade: secondary2,
            track: taScientific,
          ),
          catalog,
          now,
        ),
      ).registration;
      expect(reg.versionNumber, 2);
      expect(reg.form.studentName, 'Corrected Name');
      expect(reg.form.gradeId, secondary2);
      expect(reg.status, RegistrationStatus.confirmed);
      expect(
        refusal(
          applyRequestedCorrection(
            registrationFixture(),
            formFixture(),
            catalog,
            now,
          ),
        ),
        RegistrationRefusal.notConfirmed,
      );
    });
  });

  group('academic year', () {
    test('a registration expires when its year has ended (derived)', () {
      final reg = registrationFixture(status: RegistrationStatus.confirmed);
      expect(isExpired(reg, fixtureYear, CalendarDate(2027, 6, 30)), isFalse);
      expect(isExpired(reg, fixtureYear, CalendarDate(2027, 7, 1)), isTrue);
    });

    test('the year and the policy validate their inputs', () {
      expect(
        () => AcademicYear(
          id: const AcademicYearId('x'),
          label: 'x',
          startsOn: CalendarDate(2027, 1, 2),
          endsOn: CalendarDate(2027, 1, 1),
        ),
        throwsArgumentError,
      );
      expect(() => policyFixture(holdHours: 11), throwsArgumentError);
      expect(() => policyFixture(holdHours: 73), throwsArgumentError);
      expect(() => policyFixture(cancelNoticeHours: 23), throwsArgumentError);
      expect(() => policyFixture(submissionLimit: 0), throwsArgumentError);
      expect(policyFixture(holdHours: 12).holdHours, 12);
      expect(policyFixture(holdHours: 72).holdHours, 72);
    });

    test(
      'the window is open only for an enabled center, between its dates',
      () {
        final policy = policyFixture();
        expect(policy.isOpenOn(CalendarDate(2026, 9, 1)), isTrue);
        expect(policy.isOpenOn(CalendarDate(2026, 12, 31)), isTrue);
        expect(policy.isOpenOn(CalendarDate(2027, 1, 1)), isFalse);
        expect(
          policyFixture(enabled: false).isOpenOn(CalendarDate(2026, 10, 1)),
          isFalse,
        );
      },
    );
  });
}
