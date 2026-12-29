import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_choices.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Three optional steps: font size, reminders, start.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _steps = 3;
  int _step = 0;

  /// Null until the reminders step is first shown.
  ReminderChoice? _choice;
  bool _busy = false;

  void _finish() {
    final ask = ref.read(reminderAskProvider);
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
    // Who skipped the reminders step is asked once on the home screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => ask.maybeShow());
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
        .change((s) => s.copyWith(remindersAsked: true));
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final last = _step == _steps - 1;
    final choice = _choice ??= ReminderChoice.of(
      ref.read(settingsProvider),
      ref.read(contentProvider),
    );
    final (title, body, child) = switch (_step) {
      0 => (l10n.introFontTitle, l10n.introFontBody, const FontSizeEditor()),
      1 => (
        l10n.introRemindersTitle,
        l10n.askBody,
        ReminderChoices(
          choice: choice,
          onChanged: (c) => setState(() => _choice = c),
        ),
      ),
      _ => (l10n.introReadyTitle, l10n.introReadyBody, null),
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
                          // The first and last steps sit in the middle.
                          mainAxisAlignment: _step == 1
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_step != 1) ...[
                              _Hero(size: last ? 208 : 152),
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
                            if (_step == 1 && hasLargeText(context)) ...[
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
                    _Dots(step: _step, count: _steps),
                    const SizedBox(height: 12),
                    if (_step == 1) ...[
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

/// The signature medallion over a faint lattice, with the horizon inside.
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
          padding: const EdgeInsets.all(AppSpacing.unit),
          child: StarMedallion(
            size: side,
            child: const SizedBox(
              width: 88,
              height: 56,
              child: HorizonArc(progress: 0.5, height: 56),
            ),
          ),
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
