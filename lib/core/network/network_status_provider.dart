import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NetworkStatusState {
  const NetworkStatusState({
    this.isOnline = true,
    this.isChecking = false,
    this.justReconnected = false,
  });

  final bool isOnline;
  final bool isChecking;
  final bool justReconnected;

  bool get isOffline => !isOnline;

  NetworkStatusState copyWith({
    bool? isOnline,
    bool? isChecking,
    bool? justReconnected,
  }) {
    return NetworkStatusState(
      isOnline: isOnline ?? this.isOnline,
      isChecking: isChecking ?? this.isChecking,
      justReconnected: justReconnected ?? this.justReconnected,
    );
  }
}

/// Real-time device network connectivity state backed by `connectivity_plus`.
/// Defaults safely to online in headless widget tests when no platform channel is bound.
class NetworkStatusNotifier extends Notifier<NetworkStatusState> {
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _reconnectedTimer;
  bool _disposed = false;

  static bool hasActiveConnection(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  NetworkStatusState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _sub?.cancel();
      _sub = null;
      _reconnectedTimer?.cancel();
      _reconnectedTimer = null;
    });

    unawaited(_initConnectivity());
    return const NetworkStatusState();
  }

  Future<void> _initConnectivity() async {
    try {
      final connectivity = Connectivity();
      final initial = await connectivity.checkConnectivity();
      if (_disposed) return;
      _applyOnline(hasActiveConnection(initial), allowReconnectedToast: false);

      _sub = connectivity.onConnectivityChanged.listen(
        (results) {
          if (_disposed) return;
          _applyOnline(
            hasActiveConnection(results),
            allowReconnectedToast: true,
          );
        },
        onError: (_) {},
      );
    } catch (_) {
      // Safe no-op in headless widget tests without platform connectivity channel.
    }
  }

  void _applyOnline(bool online, {required bool allowReconnectedToast}) {
    final wasOffline = state.isOffline;
    if (online && wasOffline && allowReconnectedToast) {
      _reconnectedTimer?.cancel();
      state = state.copyWith(
        isOnline: true,
        isChecking: false,
        justReconnected: true,
      );
      _reconnectedTimer = Timer(const Duration(milliseconds: 2600), () {
        if (!_disposed && state.justReconnected) {
          state = state.copyWith(justReconnected: false);
        }
      });
      return;
    }

    if (!online) {
      _reconnectedTimer?.cancel();
      _reconnectedTimer = null;
      state = state.copyWith(
        isOnline: false,
        isChecking: false,
        justReconnected: false,
      );
      return;
    }

    if (state.isOnline != online || state.isChecking) {
      state = state.copyWith(
        isOnline: online,
        isChecking: false,
      );
    }
  }

  Future<bool> recheck() async {
    if (_disposed) return state.isOnline;
    state = state.copyWith(isChecking: true);
    try {
      final results = await Connectivity().checkConnectivity();
      if (_disposed) return state.isOnline;
      final online = hasActiveConnection(results);
      _applyOnline(online, allowReconnectedToast: true);
      return online;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(isChecking: false);
      }
      return state.isOnline;
    }
  }
}

final networkStatusProvider =
    NotifierProvider<NetworkStatusNotifier, NetworkStatusState>(
  NetworkStatusNotifier.new,
);

final isOfflineProvider = Provider<bool>((ref) {
  return ref.watch(networkStatusProvider.select((s) => s.isOffline));
});
