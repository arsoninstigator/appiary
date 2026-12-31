/// the loom project model. plain immutable data, parsed from json.
///
/// design rules:
///  - widget nodes are a sealed hierarchy, so a compiler `switch` over them is
///    exhaustive: adding a widget without teaching the compiler is a compile
///    error, not a silent gap.
///  - every value is either a literal or a binding to named state, never an
///    arbitrary expression string. that keeps generated dart safe and
///    analyzable, and keeps the schema editable by a visual tool.
library;

/// a value that is either a literal or a reference to a state variable.
sealed class Value<T> {
  const Value();
}

class Literal<T> extends Value<T> {
  final T value;
  const Literal(this.value);
}

class Bind<T> extends Value<T> {
  /// name of a state variable declared on the screen.
  final String state;
  const Bind(this.state);
}

enum StateType { string, integer, boolean, number }

class StateVar {
  final String name;
  final StateType type;
  final Object? initial;
  const StateVar(this.name, this.type, this.initial);
}

/// what a button (or other trigger) does. closed set: each maps to real dart.
sealed class Action {
  const Action();
}

class SetState extends Action {
  final String state;
  final Object? value;
  const SetState(this.state, this.value);
}

class Increment extends Action {
  final String state;
  final num by;
  const Increment(this.state, this.by);
}

class Toggle extends Action {
  final String state;
  const Toggle(this.state);
}

/// follow an edge of the flow graph by its id.
class Navigate extends Action {
  final String flow;
  const Navigate(this.flow);
}

class Back extends Action {
  const Back();
}

sealed class Node {
  /// stable id, used in error paths and as the key for motion targets.
  final String id;
  const Node(this.id);
}

class ColumnNode extends Node {
  final List<Node> children;
  final double gap;
  const ColumnNode(super.id, this.children, {this.gap = 0});
}

class RowNode extends Node {
  final List<Node> children;
  final double gap;
  const RowNode(super.id, this.children, {this.gap = 0});
}

class StackNode extends Node {
  final List<Node> children;
  const StackNode(super.id, this.children);
}

class TextNode extends Node {
  final Value<String> text;
  final double size;
  final bool bold;
  final String? color;
  const TextNode(super.id, this.text,
      {this.size = 16, this.bold = false, this.color});
}

class ImageNode extends Node {
  final String url;
  final double? width;
  final double? height;
  const ImageNode(super.id, this.url, {this.width, this.height});
}

class ButtonNode extends Node {
  final String label;
  final List<Action> onTap;
  const ButtonNode(super.id, this.label, this.onTap);
}

class ContainerNode extends Node {
  final Node? child;
  final String? color;
  final double padding;
  final double radius;
  const ContainerNode(super.id, this.child,
      {this.color, this.padding = 0, this.radius = 0});
}

enum Curve { linear, easeIn, easeOut, easeInOut }

/// how a flow edge animates. lowered to flutter's own route transitions.
enum TransitionKind { none, fade, slideUp, slideLeft }

class Transition {
  final TransitionKind kind;
  final int durationMs;
  final Curve curve;
  const Transition(this.kind, {this.durationMs = 300, this.curve = Curve.easeInOut});
}

/// a directed edge: from one screen to another, triggered by a Navigate action.
class FlowEdge {
  final String id;
  final String from;
  final String to;
  final Transition transition;
  const FlowEdge(this.id, this.from, this.to, this.transition);
}

/// what an entrance animation drives. from/to are implied per property, so
/// the schema stays small and the generated code stays predictable:
///  - fade: opacity 0 -> 1
///  - slideUp: offset y 15% of the widget's size -> 0
///  - slideLeft: offset x 15% of the widget's size -> 0
///  - scale: 0.9 -> 1
enum MotionProperty { fade, slideUp, slideLeft, scale }

/// one entrance animation on one node. a list of these on a screen is a
/// timeline: startMs offsets give sequences and staggers for free.
class Motion {
  final String id;
  final String node;
  final MotionProperty property;
  final int startMs;
  final int durationMs;
  final Curve curve;
  const Motion(this.id, this.node, this.property,
      {this.startMs = 0, this.durationMs = 400, this.curve = Curve.easeOut});
}

class Screen {
  final String id;
  final String title;
  final List<StateVar> state;
  final Node root;

  /// entrance timeline, empty when the screen is static.
  final List<Motion> motion;
  const Screen(this.id, this.title, this.state, this.root,
      [this.motion = const []]);
}

/// field types the backend lane understands. json means "a json string";
/// serverpod has no generic json column, so it maps to text.
enum FieldType { string, integer, number, boolean, dateTime, json }

class ModelField {
  final String name;
  final FieldType type;
  const ModelField(this.name, this.type);
}

/// a persisted model. becomes a serverpod yaml model plus a crud endpoint.
class DataModel {
  final String name;

  /// optional table name override; defaults to the snake_case model name.
  final String? table;
  final List<ModelField> fields;
  const DataModel(this.name, this.table, this.fields);
}

class Project {
  final String name;
  final String initialScreen;
  final List<Screen> screens;
  final List<FlowEdge> flows;

  /// data models, empty when the project has no backend.
  final List<DataModel> models;
  const Project(this.name, this.initialScreen, this.screens, this.flows,
      [this.models = const []]);
}
