import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/player/providers/player_providers.dart';
import '../security/network_security_guard.dart';
import '../theme/omnime_colors.dart';
import 'liquid_glass.dart';

/// Bottom-anchored iOS 26 dark frosted glass blocker mounted above all routes.
/// Pauses playback and holds network access while VPN or Proxy is active,
/// using calm typography and plain everyday Indonesian copy.
class NetworkSecurityShield extends ConsumerWidget {
  const NetworkSecurityShield({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<bool>(isNetworkSecurityBlockedProvider, (prev, blocked) {
      if (blocked) {
        ref.read(floatingPipProvider.notifier).pauseIfPlaying();
      }
    });

    final status = ref.watch(networkSecurityProvider);
    if (!status.isBlocked) return const SizedBox.shrink();

    final detectedItems = <String>[
      if (status.isVpnDetected) 'VPN sedang aktif',
      if (status.isProxyDetected) 'Proxy Wi-Fi sedang aktif',
    ];

    return Positioned.fill(
      child: PopScope(
        canPop: false,
        child: Material(
          color: Colors.black.withValues(alpha: 0.62),
          child: OmnimeGlassSheetFrame(
            maxWidth: 460,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OmnimeGlassSheetGrabber(),
                  const SizedBox(height: 18),
                  const Text(
                    'KONEKSI DIJEDA',
                    style: TextStyle(
                      color: OmnimeColors.accentBlue,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    status.title,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.35,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status.message,
                    style: const TextStyle(
                      color: Color(0xFFB3BDCE),
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                  if (detectedItems.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.055),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.09),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(
                          detectedItems.length,
                          (i) => Padding(
                            padding: EdgeInsets.only(
                              bottom: i < detectedItems.length - 1 ? 8 : 0,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: OmnimeColors.warningAmber,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    detectedItems[i],
                                    style: const TextStyle(
                                      color: OmnimeColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const Text(
                                  'Aktif',
                                  style: TextStyle(
                                    color: Color(0xFF9EA8BC),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: status.checking
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              ref
                                  .read(networkSecurityProvider.notifier)
                                  .recheck();
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: OmnimeColors.primaryBlue,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      child: status.checking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Coba Lagi',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
