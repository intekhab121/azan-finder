# Smart Masjid Network

A production-ready Flutter mobile platform & Supabase backend connecting worshippers (Namazis), verified mosques, Islamic foundations, and religious organizations.

## Key Features
- **Eye-Friendly Soft White & Emerald Green UI**: Material Design 3 with `Plus Jakarta Sans` typography and English, Hindi, and Urdu (RTL) support.
- **Verified vs. Unlisted Discovery**: Canonical mosque identity (`masjid_id`), 3-stage duplicate detection, green Verified badges (authoritative Adhan/Jamaat timings), and red Not Listed badges from OpenStreetMap Overpass API.
- **Follow Many, 1 Active Prayer Alert**: Follow multiple mosques while activating offline Jamaat reminders for strictly one mosque at a time.
- **Role-Based Access Control**: Normal User, Mosque Admin, Organization Admin, and Super Admin enforced by PostgreSQL Row-Level Security (RLS) and transactional RPCs.
- **Community & Foundations**: Verified announcements from mosques and Islamic organizations, reporting, and a read-only lightweight Masjid AI assistant.

## Repository Structure
- `mobile/` — Flutter mobile application (`lib/`, `test/`, `android/`, `ios/`)
- `backend/` — Supabase PostgreSQL migrations, RLS policies, server RPCs, and tests
- `docs/` — Architecture, Database Schema, Cost Guide, Installation, QA Matrix, and UI Theme mockups

## Quick Start
```powershell
cd mobile
flutter pub get
flutter test
flutter run
```
