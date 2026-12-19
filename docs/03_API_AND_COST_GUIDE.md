# SMART MASJID NETWORK — APIs, Free-Tier / Trial Budget & Operating Cost Guide

## 1. Staying Within Free / Trial Limits ("Trial Budget Mode")

Smart Masjid Network is architected so that early rollout and development stay within Firebase Spark / Blaze free-tier allowances and Google Maps monthly free credits without compromising security or functionality.

| Component | Free / Trial Allowance | How Our Implementation Stays Within Limits |
|---|---|---|
| **Firebase Authentication** | Phone Auth (free tier limits apply per region; Email/Password & Google Sign-In are free) | Primary Email/Password + Google Sign-In (zero cost) + Phone OTP when configured |
| **Cloud Firestore** | 50K reads/day, 20K writes/day, 20K deletes/day, 1 GiB storage | Geohash bounding queries + `limit(20)` pagination + Firestore offline persistence + client caching |
| **Firebase Storage** | 5 GiB stored, 1 GB/day download | Client-side image compression before upload (`maxWidth: 1200`, quality 75%) |
| **Firebase Cloud Messaging** | Unlimited free notifications | Used only for important announcements (`isImportantPush == true`), never every routine post |
| **Local Prayer Alarms** | \$0 (100% on-device) | All 5 daily prayers + Jumu'ah scheduled locally with `flutter_local_notifications` |
| **Google Maps SDK (Mobile)** | Free native mobile map loads | Standard MapView for Android/iOS |
| **Google Places API** | Covered by Google Cloud monthly Maps credit / trial | 500ms search debounce, 15-min geohash tile cache in Firestore (`places_tile_cache`), manual search fallback if disabled |
| **Directions** | \$0 via Google Maps Universal Deep Link | Opens native Google Maps navigation (`https://www.google.com/maps/dir/?api=1&destination=...`); Directions API polyline optional |
| **Lightweight AI Assistant** | \$0 local mode; optional Gemini Flash free tier | On-device/local deterministic NL parser handles search, nearest mosque, active mosque, and next Jamaat queries offline at \$0; optional Cloud Function Gemini proxy when `GEMINI_API_KEY` secret is set |

## 2. Secret Management Policy
- **Zero secrets in Flutter source code**: `GEMINI_API_KEY` and server-side `GOOGLE_PLACES_SERVER_KEY` are read exclusively via Firebase Cloud Functions `defineSecret(...)` / environment variables.
- Mobile Google Maps SDK keys (`AndroidManifest.xml` / `AppDelegate.swift`) must be restricted in Google Cloud Console by **Android Package Name + SHA-1** and **iOS Bundle Identifier**.
