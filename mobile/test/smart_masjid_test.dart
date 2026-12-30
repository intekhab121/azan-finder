import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_masjid_network/app/providers/app_providers.dart';
import 'package:smart_masjid_network/app/theme/app_theme.dart';
import 'package:smart_masjid_network/core/models/domain_models.dart';
import 'package:smart_masjid_network/core/repositories/local_test_repository.dart';
import 'package:smart_masjid_network/core/services/prayer_notification_scheduler.dart';
import 'package:smart_masjid_network/core/utils/error_formatter.dart' as app_err;
import 'package:smart_masjid_network/core/widgets/announcement_feed_widgets.dart';
import 'package:smart_masjid_network/features/community/community_screen.dart';
import 'package:smart_masjid_network/features/hadith/book_reader_screen.dart';
import 'package:smart_masjid_network/features/hadith/hadith_books_screen.dart';
import 'package:smart_masjid_network/features/home/home_screen.dart';
import 'package:smart_masjid_network/features/masjid/masjid_detail_screen.dart';
import 'package:smart_masjid_network/features/masjid/mosque_admin_dashboard.dart';
import 'package:smart_masjid_network/features/organizations/organization_detail_screen.dart';
import 'package:smart_masjid_network/features/profile/profile_screen.dart';
import 'package:smart_masjid_network/features/quran/quran_hub_screen.dart';
import 'package:smart_masjid_network/features/quran/quran_index_data.dart';
import 'package:smart_masjid_network/features/skills/skills_screen.dart';
import 'package:smart_masjid_network/features/super_admin/alert_assets_screen.dart';
import 'package:smart_masjid_network/features/super_admin/super_admin_dashboard.dart';
import 'package:smart_masjid_network/features/tools/hijri_calendar_screen.dart';
import 'package:smart_masjid_network/features/tools/qibla_screen.dart';
import 'package:smart_masjid_network/features/tools/tasbih_screen.dart';
import 'package:smart_masjid_network/main.dart';

class RecordingNotificationDriver implements NotificationDriver {
  int cancelAllCount = 0;
  final List<({int id, String title, String body, DateTime time, String tz})>
      scheduled = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    scheduled.clear();
  }

  @override
  Future<void> scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String timezoneName,
    String masjidName = 'Active Masjid',
    String prayerLabel = 'Salah',
    String jamaatDisplay = '',
    String soundMode = 'sound',
  }) async {
    scheduled.add((
      id: id,
      title: title,
      body: body,
      time: scheduledTime,
      tz: timezoneName,
    ));
  }
}

class _FakeGeolocator extends GeolocatorPlatform {
  LocationPermission perm = LocationPermission.denied;

  @override
  Future<LocationPermission> checkPermission() async => perm;

  @override
  Future<LocationPermission> requestPermission() async {
    perm = LocationPermission.whileInUse;
    return perm;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    return Position(
      latitude: 26.1542,
      longitude: 85.8918,
      timestamp: DateTime(2026, 12, 23),
      accuracy: 10.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Smart Masjid Network — Core Architecture & New Features', () {
    test(
      'Cases 1-4: Identical names stay separate, Google Places duplicates merge, unverified closer stays red',
      () async {
        final repo = LocalSmartMasjidRepository();
        final res = await repo.searchMasjids(
          query: '',
          latitude: 25.6110,
          longitude: 85.1570,
        );

        final lalMatches =
            res.items.where((i) => i.name == 'Lal Masjid').toList();
        expect(
          lalMatches.length,
          2,
          reason: 'Two physical Lal Masjids must remain separate',
        );
        expect(lalMatches.every((m) => m.isVerified), isTrue);

        expect(
          res.items.where((i) => !i.isVerified && i.name.contains('Lal')),
          isEmpty,
        );

        expect(res.items.first.isVerified, isFalse);
        expect(res.items.first.name, contains('Noorani'));
        expect(
          res.items.first.distanceMeters < res.items[1].distanceMeters,
          isTrue,
        );
      },
    );

    test(
      'Cases 5-10: Multi-follow, single active alert mosque, switching cancels old alarms, timetable update & offline schedule',
      () async {
        final repo = LocalSmartMasjidRepository();
        final driver = RecordingNotificationDriver();
        final scheduler = PrayerNotificationScheduler(driver);

        await repo.followMasjid('u_namazi', 'm_lal_2');
        final followed = await repo.getFollowedMasjids('u_namazi');
        expect(followed.length, 3);

        final lal = await repo.getMasjidById('m_lal_1');
        final settings1 = await repo.setActivePrayerMosque(
          uid: 'u_namazi',
          masjidId: 'm_lal_1',
          alertsEnabled: true,
          reminderOffsetsMinutes: [15],
          enabledPrayers: ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah'],
        );
        final prefs = await repo.getNotificationPreferences('u_namazi');
        await scheduler.syncActiveMosqueSchedule(
          activeMasjid: lal,
          settings: settings1,
          notificationPrefs: prefs,
          referenceNow: DateTime(2026, 12, 18, 4, 0),
          daysAhead: 2,
        );
        expect(scheduler.currentlyScheduledMasjidId, 'm_lal_1');
        expect(driver.scheduled.isNotEmpty, isTrue);
        expect(
          driver.scheduled.every((s) => s.title.contains('Lal Masjid')),
          isTrue,
        );

        final pili = await repo.getMasjidById('m_pili_1');
        final settings2 = await repo.setActivePrayerMosque(
          uid: 'u_namazi',
          masjidId: 'm_pili_1',
          alertsEnabled: true,
          reminderOffsetsMinutes: [10, 0],
          enabledPrayers: ['fajr', 'asr'],
        );
        await scheduler.syncActiveMosqueSchedule(
          activeMasjid: pili,
          settings: settings2,
          notificationPrefs: prefs,
          referenceNow: DateTime(2026, 12, 18, 4, 0),
          daysAhead: 2,
        );
        expect(driver.cancelAllCount, 2);
        expect(scheduler.currentlyScheduledMasjidId, 'm_pili_1');
        expect(
          driver.scheduled.every((s) => s.title.contains('Pili Masjid')),
          isTrue,
        );

        repo.switchActiveUserForTesting('u_mosque_admin');
        const newTimings = PrayerTimings(
          masjidId: 'm_pili_1',
          fajrAdhan: '04:35',
          fajrJamaat: '05:25',
          dhuhrAdhan: '12:20',
          dhuhrJamaat: '13:00',
          asrAdhan: '16:20',
          asrJamaat: '16:55',
          maghribAdhan: '18:12',
          maghribJamaat: '18:18',
          ishaAdhan: '19:50',
          ishaJamaat: '20:20',
          jumuahAdhan: '12:45',
          jumuahJamaat: '13:30',
        );
        await repo.updateTimetable(masjidId: 'm_pili_1', timings: newTimings);
        final updatedPili = await repo.getMasjidById('m_pili_1');
        await scheduler.syncActiveMosqueSchedule(
          activeMasjid: updatedPili,
          settings: settings2,
          notificationPrefs: prefs,
          referenceNow: DateTime(2026, 12, 18, 4, 0),
          daysAhead: 1,
        );
        expect(driver.scheduled.any((s) => s.body.contains('05:25')), isTrue);
      },
    );

    test(
      'Cases 11-15: Disabled notification prefs, unauthorized timetable edit, duplicate registration, unverified org',
      () async {
        final repo = LocalSmartMasjidRepository();

        await repo.updateNotificationPreferences(
          'u_namazi',
          const NotificationPreferences(
            prayerRemindersEnabled: true,
            mosqueAnnouncementsEnabled: false,
          ),
        );
        final prefs = await repo.getNotificationPreferences('u_namazi');
        expect(prefs.mosqueAnnouncementsEnabled, isFalse);

        repo.switchActiveUserForTesting('u_namazi');
        final lalForEdit = await repo.getMasjidById('m_lal_1');
        await expectLater(
          () => repo.updateTimetable(
            masjidId: 'm_lal_1',
            timings: lalForEdit!.timings!,
          ),
          throwsStateError,
        );

        await expectLater(
          () => repo.registerMasjid(
            name: 'Lal Mosque',
            address: 'Sabzibagh',
            state: 'Bihar',
            district: 'Patna',
            city: 'Patna',
            locality: 'Sabzibagh',
            latitude: 25.6121,
            longitude: 85.1581,
            contactName: 'Imam',
            contactPhone: '+919999999999',
            initialTimings: const PrayerTimings(
              masjidId: 'x',
              fajrAdhan: '04:30',
              fajrJamaat: '05:00',
              dhuhrAdhan: '12:30',
              dhuhrJamaat: '13:00',
              asrAdhan: '16:15',
              asrJamaat: '16:45',
              maghribAdhan: '18:10',
              maghribJamaat: '18:15',
              ishaAdhan: '19:45',
              ishaJamaat: '20:15',
              jumuahAdhan: '12:30',
              jumuahJamaat: '13:15',
            ),
          ),
          throwsStateError,
        );
        expect((await repo.getDuplicateCandidates()).length, 1);

        final unverifiedOrg = await repo.registerOrganization(
          name: 'Unverified Trust',
          category: 'foundation',
          description: 'Pending org',
          address: 'Patna',
          city: 'Patna',
          state: 'Bihar',
          contactEmail: 'a@b.com',
          contactPhone: '+9100000000',
        );
        await expectLater(
          () => repo.publishAnnouncement(
            sourceType: 'organization',
            sourceId: unverifiedOrg.organizationId,
            category: 'important',
            title: 'Fake Notice',
            description: 'Must be blocked',
          ),
          throwsStateError,
        );
      },
    );

    test(
      'Cases 16-20: Places outage, Fuzzy typo search & area geocoding, suspended mosque hidden, clean announcement seed',
      () async {
        final repo = LocalSmartMasjidRepository();

        // Demo announcements removed cleanly
        expect((await repo.getAnnouncementsFeed()), isEmpty);

        // Case 16: Google Places unavailable -> verified internal mosques still returned
        final offlineDiscovery = await repo.searchMasjids(
          query: 'Lal',
          latitude: 25.6110,
          longitude: 85.1570,
          simulatePlacesUnavailable: true,
        );
        expect(offlineDiscovery.items.length, 2);

        // Fuzzy typo matching: "lal msjid" -> returns Lal Masjid + suggestions
        final typoSearch = await repo.searchMasjids(
          query: 'lal msjid',
          latitude: 25.6110,
          longitude: 85.1570,
        );
        expect(
          typoSearch.items.any((i) => i.name == 'Lal Masjid') ||
              typoSearch.suggestions.contains('Lal Masjid'),
          isTrue,
        );

        // Area geocoding locates Darbhanga
        final darbhanga = await repo.geocodePlaceQuery('Darbhanga');
        expect(darbhanga, isNotNull);
        expect(darbhanga!.displayName, contains('Darbhanga'));

        // Case 19: Suspended mosque excluded from public search
        repo.setMasjidStatusForTesting('m_pili_1', VerificationStatus.suspended);
        final afterSuspend = await repo.searchMasjids(
          query: 'Pili',
          latitude: 25.6110,
          longitude: 85.1570,
        );
        expect(afterSuspend.items, isEmpty);
      },
    );

    test(
      'Quran Index (114 Surahs / 30 Paras), Bookmarks, and Admin-Only Hadith Home Control',
      () async {
        expect(QuranIndexData.surahs.length, 114);
        expect(QuranIndexData.paras.length, 30);
        expect(QuranIndexData.surahs.first.startPage, 2);
        expect(QuranIndexData.surahs[1].startPage, 3);
        expect(QuranIndexData.surahs[66].startPage, 563); // Al-Mulk
        expect(QuranIndexData.surahs[77].startPage, 587); // An-Naba / Para 30
        expect(QuranIndexData.surahs.last.startPage, 611); // An-Nas

        final repo = LocalSmartMasjidRepository();
        await repo.addQuranBookmark(
          QuranBookmark(
            bookmarkId: 'bm_1',
            uid: 'u_namazi',
            mushafPage: 441,
            surahNumber: 36,
            surahName: 'Ya-Sin',
            createdAt: DateTime.now(),
          ),
        );
        expect((await repo.getQuranBookmarks('u_namazi')).length, 1);

        // Normal user CANNOT add/pin Hadith
        repo.switchActiveUserForTesting('u_namazi');
        await expectLater(
          () => repo.setHomeHadith('hadith-muslim-001'),
          throwsStateError,
        );

        // Super Admin CAN pin Hadith to Home Front Page
        repo.switchActiveUserForTesting('u_super_admin');
        await repo.setHomeHadith('hadith-muslim-001');
        final featured = await repo.getHomeHadith();
        expect(featured?.hadithId, 'hadith-muslim-001');
      },
    );

    testWidgets(
      'Login-First on First Launch -> Strict Permissions Screen -> 3-Tab Home & Mosque Owner Studio',
      (tester) async {
        final prevGeolocator = GeolocatorPlatform.instance;
        GeolocatorPlatform.instance = _FakeGeolocator();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('com.smartmasjid/prayer_alarm'),
          (call) async {
            if (call.method == 'checkAlarmReadiness') {
              return {
                'notifications': true,
                'exactAlarm': true,
                'fullScreenIntent': true,
                'batteryOptimized': true,
              };
            }
            return true;
          },
        );
        addTearDown(() {
          GeolocatorPlatform.instance = prevGeolocator;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('com.smartmasjid/prayer_alarm'),
            null,
          );
        });

        final loggedOutRepo = LocalSmartMasjidRepository()..signOut();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              repositoryProvider.overrideWithValue(loggedOutRepo),
            ],
            child: const SmartMasjidNetworkApp(),
          ),
        );
        await tester.pumpAndSettle();

        // First launch opens Majlis Account (Login) screen directly
        expect(find.text('Majlis'), findsOneWidget);
        expect(find.text('Sign in'), findsWidgets);

        // Sign in transitions directly to Strict Permissions Screen (guide video removed)
        await tester.enterText(find.byType(TextField).first, 'ahmad@smartmasjid.in');
        await tester.enterText(find.byType(TextField).last, 'password123');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
        await tester.pumpAndSettle();

        expect(find.text('Enable Essential Permissions'), findsOneWidget);
        expect(find.text('Auto-Start / App Info'), findsNothing);
        expect(find.text('Test Alarm'), findsNothing);
        expect(find.text('Continue to Home'), findsNothing);
        expect(find.text('Set up later in Settings'), findsNothing);
        expect(find.text('1. Location Access'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('5. Unrestricted Background Battery'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('5. Unrestricted Background Battery'), findsOneWidget);

        // Scroll back to Location & grant Location then Continue -> lands on 3-Tab Main Home Shell
        await tester.scrollUntilVisible(
          find.text('Allow Location'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Allow Location'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue to Majlis'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));

        expect(find.text('Assalamu Alaikum'), findsOneWidget);
        expect(find.text('Fajr'), findsOneWidget);
        expect(find.text('Near Me'), findsOneWidget);
        expect(find.text('Masjid Map'), findsOneWidget);
        expect(find.text('Quran'), findsOneWidget);
        expect(find.text('Books'), findsOneWidget);
        expect(find.text('Hadith of the Day'), findsNothing);
        expect(find.text('Academic'), findsOneWidget);
        expect(find.text('Ummah'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Ask Masjid AI'), findsNothing);

        // Switching to Ummah/Profile then tapping Back returns to Home first
        await tester.tap(find.text('Ummah'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
        await widgetsAppState.didPopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Near Me'), findsOneWidget);

        // Mosque Owner Studio renders quick steppers + direct edit for mosqueAdmin
        final adminRepo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_mosque_admin');
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(adminRepo),
              notificationSchedulerProvider.overrideWithValue(
                PrayerNotificationScheduler(RecordingNotificationDriver()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MosqueAdminDashboard(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mosque Owner Studio'), findsOneWidget);
        expect(find.text('+5'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text("Publish Today's Timings"),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text("Publish Today's Timings"), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      },
    );

    test(
      'Monday hides Jumuah, PrayerAlertSoundMode.silent skips alarms, and Admin CRUD RBAC',
      () async {
        const timings = PrayerTimings(
          masjidId: 'm_1',
          fajrAdhan: '04:30',
          fajrJamaat: '05:00',
          dhuhrAdhan: '12:15',
          dhuhrJamaat: '12:45',
          asrAdhan: '16:15',
          asrJamaat: '16:45',
          maghribAdhan: '18:10',
          maghribJamaat: '18:15',
          ishaAdhan: '19:45',
          ishaJamaat: '20:15',
          jumuahAdhan: '12:30',
          jumuahJamaat: '13:15',
        );

        final monday = DateTime(2026, 12, 21); // Monday
        final friday = DateTime(2026, 12, 25); // Friday
        expect(timings.rowsForDate(monday).length, 5);
        expect(timings.rowsForDate(monday).any((r) => r.key == 'jumuah'), isFalse);
        expect(timings.rowsForDate(friday).length, 5);
        expect(timings.rowsForDate(friday).any((r) => r.key == 'jumuah'), isTrue);
        expect(timings.rowsForDate(friday).any((r) => r.key == 'dhuhr'), isFalse);

        // Silent mode suppresses scheduled alarms for silenced prayers
        final repo = LocalSmartMasjidRepository();
        final driver = RecordingNotificationDriver();
        final scheduler = PrayerNotificationScheduler(driver);
        final lal = await repo.getMasjidById('m_lal_1');
        final settings = await repo.setActivePrayerMosque(
          uid: 'u_namazi',
          masjidId: 'm_lal_1',
          alertsEnabled: true,
          reminderOffsetsMinutes: [15],
          enabledPrayers: ['fajr', 'dhuhr'],
        );
        final prefs = await repo.getNotificationPreferences('u_namazi');
        await scheduler.syncActiveMosqueSchedule(
          activeMasjid: lal,
          settings: settings,
          notificationPrefs: prefs,
          prayerModes: {
            'fajr': PrayerAlertSoundMode.silent,
            'dhuhr': PrayerAlertSoundMode.vibrate,
          },
          referenceNow: DateTime(2026, 12, 21, 4, 0),
          daysAhead: 1,
        );
        expect(driver.scheduled.any((s) => s.title.contains('Fajr')), isFalse);
        expect(driver.scheduled.any((s) => s.title.contains('Dhuhr')), isTrue);

        // Admin RBAC for HadithBook, TasbihDua, Report resolution & Delete Masjid
        repo.switchActiveUserForTesting('u_namazi');
        const book = HadithBook(
          bookId: 'book_1',
          title: 'Test Book',
          pdfUrl: 'https://example.com/test.pdf',
          totalPages: 10,
        );
        await expectLater(() => repo.upsertHadithBook(book), throwsStateError);

        const dua = TasbihDua(
          duaId: 'dua_test',
          arabicText: 'سُبْحَانَ اللَّهِ',
          transliteration: 'SubhanAllah',
          meaning: 'Glory be to Allah',
        );
        await expectLater(() => repo.upsertTasbihDua(dua), throwsStateError);

        await repo.submitReport(
          targetType: 'masjid',
          targetId: 'm_pili_1',
          reason: 'Incorrect address',
          details: 'Pin needs removal',
        );
        expect((await repo.getOpenReports()).length, 1);

        repo.switchActiveUserForTesting('u_super_admin');
        await repo.upsertHadithBook(book);
        expect((await repo.getHadithBooks()).any((b) => b.bookId == 'book_1'),
            isTrue);
        await repo.deleteHadithBook('book_1');
        expect((await repo.getHadithBooks()).any((b) => b.bookId == 'book_1'),
            isFalse);

        await repo.upsertTasbihDua(dua);
        expect((await repo.getTasbihDuas()).any((d) => d.duaId == 'dua_test'),
            isTrue);
        await repo.deleteTasbihDua('dua_test');

        final reports = await repo.getOpenReports();
        await repo.resolveReport(reports.first.reportId, 'delete_masjid');
        expect(await repo.getMasjidById('m_pili_1'), isNull);

        // Alert Tone & Full-Screen Image RBAC
        repo.switchActiveUserForTesting('u_namazi');
        const tone = AlertAsset(
          assetId: 'tone_1',
          assetType: 'tone',
          title: 'Makkah Azan',
          fileUrl: 'https://example.com/makkah.mp3',
          isDefault: true,
        );
        await expectLater(() => repo.upsertAlertAsset(tone), throwsStateError);
        repo.switchActiveUserForTesting('u_super_admin');
        await repo.upsertAlertAsset(tone);
        expect((await repo.getAlertAssets(assetType: 'tone')).length, 1);
        await repo.deleteAlertAsset('tone_1');
        expect((await repo.getAlertAssets(assetType: 'tone')), isEmpty);
      },
    );

    testWidgets(
      'New Screens: Qibla without alignment slider, Tasbih video UI, Hadith 2-partition, Clean Profile',
      (tester) async {
        final repo = LocalSmartMasjidRepository();
        final testScheduler =
            PrayerNotificationScheduler(RecordingNotificationDriver());

        // 1. Qibla Screen
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const QiblaScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('alignment'), findsNothing);

        // 2. Tasbih Screen
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const TasbihScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText() == '0 / 99',
          ),
          findsOneWidget,
        );

        // 3. Books 2-Partition Screen ('Hadith Book' & 'Book')
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const HadithBooksScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Books'), findsOneWidget);
        expect(find.text('Hadith Book'), findsOneWidget);
        expect(find.text('Book'), findsOneWidget);
        expect(find.text('Hadiths'), findsNothing);

        // 5. Friendly Error formatting never exposes technical exceptions
        expect(
          app_err.ErrorFormatter.friendly(
              'SocketException: Failed host lookup'),
          contains('internet connection'),
        );
        expect(
          app_err.ErrorFormatter.friendly(
              'PostgrestException: 42501 row-level security'),
          contains('permission'),
        );

        // 4. Clean Profile Screen without Quick Shortcuts & with System time format
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Quick Shortcuts'), findsNothing);
        expect(find.text('System'), findsOneWidget);
        expect(find.text('Prayer Alert Tone & Screen'), findsOneWidget);

        // 5. Super Admin Alert Assets Studio
        final superRepo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_super_admin');
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(superRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const AlertAssetsScreen(adminMode: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Add Tone'), findsOneWidget);
        await tester.pump(const Duration(seconds: 7));
      },
    );

    testWidgets(
      'New fixes: email normalization, masjid gallery photo fallback, masjid community, org detail, guide video',
      (tester) async {
        // 1. Email normalization strips invisible keyboard spaces & validates Gmail
        expect(
          app_err.ErrorFormatter.normalizeEmail('  Test.User\u200B@Gmail.com \u00A0'),
          'test.user@gmail.com',
        );
        expect(
          app_err.ErrorFormatter.isValidEmail('NewUser\u200B@gmail.com '),
          isTrue,
        );
        expect(
          app_err.ErrorFormatter.isValidEmail('invalid-email'),
          isFalse,
        );
        expect(
          app_err.ErrorFormatter.friendly('AuthApiException(email_address_invalid)'),
          contains('valid email address'),
        );

        // 2. Masjid displayPhotoUrl falls back to galleryUrls[0] when photoUrl is null
        const masjidGalleryOnly = Masjid(
          masjidId: 'm_gallery_only',
          name: 'Noor Masjid',
          photoUrl: null,
          galleryUrls: ['https://example.com/gallery1.jpg'],
          address: 'Main Road',
          state: 'Bihar',
          district: 'Darbhanga',
          city: 'Darbhanga',
          locality: 'Laheriasarai',
          latitude: 26.15,
          longitude: 85.89,
          geohash: 'tuv',
          verificationStatus: VerificationStatus.verified,
          primaryAdminUid: 'u_admin',
          contactName: 'Imam',
          contactPhone: '+919999999999',
        );
        expect(
          masjidGalleryOnly.displayPhotoUrl,
          'https://example.com/gallery1.jpg',
        );
        expect(isVideoMediaUrl('https://cdn.site/clip.mp4?token=123'), isTrue);
        expect(isVideoMediaUrl('https://cdn.site/pic.jpg'), isFalse);

        // 3. MasjidDetailScreen shows Masjid Community section
        final repo = LocalSmartMasjidRepository();
        final testScheduler =
            PrayerNotificationScheduler(RecordingNotificationDriver());
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MasjidDetailScreen(masjidId: 'm_lal_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Community'), findsWidgets);
        expect(find.text('About This Masjid'), findsNothing);

        // 4. OrganizationDetailScreen opens cleanly & renders foundation messages
        const testOrg = Organization(
          organizationId: 'org_test',
          name: 'Al-Noor Foundation',
          category: 'foundation',
          description: 'Islamic community & education center',
          address: 'Sabzibagh',
          city: 'Patna',
          state: 'Bihar',
          contactEmail: 'info@alnoor.org',
          contactPhone: '+911111111111',
          verificationStatus: VerificationStatus.verified,
          followerCount: 12,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: OrganizationDetailScreen(
                organizationId: testOrg.organizationId,
                initialOrganization: testOrg,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Al-Noor Foundation'), findsOneWidget);
        expect(find.textContaining('Official Messages'), findsOneWidget);

        // 5. ProfileScreen hides guide video & MainNavigationShell has 4 tabs (Home, Academic, Ummah, Profile)
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('My Profile'), findsOneWidget);
        expect(find.text('Watch App Guide Video'), findsNothing);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MainNavigationShell(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Academic'), findsOneWidget);
        expect(find.text('Ummah'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);

        // 6. Announcement delete permission + Super Admin Console icon tabs + Quran Offline card
        final superAdminRepo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_super_admin');
        final post = await superAdminRepo.publishAnnouncement(
          sourceType: 'masjid',
          sourceId: 'm_lal_1',
          category: 'community',
          title: '',
          description: 'Clean single notice details text',
        );
        superAdminRepo.switchActiveUserForTesting('u_namazi');
        await expectLater(
          () => superAdminRepo.deleteAnnouncement(post.announcementId),
          throwsStateError,
        );
        superAdminRepo.switchActiveUserForTesting('u_super_admin');
        await superAdminRepo.deleteAnnouncement(post.announcementId);

        final p2 = await superAdminRepo.publishAnnouncement(
          sourceType: 'masjid',
          sourceId: 'm_lal_1',
          category: 'community',
          title: '',
          description: 'Page item A',
        );
        final p3 = await superAdminRepo.publishAnnouncement(
          sourceType: 'masjid',
          sourceId: 'm_lal_1',
          category: 'community',
          title: '',
          description: 'Page item B',
        );
        final page1 = await superAdminRepo.getAnnouncementsFeed(limit: 1, offset: 0);
        final page2 = await superAdminRepo.getAnnouncementsFeed(limit: 1, offset: 1);
        expect(page1.length, 1);
        expect(page2.length, 1);
        expect(page1.first.announcementId, isNot(page2.first.announcementId));
        await superAdminRepo.deleteAnnouncement(p2.announcementId);
        await superAdminRepo.deleteAnnouncement(p3.announcementId);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(superAdminRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const SuperAdminDashboard(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pending Mosques'), findsOneWidget);
        expect(find.text('Duplicates'), findsOneWidget);
        expect(find.text('Live Verified'), findsOneWidget);
        await tester.tap(find.text('Duplicates'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Duplicate Candidates'), findsOneWidget);
        await tester.tap(find.text('Live Verified'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Live Verified Mosques'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const QuranHubScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Save Full Quran Offline'), findsNothing);
        expect(QuranIndexData.pageUrl(2), contains('cdn.jsdelivr.net'));

        // 7. YouTube ID parser, Skills UI, and Hijri Calendar dual-events
        expect(
          SkillVideo.extractYoutubeId('https://youtu.be/rfscVS0vtbw'),
          'rfscVS0vtbw',
        );
        expect(
          SkillVideo.extractYoutubeId(
            'https://www.youtube.com/watch?v=8DvywoWv6fI',
          ),
          '8DvywoWv6fI',
        );
        expect(
          SkillVideo.extractYoutubeId('https://www.youtube.com/live/abc12345678'),
          'abc12345678',
        );

        await superAdminRepo.upsertSkillVideo(
          SkillVideo(
            videoId: 'vid_py_1',
            categoryId: 'skill_python',
            title: 'Python Full 3-Hour Course',
            youtubeUrl: 'https://youtu.be/rfscVS0vtbw',
            youtubeId: 'rfscVS0vtbw',
            durationLabel: '3h 10m',
            isLive: false,
            createdAt: DateTime.now(),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(superAdminRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const SkillsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Academic'), findsOneWidget);
        expect(find.text('Add More Skill'), findsWidgets);
        expect(find.text('Python & Data Science'), findsOneWidget);

        await tester.tap(find.text('Add More Skill').first);
        await tester.pumpAndSettle();
        expect(find.text('Upload Icon (Gallery)'), findsOneWidget);
        expect(find.text('Short Subtitle'), findsOneWidget);
        expect(find.text('Category'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Education'));
        await tester.pumpAndSettle();
        expect(find.text('Education Resources'), findsOneWidget);
        expect(find.text('Holy Quran (Online Reader)'), findsOneWidget);
        await tester.tap(find.text('Skills'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Python & Data Science'));
        await tester.pumpAndSettle();
        expect(find.text('Python Full 3-Hour Course'), findsOneWidget);
        expect(find.text('3h 10m'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const HijriCalendarScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('1st Ramadan'),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.textContaining('Islamic Festivals'), findsOneWidget);
        expect(find.text('Eid al-Fitr'), findsOneWidget);
        expect(find.text('1st Ramadan'), findsOneWidget);
      },
    );

    testWidgets(
      'Latest fixes: post likes/comments, Home Set Fullscreen Alarm shortcut, and verified-only Community pencil FAB',
      (tester) async {
        final testScheduler = PrayerNotificationScheduler(
          RecordingNotificationDriver(),
        );
        final repo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_mosque_admin');

        final post = await repo.publishAnnouncement(
          sourceType: 'masjid',
          sourceId: 'm_lal_1',
          category: 'community',
          title: '',
          description: 'Jumuah bayaan at 1:15 PM today.',
        );
        expect(post.likeCount, 0);
        expect(post.commentCount, 0);
        expect(post.isLikedByMe, isFalse);

        final likedNow = await repo.toggleAnnouncementLike(post.announcementId);
        expect(likedNow, isTrue);
        final feedAfterLike = await repo.getAnnouncementsFeed();
        final postAfterLike = feedAfterLike.firstWhere(
          (a) => a.announcementId == post.announcementId,
        );
        expect(postAfterLike.likeCount, 1);
        expect(postAfterLike.isLikedByMe, isTrue);

        final unlikedNow = await repo.toggleAnnouncementLike(post.announcementId);
        expect(unlikedNow, isFalse);
        final feedAfterUnlike = await repo.getAnnouncementsFeed();
        final postAfterUnlike = feedAfterUnlike.firstWhere(
          (a) => a.announcementId == post.announcementId,
        );
        expect(postAfterUnlike.likeCount, 0);
        expect(postAfterUnlike.isLikedByMe, isFalse);

        await repo.addAnnouncementComment(
          announcementId: post.announcementId,
          body: 'JazakAllah Khair!',
        );
        final comments = await repo.getAnnouncementComments(post.announcementId);
        expect(comments.length, 1);
        expect(comments.first.body, 'JazakAllah Khair!');

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: HomeScreen(
                onOpenCommunity: () {},
                onOpenProfile: () {},
                onOpenSettings: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.scrollUntilVisible(
          find.text('Set Fullscreen Alarm'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Set Fullscreen Alarm'), findsOneWidget);

        // Verified mosque admin sees pencil FAB + Like/Comment/Share buttons in CommunityScreen
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(repo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CommunityScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(FloatingActionButton), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Share'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Share'), findsWidgets);

        // Normal user without verified Masjid/Org does NOT see pencil FAB
        final normalRepo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_namazi');
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(normalRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CommunityScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(FloatingActionButton), findsNothing);

        // DPDP Privacy Policy & Account Erasure + SuperAdminDashboard RBAC guard
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(normalRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const SuperAdminDashboard(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Super Admin privileges are required to view this console.',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              repositoryProvider.overrideWithValue(normalRepo),
              notificationSchedulerProvider.overrideWithValue(testScheduler),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Privacy Policy & DPDP Rights'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Privacy Policy & DPDP Rights'), findsOneWidget);
        expect(find.text('Delete My Account'), findsOneWidget);

        await normalRepo.deleteAccount();
        expect(await normalRepo.getCurrentUser(), isNull);

        // Large 500-600 MB book URL normalization & Quran-style page-template mode
        expect(
          BookReaderScreen.normalizeBookUrl(
            'https://drive.google.com/file/d/1AbCdEfGhIjK/view?usp=sharing',
          ),
          'https://drive.google.com/uc?export=download&confirm=t&id=1AbCdEfGhIjK',
        );
        expect(
          BookReaderScreen.isPageTemplateUrl(
            'https://cdn.jsdelivr.net/gh/intekhab121/azan-finder@main/book_pages/p_{001}.jpg',
          ),
          isTrue,
        );
        expect(
          BookReaderScreen.resolvePageImageUrl(
            'https://cdn.jsdelivr.net/gh/intekhab121/azan-finder@main/book_pages/p_{001}.jpg',
            7,
          ),
          'https://cdn.jsdelivr.net/gh/intekhab121/azan-finder@main/book_pages/p_007.jpg',
        );

        // Super-Admin-only global platform broadcast without any Masjid/Org
        final superBroadcastRepo = LocalSmartMasjidRepository()
          ..switchActiveUserForTesting('u_mosque_admin');
        await expectLater(
          () => superBroadcastRepo.publishAnnouncement(
            sourceType: 'platform',
            sourceId: 'majlis_official',
            category: 'important',
            title: '',
            description: 'Unauthorized global attempt',
            isImportantPush: true,
          ),
          throwsStateError,
        );
        superBroadcastRepo.switchActiveUserForTesting('u_super_admin');
        final officialPost = await superBroadcastRepo.publishAnnouncement(
          sourceType: 'platform',
          sourceId: 'majlis_official',
          category: 'important',
          title: '',
          description: 'Ramadan moon announcement for all users.',
          isImportantPush: true,
        );
        expect(officialPost.sourceType, 'platform');
        expect(officialPost.sourceName, 'Majlis Official');
      },
    );
  });
}
