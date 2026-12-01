import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';
import 'package:thanawia_dashboard_kit/load_failure.dart';

void main() {
  test('only offline reads are retried, three times at most', () {
    const offline = LoadFailure(OfflineFailure());
    const refused = LoadFailure(UnexpectedFailure('PGRST201'));
    expect(dashboardRetry(0, offline), const Duration(seconds: 1));
    expect(dashboardRetry(2, offline), const Duration(seconds: 4));
    expect(dashboardRetry(3, offline), isNull);
    expect(dashboardRetry(0, refused), isNull);
    expect(dashboardRetry(0, StateError('x')), isNull);
  });
}
