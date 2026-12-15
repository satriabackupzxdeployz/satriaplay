import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/auth/auth_service.dart';
import '../../core/services/system_notification_service.dart';
import '../../core/theme/omnime_colors.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/widgets/omnime_icons.dart';
import '../../core/widgets/omnime_toast.dart';
import '../auth/widgets/permissions_setup_sheet.dart';
import '../auth/widgets/terms_privacy_sheet.dart';
import '../movies/movies_view.dart';
import '../notifications/models/notification_item.dart';
import '../notifications/notifications_view.dart';
import '../notifications/providers/notifications_providers.dart';
import '../profile/profile_view.dart';
import '../schedule/schedule_view.dart';
import '../search/search_anime_screen.dart';
import 'providers/home_providers.dart';
import 'widgets/home_discover_view.dart';

/// Root navigation shell hosting Discover, Schedule, Movies, Notifications, and Profile tabs.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @visibleForTesting
  static bool suppressFirstRunOnboarding = false;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _selectedTab = 0;
  Timer? _setupTimer;
  bool _ranFirstRunCheck = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncNotificationsNow();
      _scheduleFirstRunOnboarding();
    });
  }

  @override
  void dispose() {
    _setupTimer?.cancel();
    _setupTimer = null;
    super.dispose();
  }

  void _syncNotificationsNow() {
    if (!mounted) return;
    final items = ref.read(notificationItemsProvider);
    final reminderEnabled = ref.read(releaseReminderEnabledProvider);
    unawaited(
      NotificationTraySync.syncUnseenToday(
        repo: ref.read(omnifyRepositoryProvider),
        items: items,
        reminderEnabled: reminderEnabled,
      ),
    );
  }

  void _scheduleFirstRunOnboarding() {
    if (_ranFirstRunCheck || HomeShell.suppressFirstRunOnboarding) return;
    _ranFirstRunCheck = true;
    _setupTimer?.cancel();
    _setupTimer = Timer(const Duration(milliseconds: 360), () {
      if (mounted) {
        unawaited(_runFirstRunOnboarding());
      }
    });
  }

  Future<void> _runFirstRunOnboarding() async {
    if (!mounted || HomeShell.suppressFirstRunOnboarding) return;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    if (!mounted) return;

    final tosAccepted = prefs.getBool(kOmnimeTosAcceptedKey) ?? false;
    if (!tosAccepted) {
      await showTermsAndPrivacySheet(context);
      if (!mounted) return;
    }

    final permPrompted = prefs.getBool(kOmnimePermissionsPromptedKey) ?? false;
    final notifPermitted = await SystemNotificationService.hasPermission();
    if (!mounted) return;

    if (!permPrompted || !notifPermitted) {
      final grantedNow = await showPostLoginPermissionsSheet(context);
      if (!mounted) return;
      if (grantedNow) {
        await ref.read(releaseReminderEnabledProvider.notifier).setEnabled(true);
        _syncNotificationsNow();
        if (mounted) {
          showOmnimeToast(
            context,
            message: 'Izin notifikasi & penyimpanan aktif',
            subtitle: 'Update episode baru & unduhan offline siap berjalan.',
            icon: LucideIcons.bell_ring,
            tone: OmnimeToastTone.success,
          );
        }
      }
    }
  }

  static List<_DockNavItem> _buildDockItems({required bool hasUnreadNotif}) => [
        const _DockNavItem(label: 'Home', iconType: OmnimeNavIconType.home),
        const _DockNavItem(
          label: 'Jadwal',
          iconType: OmnimeNavIconType.schedule,
        ),
        const _DockNavItem(label: 'Movie', iconType: OmnimeNavIconType.movie),
        _DockNavItem(
          label: 'Notif',
          iconType: OmnimeNavIconType.notif,
          hasUnreadDot: hasUnreadNotif,
        ),
        const _DockNavItem(
          label: 'Profile',
          iconType: OmnimeNavIconType.profile,
        ),
      ];

  void _openSearchScreen() {
    HapticFeedback.lightImpact();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/search');
    } else {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const SearchAnimeScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Automatically push newly arrived episode releases whenever notificationItems
    // or reminder setting updates across any tab or pull-to-refresh.
    ref.listen<List<OmnimeNotificationItem>>(
      notificationItemsProvider,
      (_, nextItems) {
        unawaited(
          NotificationTraySync.syncUnseenToday(
            repo: ref.read(omnifyRepositoryProvider),
            items: nextItems,
            reminderEnabled: ref.read(releaseReminderEnabledProvider),
          ),
        );
      },
    );
    ref.listen<bool>(
      releaseReminderEnabledProvider,
      (_, enabled) {
        if (enabled) {
          _syncNotificationsNow();
        }
      },
    );

    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final unreadNotifCount = ref.watch(unreadNotificationCountProvider);
    final dockItems = _buildDockItems(hasUnreadNotif: unreadNotifCount > 0);

    return Scaffold(
      backgroundColor: OmnimeColors.obsidian,
      body: Stack(
        children: [
          _AnimatedTabViewport(
            selectedIndex: _selectedTab,
            children: [
              HomeDiscoverView(
                onOpenScheduleTab: () => _selectTab(1),
                onOpenMoviesTab: () => _selectTab(2),
              ),
              const ScheduleView(),
              const MoviesView(),
              NotificationsView(
                isActive: _selectedTab == 3,
                onOpenScheduleTab: () => _selectTab(1),
                onOpenMoviesTab: () => _selectTab(2),
              ),
              ProfileView(
                onRequestLogout: () => _showLogoutSheet(context),
              ),
            ],
          ),
          // Bottom edge vignette behind the floating navigation dock.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: bottomPadding + 98,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      OmnimeColors.obsidian.withValues(alpha: 0.0),
                      OmnimeColors.obsidian.withValues(alpha: 0.84),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: bottomPadding + 14,
            child: Row(
              children: [
                Expanded(
                  child: _LiquidGlassNavDock(
                    items: dockItems,
                    selectedIndex: _selectedTab,
                    onSelect: _selectTab,
                  ),
                ),
                const SizedBox(width: 8),
                _LiquidGlassSearchIsland(onTap: _openSearchScreen),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _selectTab(int index) {
    if (index == _selectedTab) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedTab = index);
  }

  void _showLogoutSheet(BuildContext context) {
    final user = ref.read(authServiceProvider).currentUser;
    final email = user?.email ?? 'Akun Google aktif';

    showOmnimeGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OmnimeGlassSheetGrabber(),
              const SizedBox(height: 12),
              OmnimeGlassSheetHeader(
                title: 'Keluar dari SatriaPlay?',
                subtitle: email,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Watchlist dan riwayat tontonanmu tetap aman tersimpan di akun Google. Kamu bisa masuk kembali kapan saja sekali ketuk.',
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                        color: OmnimeColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.06),
                        foregroundColor: OmnimeColors.textPrimary,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await ref.read(authServiceProvider).signOut();
                        if (!context.mounted) return;
                        context.go('/onboarding');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: OmnimeColors.errorCrimson,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Ya, Keluar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Preserves each tab's scroll state during directional transitions (`380ms`),
/// keeping inactive tabs `Offstage` to avoid GPU overdraw and duplicate semantics.
class _AnimatedTabViewport extends StatefulWidget {
  const _AnimatedTabViewport({
    required this.selectedIndex,
    required this.children,
  });

  final int selectedIndex;
  final List<Widget> children;

  @override
  State<_AnimatedTabViewport> createState() => _AnimatedTabViewportState();
}

class _AnimatedTabViewportState extends State<_AnimatedTabViewport>
    with SingleTickerProviderStateMixin {
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final AnimationController _controller;
  int? _exitingIndex;
  double _direction = 1.0; // +1 moving right, -1 moving left

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _exitingIndex != null) {
          setState(() => _exitingIndex = null);
        }
      });
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _direction = widget.selectedIndex > oldWidget.selectedIndex ? 1.0 : -1.0;
      _exitingIndex = oldWidget.selectedIndex;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _motionCurve.transform(_controller.value);
        return Stack(
          fit: StackFit.expand,
          children: List<Widget>.generate(widget.children.length, (i) {
            final isSelected = i == widget.selectedIndex;
            final isExiting = i == _exitingIndex && !isSelected;
            final offstage = !isSelected && !isExiting;
            final opacity = isSelected ? t : (isExiting ? 1.0 - t : 0.0);
            final dx = isSelected
                ? (1.0 - t) * 34.0 * _direction
                : (isExiting ? -t * 28.0 * _direction : 0.0);

            return Offstage(
              offstage: offstage,
              child: IgnorePointer(
                ignoring: !isSelected,
                child: TickerMode(
                  enabled: isSelected || isExiting,
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: widget.children[i],
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Interactive GPU iOS 26 Liquid Glass Tab Capsule (`909` + `4294969366`):
/// - Balanced horizontal capsule (`height: 44px`, `width: slotWidth + 8px`)
///   with mathematically invariant 0.0px centering and concentric 4px edge margin
/// - Real `SpringSimulation` fluid slide + smooth single-arc glide stretch
/// - Continuous finger-drag scrubbing + haptic tick per tab
class _LiquidGlassNavDock extends StatefulWidget {
  const _LiquidGlassNavDock({
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<_DockNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  State<_LiquidGlassNavDock> createState() => _LiquidGlassNavDockState();
}

class _LiquidGlassNavDockState extends State<_LiquidGlassNavDock>
    with TickerProviderStateMixin {
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const double _tabsInsetX = 8.0;
  static const double _extraLensWidth = 8.0;
  // Apple iOS 26 fluid molten glass glide (visibly smooth ~430ms sweep + cushion)
  static final SpringDescription _lensSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 155.0,
    ratio: 0.90,
  );

  late final AnimationController _posController;
  late final AnimationController _glideSwellController;
  bool _isDragging = false;
  int? _lastHoverIndex;
  double _capsuleWidth = 320.0;

  @override
  void initState() {
    super.initState();
    _posController = AnimationController.unbounded(
      vsync: this,
      value: widget.selectedIndex.toDouble(),
    );
    _glideSwellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
  }

  @override
  void didUpdateWidget(covariant _LiquidGlassNavDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex && !_isDragging) {
      _springTo(widget.selectedIndex.toDouble());
      _glideSwellController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _posController.dispose();
    _glideSwellController.dispose();
    super.dispose();
  }

  void _springTo(double target, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      _lensSpring,
      _posController.value,
      target,
      velocity,
    );
    _posController.animateWith(simulation);
  }

  int get _visualIndex =>
      _posController.value.round().clamp(0, widget.items.length - 1);

  void _updateDrag(double localDx) {
    final tabsWidth = _capsuleWidth - (_tabsInsetX * 2);
    if (tabsWidth <= 0) return;
    final count = widget.items.length;
    final slotWidth = tabsWidth / count;
    final rawIndex = ((localDx - _tabsInsetX) / slotWidth) - 0.5;
    final clamped = rawIndex.clamp(0.0, (count - 1).toDouble());
    final hovered = clamped.round().clamp(0, count - 1);
    if (hovered != _lastHoverIndex) {
      _lastHoverIndex = hovered;
      HapticFeedback.selectionClick();
    }
    _posController.stop();
    _posController.value = clamped;
    if (!_isDragging) {
      setState(() => _isDragging = true);
    }
  }

  void _finishDrag(double primaryVelocityPx) {
    final target = _visualIndex;
    final tabsWidth = _capsuleWidth - (_tabsInsetX * 2);
    final slotWidth = tabsWidth > 0 ? tabsWidth / widget.items.length : 60.0;
    final tabVel = (primaryVelocityPx / slotWidth).clamp(-4.0, 4.0);
    setState(() {
      _isDragging = false;
      _lastHoverIndex = null;
    });
    _springTo(target.toDouble(), velocity: tabVel);
    widget.onSelect(target);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;

    return AnimatedScale(
      duration: const Duration(milliseconds: 220),
      curve: _motionCurve,
      scale: _isDragging ? 1.018 : 1.0,
      child: GestureDetector(
        onHorizontalDragStart: (d) => _updateDrag(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => _updateDrag(d.localPosition.dx),
        onHorizontalDragEnd: (d) => _finishDrag(d.primaryVelocity ?? 0.0),
        onHorizontalDragCancel: () => _finishDrag(0.0),
        child: SizedBox(
          height: 54,
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(9999),
            blurSigma: 4.5,
            refraction: 0.9,
            dispersion: 0.6,
            tintAlpha: 0.24,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _capsuleWidth = constraints.maxWidth;
                final tabsWidth =
                    (constraints.maxWidth - (_tabsInsetX * 2)).clamp(1.0, 9999.0);
                final slotWidth = tabsWidth / count;
                final baseLensWidth = slotWidth + _extraLensWidth;

                return AnimatedBuilder(
                  animation: Listenable.merge([
                    _posController,
                    _glideSwellController,
                  ]),
                  builder: (context, _) {
                    final pos = _posController.value
                        .clamp(0.0, (count - 1).toDouble());
                    // Smooth single-arc liquid glide elongation (zero jitter, zero wobble)
                    final arc = math.sin(
                      math.pi *
                          Curves.easeInOut.transform(
                            _glideSwellController.value,
                          ),
                    );
                    final stretch = _isDragging ? 0.08 : (arc * 0.16);
                    final lensWidth = (baseLensWidth * (1.0 + stretch))
                        .clamp(baseLensWidth, constraints.maxWidth - 8.0);
                    final centerX = _tabsInsetX + (pos + 0.5) * slotWidth;
                    final lensLeft = (centerX - lensWidth / 2)
                        .clamp(4.0, constraints.maxWidth - lensWidth - 4.0);
                    final activeTab = _visualIndex;
                    final highlightGlow = _isDragging || arc > 0.12;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: lensLeft,
                          top: 5,
                          bottom: 5,
                          width: lensWidth,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 320),
                            curve: _motionCurve,
                            scale: _isDragging
                                ? 1.055
                                : (arc > 0.12 ? 1.03 : 1.0),
                            child: LiquidGlassActiveLens(
                              borderRadius: BorderRadius.circular(22),
                              isPressed: highlightGlow,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _tabsInsetX,
                          ),
                          child: Row(
                            children: List.generate(count, (index) {
                              final item = widget.items[index];
                              final selected = index == activeTab;
                              return Expanded(
                                child: _DockButton(
                                  item: item,
                                  selected: selected,
                                  magnify: selected && _isDragging,
                                  onTap: () => widget.onSelect(index),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassSearchIsland extends StatefulWidget {
  const _LiquidGlassSearchIsland({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_LiquidGlassSearchIsland> createState() =>
      _LiquidGlassSearchIslandState();
}

class _LiquidGlassSearchIslandState extends State<_LiquidGlassSearchIsland> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
        scale: _pressed ? 1.09 : 1.0,
        child: SizedBox(
          width: 54,
          height: 54,
          child: LiquidGlassSurface(
            borderRadius: BorderRadius.circular(9999),
            blurSigma: 4.5,
            refraction: 0.9,
            dispersion: 0.6,
            tintAlpha: 0.24,
            child: const Center(
              child: OmnimeSearchIcon(size: 19),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockNavItem {
  const _DockNavItem({
    required this.label,
    required this.iconType,
    this.hasUnreadDot = false,
  });

  final String label;
  final OmnimeNavIconType iconType;
  final bool hasUnreadDot;
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.item,
    required this.selected,
    required this.magnify,
    required this.onTap,
  });

  final _DockNavItem item;
  final bool selected;
  final bool magnify;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedScale(
          duration: const Duration(milliseconds: 320),
          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
          scale: magnify ? 1.07 : (selected ? 1.03 : 1.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OmnimeNavIcon(
                type: item.iconType,
                active: selected,
                size: 19,
                showUnreadDot: item.hasUnreadDot,
              ),
              const SizedBox(height: 1.5),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFE0E8F5),
                  fontSize: selected ? 10.0 : 9.8,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  height: 1.1,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
