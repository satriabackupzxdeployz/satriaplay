import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DefaultVideoQuality {
  auto('Auto', 'Sesuaikan otomatis dengan kecepatan jaringan', null),
  p1080('1080p', 'Full HD · Tajam untuk layar besar & Wi-Fi', 1080),
  p720('720p', 'HD · Seimbang antara kualitas dan kuota', 720),
  p480('480p', 'SD · Hemat kuota seluler', 480),
  p360('360p', 'Ultra hemat · Lancar di jaringan lambat', 360);

  const DefaultVideoQuality(
    this.label,
    this.description,
    this.targetHeight,
  );

  final String label;
  final String description;
  final int? targetHeight;

  static DefaultVideoQuality fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw || v.label == raw) return v;
    }
    return DefaultVideoQuality.auto;
  }
}

enum ScheduleTimezoneOption {
  wib('WIB · UTC+7', 'Waktu Indonesia Barat (Jakarta, Bandung, Surabaya)', 'WIB', 0),
  wita('WITA · UTC+8', 'Waktu Indonesia Tengah (Bali, Makassar, Balikpapan)', 'WITA', 1),
  wit('WIT · UTC+9', 'Waktu Indonesia Timur (Jayapura, Ambon)', 'WIT', 2),
  jst('JST · UTC+9', 'Waktu Tayang Jepang (Tokyo)', 'JST', 2);

  const ScheduleTimezoneOption(
    this.label,
    this.description,
    this.shortCode,
    this.hourOffsetFromWib,
  );

  final String label;
  final String description;
  final String shortCode;
  final int hourOffsetFromWib;

  static ScheduleTimezoneOption fromName(String? raw) {
    for (final v in values) {
      if (v.name == raw || v.label == raw) return v;
    }
    return ScheduleTimezoneOption.wib;
  }
}

class AppSettingsState {
  const AppSettingsState({
    this.defaultQuality = DefaultVideoQuality.auto,
    this.autoNextEpisode = true,
    this.wifiOnlyDownload = true,
    this.timezone = ScheduleTimezoneOption.wib,
  });

  final DefaultVideoQuality defaultQuality;
  final bool autoNextEpisode;
  final bool wifiOnlyDownload;
  final ScheduleTimezoneOption timezone;

  AppSettingsState copyWith({
    DefaultVideoQuality? defaultQuality,
    bool? autoNextEpisode,
    bool? wifiOnlyDownload,
    ScheduleTimezoneOption? timezone,
  }) {
    return AppSettingsState(
      defaultQuality: defaultQuality ?? this.defaultQuality,
      autoNextEpisode: autoNextEpisode ?? this.autoNextEpisode,
      wifiOnlyDownload: wifiOnlyDownload ?? this.wifiOnlyDownload,
      timezone: timezone ?? this.timezone,
    );
  }
}

/// Persistent preferences controller for `15 / Pengaturan Aplikasi - Omnime`.
class AppSettingsNotifier extends Notifier<AppSettingsState> {
  static const String _keyQuality = 'omnime_pref_default_quality_v1';
  static const String _keyAutoNext = 'omnime_pref_auto_next_v1';
  static const String _keyWifiOnly = 'omnime_pref_wifi_only_dl_v1';
  static const String _keyTimezone = 'omnime_pref_timezone_v1';

  @override
  AppSettingsState build() {
    unawaited(_hydrate());
    return const AppSettingsState();
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final quality = DefaultVideoQuality.fromName(prefs.getString(_keyQuality));
      final autoNext = prefs.getBool(_keyAutoNext) ?? true;
      final wifiOnly = prefs.getBool(_keyWifiOnly) ?? true;
      final tz = ScheduleTimezoneOption.fromName(prefs.getString(_keyTimezone));
      state = AppSettingsState(
        defaultQuality: quality,
        autoNextEpisode: autoNext,
        wifiOnlyDownload: wifiOnly,
        timezone: tz,
      );
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }

  Future<void> setDefaultQuality(DefaultVideoQuality quality) async {
    state = state.copyWith(defaultQuality: quality);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyQuality, quality.name);
    } catch (_) {}
  }

  Future<void> setAutoNextEpisode(bool enabled) async {
    state = state.copyWith(autoNextEpisode: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAutoNext, enabled);
    } catch (_) {}
  }

  Future<void> setWifiOnlyDownload(bool enabled) async {
    state = state.copyWith(wifiOnlyDownload: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyWifiOnly, enabled);
    } catch (_) {}
  }

  Future<void> setTimezone(ScheduleTimezoneOption tz) async {
    state = state.copyWith(timezone: tz);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyTimezone, tz.name);
    } catch (_) {}
  }

  Future<void> resetAllPreferences() async {
    state = const AppSettingsState();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyQuality);
      await prefs.remove(_keyAutoNext);
      await prefs.remove(_keyWifiOnly);
      await prefs.remove(_keyTimezone);
    } catch (_) {}
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);
