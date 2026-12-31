import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// crud for Todo. the generated client exposes this as `client.todo`.
class TodoEndpoint extends Endpoint {
  Future<List<Todo>> list(Session session) => Todo.db.find(session);

  Future<Todo?> get(Session session, int id) => Todo.db.findById(session, id);

  Future<Todo> create(Session session, Todo row) => Todo.db.insertRow(session, row);

  Future<Todo> update(Session session, Todo row) => Todo.db.updateRow(session, row);

  Future<bool> delete(Session session, int id) async {
    final row = await Todo.db.findById(session, id);
    if (row == null) return false;
    await Todo.db.deleteRow(session, row);
    return true;
  }
}
