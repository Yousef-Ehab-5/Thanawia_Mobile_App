import 'package:flutter_test/flutter_test.dart';
import 'package:thanawia/core/result.dart';

/// The value of an [Ok] result; fails the test on [Err].
T unwrap<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('Expected Ok, got $failure'),
};

/// The failure of an [Err] result; fails the test on [Ok].
Failure failureOf<T>(Result<T> result) => switch (result) {
  Ok(:final value) => fail('Expected Err, got Ok($value)'),
  Err(:final failure) => failure,
};
