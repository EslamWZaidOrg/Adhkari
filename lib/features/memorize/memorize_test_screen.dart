/// The test of what was memorized: how much to hide, then one question at a
/// time, and what was missed comes back.
library;

import 'dart:async';
import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/quran_quiz.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/memorize/memorize_parts.dart';
import 'package:adhkari/features/memorize/memorize_range.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Where the person is with the question on the screen.
enum _Step { asking, checking, choosing, answered }

class MemorizeTestScreen extends ConsumerStatefulWidget {
  const MemorizeTestScreen({
    required this.surah,
    required this.from,
    required this.to,
    super.key,
  });

  final int surah;
  final int from;
  final int to;

  @override
  ConsumerState<MemorizeTestScreen> createState() => _MemorizeTestState();
}

class _MemorizeTestState extends ConsumerState<MemorizeTestScreen> {
  /// Empty until a level is chosen. A missed question is asked again at the
  /// end, once.
  final _queue = <QuizQuestion>[];
  int _asked = 0;
  int _at = 0;
  _Step _step = _Step.asking;
  int? _picked;

  /// The verses that were missed or needed help.
  final _missed = <int>{};
  int _missedQuestions = 0;

  void _start(Surah surah, int from, int to, QuizLevel level) => setState(() {
    _queue.addAll(
      makeQuiz(
        surah,
        from,
        to,
        level,
        Random(ref.read(clockProvider)().microsecondsSinceEpoch),
      ),
    );
    _asked = _queue.length;
    _begin();
  });

  void _begin() {
    _picked = null;
    // The other kinds are questions of choice from the start.
    _step = _at < _queue.length && _queue[_at].kind != QuizKind.recall
        ? _Step.choosing
        : _Step.asking;
  }

  /// [knew] without help.
  void _mark(QuizQuestion question, {required bool knew}) {
    if (knew) return;
    _missed.add(question.ayah);
    if (_at < _asked) {
      _missedQuestions++;
      _queue.add(question);
    }
  }

  void _next(int from, int to) {
    setState(() {
      _at++;
      _begin();
    });
    if (_at == _queue.length) unawaited(_save(from, to));
  }

  /// The passage is rated by how it went, and each missed verse comes back on
  /// its own tomorrow.
  Future<void> _save(int from, int to) async {
    final db = ref.read(databaseProvider);
    final today = ref.read(todayProvider);
    final missed = {..._missed};
    final card = (await db.select(db.quranMemoCards).get())
        .where(
          (c) =>
              c.surah == widget.surah && c.fromAyah == from && c.toAyah == to,
        )
        .firstOrNull;
    if (card != null) {
      final review = nextReview(
        step: card.step,
        easy: missed.isEmpty,
        today: today,
      );
      await db.saveQuranMemoCard(
        widget.surah,
        from,
        to,
        step: review.step,
        dueDay: review.dueDay,
      );
    }
    for (final ayah in missed) {
      await db.saveQuranMemoCard(
        widget.surah,
        ayah,
        ayah,
        step: 0,
        dueDay: addDays(today, 1),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final text = ref.watch(quranProvider).value;
    final bar = AppBar(title: Text(l10n.qhTestTitle));
    if (text == null) {
      return Scaffold(
        appBar: bar,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final surah = text.surah(widget.surah.clamp(1, text.surahs.length));
    final from = widget.from.clamp(1, surah.length);
    final to = widget.to.clamp(from, surah.length);

    final List<Widget> body;
    if (_queue.isEmpty) {
      body = [
        Text(
          '${l10n.quranSurahName(surahTitle(settings, surah.name, surah.latinName))}'
          ' · ${l10n.versesOf(settings, from, to)}',
          textAlign: TextAlign.center,
          style: theme.titleMedium?.copyWith(color: context.colors.gold),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            l10n.qhTestHide,
            textAlign: TextAlign.center,
            style: theme.titleLarge,
          ),
        ),
        const SizedBox(height: 16),
        for (final (level, label) in [
          (QuizLevel.first, l10n.qhTestFirst),
          (QuizLevel.quarter, l10n.qhTestQuarter),
          (QuizLevel.half, l10n.qhTestHalf),
          (QuizLevel.all, l10n.qhTestAll),
        ]) ...[
          OutlinedButton(
            onPressed: () => _start(surah, from, to, level),
            child: Text(label, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
        ],
      ];
    } else if (_at == _queue.length) {
      body = [
        const Center(child: IconTile(AppIcons.checkCircle, size: 96)),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.qhTestScore(
              settings.number(_asked - _missedQuestions),
              settings.number(_asked),
            ),
            textAlign: TextAlign.center,
            style: theme.headlineSmall,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _missed.isEmpty ? l10n.qhTestAllRight : l10n.qhTestComeBack,
          textAlign: TextAlign.center,
          style: theme.bodyLarge,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.memorize),
          child: Text(l10n.qhTestClose),
        ),
      ];
    } else {
      body = _question(context, surah, from, to);
    }

    return Scaffold(
      appBar: bar,
      body: SafeArea(
        child: ListView(
          // A new question starts at its top.
          key: ValueKey(_at),
          padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          children: body,
        ),
      ),
    );
  }

  List<Widget> _question(BuildContext context, Surah surah, int from, int to) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    final question = _queue[_at];
    final size = settings.quranReadingFontSize;
    final scaler = dhikrScaler(context, size);
    final style = TextStyle(
      fontFamily: AppFonts.quran,
      fontSize: size,
      height: 2.2,
      color: colors.text,
    );
    final reveal = _step == _Step.checking || _step == _Step.answered;
    final picked = _picked;

    Widget words(int ayah, {Set<int> hidden = const {}}) => Wrap(
      textDirection: TextDirection.rtl,
      alignment: WrapAlignment.center,
      spacing: size * 0.25,
      children: [
        for (final (i, word) in versePieces(surah.verses[ayah - 1]).indexed)
          MemorizeWord(
            word,
            style: style,
            scaler: scaler,
            hidden: hidden.contains(i),
            // A tap on a gap asks for help.
            onReveal: () => setState(() => _step = _Step.choosing),
          ),
      ],
    );

    Widget button(String label, VoidCallback onPressed, {bool main = false}) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 8),
          child: main
              ? FilledButton(
                  onPressed: onPressed,
                  child: Text(label, textAlign: TextAlign.center),
                )
              : OutlinedButton(
                  onPressed: onPressed,
                  child: Text(label, textAlign: TextAlign.center),
                ),
        );

    Widget choice(int i) {
      final option = question.choices[i];
      final right = _step == _Step.answered && i == question.answer;
      final wrong = _step == _Step.answered && i == picked && !right;
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: 8),
        child: Semantics(
          container: true,
          button: true,
          selected: i == picked,
          child: AppCard(
            onTap: _step == _Step.answered
                ? null
                : () => setState(() {
                    _picked = i;
                    _step = _Step.answered;
                    // A recall that needed help was not known.
                    _mark(
                      question,
                      knew:
                          question.kind != QuizKind.recall &&
                          i == question.answer,
                    );
                  }),
            padding: const EdgeInsetsDirectional.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option.cut ? '${option.text} …' : option.text,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    textScaler: scaler,
                    style: style.copyWith(
                      color: right ? colors.gold : colors.text,
                    ),
                  ),
                ),
                // A sign too, so that the color is not the only word.
                if (right || wrong) ...[
                  const SizedBox(width: 8),
                  Icon(
                    right ? AppIcons.checkCircle : AppIcons.close,
                    color: right ? colors.gold : colors.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final before = question.before;
    return [
      Text(
        l10n.qhTestProgress(
          settings.number(_at + 1),
          settings.number(_queue.length),
        ),
        textAlign: TextAlign.center,
        style: theme.bodySmall,
      ),
      Semantics(
        header: true,
        child: Text(
          switch (question.kind) {
            QuizKind.recall => l10n.qhTestSay,
            QuizKind.next => l10n.qhTestNext,
            QuizKind.word => l10n.qhTestWord,
          },
          textAlign: TextAlign.center,
          style: theme.titleMedium?.copyWith(color: colors.gold),
        ),
      ),
      if (before != null) Opacity(opacity: 0.6, child: words(before)),
      words(question.shown, hidden: reveal ? const {} : question.hidden),
      Text(
        l10n.quranVerse(settings.number(question.shown)),
        textAlign: TextAlign.center,
        style: theme.bodySmall,
      ),
      switch (_step) {
        _Step.asking => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            button(
              l10n.qhTestKnew,
              () => setState(() => _step = _Step.checking),
              main: true,
            ),
            button(
              l10n.qhTestHelp,
              () => setState(() => _step = _Step.choosing),
            ),
          ],
        ),
        _Step.checking => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            button(l10n.qhTestSaidRight, () {
              _mark(question, knew: true);
              _next(from, to);
            }, main: true),
            button(l10n.qhTestSaidWrong, () {
              _mark(question, knew: false);
              _next(from, to);
            }),
          ],
        ),
        _Step.choosing || _Step.answered => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < question.choices.length; i++) choice(i),
            if (_step == _Step.answered) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  picked == question.answer
                      ? l10n.qhTestRight
                      : l10n.qhTestNotThis,
                  textAlign: TextAlign.center,
                  style: theme.titleSmall,
                ),
              ),
              button(l10n.qhTestOn, () => _next(from, to), main: true),
            ],
          ],
        ),
      },
    ];
  }
}
