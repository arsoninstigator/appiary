import 'package:flutter/material.dart';

import '../loom/nav.dart';
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _count = 0;
  String _greeting = 'tap to count';
  late final AnimationController _motion =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 720));
  late final Animation<double> _fadeTitle = CurvedAnimation(
    parent: _motion,
    curve: const Interval(0.0000, 0.4167, curve: Curves.easeOut),
  );
  late final Animation<double> _popValue = CurvedAnimation(
    parent: _motion,
    curve: const Interval(0.1111, 0.6389, curve: Curves.easeOut),
  );
  late final Animation<double> _riseAdd = CurvedAnimation(
    parent: _motion,
    curve: const Interval(0.2222, 0.7778, curve: Curves.easeOut),
  );
  late final Animation<double> _fadeReset = CurvedAnimation(
    parent: _motion,
    curve: const Interval(0.3333, 0.8889, curve: Curves.easeOut),
  );
  late final Animation<double> _fadeAbout = CurvedAnimation(
    parent: _motion,
    curve: const Interval(0.4444, 1.0000, curve: Curves.easeOut),
  );
  @override
  void initState() {
    super.initState();
    _motion.forward();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('counter')),
      body: Column(
        spacing: 16,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FadeTransition(
            opacity: _fadeTitle,
            child: Text(
            _greeting,
            style: TextStyle(
              fontSize: 18,
            ),
          ),
          ),
          ScaleTransition(
            scale: Tween(begin: 0.9, end: 1.0).animate(_popValue),
            child: Text(
            '$_count',
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.bold,
            ),
          ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 0.15), end: Offset.zero)
                .animate(_riseAdd),
            child: FilledButton(
            onPressed: () {
              setState(() => _count += 1);
            },
            child: const Text('add one'),
          ),
          ),
          FadeTransition(
            opacity: _fadeReset,
            child: FilledButton(
            onPressed: () {
              setState(() => _count = 0);
              setState(() => _greeting = 'tap to count');
            },
            child: const Text('reset'),
          ),
          ),
          FadeTransition(
            opacity: _fadeAbout,
            child: FilledButton(
            onPressed: () {
              goToAbout(context);
            },
            child: const Text('about'),
          ),
          ),
        ],
      ),
    );
  }
}

