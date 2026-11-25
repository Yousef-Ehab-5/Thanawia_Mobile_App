// Writes supabase/seed/dev_demo_catalog.sql from the app's fictional demo data,
// so the database and the app's demo mode hold the same records (and the same
// IDs, which the prototype's registration and booking simulation relies on).
//
//   dart run tool/generate_dev_seed.dart
//
// The output is committed; a test fails if it is out of date.

import 'dart:io';

import 'package:thanawia/data/demo/prototype_demo_data.dart';

import 'catalog/catalog_encoder.dart';

void main() {
  final sql = devSeedSql(prototypeDemoData().toSnapshot());
  final file = File('supabase/seed/dev_demo_catalog.sql');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(sql);
  stdout.writeln('Wrote ${file.path} (${sql.split('\n').length} lines)');
}
