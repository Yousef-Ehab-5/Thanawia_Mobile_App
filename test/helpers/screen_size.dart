import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sets the test screen to a phone of [widthDp] × [heightDp] logical pixels with
/// [textScale] system text size, and restores the defaults after the test.
void setPhoneScreen(
  WidgetTester tester, {
  required double widthDp,
  double heightDp = 800,
  double textScale = 1,
}) {
  const pixelRatio = 3.0;
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = Size(widthDp * pixelRatio, heightDp * pixelRatio);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
