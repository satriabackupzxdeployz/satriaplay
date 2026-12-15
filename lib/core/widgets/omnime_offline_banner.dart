import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../network/network_status_provider.dart';
import '../services/device_controls_service.dart';
import '../theme/omnime_colors.dart';
import 'liquid_glass.dart';

/// Reference-counted suppression for the floating offline banner (e.g. while
/// watching a local offline MP4 or browsing the offline Downloads screen).
/// Any screen increments on enter and decrements on dispose so nested routes
/// (Downloads -> Offline Player -> Back to Downloads) keep the banner hidden.
final suppressOfflineBannerCountProvider = StateProvider<int>((ref) => 0);

/// Global floating iOS 26 Liquid Glass connectivity indicator mounted above all
/// routes. Clearly notifies the user when the device has no internet connection
/// (`Anda tidak terhubung ke internet`) with one-tap retry & offline Downloads access.
class OmnimeOfflineBanner extends ConsumerStatefulWidget {
  const OmnimeOfflineBanner({super.key});

  @override
  ConsumerState<OmnimeOfflineBanner> createState() =>
      _OmnimeOfflineBannerState();
}

class _OmnimeOfflineBannerState extends ConsumerState<OmnimeOfflineBanner> {
  bool _minimized = false;

  void _openDownloads() {
    HapticFeedback.lightImpact();
    setState(() => _minimized = true);
    ref.read(goRouterProvider).push('/downloads');
  }

  Future<void> _retryConnection() async {
    HapticFeedback.lightImpact();
    await ref.read(networkStatusProvider.notifier).recheck();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(networkStatusProvider);
    final suppressed = ref.watch(suppressOfflineBannerCountProvider) > 0;
    ref.listen<bool>(isOfflineProvider, (prev, next) {
      if (prev == false && next == true && _minimized) {
        setState(() => _minimized = false);
      }
    });

    if ((!status.isOffline || suppressed) && !status.justReconnected) {
      return const SizedBox.shrink();
    }

    return ValueListenableBuilder<bool>(
      valueListenable: DeviceControlsService.inSystemPipMode,
      builder: (context, inSystemPip, _) {
        if (inSystemPip) return const SizedBox.shrink();

        final topInset = MediaQuery.of(context).padding.top;

        return Positioned(
          top: topInset + 10,
          left: 14,
          right: 14,
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: status.justReconnected
                  ? Center(
                      key: const ValueKey<String>('net_reconnected_pill'),
                      child: LiquidGlassSurface(
                        borderRadius: BorderRadius.circular(9999),
                        blurSigma: 8.0,
                        tintAlpha: 0.56,
                        tintColor: const Color(0xCC0C221A),
                        borderWidth: 1.2,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.wifi,
                              size: 15,
                              color: OmnimeColors.successEmerald,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Kembali terhubung ke internet',
                              style: TextStyle(
                                color: OmnimeColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _minimized
                      ? Center(
                          key: const ValueKey<String>('net_offline_compact'),
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _minimized = false);
                            },
                            child: LiquidGlassSurface(
                              borderRadius: BorderRadius.circular(9999),
                              blurSigma: 8.0,
                              tintAlpha: 0.62,
                              tintColor: const Color(0xCC211018),
                              borderWidth: 1.2,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.wifi_off,
                                    size: 14,
                                    color: OmnimeColors.dangerText,
                                  ),
                                  SizedBox(width: 7),
                                  Text(
                                    'Tidak ada koneksi internet',
                                    style: TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : Center(
                          key: const ValueKey<String>('net_offline_expanded'),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: LiquidGlassSurface(
                              borderRadius: BorderRadius.circular(22),
                              blurSigma: 10.0,
                              refraction: 0.85,
                              dispersion: 0.55,
                              tintAlpha: 0.64,
                              tintColor: const Color(0xCC180F17),
                              borderWidth: 1.25,
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 12, 12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: OmnimeColors.errorCrimson
                                              .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                          border: Border.all(
                                            color: OmnimeColors.errorCrimson
                                                .withValues(alpha: 0.36),
                                          ),
                                        ),
                                        child: const Center(
                                          child: Icon(
                                            LucideIcons.wifi_off,
                                            size: 16,
                                            color: OmnimeColors.dangerText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Anda tidak terhubung ke internet',
                                              style: TextStyle(
                                                color:
                                                    OmnimeColors.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'Periksa Wi-Fi atau data seluler, atau putar episode di Daftar Unduhan.',
                                              style: TextStyle(
                                                color:
                                                    OmnimeColors.textSecondary,
                                                fontSize: 11.5,
                                                height: 1.35,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _minimized = true);
                                        },
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.08),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              LucideIcons.chevron_up,
                                              size: 14,
                                              color:
                                                  OmnimeColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 34,
                                          child: FilledButton.icon(
                                            onPressed: status.isChecking
                                                ? null
                                                : _retryConnection,
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  OmnimeColors.primaryBlue,
                                              foregroundColor: Colors.white,
                                              shape: const StadiumBorder(),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                            ),
                                            icon: status.isChecking
                                                ? const SizedBox(
                                                    width: 13,
                                                    height: 13,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Icon(
                                                    LucideIcons.refresh_cw,
                                                    size: 13,
                                                  ),
                                            label: Text(
                                              status.isChecking
                                                  ? 'Memeriksa...'
                                                  : 'Coba Lagi',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: SizedBox(
                                          height: 34,
                                          child: OutlinedButton.icon(
                                            onPressed: _openDownloads,
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor: Colors.white
                                                  .withValues(alpha: 0.07),
                                              foregroundColor:
                                                  OmnimeColors.textPrimary,
                                              side: BorderSide(
                                                color: Colors.white
                                                    .withValues(alpha: 0.14),
                                              ),
                                              shape: const StadiumBorder(),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                            ),
                                            icon: const Icon(
                                              LucideIcons.download,
                                              size: 13,
                                              color: OmnimeColors.accentBlue,
                                            ),
                                            label: const Text(
                                              'Buka Unduhan',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
            ),
          ),
        );
      },
    );
  }
}
