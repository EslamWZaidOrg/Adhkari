import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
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

  void _finish() {
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(onboarded: true));
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final last = _step == _steps - 1;
    final (title, body, child) = switch (_step) {
      0 => (l10n.introFontTitle, l10n.introFontBody, const FontSizeEditor()),
      1 => (
        l10n.introRemindersTitle,
        l10n.introRemindersBody,
        const ReminderEditor(),
      ),
      _ => (
        l10n.introReadyTitle,
        l10n.introReadyBody,
        const Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          child: HorizonArc(progress: 0.5),
        ),
      ),
    };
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
                child: ListView(
                  key: ValueKey(_step),
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.all(
                        AppSpacing.screenMargin,
                      ),
                      child: Column(
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.unit),
                          Text(
                            body,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    child,
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.all(
                  AppSpacing.screenMargin,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: last ? _finish : () => setState(() => _step++),
                    child: Text(last ? l10n.start : l10n.next),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
