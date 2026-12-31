/// schema -> dart. the whole point of loom is that the output reads like
/// code a person wrote, so this file is deliberately boring: plain strings,
/// no templates engine, no visitor framework.
library;

import 'package:loom_schema/loom_schema.dart';

import 'serverpod.dart';

/// a generated project: relative file path -> file contents.
class GeneratedProject {
  final Map<String, String> files;
  const GeneratedProject(this.files);

  @override
  String toString() => 'GeneratedProject(${files.length} files)';
}

GeneratedProject generate(Project project) {
  final files = <String, String>{};
  final names = {for (final s in project.screens) s.id: _screenClass(s.id)};

  for (final screen in project.screens) {
    files['lib/screens/${_snake(screen.id)}.dart'] = _screen(screen, names);
  }
  files['lib/loom/nav.dart'] = _nav(project, names);
  files['lib/loom/router.dart'] = _router();
  files['lib/main.dart'] = _main(project, names);
  files.addAll(generateBackend(project));
  return GeneratedProject(files);
}

String _main(Project p, Map<String, String> names) {
  final home = names[p.initialScreen];
  return '''
import 'package:flutter/material.dart';

import 'screens/${_snake(p.initialScreen)}.dart';

void main() => runApp(const LoomApp());

class LoomApp extends StatelessWidget {
  const LoomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: ${_str(p.name)},
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const $home(),
    );
  }
}
''';
}

String _router() {
  return '''
import 'package:flutter/material.dart';

/// one route builder for every flow edge. the transition comes straight
/// from the edge definition, so changing it in the schema changes the app.
Route<T> loomRoute<T>(
  WidgetBuilder builder, {
  String kind = 'none',
  int durationMs = 300,
  Curve curve = Curves.easeInOut,
}) {
  final duration = Duration(milliseconds: durationMs);
  Widget animated(Animation<double> a, Animation<double> secondary, Widget child) {
    switch (kind) {
      case 'fade':
        return FadeTransition(opacity: a, child: child);
      case 'slideUp':
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .chain(CurveTween(curve: curve))
              .animate(a),
          child: child,
        );
      case 'slideLeft':
        return SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .chain(CurveTween(curve: curve))
              .animate(a),
          child: child,
        );
      default:
        return child;
    }
  }

  return PageRouteBuilder<T>(
    transitionDuration: kind == 'none' ? Duration.zero : duration,
    reverseTransitionDuration: kind == 'none' ? Duration.zero : duration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        animated(animation, secondaryAnimation, child),
  );
}
''';
}

String _nav(Project p, Map<String, String> names) {
  final targets = {for (final f in p.flows) f.to};
  final b = StringBuffer('''
import 'package:flutter/material.dart';

''');
  for (final t in targets) {
    b.writeln("import '../screens/${_snake(t)}.dart';");
  }
  b.writeln("import 'router.dart';\n");
  b.writeln('// one function per flow edge. buttons call these; nothing else does.');
  for (final f in p.flows) {
    final t = f.transition;
    final curve = 'Curves.${t.curve.name}';
    b.writeln('''
Future<void> go${_pascal(f.id)}(BuildContext context) {
  return Navigator.of(context).push<void>(
    loomRoute<void>(
      (_) => const ${names[f.to]}(),
      kind: '${t.kind.name}',
      durationMs: ${t.durationMs},
      curve: $curve,
    ),
  );
}''');
  }
  return b.toString();
}

String _screen(Screen s, Map<String, String> names) {
  final cls = names[s.id]!;
  final types = {for (final v in s.state) v.name: v.type};
  final usesNav = _hasNavigate(s.root);
  final byNode = <String, List<Motion>>{};
  for (final m in s.motion) {
    byNode.putIfAbsent(m.node, () => []).add(m);
  }
  final total = s.motion.isEmpty
      ? 0
      : s.motion
          .map((m) => m.startMs + m.durationMs)
          .reduce((a, b) => a > b ? a : b);
  final b = StringBuffer('''
import 'package:flutter/material.dart';
${usesNav ? '\nimport \'../loom/nav.dart\';' : ''}
class $cls extends StatefulWidget {
  const $cls({super.key});

  @override
  State<$cls> createState() => _${cls}State();
}

class _${cls}State extends State<$cls>${s.motion.isEmpty ? '' : ' with SingleTickerProviderStateMixin'} {
''');
  for (final v in s.state) {
    final t = _dartType(v.type);
    b.writeln('  $t _${v.name} = ${_init(v)};');
  }
  if (s.motion.isNotEmpty) {
    b.writeln('''
  late final AnimationController _motion =
      AnimationController(vsync: this, duration: const Duration(milliseconds: $total));''');
    for (final m in s.motion) {
      final begin = (m.startMs / total).toStringAsFixed(4);
      final end = ((m.startMs + m.durationMs) / total).toStringAsFixed(4);
      b.writeln('''
  late final Animation<double> _${m.id} = CurvedAnimation(
    parent: _motion,
    curve: const Interval($begin, $end, curve: Curves.${m.curve.name}),
  );''');
    }
    b.writeln('''
  @override
  void initState() {
    super.initState();
    _motion.forward();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }''');
  }
  b.writeln('');
  b.writeln('''
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(${_str(s.title)})),
      body: ${_node(s.root, 6, types, byNode)},
    );
  }
}
''');
  return b.toString();
}

String _node(Node n, int indent, Map<String, StateType> types,
    Map<String, List<Motion>> motions) {
  final body = _nodeBody(n, indent, types, motions);
  return _wrapMotions(n, body, indent, motions);
}

/// nest one transition per motion on this node, outermost first.
String _wrapMotions(Node n, String inner, int indent,
    Map<String, List<Motion>> motions) {
  final ms = motions[n.id];
  if (ms == null || ms.isEmpty) return inner;
  final pad = ' ' * indent;
  var out = inner;
  for (final m in ms.reversed) {
    out = switch (m.property) {
      MotionProperty.fade => '''
FadeTransition(
$pad  opacity: _${m.id},
$pad  child: $out,
$pad)''',
      MotionProperty.slideUp => '''
SlideTransition(
$pad  position: Tween(begin: const Offset(0, 0.15), end: Offset.zero)
$pad      .animate(_${m.id}),
$pad  child: $out,
$pad)''',
      MotionProperty.slideLeft => '''
SlideTransition(
$pad  position: Tween(begin: const Offset(0.15, 0), end: Offset.zero)
$pad      .animate(_${m.id}),
$pad  child: $out,
$pad)''',
      MotionProperty.scale => '''
ScaleTransition(
$pad  scale: Tween(begin: 0.9, end: 1.0).animate(_${m.id}),
$pad  child: $out,
$pad)''',
    };
  }
  return out;
}

String _nodeBody(Node n, int indent, Map<String, StateType> types,
    Map<String, List<Motion>> motions) {
  final pad = ' ' * indent;
  return switch (n) {
    ColumnNode(:final children, :final gap) => '''
Column(
$pad  spacing: ${_num(gap)},
$pad  crossAxisAlignment: CrossAxisAlignment.stretch,
$pad  children: [
${_kids(children, indent, types, motions)},
$pad  ],
$pad)''',
    RowNode(:final children, :final gap) => '''
Row(
$pad  spacing: ${_num(gap)},
$pad  mainAxisAlignment: MainAxisAlignment.center,
$pad  children: [
${_kids(children, indent, types, motions)},
$pad  ],
$pad)''',
    StackNode(:final children) => '''
Stack(
$pad  children: [
${_kids(children, indent, types, motions)},
$pad  ],
$pad)''',
    TextNode(:final text, :final size, :final bold, :final color) => '''
Text(
$pad  ${_textExpr(text, types)},
$pad  style: TextStyle(
$pad    fontSize: ${_num(size)},${bold ? '\n$pad    fontWeight: FontWeight.bold,' : ''}${color == null ? '' : '\n$pad    color: ${_color(color)},'}
$pad  ),
$pad)''',
    ImageNode(:final url, :final width, :final height) => '''
Image.network(
$pad  ${_str(url)},${width == null ? '' : '\n$pad  width: ${_num(width)},'}${height == null ? '' : '\n$pad  height: ${_num(height)},'}
$pad  fit: BoxFit.cover,
$pad)''',
    ButtonNode(:final label, :final onTap) => '''
FilledButton(
$pad  onPressed: () {
${onTap.map((a) => _action(a, indent + 4)).join('\n')}
$pad  },
$pad  child: const Text(${_str(label)}),
$pad)''',
    ContainerNode(:final child, :final color, :final padding, :final radius) => '''
Container(
$pad  padding: const EdgeInsets.all(${_num(padding)}),
$pad  decoration: BoxDecoration(
${color == null ? '' : '$pad    color: ${_color(color)},\n'}$pad    borderRadius: BorderRadius.circular(${_num(radius)}),
$pad  ),
$pad  child: ${child == null ? 'const SizedBox.shrink()' : _node(child, indent + 2, types, motions)},
$pad)''',
  };
}

bool _hasNavigate(Node n) {
  final kids = switch (n) {
    ColumnNode(:final children) || RowNode(:final children) || StackNode(:final children) => children,
    ContainerNode(:final child) => [?child],
    _ => <Node>[],
  };
  if (n is ButtonNode && n.onTap.any((a) => a is Navigate)) return true;
  return kids.any(_hasNavigate);
}

String _kids(List<Node> children, int indent, Map<String, StateType> types,
    Map<String, List<Motion>> motions) {
  // _node indents its own inner lines; only the first line needs the pad.
  final pad = ' ' * (indent + 4);
  return children
      .map((c) => pad + _node(c, indent + 4, types, motions))
      .join(',\n');
}

String _action(Action a, int indent) {
  final pad = ' ' * indent;
  return switch (a) {
    SetState(:final state, :final value) => '${pad}setState(() => _$state = ${_literal(value)});',
    Increment(:final state, :final by) => '${pad}setState(() => _$state += ${_num(by)});',
    Toggle(:final state) => '${pad}setState(() => _$state = !_$state);',
    Navigate(:final flow) => '${pad}go${_pascal(flow)}(context);',
    Back() => '${pad}Navigator.of(context).pop();',
  };
}

String _textExpr(Value<String> v, Map<String, StateType> types) => switch (v) {
      Literal(:final value) => _str(value),
      // a String binding needs no interpolation - and the linter agrees.
      Bind(:final state) when types[state] == StateType.string => '_$state',
      Bind(:final state) => "'\$_$state'",
    };

String _dartType(StateType t) => switch (t) {
      StateType.string => 'String',
      StateType.integer => 'int',
      StateType.boolean => 'bool',
      StateType.number => 'double',
    };

String _init(StateVar v) {
  final initial = v.initial;
  if (initial == null) {
    return switch (v.type) {
      StateType.string => "''",
      StateType.integer => '0',
      StateType.boolean => 'false',
      StateType.number => '0',
    };
  }
  return _literal(initial);
}

String _literal(Object? v) {
  if (v == null) return 'null';
  if (v is num) return _num(v);
  if (v is bool) return '$v';
  return _str('$v');
}

String _str(String s) {
  final escaped = s
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n');
  return "'$escaped'";
}

/// 0.0 -> "0", 0.5 -> "0.5": keep generated numbers tidy.
String _num(num n) {
  if (n is double && n == n.truncateToDouble()) return n.toInt().toString();
  return n.toString();
}

String _color(String hex) {
  final h = hex.replaceFirst('#', '');
  final argb = h.length == 6 ? 'FF$h' : h;
  return 'Color(0x$argb)';
}

String _pascal(String id) => id
    .split(RegExp('[^a-zA-Z0-9]+'))
    .where((p) => p.isNotEmpty)
    .map((p) => p[0].toUpperCase() + p.substring(1))
    .join();

String _screenClass(String id) {
  final p = _pascal(id);
  return p.endsWith('Screen') ? p : '${p}Screen';
}

String _snake(String id) => id
    .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
    .replaceAll(RegExp('[^a-zA-Z0-9]+'), '_')
    .toLowerCase()
    .replaceAll(RegExp('^_+'), '');
