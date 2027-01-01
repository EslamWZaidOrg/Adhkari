import 'dart:async';

import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/online_library/library_widgets.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/features/settings/settings_screen.dart'
    show supportNumber;
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The whole library: pictures or articles, by category.
class OnlineLibraryScreen extends ConsumerStatefulWidget {
  const OnlineLibraryScreen({super.key});

  @override
  ConsumerState<OnlineLibraryScreen> createState() =>
      _OnlineLibraryScreenState();
}

class _OnlineLibraryScreenState extends ConsumerState<OnlineLibraryScreen> {
  LibraryKind _kind = LibraryKind.image;
  String? _category;

  final _search = TextEditingController();

  /// What is searched for, once the typing paused.
  String _query = '';
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _typing?.cancel();
    final query = text.trim();
    if (query.isEmpty) return setState(() => _query = '');
    _typing = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _query = query);
    });
  }

  /// Kept while another list loads, so that the chips do not jump.
  List<LibraryCategory> _categories = const [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = (kind: _kind, category: _category);
    final feed = ref.watch(libraryFeedProvider(query));
    final notifier = ref.read(libraryFeedProvider(query).notifier);
    if (feed.categories.isNotEmpty) _categories = feed.categories;
    final number = MediaQuery.sizeOf(context).width;
    final columns = number >= 600 ? 3 : (hasLargeText(context) ? 1 : 2);

    final canAdd = ref.watch(
      remoteSwitchProvider(RemoteFeature.submissions).select((s) => s.on),
    );

    return BackFallback(
      location: AppRoutes.home,
      title: l10n.olibTitle,
      actions: [
        if (canAdd)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.onlineAdd),
              icon: const Icon(AppIcons.add, size: AppIconSize.inline),
              label: Text(l10n.olibAdd),
            ),
          ),
      ],
      body: RefreshIndicator(
        onRefresh: notifier.refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (scroll) {
            // Not again by itself after it failed: a button asks for that.
            if (_query.isEmpty &&
                scroll.metrics.extentAfter < 600 &&
                feed.next != null &&
                feed.problem == null) {
              unawaited(notifier.loadMore());
            }
            return false;
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.screenMargin,
                  vertical: AppSpacing.unit,
                ),
                sliver: SliverList.list(
                  children: [
                    AppSearchField(
                      controller: _search,
                      hint: l10n.olibSearch,
                      clearTooltip: l10n.olibSearchClear,
                      onChanged: _typed,
                    ),
                    if (_query.isEmpty) ...[
                      const SizedBox(height: AppSpacing.unit),
                      ChoiceBar<LibraryKind>(
                        choices: [
                          (
                            value: LibraryKind.image,
                            label: l10n.olibImages,
                            icon: null,
                          ),
                          (
                            value: LibraryKind.article,
                            label: l10n.olibArticles,
                            icon: null,
                          ),
                        ],
                        selected: _kind,
                        onSelected: (kind) => setState(() => _kind = kind),
                      ),
                      if (_categories.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.unit),
                        _Categories(
                          _categories,
                          selected: _category,
                          onSelected: (id) => setState(() => _category = id),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              if (_query.isEmpty)
                ..._list(context, l10n, feed, notifier, columns)
              else
                ..._found(l10n, columns),
              const SliverPadding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screenMargin,
                  16,
                  AppSpacing.screenMargin,
                  0,
                ),
                sliver: SliverToBoxAdapter(child: _Join()),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 24 + MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pictures and articles of every section that hold the words searched for.
  List<Widget> _found(AppLocalizations l10n, int columns) {
    final found = ref.watch(librarySearchProvider(_query));
    const margin = EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.screenMargin,
    );
    final items = found.value ?? const <LibraryItem>[];
    if (items.isEmpty) {
      return [
        SliverPadding(
          padding: margin,
          sliver: SliverToBoxAdapter(
            child: found.isLoading
                ? LibraryNotice(l10n.olibLoading, icon: AppIcons.busy)
                : found.hasError
                ? LibraryNotice(l10n.olibOffline, icon: AppIcons.blocked)
                : LibraryNotice(l10n.olibSearchNone, icon: AppIcons.search),
          ),
        ),
      ];
    }
    final pictures = [
      for (final item in items)
        if (item.kind == LibraryKind.image) item,
    ];
    final articles = [
      for (final item in items)
        if (item.kind == LibraryKind.article) item,
    ];
    return [
      SliverPadding(
        padding: margin.add(const EdgeInsets.only(top: AppSpacing.unit)),
        sliver: SliverList.separated(
          itemCount: articles.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => ArticleRow(articles[i]),
        ),
      ),
      if (pictures.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin - 6,
            12,
            AppSpacing.screenMargin - 6,
            0,
          ),
          sliver: _Staggered(pictures, columns),
        ),
    ];
  }

  List<Widget> _list(
    BuildContext context,
    AppLocalizations l10n,
    LibraryFeed feed,
    LibraryFeedNotifier notifier,
    int columns,
  ) {
    const margin = EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.screenMargin,
    );
    Widget box(Widget child) => SliverPadding(
      padding: margin,
      sliver: SliverToBoxAdapter(child: child),
    );
    final retry = OutlinedButton.icon(
      onPressed: notifier.refresh,
      icon: const Icon(AppIcons.refresh),
      label: Text(l10n.olibRetry),
    );
    final link = ref.watch(storeLinkProvider);
    final update = link == null
        ? null
        : FilledButton(
            onPressed: () => ref.read(platformProvider).openLink(link).ignore(),
            child: Text(l10n.olibGetUpdate),
          );

    if (feed.problem == LibraryProblem.tooOld) {
      return [
        box(
          LibraryNotice(l10n.olibTooOld, icon: AppIcons.info, action: update),
        ),
      ];
    }
    if (feed.items.isEmpty) {
      return [
        box(
          feed.loading
              ? LibraryNotice(l10n.olibLoading, icon: AppIcons.busy)
              : switch (feed.problem) {
                  null => LibraryNotice(
                    _category == null ? l10n.olibEmpty : l10n.olibEmptyHere,
                    icon: AppIcons.quranDuas,
                  ),
                  LibraryProblem.offline => LibraryNotice(
                    l10n.olibOffline,
                    icon: AppIcons.blocked,
                    action: retry,
                  ),
                  _ => LibraryNotice(
                    l10n.olibError,
                    icon: AppIcons.info,
                    action: retry,
                  ),
                },
        ),
      ];
    }
    // What the phone keeps is shown as it is, without a word about where from.
    return [
      SliverPadding(
        // The columns of pictures bring half of their gap with them.
        padding: _kind == LibraryKind.article
            ? margin
            : const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenMargin - 6,
              ),
        sliver: _kind == LibraryKind.article
            ? SliverList.separated(
                itemCount: feed.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => ArticleRow(feed.items[i]),
              )
            : _Staggered(feed.items, columns),
      ),
      if (feed.loadingMore)
        box(LibraryNotice(l10n.olibLoading, icon: AppIcons.busy))
      else if (feed.next != null && feed.problem != null)
        box(
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton(
              onPressed: notifier.loadMore,
              child: Text(l10n.olibMore),
            ),
          ),
        ),
    ];
  }
}

/// Asks who wants to take part to write to the owner on WhatsApp.
class _Join extends ConsumerWidget {
  const _Join();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    // As it is dialled inside Egypt, and kept left to right in Arabic.
    final number = '\u{2066}0${supportNumber.substring(2)}\u{2069}';
    Future<void> write() async {
      final messenger = ScaffoldMessenger.of(context);
      final opened = await ref
          .read(platformProvider)
          .openLink(
            Uri.https('wa.me', '/$supportNumber', {
              'text': l10n.olibJoinMessage,
            }).toString(),
          );
      if (!opened) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.supportFailed('+$supportNumber'))),
        );
      }
    }

    return ListGroup(
      children: [
        ListTile(
          contentPadding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: const Icon(AppIcons.share),
          title: Text(l10n.olibJoinTitle, style: theme.bodyLarge),
          subtitle: Text(l10n.olibJoinNote(number), style: theme.bodySmall),
          onTap: write,
        ),
      ],
    );
  }
}

/// "All" and the categories that have something in them.
class _Categories extends StatelessWidget {
  const _Categories(
    this.categories, {
    required this.selected,
    required this.onSelected,
  });

  final List<LibraryCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget chip(String label, String? id) => Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
      child: ChoiceChip(
        label: Text(label, textDirection: libraryDirection(label)),
        selected: selected == id,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => onSelected(id),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(l10n.olibAll, null),
          for (final category in categories)
            chip(category.name(l10n.localeName), category.id),
        ],
      ),
    );
  }
}

/// Every picture in its own shape, each new one under the shortest column.
class _Staggered extends StatelessWidget {
  const _Staggered(this.items, this.columns);

  final List<LibraryItem> items;
  final int columns;

  /// Very tall and very wide pictures are framed, so that none takes over.
  static double aspectOf(LibraryItem item) =>
      (item.preview?.aspect ?? 1).clamp(0.56, 1.8);

  @override
  Widget build(BuildContext context) {
    final lists = [for (var i = 0; i < columns; i++) <LibraryItem>[]];
    final heights = List.filled(columns, 0.0);
    for (final item in items) {
      var shortest = 0;
      for (var i = 1; i < columns; i++) {
        if (heights[i] < heights[shortest]) shortest = i;
      }
      lists[shortest].add(item);
      // The picture by its width, and some room for the title.
      heights[shortest] += 1 / aspectOf(item) + 0.3;
    }
    // The group lays its columns from the left in both directions.
    final ordered = Directionality.of(context) == TextDirection.rtl
        ? lists.reversed
        : lists;
    return SliverCrossAxisGroup(
      slivers: [
        for (final column in ordered)
          SliverCrossAxisExpanded(
            flex: 1,
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              sliver: SliverList.builder(
                itemCount: column.length,
                itemBuilder: (context, row) => Padding(
                  key: ValueKey(column[row].id),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _Tile(column[row]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.item);

  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.medium);
    final image = item.preview;
    return Semantics(
      container: true,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: () => openLibraryItem(context, item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: _Staggered.aspectOf(item),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.backgroundAlt,
                    borderRadius: radius,
                  ),
                  foregroundDecoration: BoxDecoration(
                    border: Border.all(color: colors.border),
                    borderRadius: radius,
                  ),
                  // The whole picture, never cut.
                  child: image == null
                      ? null
                      : LibraryPicture(image, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 6),
              ServerText(
                item.title,
                style: Theme.of(context).textTheme.labelLarge,
                maxLines: 2,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A calm sign, a sentence and at most one button.
class LibraryNotice extends StatelessWidget {
  const LibraryNotice(this.text, {required this.icon, this.action, super.key});

  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        IconTile(icon, size: 64),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}
