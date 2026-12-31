import 'package:flutter/material.dart';

import '../loom/nav.dart';
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _count = 0;
  String _greeting = 'tap to count';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('counter')),
      body: Column(
        spacing: 16,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _greeting,
            style: TextStyle(
              fontSize: 18,
            ),
          ),
          Text(
            '$_count',
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.bold,
            ),
          ),
          FilledButton(
            onPressed: () {
              setState(() => _count += 1);
            },
            child: const Text('add one'),
          ),
          FilledButton(
            onPressed: () {
              setState(() => _count = 0);
              setState(() => _greeting = 'tap to count');
            },
            child: const Text('reset'),
          ),
          FilledButton(
            onPressed: () {
              goToAbout(context);
            },
            child: const Text('about'),
          ),
        ],
      ),
    );
  }
}

