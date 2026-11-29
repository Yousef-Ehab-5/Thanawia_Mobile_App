import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/data/catalog/study_catalog.dart';
import 'package:thanawia/data/models/ids.dart';
import 'package:thanawia/data/models/offering.dart';
import 'package:thanawia/display/teacher_profile_data.dart';
import 'package:thanawia/l10n/generated/app_localizations_en.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final describer = ClassDescriber(catalog: bundledStudyCatalog);

  test('a classification in words, with the catalog names', () {
    expect(
      describer.describe(
        OfferingClassification(
          systemId: thanaweyaAmma,
          trackScope: TrackScope.listed,
          trackIds: const [taScience, taMathematics],
          academicYearId: '2026-2027',
        ),
        l10n,
      ),
      'Thanaweya Amma · Mathematics, Science · 2026–2027',
    );
    expect(
      describer.describe(
        OfferingClassification(
          systemId: egyptianBaccalaureate,
          trackScope: TrackScope.all,
          academicYearId: '2026-2027',
        ),
        l10n,
      ),
      'Egyptian Baccalaureate · All tracks · 2026–2027',
    );
    expect(
      describer.describe(
        OfferingClassification(
          systemId: const EducationSystemId('unknown-system'),
          trackScope: TrackScope.none,
          academicYearId: '2027-2028',
        ),
        l10n,
      ),
      'unknown-system · 2027–2028',
    );
  });
}
