import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable snapshot of VPN / Proxy / traffic-capture detection.
@immutable
class NetworkSecurityStatus {
  const NetworkSecurityStatus({
    this.isBlocked = false,
    this.isVpnDetected = false,
    this.isProxyDetected = false,
    this.vpnDetail = '',
    this.proxyDetail = '',
    this.checking = false,
  });

  static const NetworkSecurityStatus safe = NetworkSecurityStatus();

  final bool isBlocked;
  final bool isVpnDetected;
  final bool isProxyDetected;
  final String vpnDetail;
  final String proxyDetail;
  final bool checking;

  String get title {
    if (isVpnDetected && isProxyDetected) {
      return 'Matikan VPN dan proxy dulu';
    }
    if (isVpnDetected) {
      return 'Matikan VPN dulu';
    }
    if (isProxyDetected) {
      return 'Matikan proxy jaringan dulu';
    }
    return 'Koneksi normal';
  }

  String get message {
    if (isVpnDetected && isProxyDetected) {
      return 'SatriaPlay butuh koneksi langsung dari Wi-Fi atau data seluler. Nonaktifkan VPN dan pengaturan proxy di perangkatmu, lalu coba lagi.';
    }
    if (isVpnDetected) {
      return 'SatriaPlay butuh koneksi langsung dari Wi-Fi atau data seluler. Matikan aplikasi VPN yang sedang aktif di perangkatmu, lalu coba lagi.';
    }
    if (isProxyDetected) {
      return 'SatriaPlay butuh koneksi langsung tanpa perantara jaringan. Nonaktifkan proxy di pengaturan Wi-Fi perangkatmu, lalu coba lagi.';
    }
    return 'Koneksi langsung aktif.';
  }

  NetworkSecurityStatus copyWith({
    bool? isBlocked,
    bool? isVpnDetected,
    bool? isProxyDetected,
    String? vpnDetail,
    String? proxyDetail,
    bool? checking,
  }) {
    return NetworkSecurityStatus(
      isBlocked: isBlocked ?? this.isBlocked,
      isVpnDetected: isVpnDetected ?? this.isVpnDetected,
      isProxyDetected: isProxyDetected ?? this.isProxyDetected,
      vpnDetail: vpnDetail ?? this.vpnDetail,
      proxyDetail: proxyDetail ?? this.proxyDetail,
      checking: checking ?? this.checking,
    );
  }

  factory NetworkSecurityStatus.fromMap(Map<Object?, Object?> raw) {
    final vpn = raw['isVpnDetected'] == true;
    final proxy = raw['isProxyDetected'] == true;
    final blocked = raw['isBlocked'] == true || vpn || proxy;
    return NetworkSecurityStatus(
      isBlocked: blocked,
      isVpnDetected: vpn,
      isProxyDetected: proxy,
      vpnDetail: raw['vpnDetail']?.toString().trim() ?? '',
      proxyDetail: raw['proxyDetail']?.toString().trim() ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NetworkSecurityStatus &&
            other.isBlocked == isBlocked &&
            other.isVpnDetected == isVpnDetected &&
            other.isProxyDetected == isProxyDetected &&
            other.vpnDetail == vpnDetail &&
            other.proxyDetail == proxyDetail &&
            other.checking == checking;
  }

  @override
  int get hashCode => Object.hash(
        isBlocked,
        isVpnDetected,
        isProxyDetected,
        vpnDetail,
        proxyDetail,
        checking,
      );
}

/// Thrown when an outbound HTTP/API/Stream request is rejected because an active
/// VPN, HTTP/SOCKS proxy, or packet capture tunnel (e.g. Reqable) is detected.
class NetworkSecurityBlockedException implements Exception {
  const NetworkSecurityBlockedException(this.status);

  final NetworkSecurityStatus status;

  @override
  String toString() => 'NetworkSecurityBlockedException(${status.title})';
}

/// Global [HttpOverrides] that forces every Dart [HttpClient] to connect
/// strictly `DIRECT` (bypassing any OS HTTP/HTTPS proxy) and preserves strict
/// system TLS certificate verification (never allowing untrusted MITM CAs).
class OmnimeSecureHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (_) => 'DIRECT';
    return client;
  }
}

/// Native Android bridge for real-time Anti-VPN and Anti-Proxy enforcement.
abstract final class NetworkSecurityService {
  static const MethodChannel _channel =
      MethodChannel('com.omnifylabs.anime.app/network_security');

  static final ValueNotifier<NetworkSecurityStatus> liveStatus =
      ValueNotifier<NetworkSecurityStatus>(NetworkSecurityStatus.safe);

  static bool _handlerAttached = false;
  static DateTime? _lastCheckedAt;
  static NetworkSecurityStatus? _testOverride;
  static bool? _firestoreNetworkDisabled;

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Cuts off Firebase Firestore's native gRPC/Cronet transport whenever VPN
  /// or Proxy is active so background Firestore sync cannot bypass Dart guards.
  static Future<void> syncFirestoreNetworkState(bool blocked) async {
    if (Firebase.apps.isEmpty) return;
    if (_firestoreNetworkDisabled == blocked) return;
    _firestoreNetworkDisabled = blocked;
    try {
      if (blocked) {
        await FirebaseFirestore.instance.disableNetwork();
      } else {
        await FirebaseFirestore.instance.enableNetwork();
      }
    } catch (_) {}
  }

  @visibleForTesting
  static void setTestOverride(NetworkSecurityStatus? status) {
    _testOverride = status;
    liveStatus.value = status ?? NetworkSecurityStatus.safe;
  }

  static void ensureInitialized() {
    if (_handlerAttached || !isAndroid) return;
    _handlerAttached = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSecurityStatusChanged' && call.arguments is Map) {
        final parsed = NetworkSecurityStatus.fromMap(
          call.arguments as Map<Object?, Object?>,
        );
        _lastCheckedAt = DateTime.now();
        unawaited(syncFirestoreNetworkState(parsed.isBlocked));
        if (liveStatus.value != parsed) {
          liveStatus.value = parsed;
        }
      }
    });
  }

  /// Inspects active VPN / Proxy signals via native Android `NetworkSecurityGuard`.
  /// Safely returns [NetworkSecurityStatus.safe] on non-Android or headless tests.
  static Future<NetworkSecurityStatus> checkNow() async {
    if (_testOverride != null) {
      liveStatus.value = _testOverride!;
      return _testOverride!;
    }
    if (!isAndroid) {
      liveStatus.value = NetworkSecurityStatus.safe;
      return NetworkSecurityStatus.safe;
    }
    ensureInitialized();
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'checkNetworkSecurity',
      );
      final parsed = raw != null
          ? NetworkSecurityStatus.fromMap(raw)
          : NetworkSecurityStatus.safe;
      _lastCheckedAt = DateTime.now();
      unawaited(syncFirestoreNetworkState(parsed.isBlocked));
      liveStatus.value = parsed;
      return parsed;
    } on MissingPluginException {
      return NetworkSecurityStatus.safe;
    } catch (_) {
      return liveStatus.value;
    }
  }

  /// Fast pre-flight check invoked before every Dio request and video stream load.
  /// Reuses a fresh check within 1.5s unless already blocked or [force] is true.
  static Future<NetworkSecurityStatus> ensureSafe({bool force = false}) async {
    if (_testOverride != null) {
      return _testOverride!;
    }
    if (!isAndroid) return NetworkSecurityStatus.safe;
    final last = _lastCheckedAt;
    if (!force &&
        !liveStatus.value.isBlocked &&
        last != null &&
        DateTime.now().difference(last) < const Duration(milliseconds: 1500)) {
      return liveStatus.value;
    }
    return checkNow();
  }
}

class NetworkSecurityNotifier extends StateNotifier<NetworkSecurityStatus> {
  NetworkSecurityNotifier() : super(NetworkSecurityService.liveStatus.value) {
    NetworkSecurityService.ensureInitialized();
    NetworkSecurityService.liveStatus.addListener(_syncFromService);
    unawaited(recheck(silent: true));
  }

  void _syncFromService() {
    if (!mounted) return;
    final next = NetworkSecurityService.liveStatus.value;
    if (state != next) {
      state = next;
    }
  }

  Future<void> recheck({bool silent = false}) async {
    if (!silent && mounted) {
      state = state.copyWith(checking: true);
    }
    final next = await NetworkSecurityService.checkNow();
    if (!mounted) return;
    state = next.copyWith(checking: false);
  }

  @override
  void dispose() {
    NetworkSecurityService.liveStatus.removeListener(_syncFromService);
    super.dispose();
  }
}

final networkSecurityProvider =
    StateNotifierProvider<NetworkSecurityNotifier, NetworkSecurityStatus>(
  (ref) => NetworkSecurityNotifier(),
);

final isNetworkSecurityBlockedProvider = Provider<bool>(
  (ref) => ref.watch(networkSecurityProvider.select((s) => s.isBlocked)),
);
