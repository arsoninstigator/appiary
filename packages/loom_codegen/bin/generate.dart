// loom generate <project.json> <out-dir>
//
// validates the schema, then writes the dart files. exits non-zero with
// every schema problem listed when validation fails - the editor will use
// the same list to underline fields.
import 'dart:convert';
import 'dart:io';

import 'package:loom_codegen/loom_codegen.dart';
import 'package:loom_schema/loom_schema.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: loom generate <project.json> <out-dir>');
    exit(64);
  }
  final source = File(args[0]);
  if (!source.existsSync()) {
    stderr.writeln('no such file: ${args[0]}');
    exit(66);
  }
  final json = jsonDecode(source.readAsStringSync());
  if (json is! Map<String, Object?>) {
    stderr.writeln('project must be a json object');
    exit(65);
  }
  final result = parseProject(json);
  if (result.project == null) {
    stderr.writeln('${result.issues.length} problem(s):');
    for (final i in result.issues) {
      stderr.writeln('  $i');
    }
    exit(65);
  }
  final generated = generate(result.project!);
  final out = Directory(args[1]);
  for (final entry in generated.files.entries) {
    final file = File('${out.path}/${entry.key}');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(entry.value);
    stdout.writeln('wrote ${entry.key}');
  }
}
