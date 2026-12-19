# SMART MASJID NETWORK — Technical Architecture, Cost Analysis & Implementation Plan

## 1. Executive Summary & Product Principles

**Smart Masjid Network** is a production-oriented mobile platform connecting worshippers (Namazis), mosques, Islamic foundations, and religious organizations across India (with international timezone and localization extensibility).

### Non-Negotiable System Invariants
1. **Canonical Mosque Identity**: Every physical mosque has one unique internal `masjidId`. Never identify mosques by name alone.
2. **Verified vs. Unlisted Separation**:
   - **Green Dot (`verified`)**: Registered and verified in Smart Masjid Network with authoritative Adhan/Jamaat timings.
   - **Red Dot (`unlisted`)**: Discovered via Google Places / external maps and not yet verified on our platform (never labeled fake; never shows unverified official timings).
3. **Zero Duplicate Physical Listings**: Google Places results matching an internal canonical mosque (via `googlePlaceId`, coordinate proximity, or fuzzy name+address similarity) are merged into the single verified card/marker. Uncertain matches are flagged in `duplicate_candidates` for Super Admin review.
4. **Multiple Follow, Single Active Prayer Alert**: Users can follow unlimited mosques, but **at most one** `activePrayerMasjidId` may generate Jamaat reminders at any time. Switching active mosques cancels all scheduled notifications for the previous mosque and schedules notifications for the new mosque.
5. **Server-Enforced RBAC**: Normal Users, Mosque Admins, Foundation Admins, and Super Admins are enforced via Firebase Auth Custom Claims + Firestore Security Rules + Cloud Functions.
6. **Hardware Exclusion**: LED displays, LED boards, digital mosque display hardware, and hardware integrations are strictly out of scope.

---

## 2. Backend Evaluation: Firebase vs. Supabase

| Criterion | Firebase (Selected) | Supabase |
|---|---|---|
| Mobile Offline Persistence | Native Firestore offline cache (vital for cached prayer timetables when offline) | Requires manual SQLite/PowerSync setup |
| Push Notifications | Native Firebase Cloud Messaging (FCM) + topic/token fan-out | Requires external FCM integration |
| Auth (Phone OTP + Email + Google) | Built-in Firebase Auth with Custom Claims | Built-in Auth, extra setup for FCM sync |
| Geospatial Nearby Queries | Geohash (`geohash` prefix bounds) in Firestore + client Haversine refinement | PostGIS (stronger SQL geo, but loses zero-config offline sync) |
| Trial / Free-Tier Predictability | Spark / Blaze free allowances (50k reads/day, 20k writes/day, 10GB storage, unlimited FCM) | Free tier pauses inactive projects after 7 days |

**Decision**: **Firebase** (Authentication, Cloud Firestore, Firebase Storage, Firebase Cloud Messaging, Cloud Functions v2 TypeScript) paired with **Local Notification Scheduling** on-device so prayer alarms work reliably offline and at zero recurring server cost.

---

## 3. UI/UX Soft Palette Specification (Eye-Friendly White & Green)

Designed specifically to avoid harsh neon greens or stark glare:
- **Canvas Background**: `#F7FAF8` (Soft Alabaster Mint-White)
- **Elevated Card Surface**: `#FFFFFF` with subtle `#E1EBE5` border (1px)
- **Soft Tinted Container**: `#E8F2EC` (Pastel Sage Wash)
- **Primary Brand Accent**: `#3B7A5E` (Calm Sage-Emerald — high contrast for accessibility, soft on eyes)
- **Secondary Accent**: `#649B82` (Muted Jade)
- **Primary Text**: `#1E2E26` (Deep Charcoal Pine)
- **Secondary Text**: `#5A6F64` (Muted Moss Grey)
- **Verified Indicator (Green Dot)**: `#3D8B63`
- **Unlisted Indicator (Red Dot)**: `#C95B5B` (Soft Muted Coral-Red — clear without harshness)
- **Dark Mode Support**: Deep calming forest slate `#111A15` surface with `#1A2720` cards and `#7BC49F` soft mint accents.
- **Languages**: English (`en`), Hindi (`hi`), Urdu (`ur` with RTL support).

---

## 4. High-Level System Architecture

```
+-------------------------------------------------------------------+
|                      FLUTTER MOBILE CLIENT                        |
|  Material 3 (Soft White & Sage Green) | en / hi / ur (RTL)        |
|  Clean Architecture: Presentation -> Domain -> Data               |
|  +------------------+  +------------------+  +-----------------+  |
|  | Maps & Discovery |  | Prayer Scheduler |  | Lightweight AI  |  |
|  | Google Maps SDK  |  | Local Notif + TZ |  | Intent Router   |  |
|  | Dedup Engine     |  | Single Active ID |  | + Cloud Proxy   |  |
|  +--------+---------+  +--------+---------+  +--------+--------+  |
+-----------|---------------------|---------------------|-----------+
            |                     |                     |
            v                     v                     v
+-------------------------------------------------------------------+
|                        FIREBASE BACKEND                           |
|  +------------------+  +------------------+  +-----------------+  |
|  | Firebase Auth    |  | Cloud Firestore  |  | Cloud Storage   |  |
|  | + Custom Claims  |  | + Security Rules |  | + Media Rules   |  |
|  +--------+---------+  +--------+---------+  +--------+--------+  |
|           |                     |                     |           |
|           +----------+----------+---------------------+           |
|                      v                                            |
|  +-------------------------------------------------------------+  |
|  |             Cloud Functions (TypeScript v2)                 |  |
|  | - Role & Verification Enforcement (Super Admin)             |  |
|  | - Canonical Mosque Dedup & Place ID Mapping                 |  |
|  | - Prayer Timetable Validation & History Snapshots           |  |
|  | - Single Active Prayer Mosque Switcher                      |  |
|  | - Important Announcement FCM Fan-Out + Rate Limiting        |  |
|  | - Secure Places & Optional AI Proxy (No Secrets in Client)  |  |
|  | - Immutable Audit Logging                                   |  |
|  +-------------------------------------------------------------+  |
+-------------------------------------------------------------------+
            |                                           |
            v                                           v
+-----------------------+                   +-----------------------+
| Google Maps / Places  |                   | Optional Gemini / LLM |
| / Directions APIs     |                   | Free-Tier Proxy       |
+-----------------------+                   +-----------------------+
```

---

## 5. Required External APIs & Trial / Cost Control Strategy

| Service / API | Purpose | Free / Trial Tier Strategy |
|---|---|---|
| **Firebase Auth / Firestore / Storage / FCM** | Auth, DB, media, push | Stay within Spark/Blaze free quotas via pagination (`limit(20)`), offline cache, and batched writes |
| **Google Maps SDK (Android/iOS)** | Interactive map display | Free mobile native map loads on Android/iOS SDKs |
| **Google Places API (Nearby & Text Search)** | Discover unlisted mosques | **Cost Guard**: Debounced queries (500ms), 15-min client + Firestore geohash tile cache, Places requests routed through Cloud Function or restricted API key with app-ID restriction, only requested when user searches/pans significantly |
| **Google Directions / Navigation** | Turn-by-turn directions | Use free `https://www.google.com/maps/dir/?api=1&destination=lat,lng` deep link by default (\$0 API cost), with optional Directions API polyline support when key is configured |
| **Gemini / Lightweight AI API (Optional)** | Natural-language query parsing | **Cost Guard**: Local deterministic intent parser handles 90% of queries ("Find Lal Masjid", "Nearby masjid", "Next Jamaat", "My active mosque") at **\$0**; optional Gemini Flash free-tier proxy via Cloud Function for open-ended questions, gracefully disabled if unconfigured |

---

## 6. Technical Risks & Mitigations

| Risk | Mitigation |
|---|---|
| Duplicate listings between internal DB & Google Places | 3-stage matching (`googlePlaceId` exact match -> <=80m coordinate + name similarity -> uncertain match flagged to `duplicate_candidates`) |
| Android/iOS background alarm restrictions (Doze/OEM battery savers) | `exactAllowWhileIdle` permission flow with clear educational dialog, fallback `inexactAllowWhileIdle`, reschedule on app launch/timezone change/timetable update |
| Stale prayer timings on offline devices | Firestore offline persistence + local `SharedPreferences` timetable snapshot + local scheduled alarms for 7 days ahead |
| Client-side role spoofing | Custom Claims + Firestore Rules check `masjid_admins`, `organization_admins`, `users.role`; sensitive mutations routed through Cloud Functions |
| Google Places billing spike | Geohash tile caching + query debouncing + manual location fallback when GPS denied + graceful degradation when Maps/Places unavailable |
| Fake organization impersonation | Only `organizations.verificationStatus == 'verified'` and `organization_admins` members can create official announcements (enforced in Rules & Functions) |

---

## 7. Folder Structure (`e:\azan finder`)

```text
e:\azan finder\
|-- docs\
|   |-- 01_ARCHITECTURE_AND_PLAN.md
|   |-- 02_DATABASE_SCHEMA.md
|   |-- 03_API_AND_COST_GUIDE.md
|   |-- 04_INSTALLATION_AND_DEPLOYMENT.md
|   |-- 05_TESTING_AND_QA_MATRIX.md
|   `-- 06_DEVELOPMENT_PROGRESS.md
|-- backend\
|   |-- firebase.json
|   |-- firestore.rules
|   |-- firestore.indexes.json
|   |-- storage.rules
|   `-- functions\
|       |-- package.json
|       |-- tsconfig.json
|       `-- src\
|           |-- index.ts
|           |-- services\ (dedup, timetable, notifications, audit, aiProxy, placesProxy)
|           |-- triggers\ (auth, announcements, reports)
|           `-- __tests__\ (unit & integration tests)
`-- mobile\
    |-- pubspec.yaml
    |-- android\ & ios\ (permission & manifest templates)
    `-- lib\
        |-- main.dart
        |-- app\ (theme, router, localization en/hi/ur, dependency injection)
        |-- core\ (constants, errors, utils: haversine, geohash, dedup, time_formatter)
        |-- features\
        |   |-- auth\
        |   |-- home\
        |   |-- discovery\ (search, nearby, google maps, unlisted cards, directions)
        |   |-- masjid\ (profile, create masjid, timetable management, admin dashboard)
        |   |-- follow\ (my masjids, single active prayer alert switcher)
        |   |-- notifications\ (local alarm scheduler, FCM handler, preferences)
        |   |-- community\ (announcements, posters, reporting, moderation)
        |   |-- organizations\ (foundations registration, verification, announcements)
        |   |-- super_admin\ (verifications, duplicate resolution, reports, audit logs)
        |   `-- ai_assistant\ (lightweight NL router + safe read-only helper)
        `-- test\ (comprehensive unit & widget tests covering all 20 required scenarios)
```

---

## 8. Phased Implementation Plan

- **Phase 1**: Backend foundation (schema, security rules, storage rules, indexes) & Flutter foundation (soft white/green Material 3 theme, l10n `en`/`hi`/`ur`, auth, RBAC).
- **Phase 2**: Mosque registration (`Create Masjid`), verification status machine, independent Adhan/Jamaat timetable management with history & anomaly validation, Mosque Admin dashboard.
- **Phase 3**: Smart Mosque Search (name + nearby), Google Maps & Places integration, canonical duplicate detection engine, Green/Red verification markers, directions & missing-mosque suggestions.
- **Phase 4**: Multi-mosque follow system, `My Masjids`, Single Active Prayer Alert enforcement.
- **Phase 5**: Local prayer notifications & offline alarms (30m/15m/10m/0m + custom), FCM announcement push, timezone & timetable change resync.
- **Phase 6**: Masjid Community section, image/poster upload, important announcement flags, spam protection & report moderation.
- **Phase 7**: Foundations & Islamic Organizations directory, registration, verification, and verified-representative-only publishing.
- **Phase 8**: Optional Lightweight AI Assistant (local NL intent parser + optional Cloud Function LLM proxy, zero write authority).
- **Phase 9**: Automated backend & Flutter test suite covering all 20 test cases + deployment & operations documentation.
