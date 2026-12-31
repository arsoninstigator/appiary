import 'package:todo_client/todo_client.dart';

/// typed access to Todo rows through the serverpod generated client.
class TodoRepo {
  final Client client;

  const TodoRepo(this.client);

  Future<List<Todo>> list() => client.todo.list();

  Future<Todo?> get(int id) => client.todo.get(id);

  Future<Todo> create(Todo row) => client.todo.create(row);

  Future<Todo> update(Todo row) => client.todo.update(row);

  Future<bool> delete(int id) => client.todo.delete(id);
}
