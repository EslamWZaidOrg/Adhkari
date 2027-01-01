import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_choices.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/settings/theme_choice.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/share_today/share_today_card.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Step { look, share, reminders, ready }

/// Optional steps: the look, sharing, reminders, start.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  /// Without a record to share that step is left out.
  late final List<_Step> _steps = [
    _Step.look,
    if (_toShare != null) _Step.share,
    _Step.reminders,
    _Step.ready,
  ];

  /// The record of the day, as the home screen offers it.
  late final Dhikr? _toShare = dailyShare(
    dailySharePool(ref.read(contentProvider)),
    ref.read(todayProvider),
  );
  int _step = 0;

  ReminderChoice _choice = const ReminderChoice();
  bool _busy = false;

  void _finish() {
    final ask = ref.read(reminderAskProvider);
    final router = ref.read(routerProvider);
    final always = ref.read(alwaysEnabledProvider);
    final now = ref.read(clockProvider)();
    ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            onboarded: true,
            // Nobody recommends an app that they have not used yet.
            appOffer: s.appOffer.doneOn(s.dayKeyAt(now)),
          ),
        );
    context.go(AppRoutes.home);
    // Then the page that keeps the adhan and the spoken dhikr on. Without it,
    // who skipped the reminders step is asked once on the home screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (always) {
        unawaited(router.push<void>(AppRoutes.always));
      } else {
        unawaited(ask.maybeShow());
      }
    });
  }

  Future<void> _turnOn(ReminderChoice choice) async {
    setState(() => _busy = true);
    await ref.read(reminderAskProvider).turnOn(choice);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step++;
    });
  }

  void _notNow() {
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(offerSeen: AppSettings.offerVersion));
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final step = _steps[_step];
    final last = step == _Step.ready;
    final reminders = step == _Step.reminders;
    final choice = _choice;
    final (title, body, child) = switch (step) {
      _Step.look => (
        l10n.introLookTitle,
        l10n.introLookBody,
        const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ThemeChoice(),
            SizedBox(height: AppSpacing.unit * 2),
            FontSizeEditor(),
          ],
        ),
      ),
      _Step.share => (
        l10n.introShareTitle,
        l10n.introShareBody,
        _ShareSample(_toShare!),
      ),
      _Step.reminders => (
        l10n.introRemindersTitle,
        l10n.askBody,
        ReminderChoices(
          choice: choice,
          onChanged: (c) => setState(() => _choice = c),
        ),
      ),
      _Step.ready => (l10n.introReadyTitle, l10n.introReadyBody, null),
    };
    // The two answers of the reminders step.
    final answer = [
      FilledButton(
        onPressed: _busy || choice.isEmpty ? null : () => _turnOn(choice),
        child: Text(l10n.askEnable, textAlign: TextAlign.center),
      ),
      const SizedBox(height: 4),
      TextButton(onPressed: _busy ? null : _notNow, child: Text(l10n.notNow)),
    ];
    final intro = Column(
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.bodyLarge?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsetsDirectional.all(AppSpacing.unit),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    const OtherLanguageButton(),
                    Visibility.maintain(
                      visible: !last,
                      child: TextButton(
                        onPressed: _finish,
                        child: Text(l10n.skipIntro),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    key: ValueKey(_step),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.screenMargin,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: AppEntrance(
                        child: Column(
                          // The other steps sit in the middle.
                          mainAxisAlignment: reminders
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (step == _Step.look) ...[
                              const Center(child: AppIconBadge(size: 88)),
                              const SizedBox(height: AppSpacing.unit * 2),
                            ] else if (last) ...[
                              const _Hero(size: 152),
                              const SizedBox(height: AppSpacing.unit),
                              Text(
                                l10n.appTitle,
                                textAlign: TextAlign.center,
                                style: theme.displaySmall?.copyWith(
                                  color: colors.gold,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.unit),
                              const GoldDivider(),
                              const SizedBox(height: AppSpacing.unit * 2),
                            ] else
                              const SizedBox(height: AppSpacing.unit * 2),
                            intro,
                            if (child != null) ...[
                              const SizedBox(height: AppSpacing.unit * 3),
                              child,
                            ],
                            // With large text they scroll with the rest, so
                            // that the choices keep their room.
                            if (reminders && hasLargeText(context)) ...[
                              const SizedBox(height: AppSpacing.unit * 2),
                              ...answer,
                            ],
                            const SizedBox(height: AppSpacing.unit * 2),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screenMargin,
                  AppSpacing.unit,
                  AppSpacing.screenMargin,
                  AppSpacing.screenMargin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Dots(step: _step, count: _steps.length),
                    const SizedBox(height: 12),
                    if (reminders) ...[
                      if (!hasLargeText(context)) ...answer,
                    ] else
                      FilledButton(
                        onPressed: last
                            ? _finish
                            : () => setState(() => _step++),
                        child: Text(last ? l10n.start : l10n.next),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The picture of the day as it is sent, and a way to try it at once.
class _ShareSample extends StatelessWidget {
  const _ShareSample(this.dhikr);

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The button stays in view on a short phone.
    final width = (MediaQuery.sizeOf(context).height * 0.27).clamp(
      150.0,
      250.0,
    );
    return Column(
      children: [
        Semantics(
          container: true,
          image: true,
          label: '${l10n.kindName(dhikr)}: ${dhikr.text}',
          excludeSemantics: true,
          child: SharePreview(dhikr, width: width),
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        OutlinedButton.icon(
          onPressed: () => showShareSheet(context, dhikr),
          icon: const Icon(AppIcons.share, size: AppIconSize.inline),
          label: Text(l10n.introShareTry, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

/// The icon of the app over a faint lattice.
class _Hero extends StatelessWidget {
  const _Hero({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    // Smaller on a short phone, and more so with large text, so that the words
    // stay in view.
    final short = MediaQuery.sizeOf(context).height < 700;
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;
    final side = size * (short ? (large ? 0.55 : 0.7) : 1);
    return Stack(
      alignment: Alignment.center,
      children: [
        // The lattice fades out, so that it has no hard edges.
        Positioned.fill(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const RadialGradient(
              radius: 1,
              colors: [Color(0xFF000000), Color(0x00000000)],
              stops: [0.4, 1],
            ).createShader(bounds),
            child: const GeometricPattern(opacity: 0.1),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.unit * 4),
          child: AppIconBadge(size: side),
        ),
      ],
    );
  }
}

/// Where the user is among the steps. The current one is longer.
class _Dots extends StatelessWidget {
  const _Dots({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.standard,
              curve: AppMotion.curve,
              width: i == step ? 24 : 8,
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == step ? colors.gold : colors.textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}
