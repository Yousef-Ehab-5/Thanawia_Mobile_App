// Checks a folder of catalog CSV files before a real import:
//
//   dart run tool/catalog_csv/validate.dart <folder>
//
// The folder holds any of centers.csv, branches.csv, teachers.csv,
// affiliations.csv, classes.csv and schedules.csv (templates in
// docs/data-collection/templates/). Prints every problem and exits with 1 when
// there is an error (warnings alone exit with 0). Reads files only; writes
// nothing and connects to nothing.

import 'dart:io';

import 'catalog_csv.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/catalog_csv/validate.dart <folder>');
    exit(2);
  }
  final dir = Directory(args.single);
  final files = <String, List<Map<String, String>>>{};
  for (final name in templateColumns.keys) {
    final f = File('${dir.path}/$name.csv');
    if (f.existsSync()) files[name] = parseCsv(f.readAsStringSync());
  }
  if (files.isEmpty) {
    stderr.writeln('no template file found in ${dir.path}');
    exit(2);
  }
  final problems = validateCatalogImport(files, today: DateTime.now());
  for (final p in problems) {
    stdout.writeln(p);
  }
  final errors = problems.where((p) => !p.warning).length;
  stdout.writeln(
    '${files.length} files, '
    '${files.values.fold<int>(0, (n, r) => n + r.length)} rows: '
    '$errors errors, ${problems.length - errors} warnings',
  );
  exit(errors == 0 ? 0 : 1);
}
