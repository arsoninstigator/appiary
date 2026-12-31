/// the backend lane: data models become serverpod yaml models, crud
/// endpoints, and typed client repositories. everything here is plain text
/// in the same style as the screen generator, so the output is readable and
/// reviewable before it is generated into a real serverpod project.
library;

import 'package:loom_schema/loom_schema.dart';

String _snake(String id) => id
    .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
    .replaceAll(RegExp('[^a-zA-Z0-9]+'), '_')
    .toLowerCase()
    .replaceAll(RegExp('^_+'), '');

String _fieldType(FieldType t) => switch (t) {
      FieldType.string => 'String',
      FieldType.integer => 'int',
      FieldType.number => 'double',
      FieldType.boolean => 'bool',
      FieldType.dateTime => 'DateTime',
      // serverpod has no generic json column; json fields are stored as text.
      FieldType.json => 'String',
    };

/// one serverpod yaml model. the `class`/`table`/`fields` shape is what
/// `serverpod generate` reads.
String _modelYaml(DataModel m) {
  final b = StringBuffer('class: ${m.name}\n');
  b.writeln('table: ${m.table ?? _snake(m.name)}');
  b.writeln('fields:');
  for (final f in m.fields) {
    b.writeln('  ${f.name}: ${_fieldType(f.type)}');
  }
  return b.toString();
}

String _endpoint(DataModel m) {
  final cls = '${m.name}Endpoint';
  final t = m.name;
  return '''
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// crud for $t. the generated client exposes this as `client.${_snake(m.name)}`.
class $cls extends Endpoint {
  Future<List<$t>> list(Session session) => $t.db.find(session);

  Future<$t?> get(Session session, int id) => $t.db.findById(session, id);

  Future<$t> create(Session session, $t row) => $t.db.insertRow(session, row);

  Future<$t> update(Session session, $t row) => $t.db.updateRow(session, row);

  Future<bool> delete(Session session, int id) async {
    final row = await $t.db.findById(session, id);
    if (row == null) return false;
    await $t.db.deleteRow(session, row);
    return true;
  }
}
''';
}

String _repo(DataModel m, String clientPackage) {
  final t = m.name;
  final snake = _snake(m.name);
  return '''
import 'package:$clientPackage/$clientPackage.dart';

/// typed access to $t rows through the serverpod generated client.
class ${t}Repo {
  final Client client;

  const ${t}Repo(this.client);

  Future<List<$t>> list() => client.$snake.list();

  Future<$t?> get(int id) => client.$snake.get(id);

  Future<$t> create($t row) => client.$snake.create(row);

  Future<$t> update($t row) => client.$snake.update(row);

  Future<bool> delete(int id) => client.$snake.delete(id);
}
''';
}

/// every backend file for the project. [clientPackage] is the serverpod
/// client package name, conventionally `<project>_client`.
Map<String, String> generateBackend(Project project, {String? clientPackage}) {
  final files = <String, String>{};
  if (project.models.isEmpty) return files;
  final pkg = clientPackage ?? '${_snake(project.name)}_client';
  for (final m in project.models) {
    final snake = _snake(m.name);
    // serverpod 4.2+ requires the .spy.yaml extension for model files.
    files['server/lib/src/models/$snake.spy.yaml'] = _modelYaml(m);
    files['server/lib/src/endpoints/${snake}_endpoint.dart'] = _endpoint(m);
    files['lib/loom/data/${snake}_repo.dart'] = _repo(m, pkg);
  }
  return files;
}
