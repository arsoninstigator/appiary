import 'package:loom_codegen/loom_codegen.dart';
import 'package:loom_schema/loom_schema.dart';
import 'package:test/test.dart';

Map<String, Object?> counter() => {
      'name': 'counter',
      'initialScreen': 'home',
      'screens': [
        {
          'id': 'home',
          'title': 'counter',
          'state': [
            {'name': 'count', 'type': 'integer', 'initial': 0},
            {'name': 'dark', 'type': 'boolean', 'initial': false},
          ],
          'root': {
            'type': 'column',
            'id': 'c1',
            'gap': 12,
            'children': [
              {'type': 'text', 'id': 't1', 'text': {'bind': 'count'}, 'size': 40},
              {
                'type': 'button',
                'id': 'b1',
                'label': 'add',
                'onTap': [
                  {'type': 'increment', 'state': 'count', 'by': 1},
                ],
              },
              {
                'type': 'button',
                'id': 'b2',
                'label': 'theme',
                'onTap': [
                  {'type': 'toggle', 'state': 'dark'},
                ],
              },
              {
                'type': 'button',
                'id': 'b3',
                'label': 'settings',
                'onTap': [
                  {'type': 'navigate', 'flow': 'toSettings'},
                ],
              },
            ],
          },
        },
        {
          'id': 'settings',
          'root': {'type': 'text', 'id': 't2', 'text': 'settings'},
        },
      ],
      'flows': [
        {
          'id': 'toSettings',
          'from': 'home',
          'to': 'settings',
          'transition': {'kind': 'slideLeft', 'durationMs': 250},
        },
      ],
    };

GeneratedProject gen([Map<String, Object?>? j]) {
  final r = parseProject(j ?? counter());
  if (r.project == null) throw StateError('schema errors: ${r.issues}');
  return generate(r.project!);
}


Map<String, Object?> withBackend() {
  final j = counter();
  j['models'] = [
    {
      'name': 'Todo',
      'fields': [
        {'name': 'title', 'type': 'string'},
        {'name': 'done', 'type': 'boolean'},
        {'name': 'dueAt', 'type': 'dateTime'},
      ],
    },
    {
      'name': 'Note',
      'table': 'notes',
      'fields': [
        {'name': 'body', 'type': 'string'},
        {'name': 'weight', 'type': 'number'},
        {'name': 'meta', 'type': 'json'},
      ],
    },
  ];
  return j;
}

void main() {
  test('emits one file per screen plus app, nav and router', () {
    final g = gen();
    expect(
      g.files.keys.toList()..sort(),
      [
        'lib/loom/nav.dart',
        'lib/loom/router.dart',
        'lib/main.dart',
        'lib/screens/home.dart',
        'lib/screens/settings.dart',
      ],
    );
  });

  test('a screen is a plain StatefulWidget with typed state', () {
    final home = gen().files['lib/screens/home.dart']!;
    expect(home, contains('class HomeScreen extends StatefulWidget'));
    expect(home, contains('int _count = 0;'));
    expect(home, contains('bool _dark = false;'));
    expect(home, contains('setState(() => _count += 1);'));
    expect(home, contains('setState(() => _dark = !_dark);'));
  });

  test('a bound text interpolates its state variable', () {
    final home = gen().files['lib/screens/home.dart']!;
    expect(home, contains(r"Text("));
    expect(home, contains(r"'$_count'"));
    expect(home, contains('fontSize: 40'));
  });

  test('navigation calls the flow function, which carries the transition', () {
    final home = gen().files['lib/screens/home.dart']!;
    expect(home, contains('goToSettings(context);'));
    final nav = gen().files['lib/loom/nav.dart']!;
    expect(nav, contains('Future<void> goToSettings(BuildContext context)'));
    expect(nav, contains("kind: 'slideLeft'"));
    expect(nav, contains('durationMs: 250'));
    expect(nav, contains('const SettingsScreen()'));
  });

  test('the router lowers every transition kind to a real widget', () {
    final r = gen().files['lib/loom/router.dart']!;
    for (final s in ['FadeTransition', 'SlideTransition', 'PageRouteBuilder']) {
      expect(r, contains(s));
    }
    expect(r, contains('CurveTween'));
  });

  test('state initial values render by type', () {
    final j = counter();
    ((j['screens'] as List)[0] as Map)['state'] = [
      {'name': 'title', 'type': 'string', 'initial': "it's \$5"},
      {'name': 'ratio', 'type': 'number', 'initial': 0.5},
    ];
    ((j['screens'] as List)[0] as Map)['root'] = {
      'type': 'text', 'id': 't', 'text': {'bind': 'title'},
    };
    final home = gen(j).files['lib/screens/home.dart']!;
    expect(home, contains(r"String _title = 'it\'s \$5';"));
    expect(home, contains('double _ratio = 0.5;'));
  });

  test('models emit serverpod yaml, endpoints and client repos', () {
    final g = generate(parseProject(withBackend()).project!);
    expect(g.files.keys, contains('server/lib/src/models/todo.spy.yaml'));
    expect(g.files.keys, contains('server/lib/src/endpoints/todo_endpoint.dart'));
    expect(g.files.keys, contains('lib/loom/data/todo_repo.dart'));
    expect(g.files.keys, contains('server/lib/src/models/note.spy.yaml'));
  });

  test('yaml maps every field type to a serverpod dart type', () {
    final g = generate(parseProject(withBackend()).project!);
    final yaml = g.files['server/lib/src/models/todo.spy.yaml']!;
    expect(yaml, contains('class: Todo'));
    expect(yaml, contains('table: todo'));
    expect(yaml, contains('title: String'));
    expect(yaml, contains('done: bool'));
    expect(yaml, contains('dueAt: DateTime'));
    final note = g.files['server/lib/src/models/note.spy.yaml']!;
    expect(note, contains('table: notes'), reason: 'explicit table wins');
    expect(note, contains('weight: double'));
    expect(note, contains('meta: String'), reason: 'json stores as text');
  });

  test('endpoints are real serverpod crud', () {
    final g = generate(parseProject(withBackend()).project!);
    final ep = g.files['server/lib/src/endpoints/todo_endpoint.dart']!;
    expect(ep, contains('class TodoEndpoint extends Endpoint'));
    expect(ep, contains('Todo.db.find(session)'));
    expect(ep, contains('Todo.db.insertRow(session, row)'));
    expect(ep, contains('Todo.db.updateRow(session, row)'));
    expect(ep, contains('Todo.db.deleteRow(session, row)'));
  });

  test('client repos call the generated serverpod client', () {
    final g = generate(parseProject(withBackend()).project!);
    final repo = g.files['lib/loom/data/todo_repo.dart']!;
    expect(repo, contains("import 'package:counter_client/counter_client.dart';"));
    expect(repo, contains('client.todo.list()'));
    expect(repo, contains('class TodoRepo'));
  });

  test('a project with no models emits no backend files', () {
    final g = generate(parseProject(counter()).project!);
    expect(g.files.keys.where((k) => k.startsWith('server/')), isEmpty);
  });
}
