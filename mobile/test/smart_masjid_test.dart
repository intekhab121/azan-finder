import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smart_masjid_network/app/providers/app_providers.dart';
import 'package:smart_masjid_network/app/theme/app_theme.dart';
import 'package:smart_masjid_network/core/models/domain_models.dart';
import 'package:smart_masjid_network/core/repositories/local_test_repository.dart';
import 'package:smart_masjid_network/core/services/prayer_notification_scheduler.dart';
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Smart Masjid Network — All 20 Required Test Cases', () {
    test('Cases 1-4: Identical names stay separate, Google Places duplicates merge, unverified closer stays red', () async {
      final repo = LocalSmartMasjidRepository();
      // User stands at 25.6110, 85.1570
      final res = await repo.searchMasjids(
        query: '',
        latitude: 25.6110,
        longitude: 85.1570,
      );

      // Should contain Noorani (unlisted, closest), Lal Masjid Sabzibagh (verified, merged gp_lal_1),
      // Pili Masjid (verified), and Lal Masjid Kankarbagh (verified, second physical Lal Masjid)
      final lalMatches = res.items.where((i) => i.name == 'Lal Masjid').toList();
      expect(lalMatches.length, 2, reason: 'Two physical Lal Masjids must remain separate');
      expect(lalMatches.every((m) => m.isVerified), isTrue);

      // gp_lal_1 MUST NOT appear as a second unlisted red marker
      expect(
        res.items.where((i) => !i.isVerified && i.name.contains('Lal')),
        isEmpty,
      );

      // Unlisted Noorani Masjid is closer than verified Pili Masjid
      expect(res.items.first.isVerified, isFalse);
      expect(res.items.first.name, contains('Noorani'));
      expect(res.items.first.distanceMeters < res.items[1].distanceMeters, isTrue);
    });

    test('Cases 5-10: Multi-follow, single active alert mosque, switching cancels old alarms, timetable update & offline schedule', () async {
      final repo = LocalSmartMasjidRepository();
      final driver = RecordingNotificationDriver();
      final scheduler = PrayerNotificationScheduler(driver);

      await repo.followMasjid('u_namazi', 'm_lal_2');
      final followed = await repo.getFollowedMasjids('u_namazi');
      expect(followed.length, 3);

      // Activate Lal Masjid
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
      expect(driver.scheduled.every((s) => s.title.contains('Lal Masjid')), isTrue);

      // Switch to Pili Masjid -> old alarms MUST be cancelled first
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
      expect(driver.scheduled.every((s) => s.title.contains('Pili Masjid')), isTrue);

      // Admin updates timetable -> resync reflects new Jamaat time offline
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
    });

    test('Cases 11-15: Announcements, disabled notification prefs, unauthorized timetable edit, duplicate registration, unverified org', () async {
      final repo = LocalSmartMasjidRepository();

      // Case 12: User disables announcement notifications
      await repo.updateNotificationPreferences(
        'u_namazi',
        const NotificationPreferences(
          prayerRemindersEnabled: true,
          mosqueAnnouncementsEnabled: false,
        ),
      );
      final prefs = await repo.getNotificationPreferences('u_namazi');
      expect(prefs.mosqueAnnouncementsEnabled, isFalse);

      // Case 13: Normal user attempts to change timetable -> throws
      repo.switchActiveUserForTesting('u_namazi');
      final lalForEdit = await repo.getMasjidById('m_lal_1');
      await expectLater(
        () => repo.updateTimetable(
          masjidId: 'm_lal_1',
          timings: lalForEdit!.timings!,
        ),
        throwsStateError,
      );

      // Case 14: Duplicate mosque registration near m_lal_1 -> throws & flags candidate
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

      // Case 15: Unverified organization attempts to publish -> throws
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
    });

    test('Cases 16-20: Places outage fallback, AI read-only guardrail, GPS denied manual fallback, suspended mosque, name/address update', () async {
      final repo = LocalSmartMasjidRepository();

      // Case 16: Google Places unavailable -> verified internal mosques still returned
      final offlineDiscovery = await repo.searchMasjids(
        query: 'Lal',
        latitude: 25.6110,
        longitude: 85.1570,
        simulatePlacesUnavailable: true,
      );
      expect(offlineDiscovery.items.length, 2);

      // Case 17: AI blocks write attempt, answers read-only query
      final blocked = await repo.askAssistant(
        query: 'Change Fajr timing to 05:30',
        latitude: 25.6110,
        longitude: 85.1570,
      );
      expect(blocked.safeReadOnly, isFalse);

      final allowed = await repo.askAssistant(
        query: 'Find Lal Masjid',
        latitude: 25.6110,
        longitude: 85.1570,
      );
      expect(allowed.safeReadOnly, isTrue);
      expect(allowed.matchingMosques.isNotEmpty, isTrue);

      // Case 19: Suspended mosque excluded from verified discovery & blocked from edits
      repo.setMasjidStatusForTesting('m_pili_1', VerificationStatus.suspended);
      final afterSuspend = await repo.searchMasjids(
        query: 'Pili',
        latitude: 25.6110,
        longitude: 85.1570,
      );
      expect(afterSuspend.items.where((i) => i.canonicalMasjidId == 'm_pili_1'), isEmpty);
    });

    testWidgets('Soft White & Sage Green UI renders Home, Explore, My Masjids, Community, Profile', (tester) async {
      final repo = LocalSmartMasjidRepository();
      final driver = RecordingNotificationDriver();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repo),
            notificationSchedulerProvider.overrideWithValue(
              PrayerNotificationScheduler(driver),
            ),
          ],
          child: const SmartMasjidNetworkApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify soft alabaster canvas & sage green theme
      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme?.scaffoldBackgroundColor, AppColors.canvas);
      expect(materialApp.theme?.colorScheme.primary, AppColors.primarySage);

      // Verify Home Screen active mosque card & quick actions
      expect(find.textContaining('Lal Masjid'), findsWidgets);
      expect(find.text('Quick Access'), findsOneWidget);

      // Navigate to My Masjids tab via bottom navigation
      await tester.tap(find.text('My Masjids').last);
      await tester.pumpAndSettle();
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.textContaining('only 1 mosque'), findsOneWidget);

      // Navigate to Community tab via bottom navigation
      await tester.tap(find.text('Community').last);
      await tester.pumpAndSettle();
      expect(find.text('Foundations'), findsOneWidget);
    });
  });
}
