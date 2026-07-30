import 'package:flutter/material.dart';

import 'data/question_repository.dart';
import 'settings/settings_store.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bank = await QuestionRepository.load();
  runApp(HayaoshiGakuenApp(bank: bank));
}

class HayaoshiGakuenApp extends StatefulWidget {
  const HayaoshiGakuenApp({super.key, required this.bank});

  final QuestionBank bank;

  @override
  State<HayaoshiGakuenApp> createState() => _HayaoshiGakuenAppState();
}

class _HayaoshiGakuenAppState extends State<HayaoshiGakuenApp> {
  final SettingsStore _settings = SettingsStore();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '早押学園',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomeScreen(bank: widget.bank, settings: _settings),
    );
  }
}
