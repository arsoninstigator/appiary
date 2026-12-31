import 'package:loom_schema/loom_schema.dart';
import 'package:test/test.dart';

Map<String, Object?> counterProject() => {
      'name': 'counter',
      'initialScreen': 'home',
      'screens': [
        {
          'id': 'home',
          'title': 'home',
          'state': [
            {'name': 'count', 'type': 'integer', 'initial': 0},
          ],
          'root': {
            'type': 'column',
            'id': 'c1',
            'gap': 12,
            'children': [
              {'type': 'text', 'id': 't1', 'text': {'bind': 'count'}},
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

List<String> paths(ParseResult r) => r.issues.map((i) => i.path).toList();

void main() {
  test('a valid project parses with no issues', () {
    final r = parseProject(counterProject());
    expect(r.issues, isEmpty);
    expect(r.ok, isTrue);
    expect(r.project!.screens, hasLength(2));
    expect(r.project!.flows.single.transition.kind, TransitionKind.slideLeft);
  });

  test('non-object input is reported, not thrown', () {
    final r = parseProject('nope');
    expect(r.ok, isFalse);
    expect(r.issues.single.path, '');
  });

  test('missing required fields are located precisely', () {
    final j = counterProject();
    (j['screens'] as List)[0] = {'title': 'x', 'root': {'type': 'text', 'id': 'a', 'text': 'hi'}};
    final r = parseProject(j);
    expect(paths(r), contains('/screens/0/id'));
  });

  test('unknown widget type names the path', () {
    final j = counterProject();
    ((j['screens'] as List)[0] as Map)['root'] = {'type': 'carousel', 'id': 'z'};
    final r = parseProject(j);
    expect(r.issues.single.path, '/screens/0/root/type');
    expect(r.issues.single.message, contains('carousel'));
  });

  test('binding an undeclared state is an error', () {
    final j = counterProject();
    final col = ((j['screens'] as List)[0] as Map)['root'] as Map;
    ((col['children'] as List)[0] as Map)['text'] = {'bind': 'nothere'};
    final r = parseProject(j);
    expect(r.issues.map((i) => i.message), contains('unknown state "nothere"'));
  });

  test('state initial value must match its declared type', () {
    final j = counterProject();
    (((j['screens'] as List)[0] as Map)['state'] as List)[0] = {
      'name': 'count',
      'type': 'integer',
      'initial': 'zero',
    };
    final r = parseProject(j);
    expect(paths(r), contains('/screens/0/state/0/initial'));
  });

  test('cannot increment a string or toggle an integer', () {
    final j = counterProject();
    final s = (j['screens'] as List)[0] as Map;
    (s['state'] as List).add({'name': 'label', 'type': 'string', 'initial': 'a'});
    final col = s['root'] as Map;
    ((col['children'] as List)[1] as Map)['onTap'] = [
      {'type': 'increment', 'state': 'label'},
      {'type': 'toggle', 'state': 'count'},
    ];
    final msgs = parseProject(j).issues.map((i) => i.message).toList();
    expect(msgs, contains('cannot increment string state "label"'));
    expect(msgs, contains('cannot toggle integer state "count"'));
  });

  test('integer state rejects a fractional step', () {
    final j = counterProject();
    final col = ((j['screens'] as List)[0] as Map)['root'] as Map;
    ((col['children'] as List)[1] as Map)['onTap'] = [
      {'type': 'increment', 'state': 'count', 'by': 0.5},
    ];
    expect(parseProject(j).issues.single.message, contains('integer step'));
  });

  test('navigating a flow that does not exist is an error', () {
    final j = counterProject();
    final col = ((j['screens'] as List)[0] as Map)['root'] as Map;
    ((col['children'] as List)[2] as Map)['onTap'] = [
      {'type': 'navigate', 'flow': 'ghost'},
    ];
    final msgs = parseProject(j).issues.map((i) => i.message);
    expect(msgs, contains('no flow with id "ghost"'));
  });

  test('a flow can only be triggered from the screen it starts at', () {
    final j = counterProject();
    (j['screens'] as List)[1] = {
      'id': 'settings',
      'root': {
        'type': 'button',
        'id': 'bx',
        'label': 'go',
        'onTap': [
          {'type': 'navigate', 'flow': 'toSettings'},
        ],
      },
    };
    final msgs = parseProject(j).issues.map((i) => i.message).join('|');
    expect(msgs, contains('starts at "home", not this screen ("settings")'));
  });

  test('dangling flow endpoints are reported on the right field', () {
    final j = counterProject();
    ((j['flows'] as List)[0] as Map)['to'] = 'nowhere';
    expect(paths(parseProject(j)), contains('/flows/0/to'));
  });

  test('an unreachable screen is flagged', () {
    final j = counterProject();
    (j['screens'] as List).add({
      'id': 'island',
      'root': {'type': 'text', 'id': 'ti', 'text': 'lost'},
    });
    final r = parseProject(j);
    expect(r.issues.single.path, '/screens/2');
    expect(r.issues.single.message, contains('unreachable'));
  });

  test('duplicate node ids on one screen are caught', () {
    final j = counterProject();
    final col = ((j['screens'] as List)[0] as Map)['root'] as Map;
    ((col['children'] as List)[1] as Map)['id'] = 't1';
    expect(parseProject(j).issues.map((i) => i.message),
        contains('duplicate node id "t1"'));
  });

  test('the same node id on different screens is fine', () {
    final j = counterProject();
    ((j['screens'] as List)[1] as Map)['root'] = {
      'type': 'text',
      'id': 't1',
      'text': 'ok',
    };
    expect(parseProject(j).issues, isEmpty);
  });

  test('bad transition kind, curve and duration all report', () {
    final j = counterProject();
    ((j['flows'] as List)[0] as Map)['transition'] = {
      'kind': 'explode',
    };
    expect(paths(parseProject(j)), contains('/flows/0/transition/kind'));

    final k = counterProject();
    ((k['flows'] as List)[0] as Map)['transition'] = {
      'kind': 'fade',
      'curve': 'wobble',
      'durationMs': 99999,
    };
    final p = paths(parseProject(k));
    expect(p, contains('/flows/0/transition/curve'));
    expect(p, contains('/flows/0/transition/durationMs'));
  });

  Map<String, Object?> withModels(List<Object?> models) => {
        ...counterProject(),
        'models': models,
      };

  test('data models parse with typed fields', () {
    final r = parseProject(withModels([
      {
        'name': 'Todo',
        'fields': [
          {'name': 'title', 'type': 'string'},
          {'name': 'done', 'type': 'boolean'},
          {'name': 'dueAt', 'type': 'dateTime'},
        ],
      },
    ]));
    expect(r.issues, isEmpty);
    final m = r.project!.models.single;
    expect(m.name, 'Todo');
    expect(m.fields.map((f) => f.type), [
      FieldType.string,
      FieldType.boolean,
      FieldType.dateTime,
    ]);
  });

  test('a project without models still parses (backend is optional)', () {
    expect(parseProject(counterProject()).project!.models, isEmpty);
  });

  test('an unknown field type names the exact path', () {
    final r = parseProject(withModels([
      {
        'name': 'Todo',
        'fields': [
          {'name': 'title', 'type': 'varchar'},
        ],
      },
    ]));
    expect(r.issues.single.path, '/models/0/fields/0/type');
    expect(r.issues.single.message, contains('unknown field type'));
  });

  test('duplicate model names, duplicate fields and a reserved id all report', () {
    final r = parseProject(withModels([
      {
        'name': 'Todo',
        'fields': [
          {'name': 'id', 'type': 'integer'},
          {'name': 'title', 'type': 'string'},
          {'name': 'title', 'type': 'string'},
        ],
      },
      {
        'name': 'Todo',
        'fields': [
          {'name': 'x', 'type': 'number'},
        ],
      },
    ]));
    final paths = r.issues.map((i) => i.path).toList();
    expect(paths, contains('/models/0/fields/0/name'));
    expect(paths, contains('/models/0/fields/2/name'));
    expect(paths, contains('/models/1/name'));
  });

  test('model names must be UpperCamelCase', () {
    final r = parseProject(withModels([
      {
        'name': 'todo_item',
        'fields': [
          {'name': 'x', 'type': 'string'},
        ],
      },
    ]));
    expect(r.issues.single.message, contains('UpperCamelCase'));
  });

  Map<String, Object?> withMotion(List<Object?> motion) {
    final j = counterProject();
    ((j['screens'] as List)[0] as Map)['motion'] = motion;
    return j;
  }

  test('motion items parse with defaults and overrides', () {
    final r = parseProject(withMotion([
      {'id': 'm1', 'node': 't1', 'property': 'fade'},
      {
        'id': 'm2',
        'node': 'b1',
        'property': 'slideUp',
        'startMs': 120,
        'durationMs': 600,
        'curve': 'linear',
      },
    ]));
    expect(r.issues, isEmpty);
    final motion = r.project!.screens.first.motion;
    expect(motion, hasLength(2));
    expect(motion[0].durationMs, 400);
    expect(motion[1].startMs, 120);
    expect(motion[1].curve, Curve.linear);
  });

  test('a screen without motion parses with an empty timeline', () {
    expect(parseProject(counterProject()).project!.screens.first.motion, isEmpty);
  });

  test('unknown motion property names the path', () {
    final r = parseProject(withMotion([
      {'id': 'm1', 'node': 't1', 'property': 'explode'},
    ]));
    expect(r.issues.single.path, '/screens/0/motion/0/property');
  });

  test('motion on a node that does not exist is caught', () {
    final r = parseProject(withMotion([
      {'id': 'm1', 'node': 'ghost', 'property': 'fade'},
    ]));
    expect(r.issues.single.path, '/screens/0/motion/0/node');
    expect(r.issues.single.message, contains('no node with id'));
  });

  test('motion timing bounds and duplicate motion ids report', () {
    final r = parseProject(withMotion([
      {'id': 'm1', 'node': 't1', 'property': 'fade', 'startMs': -5},
    ]));
    expect(r.issues.single.path, '/screens/0/motion/0/startMs');

    final r2 = parseProject(withMotion([
      {'id': 'm1', 'node': 't1', 'property': 'fade', 'durationMs': 0},
    ]));
    expect(r2.issues.single.path, '/screens/0/motion/0/durationMs');

    final r3 = parseProject(withMotion([
      {'id': 'm1', 'node': 't1', 'property': 'fade'},
      {'id': 'm1', 'node': 'b1', 'property': 'scale'},
    ]));
    expect(r3.issues.single.message, contains('duplicate motion id'));
  });

  test('a malformed screen does not cascade into a bogus missing-screen error', () {
    // regression: a screen whose root failed to parse used to be dropped,
    // which then made cross-reference checks claim the screen did not exist.
    final r = parseProject({
      'name': 'c',
      'initialScreen': 'home',
      'screens': [
        {'id': 'home', 'root': {'type': 'carousel', 'id': 'z'}},
      ],
    });
    expect(r.issues.single.message, contains('unknown widget type'));
  });

  test('several structural problems are all collected together', () {
    final j = counterProject();
    ((j['screens'] as List)[0] as Map)['root'] = {'type': 'nope', 'id': 'q'};
    ((j['screens'] as List)[1] as Map)['root'] = {'type': 'alsonope', 'id': 'r'};
    expect(parseProject(j).issues.length, 2);
  });

  test('reference errors are collected together once the structure is sound', () {
    final j = counterProject();
    ((j['flows'] as List)[0] as Map)['to'] = 'nowhere';
    (j['screens'] as List).add({
      'id': 'island',
      'root': {'type': 'text', 'id': 'ti', 'text': 'lost'},
    });
    expect(parseProject(j).issues.length, greaterThan(1));
  });

  test('structural errors are reported before reference errors', () {
    // documented tradeoff: a broken node hides reference checks until fixed.
    final j = counterProject();
    ((j['flows'] as List)[0] as Map)['to'] = 'nowhere';
    ((j['screens'] as List)[0] as Map)['root'] = {'type': 'nope', 'id': 'q'};
    final r = parseProject(j);
    expect(r.issues.map((i) => i.message).join('|'), isNot(contains('nowhere')));
  });
}
