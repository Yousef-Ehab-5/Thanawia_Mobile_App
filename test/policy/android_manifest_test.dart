import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Policy test over the Android manifest (authentication completion phase, S1):
// a release build needs the INTERNET permission to reach Supabase, and Android
// Auto Backup must not copy the app's data (the sign-in session).

String _manifest() =>
    File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

void main() {
  test('the main manifest declares the INTERNET permission', () {
    expect(
      _manifest(),
      contains('<uses-permission android:name="android.permission.INTERNET"/>'),
    );
  });

  test('Android Auto Backup is disabled for the app', () {
    final manifest = _manifest();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('the Android 12 rules exclude every backup domain', () {
    final rules = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
    ]) {
      // Once for cloud backup and once for device-to-device transfer.
      expect(
        RegExp('<exclude domain="$domain" />').allMatches(rules).length,
        2,
        reason: 'domain $domain must be excluded from both',
      );
    }
    expect(rules, isNot(contains('<include')));
  });

  test('the sign-in email link opens the app (development scheme)', () {
    final manifest = _manifest();
    expect(manifest, contains('android:scheme="thanawia"'));
    expect(manifest, contains('android:host="auth-callback"'));
    expect(manifest, contains('android.intent.category.BROWSABLE'));
    // supabase_flutter reads the link; Flutter's own routing must not.
    expect(manifest, contains('android:name="flutter_deeplinking_enabled"'));
    expect(manifest, contains('android:value="false"'));
  });

  test('the iOS app registers the same scheme', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<string>thanawia</string>'));
    expect(plist, contains('CFBundleURLSchemes'));
    expect(plist, contains('FlutterDeepLinkingEnabled'));
  });

  test('the app does not request permissions it does not need', () {
    final permissions = RegExp(
      r'<uses-permission android:name="([^"]+)"',
    ).allMatches(_manifest()).map((m) => m.group(1)).toList();
    expect(permissions, ['android.permission.INTERNET']);
  });
}
