# SMART MASJID NETWORK — Testing & QA Verification Matrix

| # | Required Scenario | Backend Test Coverage | Flutter Test Coverage |
|---|---|---|---|
| 1 | Two mosques with identical names | `backend.test.ts` (`m_lal_near`, `m_lal_far`) | `smart_masjid_test.dart` |
| 2 | Mosque in Google Places & internal DB | `backend.test.ts` (merged into single green entry) | `smart_masjid_test.dart` |
| 3 | Nearby mosque is unverified | `backend.test.ts` (`Noorani Masjid` shown as `unlisted`) | `smart_masjid_test.dart` |
| 4 | Verified mosque farther than unverified | `backend.test.ts` (distance sort preserved) | `smart_masjid_test.dart` |
| 5 | User follows multiple mosques | Firestore rules + repo | `smart_masjid_test.dart` |
| 6 | User activates alerts for 1 mosque | `backend.test.ts` (`switchActivePrayerMasjid`) | `smart_masjid_test.dart` |
| 7 | User switches active mosque | `backend.test.ts` (`shouldCancelPreviousAlarms`) | `smart_masjid_test.dart` |
| 8 | Old notifications cancelled | `backend.test.ts` + `PrayerNotificationScheduler` | `smart_masjid_test.dart` (`cancelAllCount`) |
| 9 | Admin changes Jamaat timing | `backend.test.ts` (`updateMasjidTimetable`) | `smart_masjid_test.dart` |
| 10 | User offline when reminder due | Local scheduled alarms (`zonedSchedule`) | `smart_masjid_test.dart` |
| 11 | Admin publishes announcement | `backend.test.ts` (`publishAnnouncement`) | `CommunityScreen` + repo |
| 12 | User disables announcement notifications | `backend.test.ts` (`getEligibleSubscriberTokens`) | `smart_masjid_test.dart` |
| 13 | Unauthorized user changes timetable | `backend.test.ts` (`AuthError`) | `smart_masjid_test.dart` |
| 14 | Duplicate mosque registration | `backend.test.ts` (`detectDuplicateRegistration`) | `smart_masjid_test.dart` |
| 15 | Unverified org publishes announcement | `backend.test.ts` (`AuthError`) | `smart_masjid_test.dart` |
| 16 | Google Maps/Places unavailable | `backend.test.ts` (`searchPlacesWithTileCache`) | `smart_masjid_test.dart` |
| 17 | AI services unavailable / write blocked | `backend.test.ts` (`interpretAssistantQuery`) | `smart_masjid_test.dart` |
| 18 | GPS permission denied | `ExploreScreen` manual city fallback | `ExploreScreen` |
| 19 | Mosque temporarily suspended | `backend.test.ts` (`AuthError`) | `smart_masjid_test.dart` |
| 20 | Mosque changes name or address | Canonical `masjidId` preserves identity | `Masjid.copyWith` |
