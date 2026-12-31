import 'model.dart';

/// one problem, located by a json-pointer-ish path so an editor can point at
/// the exact node.
class Issue {
  final String path;
  final String message;
  const Issue(this.path, this.message);

  @override
  String toString() => '$path: $message';
}

class ParseResult {
  final Project? project;
  final List<Issue> issues;
  const ParseResult(this.project, this.issues);

  bool get ok => project != null && issues.isEmpty;
}

/// parse AND validate. never throws on bad input: every problem is collected,
/// because a visual editor needs the full list, not the first failure.
ParseResult parseProject(Object? json) {
  final p = _Parser();
  final project = p.project(json, '');
  // cross-reference checks only make sense on a structurally complete
  // project. if parsing already failed, a dropped screen would make them
  // report misleading cascades ("no screen with id home" for a screen that
  // exists but is malformed). report the root causes only.
  if (project != null && p.issues.isEmpty) p.validate(project);
  return ParseResult(p.issues.isEmpty ? project : null, p.issues);
}

class _Parser {
  final List<Issue> issues = [];

  void err(String path, String msg) => issues.add(Issue(path, msg));

  Map<String, Object?>? obj(Object? v, String path) {
    if (v is Map<String, Object?>) return v;
    err(path, 'expected an object');
    return null;
  }

  List<Object?>? list(Object? v, String path) {
    if (v is List<Object?>) return v;
    err(path, 'expected a list');
    return null;
  }

  String? str(Map<String, Object?> m, String key, String path,
      {bool required = true}) {
    final v = m[key];
    if (v == null) {
      if (required) err('$path/$key', 'required');
      return null;
    }
    if (v is String) return v;
    err('$path/$key', 'expected a string');
    return null;
  }

  double? num_(Map<String, Object?> m, String key, String path) {
    final v = m[key];
    if (v == null) return null;
    if (v is num) return v.toDouble();
    err('$path/$key', 'expected a number');
    return null;
  }

  Project? project(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final name = str(m, 'name', path);
    final initial = str(m, 'initialScreen', path);
    final screens = <Screen>[];
    final rawScreens = list(m['screens'], '$path/screens');
    if (rawScreens != null) {
      for (var i = 0; i < rawScreens.length; i++) {
        final s = screen(rawScreens[i], '$path/screens/$i');
        if (s != null) screens.add(s);
      }
    }
    final flows = <FlowEdge>[];
    final rawFlows = m['flows'];
    if (rawFlows != null) {
      final l = list(rawFlows, '$path/flows');
      if (l != null) {
        for (var i = 0; i < l.length; i++) {
          final f = flow(l[i], '$path/flows/$i');
          if (f != null) flows.add(f);
        }
      }
    }
    final models = <DataModel>[];
    final rawModels = m['models'];
    if (rawModels != null) {
      final l = list(rawModels, '$path/models');
      if (l != null) {
        for (var i = 0; i < l.length; i++) {
          final dm = dataModel(l[i], '$path/models/$i');
          if (dm != null) models.add(dm);
        }
      }
    }
    if (name == null || initial == null) return null;
    return Project(name, initial, screens, flows, models);
  }

  Motion? motionItem(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final id = str(m, 'id', path);
    final nodeRef = str(m, 'node', path);
    final propName = str(m, 'property', path);
    if (id == null || nodeRef == null || propName == null) return null;
    final property =
        MotionProperty.values.where((p) => p.name == propName).firstOrNull;
    if (property == null) {
      err('$path/property',
          'unknown motion property "$propName" (one of: ${MotionProperty.values.map((p) => p.name).join(', ')})');
      return null;
    }
    var curve = Curve.easeOut;
    final curveName = str(m, 'curve', path, required: false);
    if (curveName != null) {
      final c = Curve.values.where((c) => c.name == curveName).firstOrNull;
      if (c == null) {
        err('$path/curve', 'unknown curve "$curveName"');
      } else {
        curve = c;
      }
    }
    final start = m['startMs'];
    if (start != null && (start is! int || start < 0 || start > 10000)) {
      err('$path/startMs', 'expected an integer 0-10000');
      return null;
    }
    final dur = m['durationMs'];
    if (dur != null && (dur is! int || dur <= 0 || dur > 10000)) {
      err('$path/durationMs', 'expected an integer 1-10000');
      return null;
    }
    return Motion(id, nodeRef, property,
        startMs: start is int ? start : 0,
        durationMs: dur is int ? dur : 400,
        curve: curve);
  }

  static const _fieldTypes = {
    'string': FieldType.string,
    'integer': FieldType.integer,
    'number': FieldType.number,
    'boolean': FieldType.boolean,
    'dateTime': FieldType.dateTime,
    'json': FieldType.json,
  };

  DataModel? dataModel(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final name = str(m, 'name', path);
    final table = str(m, 'table', path, required: false);
    final fields = <ModelField>[];
    final rawFields = list(m['fields'], '$path/fields');
    if (rawFields != null) {
      if (rawFields.isEmpty) err('$path/fields', 'a model needs at least one field');
      for (var i = 0; i < rawFields.length; i++) {
        final fm = obj(rawFields[i], '$path/fields/$i');
        if (fm == null) continue;
        final fname = str(fm, 'name', '$path/fields/$i');
        final rawType = str(fm, 'type', '$path/fields/$i');
        if (rawType == null) continue;
        final type = _fieldTypes[rawType];
        if (type == null) {
          err('$path/fields/$i/type',
              'unknown field type "$rawType" (one of: ${_fieldTypes.keys.join(', ')})');
          continue;
        }
        if (fname != null) fields.add(ModelField(fname, type));
      }
    }
    if (name == null) return null;
    return DataModel(name, table, fields);
  }

  Screen? screen(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final id = str(m, 'id', path);
    final title = str(m, 'title', path, required: false) ?? id ?? '';
    final state = <StateVar>[];
    final rawState = m['state'];
    if (rawState != null) {
      final l = list(rawState, '$path/state');
      if (l != null) {
        for (var i = 0; i < l.length; i++) {
          final v = stateVar(l[i], '$path/state/$i');
          if (v != null) state.add(v);
        }
      }
    }
    final root = node(m['root'], '$path/root');
    final motion = <Motion>[];
    final rawMotion = m['motion'];
    if (rawMotion != null) {
      final l = list(rawMotion, '$path/motion');
      if (l != null) {
        for (var i = 0; i < l.length; i++) {
          final mo = motionItem(l[i], '$path/motion/$i');
          if (mo != null) motion.add(mo);
        }
      }
    }
    if (id == null || root == null) return null;
    return Screen(id, title, state, root, motion);
  }

  StateVar? stateVar(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final name = str(m, 'name', path);
    final typeName = str(m, 'type', path);
    if (name == null || typeName == null) return null;
    final type = StateType.values.where((t) => t.name == typeName).firstOrNull;
    if (type == null) {
      err('$path/type',
          'unknown state type "$typeName" (use ${StateType.values.map((t) => t.name).join(", ")})');
      return null;
    }
    final initial = m['initial'];
    final okType = switch (type) {
      StateType.string => initial is String,
      StateType.integer => initial is int,
      StateType.boolean => initial is bool,
      StateType.number => initial is num,
    };
    if (!okType) {
      err('$path/initial', 'initial value does not match type ${type.name}');
      return null;
    }
    return StateVar(name, type, initial);
  }

  Value<String>? stringValue(Object? v, String path) {
    if (v is String) return Literal(v);
    if (v is Map<String, Object?> && v.length == 1 && v['bind'] is String) {
      return Bind(v['bind'] as String);
    }
    err(path, 'expected a string or {"bind": "stateName"}');
    return null;
  }

  Node? node(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final type = str(m, 'type', path);
    final id = str(m, 'id', path);
    if (type == null || id == null) return null;

    List<Node> children() {
      final out = <Node>[];
      final l = list(m['children'], '$path/children');
      if (l == null) return out;
      for (var i = 0; i < l.length; i++) {
        final c = node(l[i], '$path/children/$i');
        if (c != null) out.add(c);
      }
      return out;
    }

    switch (type) {
      case 'column':
        return ColumnNode(id, children(), gap: num_(m, 'gap', path) ?? 0);
      case 'row':
        return RowNode(id, children(), gap: num_(m, 'gap', path) ?? 0);
      case 'stack':
        return StackNode(id, children());
      case 'text':
        final v = stringValue(m['text'], '$path/text');
        if (v == null) return null;
        return TextNode(id, v,
            size: num_(m, 'size', path) ?? 16,
            bold: m['bold'] == true,
            color: str(m, 'color', path, required: false));
      case 'image':
        final url = str(m, 'url', path);
        if (url == null) return null;
        return ImageNode(id, url,
            width: num_(m, 'width', path), height: num_(m, 'height', path));
      case 'button':
        final label = str(m, 'label', path);
        if (label == null) return null;
        final actions = <Action>[];
        final raw = m['onTap'];
        if (raw != null) {
          final l = list(raw, '$path/onTap');
          if (l != null) {
            for (var i = 0; i < l.length; i++) {
              final a = action(l[i], '$path/onTap/$i');
              if (a != null) actions.add(a);
            }
          }
        }
        return ButtonNode(id, label, actions);
      case 'container':
        Node? child;
        if (m['child'] != null) child = node(m['child'], '$path/child');
        return ContainerNode(id, child,
            color: str(m, 'color', path, required: false),
            padding: num_(m, 'padding', path) ?? 0,
            radius: num_(m, 'radius', path) ?? 0);
      default:
        err('$path/type', 'unknown widget type "$type"');
        return null;
    }
  }

  Action? action(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final type = str(m, 'type', path);
    if (type == null) return null;
    switch (type) {
      case 'setState':
        final s = str(m, 'state', path);
        if (s == null) return null;
        if (!m.containsKey('value')) {
          err('$path/value', 'required');
          return null;
        }
        return SetState(s, m['value']);
      case 'increment':
        final s = str(m, 'state', path);
        if (s == null) return null;
        final by = m['by'];
        if (by != null && by is! num) {
          err('$path/by', 'expected a number');
          return null;
        }
        return Increment(s, (by as num?) ?? 1);
      case 'toggle':
        final s = str(m, 'state', path);
        return s == null ? null : Toggle(s);
      case 'navigate':
        final f = str(m, 'flow', path);
        return f == null ? null : Navigate(f);
      case 'back':
        return const Back();
      default:
        err('$path/type', 'unknown action "$type"');
        return null;
    }
  }

  FlowEdge? flow(Object? json, String path) {
    final m = obj(json, path);
    if (m == null) return null;
    final id = str(m, 'id', path);
    final from = str(m, 'from', path);
    final to = str(m, 'to', path);
    if (id == null || from == null || to == null) return null;
    var t = const Transition(TransitionKind.none);
    final rawT = m['transition'];
    if (rawT != null) {
      final tm = obj(rawT, '$path/transition');
      if (tm != null) {
        final kindName = str(tm, 'kind', '$path/transition') ?? 'none';
        final kind =
            TransitionKind.values.where((k) => k.name == kindName).firstOrNull;
        if (kind == null) {
          err('$path/transition/kind',
              'unknown transition "$kindName" (use ${TransitionKind.values.map((k) => k.name).join(", ")})');
        } else {
          final curveName = str(tm, 'curve', '$path/transition', required: false);
          var curve = Curve.easeInOut;
          if (curveName != null) {
            final c = Curve.values.where((c) => c.name == curveName).firstOrNull;
            if (c == null) {
              err('$path/transition/curve', 'unknown curve "$curveName"');
            } else {
              curve = c;
            }
          }
          final dur = tm['durationMs'];
          if (dur != null && (dur is! int || dur < 0 || dur > 5000)) {
            err('$path/transition/durationMs', 'expected an integer 0-5000');
          }
          t = Transition(kind,
              durationMs: dur is int ? dur : 300, curve: curve);
        }
      }
    }
    return FlowEdge(id, from, to, t);
  }

  // ---- cross-reference validation (needs the whole project) ----

  void validate(Project p) {
    final modelNames = <String>{};
    for (var i = 0; i < p.models.length; i++) {
      final m = p.models[i];
      if (!modelNames.add(m.name)) {
        err('/models/$i/name', 'duplicate model name "${m.name}"');
      }
      if (!RegExp(r'^[A-Z][A-Za-z0-9]*$').hasMatch(m.name)) {
        err('/models/$i/name', 'model names must be UpperCamelCase, e.g. Todo');
      }
      final fieldNames = <String>{};
      for (var j = 0; j < m.fields.length; j++) {
        final f = m.fields[j];
        if (f.name == 'id') {
          err('/models/$i/fields/$j/name',
              'id is managed by serverpod; do not declare it');
        }
        if (!fieldNames.add(f.name)) {
          err('/models/$i/fields/$j/name', 'duplicate field "${f.name}"');
        }
      }
    }
    final screenIds = <String>{};
    for (var i = 0; i < p.screens.length; i++) {
      if (!screenIds.add(p.screens[i].id)) {
        err('/screens/$i/id', 'duplicate screen id "${p.screens[i].id}"');
      }
    }
    if (!screenIds.contains(p.initialScreen)) {
      err('/initialScreen', 'no screen with id "${p.initialScreen}"');
    }

    final flowIds = <String>{};
    for (var i = 0; i < p.flows.length; i++) {
      final f = p.flows[i];
      if (!flowIds.add(f.id)) err('/flows/$i/id', 'duplicate flow id "${f.id}"');
      if (!screenIds.contains(f.from)) {
        err('/flows/$i/from', 'no screen with id "${f.from}"');
      }
      if (!screenIds.contains(f.to)) {
        err('/flows/$i/to', 'no screen with id "${f.to}"');
      }
    }

    for (var i = 0; i < p.screens.length; i++) {
      final s = p.screens[i];
      final stateTypes = <String, StateType>{};
      for (var j = 0; j < s.state.length; j++) {
        if (stateTypes.containsKey(s.state[j].name)) {
          err('/screens/$i/state/$j/name',
              'duplicate state "${s.state[j].name}"');
        }
        stateTypes[s.state[j].name] = s.state[j].type;
      }
      final nodeIds = <String>{};
      final motionIds = <String>{};
      for (var j = 0; j < s.motion.length; j++) {
        final mo = s.motion[j];
        if (!motionIds.add(mo.id)) {
          err('/screens/$i/motion/$j/id', 'duplicate motion id "${mo.id}"');
        }
      }
      _walk(s.root, '/screens/$i/root', (n, path) {
        if (!nodeIds.add(n.id)) err('$path/id', 'duplicate node id "${n.id}"');
        switch (n) {
          case TextNode(:final text):
            if (text is Bind<String>) {
              final t = stateTypes[text.state];
              if (t == null) {
                err('$path/text', 'unknown state "${text.state}"');
              }
            }
          case ButtonNode(:final onTap):
            for (var k = 0; k < onTap.length; k++) {
              _checkAction(onTap[k], '$path/onTap/$k', s.id, stateTypes, p);
            }
          default:
        }
      });
      for (var j = 0; j < s.motion.length; j++) {
        if (!nodeIds.contains(s.motion[j].node)) {
          err('/screens/$i/motion/$j/node',
              'no node with id "${s.motion[j].node}" on this screen');
        }
      }
    }

    // unreachable screens: reachable = initial + anything a flow leads to,
    // transitively, from a reachable screen.
    final reachable = <String>{p.initialScreen};
    var grew = true;
    while (grew) {
      grew = false;
      for (final f in p.flows) {
        if (reachable.contains(f.from) && reachable.add(f.to)) grew = true;
      }
    }
    for (var i = 0; i < p.screens.length; i++) {
      if (!reachable.contains(p.screens[i].id)) {
        err('/screens/$i',
            'screen "${p.screens[i].id}" is unreachable from "${p.initialScreen}"');
      }
    }
  }

  void _checkAction(Action a, String path, String screenId,
      Map<String, StateType> stateTypes, Project p) {
    switch (a) {
      case SetState(:final state, :final value):
        final t = stateTypes[state];
        if (t == null) {
          err('$path/state', 'unknown state "$state"');
          return;
        }
        final ok = switch (t) {
          StateType.string => value is String,
          StateType.integer => value is int,
          StateType.boolean => value is bool,
          StateType.number => value is num,
        };
        if (!ok) err('$path/value', 'value does not match state type ${t.name}');
      case Increment(:final state, :final by):
        final t = stateTypes[state];
        if (t == null) {
          err('$path/state', 'unknown state "$state"');
        } else if (t != StateType.integer && t != StateType.number) {
          err('$path/state', 'cannot increment ${t.name} state "$state"');
        } else if (t == StateType.integer && by is! int) {
          err('$path/by', 'integer state needs an integer step');
        }
      case Toggle(:final state):
        final t = stateTypes[state];
        if (t == null) {
          err('$path/state', 'unknown state "$state"');
        } else if (t != StateType.boolean) {
          err('$path/state', 'cannot toggle ${t.name} state "$state"');
        }
      case Navigate(:final flow):
        final f = p.flows.where((f) => f.id == flow).firstOrNull;
        if (f == null) {
          err('$path/flow', 'no flow with id "$flow"');
        } else if (f.from != screenId) {
          err('$path/flow',
              'flow "$flow" starts at "${f.from}", not this screen ("$screenId")');
        }
      case Back():
    }
  }

  void _walk(Node n, String path, void Function(Node, String) visit) {
    visit(n, path);
    final kids = switch (n) {
      ColumnNode(:final children) => children,
      RowNode(:final children) => children,
      StackNode(:final children) => children,
      ContainerNode(:final child) => [?child],
      _ => const <Node>[],
    };
    for (var i = 0; i < kids.length; i++) {
      final seg = n is ContainerNode ? 'child' : 'children/$i';
      _walk(kids[i], '$path/$seg', visit);
    }
  }
}
