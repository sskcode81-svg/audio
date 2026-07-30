import 'package:flutter/foundation.dart';

import '../core/constants.dart';

/// M1 では永続化しない。起動のたびに既定値に戻る。
class SettingsStore extends ChangeNotifier {
  int _revealMsPerChar = GameRules.defaultRevealMsPerChar;

  int get revealMsPerChar => _revealMsPerChar;

  set revealMsPerChar(int value) {
    final clamped = value.clamp(
      GameRules.minRevealMsPerChar,
      GameRules.maxRevealMsPerChar,
    );
    if (clamped == _revealMsPerChar) return;
    _revealMsPerChar = clamped;
    notifyListeners();
  }
}
