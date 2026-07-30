import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../settings/settings_store.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'),
        backgroundColor: AppColors.background,
      ),
      body: AnimatedBuilder(
        animation: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              '問題文の表示速度',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '1文字あたり ${settings.revealMsPerChar}ms',
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            Slider(
              value: settings.revealMsPerChar.toDouble(),
              min: GameRules.minRevealMsPerChar.toDouble(),
              max: GameRules.maxRevealMsPerChar.toDouble(),
              divisions:
                  (GameRules.maxRevealMsPerChar - GameRules.minRevealMsPerChar) ~/
                      10,
              label: '${settings.revealMsPerChar}ms',
              activeColor: AppColors.human,
              onChanged: (v) => settings.revealMsPerChar = v.round(),
            ),
            const Text(
              '既定値の100msは、プロトタイプ検証でいちばん早押しとして成立した速さです。',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
