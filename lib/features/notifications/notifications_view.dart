import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/anime_models.dart';
import '../../core/services/system_notification_service.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/omnime_artwork.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_refresh_pill.dart';
import '../../core/widgets/omnime_shimmer.dart';
import '../../core/widgets/omnime_toast.dart';
import '../detail/anime_detail_screen.dart';
import '../home/providers/home_providers.dart';
import 'models/notification_item.dart';
import 'providers/notifications_providers.dart';

/// Notifications tab backed by live releases, today's schedule, newly added
/// movies, persistent read state, unread counters, and pull-to-refresh.
class NotificationsView extends ConsumerStatefulWidget {
  const NotificationsView({
    super.key,
    required this.onOpenScheduleTab,
    required this.onOpenMoviesTab,
    this.isActive = true,
  });

  final VoidCallback onOpenScheduleTab;
  final VoidCallback onOpenMoviesTab;
  final bool isActive;

  @override
  ConsumerState<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends ConsumerState<NotificationsView> {
  static const double _refreshTriggerOffset = 68.0;

  final ValueNotifier<double> _pullOffset = ValueNotifier<double>(0.0);
  bool _manualRefreshing = false;
  bool _isPointerDown = false;
  bool _armedToRefresh = false;
  bool _promptedPermissionThisSession = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_syncUnreadToAndroidTray(requestIfNeeded: true));
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant NotificationsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      unawaited(_syncUnreadToAndroidTray(requestIfNeeded: true));
    }
  }

  @override
  void dispose() {
    _pullOffset.dispose();
    super.dispose();
  }

  static String _subTextFor(NotificationCategory category) {
    switch (category) {
      case NotificationCategory.episodeRelease:
        return 'Episode Baru';
      case NotificationCategory.scheduleReminder:
        return 'Jadwal Tayang';
      case NotificationCategory.movieAdded:
        return 'Movie Baru';
    }
  }

  Future<void> _syncUnreadToAndroidTray({
    bool requestIfNeeded = false,
  }) async {
    final reminderEnabled = ref.read(releaseReminderEnabledProvider);
    if (!reminderEnabled) return;
    var permitted = await SystemNotificationService.hasPermission();
    if (!permitted && requestIfNeeded && !_promptedPermissionThisSession) {
      _promptedPermissionThisSession = true;
      permitted = await SystemNotificationService.requestPermission();
    }
    if (!permitted || !mounted) return;
    await NotificationTraySync.syncUnseenToday(
      repo: ref.read(omnifyRepositoryProvider),
      items: ref.read(notificationItemsProvider),
      reminderEnabled: true,
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_manualRefreshing || notification.depth != 0) return false;
    final pixels = notification.metrics.pixels;

    if (notification is ScrollUpdateNotification) {
      final overscroll = pixels < 0 ? (-pixels).clamp(0.0, 140.0) : 0.0;
      if (overscroll != _pullOffset.value) {
        _pullOffset.value = overscroll;
      }
      if (_isPointerDown) {
        if (overscroll >= _refreshTriggerOffset && !_armedToRefresh) {
          _armedToRefresh = true;
          HapticFeedback.mediumImpact();
        } else if (overscroll < _refreshTriggerOffset * 0.72) {
          _armedToRefresh = false;
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_isPointerDown && !_manualRefreshing) {
        _pullOffset.value = 0.0;
      }
    }
    return false;
  }

  void _handlePointerUpOrCancel() {
    _isPointerDown = false;
    final shouldRefresh = _armedToRefresh && !_manualRefreshing;
    _armedToRefresh = false;
    if (shouldRefresh) {
      _refreshNotifications();
    }
  }

  Future<void> _refreshNotifications() async {
    if (_manualRefreshing) return;
    setState(() => _manualRefreshing = true);
    _pullOffset.value = 0.0;

    try {
      await Future.wait<void>([
        ref.read(homeFeedProvider.notifier).forceRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
      unawaited(_syncUnreadToAndroidTray(requestIfNeeded: true));
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _manualRefreshing = false);
      }
    }
  }

  void _openAnimeDetail(AnimeItem item) {
    if (item.id.trim().isEmpty) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/anime/${Uri.encodeComponent(item.id)}', extra: item);
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(
            animeId: item.id,
            seedItem: item,
          ),
        ),
      );
    }
  }

  void _handleTapNotification(SatriaPlayNotificationItem item) {
    HapticFeedback.lightImpact();
    ref.read(notificationReadIdsProvider.notifier).markRead(item.id);

    if (item.category == NotificationCategory.scheduleReminder) {
      widget.onOpenScheduleTab();
      return;
    }

    final anime = item.animeItem;
    if (anime != null && anime.id.trim().isNotEmpty) {
      _openAnimeDetail(anime);
      return;
    }

    if (item.category == NotificationCategory.movieAdded) {
      widget.onOpenMoviesTab();
    }
  }

  void _handleMarkAllRead(List<SatriaPlayNotificationItem> items) {
    final unreadIds =
        items.where((e) => e.isUnread).map((e) => e.id).toList(growable: false);
    if (unreadIds.isEmpty) return;

    HapticFeedback.selectionClick();
    ref.read(notificationReadIdsProvider.notifier).markAllRead(unreadIds);
    unawaited(SystemNotificationService.cancelAll());

    showSatriaPlayToast(
      context,
      message: 'Semua notifikasi ditandai dibaca',
      icon: LucideIcons.check_check,
      tone: SatriaPlayToastTone.success,
    );
  }

  Future<void> _handleToggleReminder(
    bool nextValue,
    List<SatriaPlayNotificationItem> items,
  ) async {
    HapticFeedback.selectionClick();

    if (!nextValue) {
      await ref.read(releaseReminderEnabledProvider.notifier).setEnabled(false);
      await SystemNotificationService.cancelAll();
      if (!mounted) return;
      showSatriaPlayToast(
        context,
        message: 'Pengingat rilis episode dimatikan',
        icon: LucideIcons.bell_off,
        tone: SatriaPlayToastTone.info,
      );
      return;
    }

    final granted = await SystemNotificationService.requestPermission();
    if (!mounted) return;

    if (!granted) {
      await ref.read(releaseReminderEnabledProvider.notifier).setEnabled(false);
      if (!mounted) return;
      showSatriaPlayToast(
        context,
        message: 'Izin notifikasi HP belum diaktifkan',
        subtitle: 'Aktifkan izin notifikasi Omnime di Pengaturan Android.',
        icon: LucideIcons.bell_off,
        tone: SatriaPlayToastTone.warning,
      );
      return;
    }

    await ref.read(releaseReminderEnabledProvider.notifier).setEnabled(true);

    // Send a real Android heads-up status bar notification for the latest item
    final latestItem = items.cast<SatriaPlayNotificationItem?>().firstWhere(
          (e) => e != null && e.isToday,
          orElse: () => items.isNotEmpty ? items.first : null,
        );
    if (latestItem != null) {
      final repo = ref.read(omnifyRepositoryProvider);
      unawaited(() async {
        final bannerUrl =
            await NotificationTraySync.resolveBannerUrl(repo, latestItem);
        final animeId = latestItem.animeItem?.id.trim() ?? '';
        await SystemNotificationService.showNotification(
          stableKey: latestItem.id,
          title: latestItem.title,
          body: latestItem.body,
          subText: _subTextFor(latestItem.category),
          posterUrl: latestItem.posterUrl,
          bannerUrl: bannerUrl,
          route: animeId.isNotEmpty
              ? '/anime/${Uri.encodeComponent(animeId)}'
              : null,
          force: true,
        );
      }());
    }

    if (!mounted) return;
    showSatriaPlayToast(
      context,
      message: 'Pengingat rilis episode aktif',
      subtitle: 'Notifikasi episode baru akan muncul di bar atas HP.',
      icon: LucideIcons.bell_ring,
      tone: SatriaPlayToastTone.accent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    final feedAsync = ref.watch(homeFeedProvider);
    final selectedFilter = ref.watch(selectedNotificationFilterProvider);
    final allItems = ref.watch(notificationItemsProvider);
    final reminderEnabled = ref.watch(releaseReminderEnabledProvider);

    final filteredItems = allItems
        .where((item) => item.matchesFilter(selectedFilter))
        .toList(growable: false);
    final todayItems =
        filteredItems.where((e) => e.isToday).toList(growable: false);
    final earlierItems =
        filteredItems.where((e) => !e.isToday).toList(growable: false);

    final totalUnreadAll = allItems.where((e) => e.isUnread).length;
    final todayUnreadCount = todayItems.where((e) => e.isUnread).length;

    return Listener(
      onPointerDown: (_) => _isPointerDown = true,
      onPointerUp: (_) => _handlePointerUpOrCancel(),
      onPointerCancel: (_) => _handlePointerUpOrCancel(),
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: Stack(
          children: [
            CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // Clearance below the pinned top navigation bar
                SliverToBoxAdapter(
                  child: SizedBox(height: topInset + 66),
                ),

                // Section 1: Filter Capsule (Semua | Episode Baru | Jadwal Tayang)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: _NotificationFilterCapsule(
                      selected: selectedFilter,
                      onSelect: (tab) {
                        if (tab == selectedFilter) return;
                        HapticFeedback.selectionClick();
                        ref
                            .read(selectedNotificationFilterProvider.notifier)
                            .state = tab;
                      },
                    ),
                  ),
                ),

                // Body content / Skeleton / Empty state
                if (!feedAsync.hasValue && feedAsync.isLoading)
                  const SliverToBoxAdapter(
                    child: SatriaPlayNotificationsBodySkeleton(),
                  )
                else if (filteredItems.isEmpty)
                  SliverToBoxAdapter(
                    child: _NotificationsEmptyCard(
                      filter: selectedFilter,
                      onReset: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(selectedNotificationFilterProvider.notifier)
                            .state = NotificationFilterTab.all;
                      },
                    ),
                  )
                else ...[
                  // Section 2: Hari Ini
                  if (todayItems.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Hari Ini',
                                  style: TextStyle(
                                    color: SatriaPlayColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    height: 20 / 16,
                                  ),
                                ),
                                Text(
                                  todayUnreadCount > 0
                                      ? '$todayUnreadCount belum dibaca'
                                      : 'Semua sudah dibaca',
                                  style: TextStyle(
                                    color: todayUnreadCount > 0
                                        ? SatriaPlayColors.accentBlue
                                        : SatriaPlayColors.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    height: 16 / 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _GroupedNotificationCard(
                              items: todayItems,
                              isTodayGroup: true,
                              onTapItem: _handleTapNotification,
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Section 3: Kemarin & Sebelumnya
                  if (earlierItems.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Kemarin & Sebelumnya',
                              style: TextStyle(
                                color: SatriaPlayColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 20 / 16,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _GroupedNotificationCard(
                              items: earlierItems,
                              isTodayGroup: false,
                              onTapItem: _handleTapNotification,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],

                // Section 4: Pengingat Rilis Episode Toggle Card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _ReleaseReminderToggleCard(
                      enabled: reminderEnabled,
                      onChanged: (next) => _handleToggleReminder(next, allItems),
                    ),
                  ),
                ),

                // Bottom breathing room above floating Liquid Glass dock
                SliverToBoxAdapter(
                  child: SizedBox(height: bottomInset + 114),
                ),
              ],
            ),

            // Top header scroll fade
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topInset + 64,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.76, 1.0],
                      colors: [
                        SatriaPlayColors.obsidian.withValues(alpha: 0.98),
                        SatriaPlayColors.obsidian.withValues(alpha: 0.92),
                        SatriaPlayColors.obsidian.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Pinned top navigation bar
            Positioned(
              top: topInset + 10,
              left: 0,
              right: 0,
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Notifikasi',
                      style: TextStyle(
                        color: SatriaPlayColors.textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        height: 34 / 28,
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: totalUnreadAll > 0
                          ? () => _handleMarkAllRead(allItems)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Tandai dibaca',
                          style: TextStyle(
                            color: totalUnreadAll > 0
                                ? SatriaPlayColors.accentBlue
                                : const Color(0xFF6B758A),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 16 / 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // iOS 26 Liquid Glass Pull-to-Refresh Pill
            SatriaPlayRefreshGlassPill(
              pullOffsetListenable: _pullOffset,
              triggerOffset: _refreshTriggerOffset,
              isRefreshing: _manualRefreshing,
            ),
          ],
        ),
      ),
    );
  }
}

/// 3-slot filter capsule (`Semua`, `Episode Baru`, `Jadwal Tayang`).
class _NotificationFilterCapsule extends StatelessWidget {
  const _NotificationFilterCapsule({
    required this.selected,
    required this.onSelect,
  });

  final NotificationFilterTab selected;
  final ValueChanged<NotificationFilterTab> onSelect;

  @override
  Widget build(BuildContext context) {
    const tabs = NotificationFilterTab.values;
    final selectedIndex = tabs.indexOf(selected).clamp(0, tabs.length - 1);

    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: SatriaPlayColors.surfaceCard,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / tabs.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                left: selectedIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: SatriaPlayColors.primaryBlue,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              Row(
                children: tabs.map((tab) {
                  final active = tab == selected;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(tab),
                      child: Center(
                        child: Text(
                          tab.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active
                                ? SatriaPlayColors.textPrimary
                                : SatriaPlayColors.textMuted,
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w500,
                            height: 15 / 12,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Grouped notification list card for `Hari Ini` and `Kemarin`.
class _GroupedNotificationCard extends StatelessWidget {
  const _GroupedNotificationCard({
    required this.items,
    required this.isTodayGroup,
    required this.onTapItem,
  });

  final List<SatriaPlayNotificationItem> items;
  final bool isTodayGroup;
  final ValueChanged<SatriaPlayNotificationItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final double rowHeight = isTodayGroup ? 84 : 80;
    final double posterWidth = isTodayGroup ? 80 : 78;
    final double borderAlpha = isTodayGroup ? 0.08 : 0.07;
    final double dividerAlpha = isTodayGroup ? 0.07 : 0.062;

    return Container(
      decoration: BoxDecoration(
        color: SatriaPlayColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: borderAlpha),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List<Widget>.generate(items.length, (index) {
          final item = items[index];
          final showPlayButton = isTodayGroup &&
              item.category == NotificationCategory.episodeRelease;
          final highlightPlay =
              showPlayButton && item.isPrimaryAction && item.isUnread;
          final timeIsBlue = item.isUnread &&
              item.category == NotificationCategory.episodeRelease;

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => onTapItem(item),
                child: SizedBox(
                  height: rowHeight,
                  child: Row(
                    children: [
                      // Left Poster Wrap with signature Poster Edge Dissolve into #131620
                      SizedBox(
                        width: posterWidth,
                        height: rowHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: SatriaPlayColors.surfaceElevated,
                              child: SatriaPlayArtwork(
                                imageUrl: item.posterUrl,
                                assetPath: item.assetPoster,
                                fit: BoxFit.cover,
                              ),
                            ),
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    stops: const [0.0, 0.45, 0.80, 1.0],
                                    colors: [
                                      SatriaPlayColors.surfaceCard
                                          .withValues(alpha: 0.0),
                                      SatriaPlayColors.surfaceCard
                                          .withValues(alpha: 0.50),
                                      SatriaPlayColors.surfaceCard
                                          .withValues(alpha: 0.92),
                                      SatriaPlayColors.surfaceCard,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Center Info Stack
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (item.isUnread) ...[
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(
                                        color: SatriaPlayColors.primaryBlue,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: item.isUnread
                                            ? SatriaPlayColors.textPrimary
                                            : const Color(0xFFD6DCE8),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        height: 17 / 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.body,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isTodayGroup
                                      ? const Color(0xFFB8C0D0)
                                      : SatriaPlayColors.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  height: 16 / 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.timeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: timeIsBlue
                                      ? SatriaPlayColors.accentBlue
                                      : (isTodayGroup
                                          ? SatriaPlayColors.textMuted
                                          : const Color(0xFF6B758A)),
                                  fontSize: 11,
                                  fontWeight: isTodayGroup
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                  height: 14 / 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Right Action (Play CTA for Today Episodes, Chevron for Schedule/Earlier)
                      if (showPlayButton)
                        Container(
                          width: 32,
                          height: 32,
                          margin: const EdgeInsets.only(right: 14),
                          decoration: BoxDecoration(
                            color: highlightPlay
                                ? SatriaPlayColors.primaryBlue
                                : SatriaPlayColors.surfaceElevated,
                            shape: BoxShape.circle,
                            border: highlightPlay
                                ? null
                                : Border.all(
                                    color: Colors.white.withValues(alpha: 0.10),
                                  ),
                          ),
                          child: const Center(
                            child: SatriaPlayPlayIcon(size: 9.5),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Text(
                            '›',
                            style: TextStyle(
                              color: isTodayGroup
                                  ? SatriaPlayColors.textMuted
                                  : const Color(0xFF6B758A),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (index < items.length - 1)
                Padding(
                  padding: EdgeInsets.only(left: posterWidth, right: 14),
                  child: Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: dividerAlpha),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

/// Release reminder toggle card.
class _ReleaseReminderToggleCard extends StatelessWidget {
  const _ReleaseReminderToggleCard({
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!enabled),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: SatriaPlayColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengingat Rilis Episode',
                    style: TextStyle(
                      color: SatriaPlayColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 17 / 13.5,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Kirim notifikasi saat anime tersimpan tayang',
                    style: TextStyle(
                      color: SatriaPlayColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      height: 15 / 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // iOS 26 Toggle Switch (50x30, radius 9999, 24x24 white thumb)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              width: 50,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: enabled
                    ? SatriaPlayColors.primaryBlue
                    : const Color(0xFF262C3E),
                borderRadius: BorderRadius.circular(9999),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                alignment:
                    enabled ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 4,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationsEmptyCard extends StatelessWidget {
  const _NotificationsEmptyCard({
    required this.filter,
    required this.onReset,
  });

  final NotificationFilterTab filter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final bool isFiltered = filter != NotificationFilterTab.all;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
        decoration: BoxDecoration(
          color: SatriaPlayColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: SatriaPlayColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: const Icon(
                LucideIcons.bell,
                size: 22,
                color: SatriaPlayColors.accentBlue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isFiltered
                  ? 'Belum Ada Notifikasi ${filter.label}'
                  : 'Belum Ada Notifikasi Baru',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SatriaPlayColors.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isFiltered
                  ? 'Coba pindah ke tab Semua atau tarik ke bawah untuk menyegarkan pembaruan.'
                  : 'Pembaruan episode baru dan pengingat jadwal tayang bakal muncul otomatis di sini.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SatriaPlayColors.textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
            if (isFiltered) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onReset,
                style: FilledButton.styleFrom(
                  backgroundColor: SatriaPlayColors.primaryBlue,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                child: const Text(
                  'Tampilkan Semua',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
