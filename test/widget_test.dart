import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omnime/app.dart';
import 'package:omnime/core/auth/auth_service.dart';
import 'package:omnime/core/data/home_cache_store.dart';
import 'package:omnime/core/data/omnify_repository.dart';
import 'package:omnime/core/models/anime_detail_models.dart';
import 'package:omnime/core/models/anime_models.dart';
import 'package:omnime/core/models/user_profile_models.dart';
import 'package:omnime/core/network/network_status_provider.dart';
import 'package:omnime/core/network/omnify_api_client.dart';
import 'package:omnime/core/security/network_security_guard.dart';
import 'package:omnime/core/theme/omnime_theme.dart';
import 'package:omnime/core/services/device_controls_service.dart';
import 'package:omnime/core/widgets/liquid_glass.dart';
import 'package:omnime/core/widgets/network_security_shield.dart';
import 'package:omnime/core/widgets/omnime_artwork.dart';
import 'package:omnime/core/widgets/omnime_offline_banner.dart';
import 'package:omnime/core/widgets/omnime_logogram.dart';
import 'package:omnime/core/widgets/omnime_refresh_pill.dart';
import 'package:omnime/core/widgets/omnime_shimmer.dart';
import 'package:omnime/features/auth/onboarding_login_screen.dart';
import 'package:omnime/features/auth/onboarding_slide_screen.dart';
import 'package:omnime/features/auth/welcome_splash_screen.dart';
import 'package:omnime/features/catalog/catalog_filter_screen.dart';
import 'package:omnime/features/detail/anime_detail_screen.dart';
import 'package:omnime/features/detail/providers/anime_detail_provider.dart';
import 'package:omnime/features/donghua/donghua_catalog_screen.dart';
import 'package:omnime/features/downloads/downloads_screen.dart';
import 'package:omnime/features/downloads/live_notif_preview_screen.dart';
import 'package:omnime/features/downloads/providers/downloads_providers.dart';
import 'package:omnime/features/home/home_shell.dart';
import 'package:omnime/features/home/widgets/home_discover_view.dart';
import 'package:omnime/features/latest/latest_episodes_screen.dart';
import 'package:omnime/features/movies/movies_view.dart';
import 'package:omnime/features/notifications/notifications_view.dart';
import 'package:omnime/features/player/models/stream_models.dart';
import 'package:omnime/features/player/providers/player_providers.dart';
import 'package:omnime/features/player/stream_player_screen.dart';
import 'package:omnime/features/player/widgets/floating_pip_overlay.dart';
import 'package:omnime/features/player/widgets/player_overlays.dart';
import 'package:omnime/features/player/widgets/player_stage_huds.dart';
import 'package:omnime/features/profile/profile_view.dart';
import 'package:omnime/features/profile/providers/profile_providers.dart';
import 'package:omnime/features/schedule/schedule_view.dart';
import 'package:omnime/features/schedule/widgets/schedule_preview_sheet.dart';
import 'package:omnime/features/search/providers/search_providers.dart';
import 'package:omnime/features/search/search_anime_screen.dart';
import 'package:omnime/features/settings/app_settings_screen.dart';
import 'package:omnime/features/settings/providers/settings_providers.dart';
import 'package:omnime/features/trending/trending_popular_screen.dart';
import 'package:omnime/features/upcoming/upcoming_anime_screen.dart';

void main() {
  testWidgets('OmnimeLogogram paints cleanly for outline and filled states',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              OmnimeLogogram(size: 48, strokeProgress: 0.7, fillProgress: 0.0),
              OmnimeLogogram(size: 64, strokeProgress: 0.0, fillProgress: 1.0),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(OmnimeLogogram), findsNWidgets(2));
  });

  testWidgets('OmnimeApp opens directly on Google Onboarding without Dev Mode',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: OmnimeApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke SatriaPlay'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Dev Mode (Lewati Login)'), findsNothing);
  });

  testWidgets('OnboardingSlideScreen supports full swipe into Welcome and Home',
      (tester) async {
    final testRouter = GoRouter(
      initialLocation: '/slide',
      routes: [
        GoRoute(
          path: '/slide',
          builder: (_, _) => const OnboardingSlideScreen(),
        ),
        GoRoute(
          path: '/welcome',
          builder: (_, _) => const WelcomeSplashScreen(),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const HomeShell(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: OmnimeTheme.dark(),
          routerConfig: testRouter,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Geser untuk mulai'), findsOneWidget);

    // Halfway swipe (~50%) must spring back and NOT prematurely enter Welcome.
    await tester.drag(
      find.byIcon(Icons.keyboard_double_arrow_right_rounded),
      const Offset(340, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Geser untuk mulai'), findsOneWidget);
    expect(find.text('Welcome to SatriaPlay'), findsNothing);

    // Full swipe to the right edge smoothly locks in and enters Welcome.
    await tester.drag(
      find.byIcon(Icons.keyboard_double_arrow_right_rounded),
      const Offset(720, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Welcome to SatriaPlay'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    expect(find.text('Trending Minggu Ini'), findsOneWidget);
  });

  testWidgets('OnboardingLoginScreen opens Ketentuan & Privasi modal sheet',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const OnboardingLoginScreen(),
        ),
      ),
    );

    expect(
      find.text(
        'Riwayat nonton dan daftar simpanmu bakal ikut tersimpan di akun Google.',
      ),
      findsOneWidget,
    );
    expect(find.text('Firebase Siap'), findsNothing);

    await tester.tap(find.text('Ketentuan & Privasi'));
    await tester.pumpAndSettle();

    expect(find.text('1. Data akun & sinkronisasi'), findsOneWidget);
    expect(find.text('Setuju'), findsOneWidget);
  });

  testWidgets('OnboardingSlideScreen renders Figcraft Swipe CTA copy',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const OnboardingSlideScreen(),
        ),
      ),
    );

    expect(find.text('Akun sudah siap,\nyuk mulai nonton'), findsOneWidget);
    expect(find.text('Geser untuk mulai'), findsOneWidget);
  });

  testWidgets('HomeShell renders all 8 Figcraft Home sections & Profile cleanly',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Jadwal'), findsOneWidget);
    expect(find.text('Movie'), findsOneWidget);
    expect(find.text('Notif'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Populer #1 · ONA'), findsOneWidget);
    expect(find.text('Trending Minggu Ini'), findsOneWidget);
    expect(find.text('Phase 1 UI'), findsNothing);

    final scrollView = find.byType(CustomScrollView);
    await tester.scrollUntilVisible(
      find.text('Episode Terbaru'),
      300,
      scrollable: find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Episode Terbaru'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Donghua Pilihan'),
      300,
      scrollable: find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Donghua Pilihan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Spotlight Movie'),
      300,
      scrollable: find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Spotlight Movie'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Segera Tayang'),
      300,
      scrollable: find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Segera Tayang'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Jadwal Tayang'),
      300,
      scrollable: find.descendant(of: scrollView, matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Jadwal Tayang'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Lanjutkan Menonton'), findsOneWidget);
    expect(find.text('Daftar Tersimpan'), findsOneWidget);
    expect(find.text('Tersinkronisasi'), findsNothing);
    expect(find.text('Tes Koneksi API (JWKS)'), findsNothing);
    expect(find.text('Status Integrasi'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('AKUN & SESI'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('AKUN & SESI'), findsOneWidget);
  });

  test('HomeFeedData serializes and restores cleanly for SWR cache', () {
    const sample = HomeFeedData(
      heroItems: [
        AnimeItem(
          id: 'jojo-sbr',
          title: 'JoJo: Steel Ball Run',
          posterUrl: 'https://premium.omnifylabs.sbs/proxy/image/abc',
          rating: '9.0',
          type: 'ONA',
          status: 'Ongoing',
          genres: ['Action', 'Adventure'],
          views: 88400,
          favorites: 3700,
          currentEpisode: 12,
          heroBadgeLabel: 'Terbaru · ONA',
        ),
      ],
      trendingWeekly: [],
      latestEpisodes: [],
      donghua: [],
      movies: [],
      upcoming: [],
      todaySchedule: ScheduleDayGroup(
        daySlug: 'minggu',
        dayLabel: 'Minggu',
        items: [
          ScheduleItem(
            id: 'sched-1',
            title: 'Anime Test',
            posterUrl: 'https://premium.omnifylabs.sbs/proxy/image/xyz',
            airTime: 'Jam 21:00 WIB',
            episode: 10,
            genres: ['Fantasy'],
            views: 1200,
            favorites: 45,
          ),
        ],
      ),
      isLiveData: true,
    );

    final restored = HomeFeedData.fromCacheJson(sample.toJson());
    expect(restored.heroItems.length, 1);
    expect(restored.heroItems.first.id, 'jojo-sbr');
    expect(
      restored.heroItems.first.posterUrl,
      'https://premium.omnifylabs.sbs/proxy/image/abc',
    );
    expect(restored.heroItems.first.currentEpisode, 12);
    expect(restored.heroItems.first.heroBadgeLabel, 'Terbaru · ONA');
    expect(restored.todaySchedule.daySlug, 'minggu');
    expect(restored.todaySchedule.items.first.episode, 10);
    expect(HomeFeedData.seedFallback().heroItems.length, 5);
  });

  testWidgets('AnimeDetailScreen renders all Figcraft sections & episodes cleanly',
      (tester) async {
    final seed = HomeFeedData.seedFallback().heroItems.first;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: AnimeDetailScreen(
            animeId: seed.id,
            seedItem: seed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(seed.title), findsAtLeastNWidgets(1));
    expect(find.text(' - Ep 12'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Sinopsis'), findsOneWidget);
    expect(find.text('Daftar Episode'), findsOneWidget);

    final allEpButton = find.text('Lihat Semua Episode (12)');
    await tester.ensureVisible(allEpButton);
    await tester.pumpAndSettle();
    expect(allEpButton, findsOneWidget);

    await tester.tap(allEpButton);
    await tester.pumpAndSettle();
    expect(find.text('Semua Episode'), findsOneWidget);
  });

  testWidgets('ScheduleView renders Figcraft 05 Schedule layout cleanly',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(body: ScheduleView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jadwal Tayang'), findsOneWidget);
    expect(find.text('WIB · UTC+7'), findsOneWidget);
    expect(find.text('Sen'), findsOneWidget);
    expect(find.text('Min'), findsOneWidget);
    expect(find.text('Tayang Paling Dinanti'), findsOneWidget);

    // Tapping a schedule item opens Overlay / Preview Jadwal Tayang bottom sheet
    final firstTitle = HomeFeedData.seedFallback().todaySchedule.items.first.title;
    final target = find.text(firstTitle).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();

    expect(find.text('Sinopsis Singkat'), findsOneWidget);
    expect(find.text('Detail'), findsOneWidget);
  });

  testWidgets('MoviesView renders Figcraft 06 Movies layout & filters by genre',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(body: MoviesView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anime Movie'), findsOneWidget);
    expect(find.text('50+ film anime · Sub Indo'), findsOneWidget);
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Drama'), findsOneWidget);
    expect(find.text('Thriller'), findsOneWidget);
    expect(find.text('Sci-Fi'), findsOneWidget);

    // Cinema Spotlight Card
    expect(find.text('Chainsaw Man: Reze-hen'), findsOneWidget);
    expect(find.text('Tonton Movie'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);

    // Paling Banyak Ditonton (#1 & #2)
    expect(find.text('Paling Banyak Ditonton'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('Kimetsu: Mugen Ressha-hen'), findsOneWidget);
    expect(find.text('Kimi no Suizou wo Tabetai'), findsOneWidget);

    // Katalog Movie Pilihan (2-column grid)
    final catalogHeading = find.text('Katalog Movie Pilihan');
    await tester.scrollUntilVisible(
      catalogHeading,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(catalogHeading, findsOneWidget);
    expect(find.text('Tenki no Ko'), findsOneWidget);
    expect(find.text('PERFECT BLUE'), findsOneWidget);

    // Genre filter switching updates catalog live
    await tester.scrollUntilVisible(
      find.text('Sci-Fi'),
      -400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Sci-Fi'));
    await tester.pumpAndSettle();

    expect(find.text('1 film anime Sci-Fi · Sub Indo'), findsOneWidget);
    expect(find.text('AKIRA'), findsOneWidget);

    await tester.tap(find.text('Semua'));
    await tester.pumpAndSettle();
    expect(find.text('50+ film anime · Sub Indo'), findsOneWidget);
  });

  testWidgets('NotificationsView renders Figcraft 09 Notifikasi, filters & marks read',
      (tester) async {
    bool openedSchedule = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: NotificationsView(
              onOpenScheduleTab: () => openedSchedule = true,
              onOpenMoviesTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Tandai dibaca'), findsOneWidget);
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Episode Baru'), findsOneWidget);
    expect(find.text('Jadwal Tayang'), findsOneWidget);
    expect(find.text('Hari Ini'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Kemarin & Sebelumnya'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kemarin & Sebelumnya'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Pengingat Rilis Episode'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pengingat Rilis Episode'), findsOneWidget);
    expect(find.text('Movie baru ditambahkan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Jadwal Tayang'),
      -400,
      scrollable: find.byType(Scrollable).first,
    );

    // Filter to Jadwal Tayang and tap schedule reminder
    await tester.tap(find.text('Jadwal Tayang'));
    await tester.pumpAndSettle();
    expect(find.text('Movie baru ditambahkan'), findsNothing);

    await tester.tap(find.textContaining('WIB').first);
    await tester.pumpAndSettle();
    expect(openedSchedule, isTrue);

    // Switch back to Semua and mark all read (shows iOS 26 Liquid Glass toast)
    await tester.tap(find.text('Semua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    expect(find.text('Semua notifikasi ditandai dibaca'), findsOneWidget);

    // Let toast auto-dismiss cleanly so no pending timer remains
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'TrendingPopularScreen renders Figcraft 16 Trending & switches periods',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const TrendingPopularScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trending & Populer'), findsOneWidget);
    expect(find.text('Hari Ini'), findsOneWidget);
    expect(find.text('Mingguan'), findsAtLeastNWidgets(1));
    expect(find.text('Bulanan'), findsOneWidget);
    expect(find.text('Semua'), findsOneWidget);

    // Champion #1 + Podium #2 & #3
    expect(find.text('#1 MINGGU INI'), findsOneWidget);
    expect(find.text('Peringkat 2 & 3'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);

    // Scroll to Peringkat 4+ leaderboard
    await tester.scrollUntilVisible(
      find.text('04'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('04'), findsOneWidget);

    // Switch period to Bulanan and verify badge updates live
    await tester.scrollUntilVisible(
      find.text('Bulanan'),
      -400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Bulanan'));
    await tester.pumpAndSettle();
    expect(find.text('#1 BULAN INI'), findsOneWidget);
  });

  testWidgets('LatestEpisodesScreen renders Figcraft 18 Episode Terbaru cleanly',
      (tester) async {
    bool openedSchedule = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: LatestEpisodesScreen(
            onOpenSchedule: () => openedSchedule = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Episode Terbaru'), findsOneWidget);
    expect(find.text('Urutan rilis terbaru · Sub Indo'), findsOneWidget);
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.textContaining('BARU · '), findsOneWidget);
    expect(find.text('Update Terbaru'), findsOneWidget);
    expect(find.text('Hari ini'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Episode Sebelumnya'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Episode Sebelumnya'), findsOneWidget);
    expect(find.text('Lihat jadwal ›'), findsOneWidget);

    await tester.tap(find.text('Lihat jadwal ›'));
    await tester.pumpAndSettle();
    expect(openedSchedule, isTrue);
  });

  testWidgets(
      'DonghuaCatalogScreen renders Figcraft 17 Katalog Donghua & filters status',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const DonghuaCatalogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Katalog Donghua'), findsOneWidget);
    expect(find.text('Semua'), findsAtLeastNWidgets(1));
    expect(find.text('Ongoing'), findsAtLeastNWidgets(1));
    expect(find.text('Tamat'), findsAtLeastNWidgets(1));
    expect(find.text('POPULER'), findsOneWidget);
    expect(find.text('Donghua Pilihan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Semua Donghua'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Semua Donghua'), findsOneWidget);
    expect(find.text('Filter ›'), findsOneWidget);

    // Tap Filter › to open Filter & Urutkan modal sheet
    await tester.tap(find.text('Filter ›'));
    await tester.pumpAndSettle();
    expect(find.text('Filter & Urutkan'), findsOneWidget);
    expect(find.text('Terapkan Filter'), findsOneWidget);
    await tester.tap(find.text('Terapkan Filter'));
    await tester.pumpAndSettle();

    // Scroll back to top and switch status tab to Tamat
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamat').first);
    await tester.pumpAndSettle();

    expect(find.text('Donghua sudah tamat · Sub Indo'), findsOneWidget);
    expect(find.text('Wu Dong Qiankun 6'), findsOneWidget);
  });

  testWidgets('UpcomingAnimeScreen renders Figcraft 19 Segera Tayang cleanly',
      (tester) async {
    bool openedSchedule = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: UpcomingAnimeScreen(
            onOpenSchedule: () => openedSchedule = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Segera Tayang'), findsAtLeastNWidgets(1));
    expect(find.text('Anime & movie yang akan tayang'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('PALING DITUNGGU'), findsOneWidget);
    expect(find.text('Dandadan 3rd Season'), findsOneWidget);
    expect(find.text('Ingatkan'), findsOneWidget);
    expect(find.text('Paling Ditunggu'), findsOneWidget);
    expect(find.text('Musim depan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Judul Lainnya'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Judul Lainnya'), findsOneWidget);
    expect(find.text('Cek jadwal ›'), findsOneWidget);
    expect(find.text('MASHLE: Sanma Taisou-hen'), findsOneWidget);

    await tester.tap(find.text('Cek jadwal ›'));
    await tester.pumpAndSettle();
    expect(openedSchedule, isTrue);
  });

  testWidgets(
      'SearchAnimeScreen renders all 3 Figcraft 07 Search states cleanly',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const SearchAnimeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // State 1: Default Discovery
    expect(find.text('Pencarian Terakhir'), findsOneWidget);
    expect(find.text('Steel Ball Run'), findsOneWidget);
    expect(find.text('Paling Banyak Dicari'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Jelajahi Genre'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Jelajahi Genre'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Movie'), findsOneWidget);

    // Top bar uses iOS 26 LiquidGlassSurface on both Back orb & Search Bar
    expect(find.byType(LiquidGlassSurface), findsAtLeastNWidgets(2));

    // State 2: Typing -> immediately renders Suggest Skeleton before debounce resolves
    await tester.enterText(find.byType(TextField), 'JoJo');
    await tester.pump();
    expect(find.byType(OmnimeSearchSuggestSkeleton), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Saran Pencarian'), findsOneWidget);
    expect(find.text('Lihat semua hasil untuk "JoJo"'), findsOneWidget);

    // State 3: Full Results + Filter Chips + Serupa dengan pencarianmu
    await tester.tap(find.text('Lihat semua hasil untuk "JoJo"'));
    await tester.pumpAndSettle();

    expect(find.textContaining('hasil untuk "JoJo"'), findsOneWidget);
    expect(find.text('Skor Tertinggi'), findsOneWidget);
    expect(find.text('Tonton'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      'CatalogFilterScreen renders Figcraft 12 Katalog & Filter, sorts & clears chips',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const CatalogFilterScreen(initialGenre: 'Action'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Katalog & Filter'), findsOneWidget);
    expect(find.text('Action ×'), findsOneWidget);
    expect(find.text('Ongoing'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Donghua'), findsOneWidget);
    expect(find.text('Movie'), findsOneWidget);
    expect(find.text('Adventure'), findsOneWidget);
    expect(find.text('Menampilkan genre Action'), findsOneWidget);
    expect(find.text('Terpopuler ↕'), findsOneWidget);

    // Open sort bottom sheet & switch sort to Rating Tertinggi
    await tester.tap(find.text('Terpopuler ↕'));
    await tester.pumpAndSettle();
    expect(find.text('Urutkan Katalog'), findsOneWidget);
    await tester.tap(find.text('Rating Tertinggi'));
    await tester.pumpAndSettle();
    expect(find.text('Rating Tertinggi ↕'), findsOneWidget);

    // Tap active Action × chip to clear genre filter
    await tester.tap(find.text('Action ×'));
    await tester.pumpAndSettle();
    expect(find.text('Menampilkan semua katalog anime'), findsOneWidget);
  });

  testWidgets(
      'AppSettingsScreen renders Figcraft 15 Pengaturan & Konfirmasi Hapus Data',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const AppSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('PEMUTARAN & UNDUHAN'), findsOneWidget);
    expect(find.text('Kualitas Video Default'), findsOneWidget);
    expect(find.text('Auto ›'), findsOneWidget);
    expect(find.text('NOTIFIKASI & JADWAL'), findsOneWidget);

    // Change default video quality to 1080p
    await tester.tap(find.text('Kualitas Video Default'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1080p'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();
    expect(find.text('1080p ›'), findsOneWidget);

    // Scroll to Hapus Semua Data Lokal & open Overlay / Konfirmasi Hapus Data
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('CACHE & PENYIMPANAN PERANGKAT'), findsOneWidget);
    await tester.tap(find.text('Hapus Semua ›'));
    await tester.pumpAndSettle();

    expect(find.text('Hapus Data Lokal?'), findsOneWidget);
    expect(find.text('Ya, Hapus Data'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Scroll to Tentang Omnime
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('TENTANG OMNIME'), findsOneWidget);
    expect(find.text('OmnifyAnime v1.3.0'), findsOneWidget);
    expect(find.text('Baca ›'), findsOneWidget);
  });

  testWidgets(
      'DownloadsScreen renders Figcraft 20 Daftar Unduhan empty, queue & offline states',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const DownloadsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty initial state (real 0 MB) and no Live Update preview banner
    expect(find.text('Daftar Unduhan'), findsOneWidget);
    expect(find.text('Penyimpanan HP'), findsOneWidget);
    expect(find.text('0 MB terpakai'), findsOneWidget);
    expect(find.text('Belum Ada Episode Diunduh'), findsOneWidget);
    expect(find.text('Live Update Notif Android Aktif'), findsNothing);
    expect(find.text('Pratinjau ›'), findsNothing);

    // Enqueue an episode and verify Active Queue renders cleanly
    container.read(downloadsProvider.notifier).enqueue(
          animeId: 'steel-ball-run',
          animeTitle: 'Steel Ball Run',
          episodeNumber: 13,
          qualityLabel: '1080p Full HD',
          totalMb: 140.0,
        );
    // Pause so periodic timer stops cleanly for deterministic pumpAndSettle
    container
        .read(downloadsProvider.notifier)
        .togglePause('steel-ball-run_ep_13');
    await tester.pumpAndSettle();

    expect(find.text('Sedang Diunduh (1)'), findsOneWidget);
    expect(find.text('Steel Ball Run · Episode 13'), findsOneWidget);
    expect(find.text('Ketuk lanjut untuk melanjutkan unduhan'), findsOneWidget);

    // Open Hapus Semua confirmation sheet and confirm clear
    await tester.tap(find.text('Bersihkan'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Semua Unduhan?'), findsOneWidget);
    await tester.tap(find.text('Ya, Hapus Semua'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();

    expect(find.text('Belum Ada Episode Diunduh'), findsOneWidget);
  });

  testWidgets(
      'LiveNotifPreviewScreen renders Figcraft 21 Android Live Notification showcase',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const LiveNotifPreviewScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mengunduh Episode (68%)'), findsOneWidget);
    expect(find.text('· Live Update'), findsOneWidget);
    expect(find.text('Daftar Unduhan ›'), findsOneWidget);
    expect(find.text('Selesai Offline'), findsOneWidget);
    expect(find.text('‹ Kembali ke Daftar Unduhan'), findsOneWidget);
  });

  testWidgets(
      'DownloadsNotifier creates and physically deletes offline files & folders on disk',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final tempRoot = Directory.systemTemp.createTempSync('omnime_dl_test_');
    DownloadsNotifier.testDownloadsRootOverride = tempRoot;
    addTearDown(() {
      DownloadsNotifier.testDownloadsRootOverride = null;
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    await tester.runAsync(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(downloadsProvider.notifier);
      notifier.enqueue(
        animeId: 'yowaki-max',
        animeTitle: 'Yowaki MAX',
        episodeNumber: 1,
        qualityLabel: '480p SD',
        totalMb: 95.0,
      );
      notifier.togglePause('yowaki-max_ep_1');
      await Future<void>.delayed(const Duration(milliseconds: 120));

      final partFile = File(
        '${tempRoot.path}/omnime_downloads/yowaki-max/yowaki-max_ep_1.part',
      );
      await partFile.parent.create(recursive: true);
      await partFile.writeAsString('partial-download');
      expect(partFile.existsSync(), isTrue);

      await notifier.removeItem('yowaki-max_ep_1');
      expect(partFile.existsSync(), isFalse);
      expect(
        Directory('${tempRoot.path}/omnime_downloads/yowaki-max').existsSync(),
        isFalse,
      );
    });
  });

  testWidgets('SearchAnimeScreen includes OmnimeRefreshGlassPill and supports pull-to-refresh',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const SearchAnimeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OmnimeRefreshGlassPill), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 120));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.byType(SearchAnimeScreen), findsOneWidget);
  });

  testWidgets(
      'HomeShell presents Ketentuan & Privasi then Izin Notifikasi & Penyimpanan on fresh install',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    HomeShell.suppressFirstRunOnboarding = false;
    const notifChannel = MethodChannel('com.omnifylabs.anime.app/notifications');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      notifChannel,
      (call) async {
        if (call.method == 'hasPermission') return false;
        if (call.method == 'requestPermission') return true;
        return false;
      },
    );
    addTearDown(() {
      HomeShell.suppressFirstRunOnboarding = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        notifChannel,
        null,
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(find.text('Ketentuan & Privasi'), findsOneWidget);
    await tester.ensureVisible(find.text('Setuju'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setuju'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();

    expect(find.text('Ketentuan & Privasi'), findsNothing);
    expect(find.text('Izin Notifikasi & Penyimpanan'), findsOneWidget);
    await tester.ensureVisible(find.text('Nanti Saja'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nanti Saja'));
    await tester.pumpAndSettle();

    expect(find.text('Izin Notifikasi & Penyimpanan'), findsNothing);
  });

  testWidgets(
      'OmnimeRefreshGlassPill loops empty -> full -> reverse -> empty cleanly',
      (tester) async {
    final pullOffset = ValueNotifier<double>(0.0);
    addTearDown(pullOffset.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: OmnimeTheme.dark(),
        home: Scaffold(
          body: Stack(
            children: [
              OmnimeRefreshGlassPill(
                pullOffsetListenable: pullOffset,
                triggerOffset: 68.0,
                isRefreshing: true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    OmnimeLogogram readLogo() =>
        tester.widget<OmnimeLogogram>(find.byType(OmnimeLogogram));

    // Start: empty
    final start = readLogo();
    expect(start.strokeProgress, 0.0);
    expect(start.fillProgress, 0.0);

    // Mid-forward (~400ms): drawing stroke cleanly with fill still 0
    await tester.pump(const Duration(milliseconds: 400));
    final midDraw = readLogo();
    expect(midDraw.strokeProgress, greaterThan(0.1));
    expect(midDraw.strokeProgress, lessThan(1.0));
    expect(midDraw.fillProgress, 0.0);

    // Reaches full (980ms): full logo
    await tester.pump(const Duration(milliseconds: 580));
    final reachedFull = readLogo();
    expect(reachedFull.strokeProgress, 1.0);
    expect(reachedFull.fillProgress, 1.0);

    // Stays full during peak pause (+500ms -> 1480ms, into reverse hold window)
    await tester.pump(const Duration(milliseconds: 500));
    final heldFull = readLogo();
    expect(heldFull.strokeProgress, 1.0);
    expect(heldFull.fillProgress, 1.0);

    // Reverse phase: unfill (+450ms -> 1930ms)
    await tester.pump(const Duration(milliseconds: 450));
    final unfill = readLogo();
    expect(unfill.strokeProgress, 1.0);
    expect(unfill.fillProgress, greaterThan(0.0));
    expect(unfill.fillProgress, lessThan(1.0));

    // Further reverse: undraw stroke back toward empty (+420ms -> 2350ms)
    await tester.pump(const Duration(milliseconds: 420));
    final undraw = readLogo();
    expect(undraw.fillProgress, 0.0);
    expect(undraw.strokeProgress, greaterThan(0.05));
    expect(undraw.strokeProgress, lessThan(0.95));

    // End of round-trip (total 2700ms): cleanly back to empty
    await tester.pump(const Duration(milliseconds: 350));
    final backToEmpty = readLogo();
    expect(backToEmpty.strokeProgress, 0.0);
    expect(backToEmpty.fillProgress, 0.0);
  });

  test('HomeCacheStore persists and restores AnimeDetail SWR cache on disk',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await HomeCacheStore.clearAll();

    const detail = AnimeDetail(
      id: 'argonavis-axia',
      title: 'Argonavis AXIA',
      type: 'Movie',
      status: 'Completed',
      duration: '82 menit',
      studio: 'SANZIGEN',
      genres: <String>['Music', 'Adult Cast'],
      episodes: <AnimeEpisode>[
        AnimeEpisode(
          episodeNumber: 1,
          title: 'Movie Sub Indo',
          episodeId: 'argonavis-axia-1',
        ),
      ],
      isFullDetailLoaded: true,
    );

    await HomeCacheStore.writeAnimeDetail(detail);
    final hit = await HomeCacheStore.readAnimeDetail('argonavis-axia');

    expect(hit, isNotNull);
    expect(hit!.data.title, 'Argonavis AXIA');
    expect(hit.data.episodes.length, 1);
    expect(hit.data.episodes.first.episodeId, 'argonavis-axia-1');
    expect(hit.data.studio, 'SANZIGEN');
    expect(hit.data.isFullDetailLoaded, isTrue);

    await HomeCacheStore.clearAll();
  });

  testWidgets(
      'AnimeDetailScreen displays inline Coba Lagi error card when seedItem exists and episode load fails',
      (tester) async {
    const seed = AnimeItem(
      id: 'argonavis-axia',
      title: 'Argonavis AXIA',
      type: 'Movie',
      status: 'Completed',
      genres: <String>['Music', 'Adult Cast'],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          animeDetailProvider.overrideWith(_FailingAnimeDetailNotifier.new),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const AnimeDetailScreen(
            animeId: 'argonavis-axia',
            seedItem: seed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Argonavis AXIA'), findsOneWidget);
    expect(find.text('Gagal memuat daftar episode'), findsOneWidget);
    expect(find.text('Daftar episode belum berhasil dimuat'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('Memuat daftar episode · Sub Indo'), findsNothing);
  });

  test(
      'EpisodeStreamData.fromJson parses only real API qualities and data.skip_times (OP + ED)',
      () {
    final parsed = EpisodeStreamData.fromJson(
      <String, dynamic>{
        'episode_id': 'sbr-ep-12',
        'title': 'Episode 12',
        'episode_number': 12,
        'skip_times': <String, dynamic>{
          'op': <String, dynamic>{'start': 85, 'end': 170},
          'ed': <String, dynamic>{'start_time': 1310.0, 'end_time': 1400.0},
        },
        'streams': <Map<String, dynamic>>[
          <String, dynamic>{
            'server': 'CDN Jakarta',
            'quality': '720p',
            'url': 'https://cdn.example.com/sbr-12-720.m3u8',
          },
          <String, dynamic>{
            'server': 'Mirror Embed',
            'quality': '480p',
            'url': 'https://embed.example.com/watch/12',
          },
        ],
      },
      episodeId: 'sbr-ep-12',
    );

    expect(parsed.hasPlayableStream, isTrue);
    expect(parsed.servers.length, 2);
    expect(parsed.servers.first.isDirectVideo, isTrue);
    expect(parsed.servers.last.isDirectVideo, isFalse);
    // Must strictly expose ONLY qualities present in API (no fabricated 1080p/360p)
    expect(parsed.qualities.map((q) => q.label).toList(), ['720p', '480p']);
    // Must parse data.skip_times OP and ED intervals accurately
    expect(parsed.introSkip?.startSeconds, 85);
    expect(parsed.introSkip?.endSeconds, 170);
    expect(parsed.endingSkip?.startSeconds, 1310);
    expect(parsed.endingSkip?.endSeconds, 1400);

    // Also verify AniSkip list shape & null when skip_times omitted
    final parsedNoSkip = EpisodeStreamData.fromJson(
      <String, dynamic>{
        'episode_id': 'ep-no-skip',
        'streams': <Map<String, dynamic>>[
          <String, dynamic>{
            'quality': '360p',
            'url': 'https://cdn.example.com/ep-360.mp4',
          },
        ],
      },
      episodeId: 'ep-no-skip',
    );
    expect(parsedNoSkip.qualities.map((q) => q.label).toList(), ['360p']);
    expect(parsedNoSkip.introSkip, isNull);
    expect(parsedNoSkip.endingSkip, isNull);
  });

  testWidgets(
      'StreamPlayerScreen renders Portrait 08, switches quality 08c/08d, and opens speed & server overlays',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const StreamPlayerScreen(
            args: StreamPlayerArgs(
              animeId: 'jojo-sbr',
              animeTitle: 'Steel Ball Run',
              episodeNumber: 12,
              initialPositionSeconds: 88,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));

    // Portrait 08 + Skip Intro 08e (since position=88s inside intro window 50..135s)
    expect(find.textContaining('Episode 12'), findsWidgets);
    expect(find.text('Daftar Episode'), findsOneWidget);
    expect(find.text('Lewati Intro'), findsOneWidget);
    expect(find.text('1080p'), findsOneWidget);
    expect(find.text('720p'), findsOneWidget);

    // Tap 720p inline pill -> triggers 08c Switching HUD -> 08d Confirmation Toast
    await tester.tap(find.text('720p'));
    await tester.pump();
    expect(find.text('Menyesuaikan kualitas stream...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Kualitas diubah ke 720p HD'), findsOneWidget);

    // Open Overlay / Pilih Server Stream
    await tester.tap(find.text('CDN 1'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Server Stream'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // Open Overlay / Kecepatan Putar
    await tester.tap(find.text('1x'));
    await tester.pumpAndSettle();
    expect(find.text('Kecepatan Putar'), findsOneWidget);
    await tester.tap(find.text('1.5x'));
    await tester.pumpAndSettle();
    expect(find.text('1.5x'), findsOneWidget);

    // Flush toast & auto-hide timers cleanly before exiting test
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'StreamPlayerScreen renders Landscape 10, Lock 10b, Episode Drawer, and Floating PiP 08b',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const StreamPlayerScreen(
            args: StreamPlayerArgs(
              animeId: 'jojo-sbr',
              animeTitle: 'Steel Ball Run',
              episodeNumber: 12,
              startLandscape: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Landscape Top Bar pills + off-screen animated drawer ready to slide in
    expect(find.text('Daftar Episode'), findsAtLeastNWidgets(1));
    expect(find.text('1080p'), findsOneWidget);

    // Open Landscape Episode Drawer (slides smoothly from Offset(1.06, 0) -> Offset.zero)
    await tester.tap(find.text('Daftar Episode').first);
    await tester.pumpAndSettle();
    expect(find.text('DIPUTAR'), findsOneWidget);

    // Verify FloatingPiP overlay renders cleanly when session is active
    container.read(floatingPipProvider.notifier).enterPip(
          const FloatingPipSession(
            animeId: 'jojo-sbr',
            animeTitle: 'Steel Ball Run',
            episodeNumber: 12,
            positionSeconds: 522,
          ),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                FloatingPipOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('EP 12'), findsOneWidget);
    expect(find.text('Steel Ball Run'), findsOneWidget);
    expect(find.text('08:42'), findsOneWidget);

    container.read(floatingPipProvider.notifier).closePip();
    await tester.pump();
  });

  test(
      'OmnifyRepository.fetchAnimeDetail and fetchEpisodeStream resolve without whenComplete deadlock and coalesce concurrent calls',
      () async {
    var detailHits = 0;
    var streamHits = 0;

    final dio = Dio(BaseOptions(baseUrl: 'https://mock.omnifylabs.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (options.path == '/anime/detail/goblin-test') {
            detailHits += 1;
            return handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  'data': <String, dynamic>{
                    'id': 'goblin-test',
                    'title': 'Tensei Goblin Test',
                    'episodes': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'episode_id': 'goblin-test-ep-10',
                        'episode_number': 10,
                        'title': 'Episode 10',
                      },
                    ],
                  },
                },
              ),
            );
          }
          if (options.path == '/anime/stream/goblin-test-ep-10') {
            streamHits += 1;
            return handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  'data': <String, dynamic>{
                    'episode_id': 'goblin-test-ep-10',
                    'episode_number': 10,
                    'skip_times': <String, dynamic>{
                      'op': <String, dynamic>{'start': 0, 'end': 90},
                    },
                    'streams': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'name': 'CDN 1',
                        'quality': '720p',
                        'url': 'https://cdn.example.com/ep10-720p.m3u8',
                      },
                    ],
                  },
                },
              ),
            );
          }
          return handler.reject(DioException(requestOptions: options));
        },
      ),
    );

    final repo = OmnifyRepository(dio);

    // Fire 2 concurrent detail calls + 2 concurrent episode calls and ensure
    // all resolve quickly (no Future.whenComplete self-await deadlock) and coalesce to 1 HTTP hit each.
    final details = await Future.wait<AnimeDetail>([
      repo.fetchAnimeDetail('goblin-test'),
      repo.fetchAnimeDetail('goblin-test'),
    ]).timeout(const Duration(seconds: 2));

    expect(detailHits, 1);
    expect(details[0].episodes.length, 1);
    expect(details[1].episodes.first.episodeId, 'goblin-test-ep-10');

    final streams = await Future.wait<EpisodeStreamData>([
      repo.fetchEpisodeStream('goblin-test-ep-10'),
      repo.fetchEpisodeStream('goblin-test-ep-10'),
    ]).timeout(const Duration(seconds: 2));

    expect(streamHits, 1);
    expect(streams[0].qualities.map((q) => q.label).toList(), ['720p']);
    expect(streams[1].introSkip?.endSeconds, 90);
  });

  testWidgets(
      'SearchAnimeScreen uses real synopses, avoids flashing random similar items while loading, and removes See All glow shadow',
      (tester) async {
    final similarCompleter = Completer<List<AnimeItem>>();
    const queryItem = AnimeItem(
      id: 'gotoubun-test-1',
      title: 'Gotoubun no Hanayome',
      status: 'Completed',
      type: 'TV',
      rating: '9.0',
      currentEpisode: 12,
      genres: <String>['Comedy', 'School', 'Harem'],
    );
    const similarItem = AnimeItem(
      id: 'bokuben-test-1',
      title: 'Bokutachi wa Benkyou ga Dekinai',
      status: 'Completed',
      type: 'TV',
      rating: '8.1',
      currentEpisode: 13,
      genres: <String>['Comedy', 'School', 'Romance'],
      synopsis: 'Nariyuki Yuiga membimbing para siswi jenius di sekolahnya.',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchResultsProvider(
            const SearchQueryRequest(query: 'gotoubun'),
          ).overrideWith((ref) async => const <AnimeItem>[queryItem]),
          searchSimilarProvider('gotoubun-test-1')
              .overrideWith((ref) => similarCompleter.future),
          animeSynopsisProvider('gotoubun-test-1').overrideWith(
            (ref) async =>
                'Fuutarou Uesugi menjadi guru privat lima saudari kembar Nakano.',
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const SearchAnimeScreen(initialQuery: 'gotoubun'),
        ),
      ),
    );

    // Pump initial frames: search results & synopsis settle, while similar is still loading.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // 1. Real synopsis is displayed; generic placeholder text must NOT appear.
    expect(
      find.text(
        'Fuutarou Uesugi menjadi guru privat lima saudari kembar Nakano.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Streaming anime Sub Indo HD di Omnime'),
      findsNothing,
    );

    // 2. While /anime/similar is still loading, NO random local fallback anime should flash.
    expect(find.text('Serupa dengan pencarianmu'), findsOneWidget);
    expect(find.text('Bokutachi wa Benkyou ga Dekinai'), findsNothing);
    expect(find.text('Tonikaku Kawaii'), findsNothing);

    // Complete /anime/similar -> real similar anime renders cleanly with its synopsis.
    similarCompleter.complete(const <AnimeItem>[similarItem]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Bokutachi wa Benkyou ga Dekinai'), findsOneWidget);
    expect(
      find.text('Nariyuki Yuiga membimbing para siswi jenius di sekolahnya.'),
      findsOneWidget,
    );

    // 3. Switch to typing suggestions and verify "Lihat semua hasil" pill has NO glow boxShadow.
    await tester.enterText(find.byType(TextField), 'gotou');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();

    final seeAllText = find.text('Lihat semua hasil untuk "gotou"');
    expect(seeAllText, findsOneWidget);
    final seeAllContainer = tester.widget<Container>(
      find.ancestor(of: seeAllText, matching: find.byType(Container)).first,
    );
    final decoration = seeAllContainer.decoration as BoxDecoration?;
    expect(decoration?.boxShadow, isNull);
  });

  testWidgets(
      'Detail starts unwatched anime at Episode 1, Player has pull-to-refresh + iOS 26 LiquidGlass + no duplicate number rail + crisp 100% Gesture HUD',
      (tester) async {
    final seed = HomeFeedData.seedFallback().heroItems.first;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: AnimeDetailScreen(
            animeId: seed.id,
            seedItem: seed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Primary CTA starts at Episode 1 when never watched (not Episode 12).
    expect(find.text('Tonton Episode 1'), findsOneWidget);
    expect(find.text('Tonton Episode 12'), findsNothing);

    // 2. Player Portrait uses OmnimeRefreshGlassPill, LiquidGlassSurface, and removes duplicate number rail.
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const StreamPlayerScreen(
            args: StreamPlayerArgs(
              animeId: 'jojo-sbr',
              animeTitle: 'Steel Ball Run',
              episodeNumber: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(OmnimeRefreshGlassPill), findsOneWidget);
    expect(find.byType(LiquidGlassSurface), findsAtLeastNWidgets(5));
    expect(find.byIcon(LucideIcons.settings), findsOneWidget);
    expect(find.text('Semua (12)'), findsOneWidget);
    // Redundant bare number rail ('01'..'12') must not exist anymore.
    expect(find.text('01'), findsNothing);
    expect(find.text('02'), findsNothing);

    // 3. Gesture HUD at 100% brightness & volume renders single-line 100% with zero overflow.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 240,
            child: PlayerGestureHudOverlay(
              brightness: 1.0,
              volume: 1.0,
              showBrightness: false,
              showVolume: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final pctWidget = tester.widget<Text>(find.text('100%'));
    expect(pctWidget.maxLines, 1);
    expect(pctWidget.softWrap, isFalse);
    expect(find.text('Volume · 100%'), findsOneWidget);
  });

  testWidgets(
      'Player overlays use clean streaming copy without MB/eps, ascending episode drawer, and animated double-tap seek',
      (tester) async {
    final demo = EpisodeStreamData.demoFallback(
      episodeId: 'test-ep-1',
      title: 'Test Anime',
      episodeNumber: 1,
    );
    expect(demo.qualities.any((q) => q.estimatedSizeLabel.contains('MB/eps')),
        isFalse);

    // Verify animated double-tap forward (+10 detik) & rewind (-10 detik)
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 220,
            child: PlayerDoubleTapSeekOverlay(
              isForward: false,
              accumulatedSeconds: 10,
              visible: true,
              tapNonce: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('-10s'), findsOneWidget);
    expect(find.text('Ketuk 2× kiri · Mundur'), findsOneWidget);

    // Verify LandscapeEpisodeDrawer orders 1 -> N from top by default
    final eps = const <AnimeEpisode>[
      AnimeEpisode(episodeId: 'ep-1', episodeNumber: 1, title: 'Episode 1'),
      AnimeEpisode(episodeId: 'ep-2', episodeNumber: 2, title: 'Episode 2'),
      AnimeEpisode(episodeId: 'ep-3', episodeNumber: 3, title: 'Episode 3'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: OmnimeTheme.dark(),
        home: Scaffold(
          body: LandscapeEpisodeDrawer(
            episodes: eps,
            activeEpisodeNumber: 1,
            fallbackBannerUrl: null,
            fallbackAssetBanner: null,
            durationBadge: '24:00',
            onSelectEpisode: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final ep1Y = tester.getTopLeft(find.text('Episode 01')).dy;
    final ep3Y = tester.getTopLeft(find.text('Episode 03')).dy;
    expect(ep1Y, lessThan(ep3Y));

    // Verify ProfileView derives Ditonton & Total Nonton from continue-watching entries
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(<WatchProgressEntry>[
              WatchProgressEntry(
                animeId: 'kusuriya-3',
                title: 'Kusuriya no Hitorigoto 3rd Season',
                episodeNumber: 1,
                episodeLabel: 'EP 1',
                positionSeconds: 510, // ~9 mnt
                durationSeconds: 1440,
                updatedAt: DateTime(2026, 12, 8),
              ),
              WatchProgressEntry(
                animeId: 'doumo-majo',
                title: 'Doumo Suki na Hito',
                episodeNumber: 10,
                episodeLabel: 'EP 10',
                positionSeconds: 600, // 10 mnt
                durationSeconds: 1440,
                updatedAt: DateTime(2026, 12, 8),
              ),
            ]),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: ProfileView(onRequestLogout: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsAtLeastNWidgets(1));
    expect(find.text('19 mnt'), findsOneWidget);
  });

  test('ScheduleItem timezone conversion and preferred quality matching work accurately', () {
    const dayItem = ScheduleItem(
      id: 'sbr',
      title: 'JoJo: Steel Ball Run',
      airTime: 'Jam 15:43 WIB',
      episode: 12,
    );
    expect(dayItem.clockInOffset(0), '15:43');
    expect(dayItem.formatTimeWithTimezone('WIB', 0), '15:43 WIB');
    expect(dayItem.formatTimeWithTimezone('WITA', 1), '16:43 WITA');
    expect(dayItem.formatTimeWithTimezone('WIT', 2), '17:43 WIT');
    expect(dayItem.formatTimeWithTimezone('JST', 2), '17:43 JST');

    // Midnight rollover: 23:30 WIB -> 00:30 WITA (+1h) / 01:30 WIT (+2h)
    const lateItem = ScheduleItem(
      id: 'late-show',
      title: 'Midnight Show',
      airTime: '23:30',
    );
    expect(lateItem.airMinutesInOffset(1), 30);
    expect(lateItem.formatTimeWithTimezone('WITA', 1), '00:30 WITA');
    expect(lateItem.formatTimeWithTimezone('JST', 2), '01:30 JST');

    // Unscheduled item preserves clean fallback text
    const tbaItem = ScheduleItem(
      id: 'tba',
      title: 'TBA Show',
      airTime: 'Segera',
    );
    expect(tbaItem.formatTimeWithTimezone('WITA', 1), 'Segera');

    // Default quality matcher picks exact, <= cap, or closest available
    const allQualities = <StreamQualityOption>[
      StreamQualityOption(
        label: '1080p',
        badge: 'Full HD',
        estimatedSizeLabel: 'Adaptif',
        bitrateLabel: '4.8 Mbps',
      ),
      StreamQualityOption(
        label: '720p',
        badge: 'HD',
        estimatedSizeLabel: 'Adaptif',
        bitrateLabel: '2.4 Mbps',
      ),
      StreamQualityOption(
        label: '480p',
        badge: 'SD',
        estimatedSizeLabel: 'Adaptif',
        bitrateLabel: '1.2 Mbps',
      ),
    ];
    expect(
      EpisodeStreamData.pickPreferredQualityLabel(allQualities),
      '1080p',
    );
    expect(
      EpisodeStreamData.pickPreferredQualityLabel(
        allQualities,
        preferredHeight: 720,
      ),
      '720p',
    );
    expect(
      EpisodeStreamData.pickPreferredQualityLabel(
        allQualities,
        preferredHeight: 360,
      ),
      '480p',
    );
    expect(
      EpisodeStreamData.pickPreferredQualityLabel(
        allQualities.where((q) => q.label != '1080p').toList(),
        preferredHeight: 1080,
      ),
      '720p',
    );
  });

  testWidgets('ScheduleView converts schedule clocks using app timezone setting',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(
            () => _FixedAppSettingsNotifier(
              const AppSettingsState(timezone: ScheduleTimezoneOption.wita),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: ScheduleView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('WITA · UTC+8'), findsOneWidget);
    expect(find.text('16:43 WITA'), findsOneWidget);
    expect(find.text('22:00 WITA'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('23:33'), findsOneWidget);
  });

  testWidgets(
      'HomeDiscoverView LANJUT card reads continueWatchingProvider, hides fake 14 mnt when empty, and opens StreamPlayerScreen',
      (tester) async {
    // 1. Empty continueWatchingProvider shows honest starter card without hardcoded 14 mnt
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('home_empty_continue'),
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(
              const <WatchProgressEntry>[],
            ),
          ),
          appSettingsProvider.overrideWith(
            () => _FixedAppSettingsNotifier(
              const AppSettingsState(timezone: ScheduleTimezoneOption.wit),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: HomeDiscoverView(
              onOpenScheduleTab: () {},
              onOpenMoviesTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MULAI · EP 1'), findsOneWidget);
    expect(find.text('14 mnt'), findsNothing);
    expect(find.textContaining('23:33 WIT'), findsNothing);
    expect(find.textContaining('00:33 WIT'), findsWidgets);

    // 2. Populated continueWatchingProvider displays real progress and opens player directly
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('home_populated_continue'),
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(<WatchProgressEntry>[
              WatchProgressEntry(
                animeId: 'frieren-s2',
                title: 'Sousou no Frieren S2',
                episodeNumber: 4,
                episodeLabel: 'EP 4',
                positionSeconds: 480,
                durationSeconds: 1440,
                updatedAt: DateTime(2026, 12, 8),
              ),
            ]),
          ),
          appSettingsProvider.overrideWith(
            () => _FixedAppSettingsNotifier(
              const AppSettingsState(timezone: ScheduleTimezoneOption.wit),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: HomeDiscoverView(
              onOpenScheduleTab: () {},
              onOpenMoviesTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LANJUT · EP 4'), findsOneWidget);
    expect(find.text('Sousou no Frieren S2'), findsOneWidget);
    expect(find.text('Sisa 16 mnt'), findsOneWidget);

    await tester.tap(find.text('LANJUT · EP 4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StreamPlayerScreen), findsOneWidget);
    expect(find.textContaining('Episode 4 · Sousou no Frieren S2'), findsWidgets);
  });

  testWidgets(
      'Profile continue card, Search Tonton button, and LatestEpisodes Putar EP launch StreamPlayerScreen directly',
      (tester) async {
    // 1. ProfileView continue card opens StreamPlayerScreen at saved episode
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('shortcut_profile'),
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(<WatchProgressEntry>[
              WatchProgressEntry(
                animeId: 'bleach-tybw',
                title: 'Bleach: TYBW',
                episodeNumber: 7,
                episodeLabel: 'EP 7',
                positionSeconds: 615,
                durationSeconds: 1440,
                updatedAt: DateTime(2026, 12, 8),
              ),
            ]),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: ProfileView(onRequestLogout: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bleach: TYBW'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StreamPlayerScreen), findsOneWidget);
    expect(find.textContaining('Episode 7 · Bleach: TYBW'), findsWidgets);

    // 2. SearchAnimeScreen "Tonton" button opens StreamPlayerScreen directly
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('shortcut_search'),
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(<WatchProgressEntry>[
              WatchProgressEntry(
                animeId: 'steel-ball-run-jojo-no-kimyou-na-bouken',
                title: 'JoJo: Steel Ball Run',
                episodeNumber: 5,
                episodeLabel: 'EP 5',
                positionSeconds: 300,
                durationSeconds: 1440,
                updatedAt: DateTime(2026, 12, 8),
              ),
            ]),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const SearchAnimeScreen(initialQuery: 'Steel Ball Run'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Tonton').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StreamPlayerScreen), findsOneWidget);
    expect(find.textContaining('Episode 5'), findsWidgets);

    // 3. LatestEpisodesScreen "Putar EP ..." spotlight CTA opens StreamPlayerScreen directly
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('shortcut_latest'),
        overrides: [
          continueWatchingProvider.overrideWith(
            (ref) => Stream<List<WatchProgressEntry>>.value(
              const <WatchProgressEntry>[],
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const LatestEpisodesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final putarFinder = find.textContaining('Putar EP ').first;
    await tester.tap(putarFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StreamPlayerScreen), findsOneWidget);
  });

  testWidgets(
      'StreamPlayerScreen respects defaultQuality (480p) and autoNextEpisode settings',
      (tester) async {
    const testDetail = AnimeDetail(
      id: 'jojo-sbr',
      title: 'Steel Ball Run',
      episodes: <AnimeEpisode>[
        AnimeEpisode(episodeId: 'jojo-ep-1', episodeNumber: 1, title: 'Episode 1'),
        AnimeEpisode(episodeId: 'jojo-ep-2', episodeNumber: 2, title: 'Episode 2'),
      ],
    );

    // 1. defaultQuality: 480p & autoNextEpisode: false -> selects 480p and suppresses Auto-Next countdown
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('player_p480_no_autonext'),
        overrides: [
          appSettingsProvider.overrideWith(
            () => _FixedAppSettingsNotifier(
              const AppSettingsState(
                defaultQuality: DefaultVideoQuality.p480,
                autoNextEpisode: false,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const StreamPlayerScreen(
            args: StreamPlayerArgs(
              animeId: 'jojo-sbr',
              animeTitle: 'Steel Ball Run',
              episodeNumber: 1,
              initialPositionSeconds: 1626,
              startLandscape: true,
              detail: testDetail,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('480p'), findsOneWidget);
    expect(find.text('1080p'), findsNothing);
    expect(find.byType(PlayerAutoNextCard), findsNothing);

    // 2. autoNextEpisode: true -> triggers Auto-Next countdown card near end of episode
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('player_p720_autonext'),
        overrides: [
          appSettingsProvider.overrideWith(
            () => _FixedAppSettingsNotifier(
              const AppSettingsState(
                defaultQuality: DefaultVideoQuality.p720,
                autoNextEpisode: true,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const StreamPlayerScreen(
            args: StreamPlayerArgs(
              animeId: 'jojo-sbr',
              animeTitle: 'Steel Ball Run',
              episodeNumber: 1,
              initialPositionSeconds: 1626,
              startLandscape: true,
              detail: testDetail,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('720p'), findsOneWidget);
    expect(find.byType(PlayerAutoNextCard), findsOneWidget);
  });

  testWidgets(
      'AppSettingsScreen and HomeShell use floating iOS 26 OmnimeGlassSheetFrame, Blurred 16:9 poster backdrop fills cleanly, and OS PiP toggles full-bleed mode',
      (tester) async {
    // 1. Settings pickers & destructive sheet use OmnimeGlassSheetFrame
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('glass_settings_sheets'),
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const AppSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kualitas Video Default'));
    await tester.pumpAndSettle();
    expect(find.byType(OmnimeGlassSheetFrame), findsOneWidget);
    expect(find.text('Resolusi bawaan saat memutar episode baru'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zona Waktu Jadwal'));
    await tester.pumpAndSettle();
    expect(find.byType(OmnimeGlassSheetFrame), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // 2. Blurred 16:9 backdrop renders Gaussian blur background when poster == banner
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 180,
            child: OmnimeBlurredVideoBackdrop(
              posterUrl: null,
              bannerUrl: null,
              assetPoster: 'assets/images/home/trending_1.jpg',
              assetBanner: null,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ImageFiltered), findsOneWidget);

    // 3. FloatingPipOverlay shows out-of-app PiP button & switches to full-bleed when OS PiP is active
    final pipContainer = ProviderContainer();
    addTearDown(() {
      DeviceControlsService.inSystemPipMode.value = false;
      pipContainer.dispose();
    });
    pipContainer.read(floatingPipProvider.notifier).enterPip(
          const FloatingPipSession(
            animeId: 'tensei-kizoku',
            animeTitle: 'Tensei Kizoku',
            episodeNumber: 11,
            assetPoster: 'assets/images/home/trending_1.jpg',
            positionSeconds: 120,
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: const ValueKey<String>('pip_expand_test'),
        container: pipContainer,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                FloatingPipOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(LucideIcons.external_link), findsOneWidget);

    DeviceControlsService.inSystemPipMode.value = true;
    await tester.pump();
    expect(find.byIcon(LucideIcons.external_link), findsNothing);
    expect(find.text('EP 11 · Tensei Kizoku'), findsOneWidget);
    DeviceControlsService.inSystemPipMode.value = false;
    pipContainer.read(floatingPipProvider.notifier).closePip();
    await tester.pump();

    // 4. HomeShell Logout confirmation sheet uses floating iOS 26 OmnimeGlassSheetFrame
    final prevSuppress = HomeShell.suppressFirstRunOnboarding;
    HomeShell.suppressFirstRunOnboarding = true;
    addTearDown(() => HomeShell.suppressFirstRunOnboarding = prevSuppress);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('glass_home_logout_sheet'),
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Keluar dari Akun'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();
    expect(find.byType(OmnimeGlassSheetFrame), findsOneWidget);
    expect(find.text('Keluar dari SatriaPlay?'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'OmnimeOfflineBanner & AnimeDetailScreen display clear offline messaging and secondary sheets use OmnimeGlassSheetFrame',
      (tester) async {
    // 1. Global Liquid Glass offline banner shows clear no-internet message, collapses, and shows reconnected pill
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('offline_banner_test'),
        overrides: [
          networkStatusProvider.overrideWith(
            () => _FixedNetworkStatusNotifier(
              const NetworkStatusState(isOnline: false),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                OmnimeOfflineBanner(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anda tidak terhubung ke internet'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('Buka Unduhan'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.chevron_up));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);

    // Reconnected confirmation pill
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('reconnected_banner_test'),
        overrides: [
          networkStatusProvider.overrideWith(
            () => _FixedNetworkStatusNotifier(
              const NetworkStatusState(isOnline: true, justReconnected: true),
            ),
          ),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                OmnimeOfflineBanner(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kembali terhubung ke internet'), findsOneWidget);

    // 2. AnimeDetailScreen shows explicit offline copy when offline & episode load fails
    const seed = AnimeItem(
      id: 'goblin-offline',
      title: 'Tensei Goblin Offline',
      type: 'TV',
      status: 'Ongoing',
      rating: '9.8',
      genres: <String>['Action', 'Adventure'],
    );
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('detail_offline_error'),
        overrides: [
          networkStatusProvider.overrideWith(
            () => _FixedNetworkStatusNotifier(
              const NetworkStatusState(isOnline: false),
            ),
          ),
          animeDetailProvider.overrideWith(_FailingAnimeDetailNotifier.new),
        ],
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const AnimeDetailScreen(
            animeId: 'goblin-offline',
            seedItem: seed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada koneksi internet'), findsOneWidget);
    expect(find.text('Anda tidak terhubung ke internet'), findsOneWidget);

    // 3. Secondary sheets (Catalog sort & Detail download) use floating iOS 26 OmnimeGlassSheetFrame
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('catalog_glass_sort'),
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const CatalogFilterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terpopuler ↕'));
    await tester.pumpAndSettle();
    expect(find.byType(OmnimeGlassSheetFrame), findsOneWidget);
    expect(find.text('Urutkan Katalog'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
  });

  test('Dio rejects outgoing API requests when VPN or Proxy is active', () async {
    addTearDown(() => NetworkSecurityService.setTestOverride(null));
    NetworkSecurityService.setTestOverride(
      const NetworkSecurityStatus(
        isBlocked: true,
        isVpnDetected: true,
        isProxyDetected: true,
        vpnDetail: 'TRANSPORT_VPN, iface:tun0',
        proxyDetail: '127.0.0.1:9000',
      ),
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final dio = container.read(omnifyDioProvider);
    Object? caughtError;
    try {
      await dio.get<dynamic>('/anime/home');
    } on DioException catch (e) {
      caughtError = e.error;
    }
    expect(caughtError, isA<NetworkSecurityBlockedException>());
  });

  testWidgets(
      'NetworkSecurityShield blocks VPN/Proxy, System PiP open expands to StreamPlayerScreen, and SchedulePreviewSheet blends seamlessly',
      (tester) async {
    addTearDown(() {
      NetworkSecurityService.setTestOverride(null);
      DeviceControlsService.inSystemPipMode.value = false;
    });

    // 1. VPN/Proxy detection displays full-screen Liquid Glass shield
    NetworkSecurityService.setTestOverride(
      const NetworkSecurityStatus(
        isBlocked: true,
        isVpnDetected: true,
        isProxyDetected: true,
        vpnDetail: 'TRANSPORT_VPN, iface:tun0',
        proxyDetail: '127.0.0.1:9000',
      ),
    );
    final secContainer = ProviderContainer();
    addTearDown(secContainer.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: secContainer,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                NetworkSecurityShield(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Matikan VPN dan proxy dulu'), findsOneWidget);
    expect(find.text('VPN sedang aktif'), findsOneWidget);
    expect(find.text('Proxy Wi-Fi sedang aktif'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    // Clear override -> shield disappears cleanly
    NetworkSecurityService.setTestOverride(NetworkSecurityStatus.safe);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Matikan VPN dan proxy dulu'), findsNothing);

    // 2. Dispatching 'open' PiP action (from Android System PiP Zoom or Notification 'Buka')
    //    expands FloatingPipOverlay directly back into StreamPlayerScreen instead of staying on Home
    final pipContainer = ProviderContainer();
    addTearDown(pipContainer.dispose);
    pipContainer.read(floatingPipProvider.notifier).enterPip(
          const FloatingPipSession(
            animeId: 'frieren-s2',
            animeTitle: 'Sousou no Frieren S2',
            episodeNumber: 9,
            assetPoster: 'assets/images/home/trending_1.jpg',
            positionSeconds: 210,
            seedItem: AnimeItem(
              id: 'frieren-s2',
              title: 'Sousou no Frieren S2',
              currentEpisode: 9,
            ),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: const ValueKey<String>('pip_expand_test'),
        container: pipContainer,
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: const Scaffold(
            body: Stack(
              children: [
                Center(child: Text('Home Placeholder')),
                FloatingPipOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(StreamPlayerScreen), findsNothing);

    DeviceControlsService.dispatchPipAction('open');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(StreamPlayerScreen), findsOneWidget);
    expect(find.textContaining('Episode 9 · Sousou no Frieren S2'), findsWidgets);

    // 3. SchedulePreviewSheet uses seamless ShaderMask blending inside OmnimeGlassSheetFrame
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('schedule_preview_seamless_glass'),
        child: MaterialApp(
          theme: OmnimeTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  onPressed: () {
                    showSchedulePreviewSheet(
                      ctx,
                      item: const ScheduleItem(
                        id: 'cheat-mage',
                        title: 'The Laid-Off Cheat-Granting Mage',
                        airTime: '22:53 WIB',
                        episode: 9,
                        type: 'TV',
                        genres: <String>['Action', 'Fantasy', 'Comedy'],
                      ),
                      daySpec: const ScheduleDaySpec(
                        weekday: DateTime.tuesday,
                        slug: 'selasa',
                        label: 'Selasa',
                        shortLabel: 'Sel',
                      ),
                      onOpenDetail: () {},
                      onWatch: () {},
                    );
                  },
                  child: const Text('Open Preview'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(OmnimeGlassSheetFrame), findsOneWidget);
    expect(find.byType(ShaderMask), findsWidgets);
    expect(find.text('Tonton Ep 9'), findsOneWidget);
  });

  test('StreamUrlSecurity blocks cleartext, LAN/metadata IPs, and suffix hijacks',
      () {
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://cdn.megacloud.blog/hls/master.m3u8'),
      ),
      isTrue,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('http://cdn.megacloud.blog/hls/master.m3u8'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('javascript:alert(1)'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://trusted.com@evil.com/player'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://127.0.0.1/stream.m3u8'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://169.254.169.254/latest/meta-data/'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://192.168.1.50/video.mp4'),
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSafeExternalMediaUri(
        Uri.parse('https://[::ffff:127.0.0.1]/video.mp4'),
      ),
      isFalse,
    );

    expect(
      StreamUrlSecurity.isDisallowedPayloadUri(
        Uri.parse('https://cdn.example.com/update.apk'),
      ),
      isTrue,
    );
    expect(
      StreamUrlSecurity.isDisallowedPayloadUri(
        Uri.parse('https://cdn.example.com/embed/ep-1'),
      ),
      isFalse,
    );

    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'cdn.megacloud.blog',
        'megacloud.blog',
      ),
      isTrue,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'cdn.megacloud.blog',
        'embed.megacloud.blog',
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'evil.co.id',
        'player.example.co.id',
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'cdn.example.co.id',
        'player.example.co.id',
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'evil.blogspot.com',
        'goodplayer.blogspot.com',
      ),
      isFalse,
    );
    expect(
      StreamUrlSecurity.isSameOriginOrSubdomain(
        'evil.github.io',
        'omnifylabs.github.io',
      ),
      isFalse,
    );

    final parsed = EpisodeStreamData.fromJson(
      <String, dynamic>{
        'servers': [
          {'name': 'Cleartext', 'url': 'http://insecure.example.com/a.mp4'},
          {'name': 'Localhost', 'url': 'https://127.0.0.1/b.mp4'},
          {'name': 'ApkPayload', 'url': 'https://cdn.example.com/drop.apk'},
          {'name': 'SafeHttps', 'url': 'https://cdn.example.com/video.m3u8'},
        ],
      },
      episodeId: 'test-ep-1',
    );
    expect(parsed.servers.length, 1);
    expect(parsed.servers.first.name, 'SafeHttps');
    expect(AuthService.isGoogleAuthenticatedUser(null), isFalse);
  });

  test('DownloadsNotifier prevents hydrate resurrection and orphan file races',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('omnime_dl_race_');
    DownloadsNotifier.testDownloadsRootOverride = tempRoot;
    addTearDown(() async {
      DownloadsNotifier.testDownloadsRootOverride = null;
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    // Seed pre-existing downloads in SharedPreferences before initializing provider.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'omnime_downloads_v1': jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'old-item_ep_1',
          'animeId': 'old-item',
          'animeTitle': 'Old Seeded Item',
          'episodeNumber': 1,
          'qualityLabel': '720p',
          'totalMb': 100.0,
          'downloadedMb': 100.0,
          'status': 'completed',
          'createdAtMs': 1000,
        },
      ]),
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Trigger build() (which starts async _hydrate) then immediately clearAll()
    // before _hydrate completes.
    container.read(downloadsProvider);
    await container.read(downloadsProvider.notifier).clearAll();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(container.read(downloadsProvider), isEmpty);

    // Enqueue then immediately remove before async disk sync completes.
    final added = container.read(downloadsProvider.notifier).enqueue(
          animeId: 'race-anime',
          animeTitle: 'Race Anime',
          episodeNumber: 3,
          qualityLabel: '1080p',
          totalMb: 250,
        );
    expect(added, isTrue);
    await container.read(downloadsProvider.notifier).removeItem('race-anime_ep_3');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(container.read(downloadsProvider), isEmpty);
    final downloadsDir = Directory('${tempRoot.path}/omnime_downloads');
    if (await downloadsDir.exists()) {
      expect(await downloadsDir.list(recursive: true).toList(), isEmpty);
    }
  });

  test('SavedAnimeEntry and seedFallback enforce Firestore rules bounds and assets',
      () {
    final longTitle = 'A' * 350;
    final longGenre = 'G' * 80;
    final entry = SavedAnimeEntry(
      id: 'anime-test',
      title: longTitle,
      type: 'T' * 70,
      status: 'Ongoing' * 10,
      rating: '9.9' * 10,
      genres: <String>[
        '',
        '   ',
        longGenre,
        for (var i = 0; i < 25; i++) 'Genre-$i',
      ],
      views: -5,
      currentEpisode: 200000,
      savedAt: DateTime.now(),
    );
    final mapped = entry.toFirestore();
    expect((mapped['title'] as String).length, 300);
    expect((mapped['type'] as String).length, 50);
    expect((mapped['status'] as String).length, 50);
    expect((mapped['rating'] as String).length, 20);
    final genres = mapped['genres'] as List<String>;
    expect(genres.length, 20);
    expect(genres.first.length, 64);
    expect(genres.every((g) => g.isNotEmpty && g.length <= 64), isTrue);
    expect(mapped['views'], 0);
    expect(mapped['currentEpisode'], 100000);

    final seedUpcoming = HomeFeedData.seedFallback().upcoming;
    expect(
      seedUpcoming.any((e) => e.assetPoster == 'assets/images/collage/c_1.jpg'),
      isFalse,
    );
    expect(
      seedUpcoming.any((e) => e.assetPoster == 'assets/images/collage/c_1.png'),
      isTrue,
    );
  });
}

class _FixedNetworkStatusNotifier extends NetworkStatusNotifier {
  _FixedNetworkStatusNotifier(this._initial);

  final NetworkStatusState _initial;

  @override
  NetworkStatusState build() => _initial;
}

class _FixedAppSettingsNotifier extends AppSettingsNotifier {
  _FixedAppSettingsNotifier(this._initial);

  final AppSettingsState _initial;

  @override
  AppSettingsState build() => _initial;
}

class _FailingAnimeDetailNotifier extends AnimeDetailNotifier {
  @override
  Future<AnimeDetail> build(AnimeDetailArgs arg) async {
    throw StateError('Simulated timeout');
  }
}
