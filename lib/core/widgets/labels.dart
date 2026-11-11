import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../models/grade.dart';
import '../models/schedule_entry.dart';
import '../models/subject.dart';
import '../models/teaching_mode.dart';

/// Localised labels for domain enums and subjects.
extension LabelsX on AppLocalizations {
  String subjectLabel(Subject? subject, {String? fallbackId}) {
    switch (subject?.name) {
      case 'Physics':
        return subjectPhysics;
      case 'Chemistry':
        return subjectChemistry;
      case 'Mathematics':
        return subjectMathematics;
      case 'Biology':
        return subjectBiology;
      case 'Arabic':
        return subjectArabic;
      case 'English':
        return subjectEnglish;
      default:
        return subject?.name ?? fallbackId ?? '';
    }
  }

  String gradeLabel(Grade grade) => switch (grade) {
    Grade.secondary1 => gradeSecondary1,
    Grade.secondary2 => gradeSecondary2,
    Grade.thanaweyaAmma => gradeThanaweyaAmma,
  };

  String trackLabel(Track track) => switch (track) {
    Track.science => trackScience,
    Track.math => trackMath,
    Track.literary => trackLiterary,
  };

  String teachingModesLabel(Set<TeachingMode> modes) {
    if (modes.length == TeachingMode.values.length) {
      return modeHybrid;
    }
    if (modes.contains(TeachingMode.online)) {
      return modeOnline;
    }
    return modeOffline;
  }

  String dayLabel(DayOfWeek day) => switch (day) {
    DayOfWeek.saturday => daySaturday,
    DayOfWeek.sunday => daySunday,
    DayOfWeek.monday => dayMonday,
    DayOfWeek.tuesday => dayTuesday,
    DayOfWeek.wednesday => dayWednesday,
    DayOfWeek.thursday => dayThursday,
    DayOfWeek.friday => dayFriday,
  };

  String lastUpdatedLabel(DateTime date) =>
      lastUpdated(DateFormat.yMMMd(localeName).format(date));
}
