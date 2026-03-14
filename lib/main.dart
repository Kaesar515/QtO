import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runApp(
    const ProviderScope(
      child: MindFlowApp(),
    ),
  );
}

class MindFlowApp extends StatelessWidget {
  const MindFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindFlow',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark, // Default to dark mode as per Rule
      ),
      home: const Scaffold(
        body: Center(
          child: Text('MindFlow Initialized'),
        ),
      ),
    );
  }
}
