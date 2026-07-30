import 'package:flutter/material.dart';

import '../../data/question_repository.dart';
import '../../settings/settings_store.dart';
import '../theme.dart';
import 'match_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.bank, required this.settings});

  final QuestionBank bank;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    final battle = bank.battlePool.length;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Text(
                '早押学園',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '知っている問題で、どこまで早く押せるか。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MatchScreen(bank: bank, settings: settings),
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(58),
                  backgroundColor: AppColors.human,
                  foregroundColor: const Color(0xFF08111C),
                ),
                child: const Text(
                  'CPU戦をはじめる',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(settings: settings),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.text,
                  side: const BorderSide(color: AppColors.outline),
                ),
                child: const Text('設定'),
              ),
              const SizedBox(height: 24),
              Text(
                '4人対戦 / 4問先取 ・ 収録 $battle問',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
