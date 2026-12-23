import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'services/chat_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QGramApp());
}

class QGramApp extends StatefulWidget {
  const QGramApp({super.key});

  @override
  State<QGramApp> createState() => _QGramAppState();
}

class _QGramAppState extends State<QGramApp> {
  final _controller = ChatController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        return MaterialApp(
          title: 'QGram • Quantum Messenger',
          debugShowCheckedModeBanner: false,
          theme: _controller.palette.toThemeData(),
          home: HomeShell(controller: _controller),
        );
      },
    );
  }
}
