import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// [child] while [feature] is on; else the short reason the owner gave.
class FeatureGate extends ConsumerWidget {
  const FeatureGate(this.feature, {required this.child, super.key});

  final RemoteFeature feature;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(remoteSwitchProvider(feature));
    if (state.on) return child;
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final reason = state.reason(language);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ExcludeSemantics(
                  child: Medallion(child: Icon(AppIcons.clock)),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.remoteOff,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    reason,
                    textAlign: TextAlign.center,
                    textDirection: language == 'en' && state.reasonEn.isNotEmpty
                        ? TextDirection.ltr
                        : TextDirection.rtl,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
