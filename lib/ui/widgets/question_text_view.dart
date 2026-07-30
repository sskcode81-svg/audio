import 'package:flutter/material.dart';

import '../../game/model/question.dart';
import '../theme.dart';

class TextMarker {
  const TextMarker({required this.index, required this.color});

  final int index;
  final Color color;
}

/// 問題文の表示。読み上げ中は出た分だけ、決着後は全文に確定ポイントと
/// 各自の押した位置を重ねて見せる。押せなかった人に全文と確定ポイントを
/// 見せないと、そこが学習の取りこぼしになる。
class QuestionTextView extends StatelessWidget {
  const QuestionTextView({
    super.key,
    required this.question,
    required this.revealedCount,
    required this.showMarkers,
    this.markers = const [],
  });

  final Question question;
  final int revealedCount;
  final bool showMarkers;
  final List<TextMarker> markers;

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
      fontSize: 22,
      height: 1.75,
      color: AppColors.text,
      fontWeight: FontWeight.w500,
    );
    final visible = revealedCount.clamp(0, question.charCount);

    final sorted = showMarkers
        ? ([...markers]..sort((a, b) => a.index.compareTo(b.index)))
        : const <TextMarker>[];

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final marker in sorted) {
      final at = marker.index.clamp(0, visible);
      if (at > cursor) {
        spans.add(_segment(question, cursor, at, base));
      }
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: _MarkerBar(color: marker.color),
      ));
      cursor = at;
    }
    if (visible > cursor) {
      spans.add(_segment(question, cursor, visible, base));
    }

    return SelectionArea(
      child: RichText(text: TextSpan(style: base, children: spans)),
    );
  }

  /// 決着後は前フリ部分をくすませ、確定後の「勝負所」を浮かせる。
  TextSpan _segment(Question q, int start, int end, TextStyle base) {
    final isLead = showMarkers && start < q.confirmIndex;
    return TextSpan(
      text: q.glyphs.sublist(start, end).join(),
      style: isLead ? base.copyWith(color: AppColors.textMuted) : base,
    );
  }
}

class _MarkerBar extends StatelessWidget {
  const _MarkerBar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
