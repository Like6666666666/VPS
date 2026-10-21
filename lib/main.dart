import 'package:flutter/material.dart';

import 'state/app_state.dart';
import 'ui/home_page.dart';
import 'ui/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LinkCollectorApp(state: AppState()));
}

class LinkCollectorApp extends StatefulWidget {
  final AppState state;
  const LinkCollectorApp({super.key, required this.state});

  @override
  State<LinkCollectorApp> createState() => _LinkCollectorAppState();
}

class _LinkCollectorAppState extends State<LinkCollectorApp> {
  bool _splash = true;

  @override
  void initState() {
    super.initState();
    widget.state.load();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VPS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0071E3),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFEAF0F9),
      ),
      home: _splash
          ? SplashPage(onDone: () => setState(() => _splash = false))
          : HomePage(state: widget.state),
    );
  }
}
