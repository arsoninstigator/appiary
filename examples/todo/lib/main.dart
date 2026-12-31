import 'package:flutter/material.dart';

import 'screens/todos.dart';

void main() => runApp(const LoomApp());

class LoomApp extends StatelessWidget {
  const LoomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'todo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const TodosScreen(),
    );
  }
}
