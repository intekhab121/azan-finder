-- Seed verified Indian mosques, prayer timetables, organizations, and official announcements
insert into public.masjids (
  masjid_id, name, name_normalized, local_name, address, state, district, city, locality,
  latitude, longitude, geohash, timezone, verification_status, google_place_id, contact_name, contact_phone, follower_count
) values
  ('m_lal_1', 'Lal Masjid', 'lal masjid', 'لال مسجد', 'Sector 2, Sabzibagh, Patna', 'Bihar', 'Patna', 'Patna', 'Sabzibagh', 25.6120, 85.1580, 'tue123a', 'Asia/Kolkata', 'verified', 'gp_lal_1', 'Maulana Tariq', '+919800000001', 245),
  ('m_pili_1', 'Pili Masjid', 'pili masjid', 'پیلی مسجد', 'North Block, Dariyapur, Patna', 'Bihar', 'Patna', 'Patna', 'Dariyapur', 25.6160, 85.1620, 'tue123b', 'Asia/Kolkata', 'verified', null, 'Hafiz Salman', '+919800000002', 164),
  ('m_lal_2', 'Lal Masjid', 'lal masjid', 'لال مسجد', 'Kankarbagh Main Road, Patna', 'Bihar', 'Patna', 'Patna', 'Kankarbagh', 25.5950, 85.1890, 'tue123c', 'Asia/Kolkata', 'verified', null, 'Qari Yusuf', '+919800000003', 98),
  ('m_jama_delhi', 'Jama Masjid Delhi', 'jama masjid delhi', 'جامع مسجد دہلی', 'Meena Bazaar, Old Delhi', 'Delhi', 'Central Delhi', 'New Delhi', 'Chandni Chowk', 28.6507, 77.2334, 'ttnfv7g', 'Asia/Kolkata', 'verified', 'gp_jama_delhi', 'Imam Syed Bukhari', '+911123260000', 1850)
on conflict (masjid_id) do nothing;

insert into public.prayer_timings (
  masjid_id, timezone, fajr_adhan, fajr_jamaat, dhuhr_adhan, dhuhr_jamaat,
  asr_adhan, asr_jamaat, maghrib_adhan, maghrib_jamaat, isha_adhan, isha_jamaat,
  jumuah_adhan, jumuah_jamaat, schedule_type, version
) values
  ('m_lal_1', 'Asia/Kolkata', '04:32', '05:00', '12:15', '12:45', '16:15', '16:45', '18:12', '18:17', '19:45', '20:15', '12:30', '13:15', 'regular', 1),
  ('m_pili_1', 'Asia/Kolkata', '04:35', '05:10', '12:20', '13:00', '16:20', '16:50', '18:12', '18:18', '19:50', '20:20', '12:45', '13:30', 'regular', 1),
  ('m_lal_2', 'Asia/Kolkata', '04:40', '05:15', '12:30', '13:15', '16:30', '17:00', '18:12', '18:20', '20:00', '20:30', '12:45', '13:20', 'regular', 1),
  ('m_jama_delhi', 'Asia/Kolkata', '04:45', '05:15', '12:30', '13:15', '16:20', '16:50', '18:05', '18:10', '19:45', '20:15', '12:30', '13:15', 'regular', 1)
on conflict (masjid_id) do nothing;

insert into public.masjid_external_places (google_place_id, masjid_id, confidence, match_method)
values
  ('gp_lal_1', 'm_lal_1', 1.0, 'admin_linked'),
  ('gp_jama_delhi', 'm_jama_delhi', 1.0, 'admin_linked')
on conflict (google_place_id) do nothing;

insert into public.organizations (
  organization_id, name, category, description, address, city, state, contact_email, contact_phone, verification_status, follower_count
) values
  ('org_imarat', 'Imarat-e-Sharia', 'religious_org', 'Community welfare, educational guidance, and religious outreach institution.', 'Phulwari Sharif, Patna', 'Patna', 'Bihar', 'info@imarat.org', '+916122555000', 'verified', 1420),
  ('org_alnoor', 'Al-Noor Educational Trust', 'educational', 'Empowering youth through primary education, scholarships, and community learning.', 'Okhla, New Delhi', 'New Delhi', 'Delhi', 'contact@alnoortrust.org', '+911122003344', 'verified', 520)
on conflict (organization_id) do nothing;

insert into public.announcements (
  announcement_id, source_type, source_id, source_name, category, title, description, is_important_push, status
) values
  ('ann_seed_1', 'masjid', 'm_lal_1', 'Lal Masjid', 'jumuah', 'Jumu''ah Khutbah Schedule', 'First Jama''at at 1:15 PM. Please arrive 15 minutes early for Sunnah and peaceful seating.', true, 'active'),
  ('ann_seed_2', 'organization', 'org_imarat', 'Imarat-e-Sharia', 'ramadan', 'Hilal & Ramadan Preparation Notice', 'Official verified announcement regarding moon-sighting coordination and community timetable guidelines.', true, 'active'),
  ('ann_seed_3', 'organization', 'org_alnoor', 'Al-Noor Educational Trust', 'educational', 'Weekend Youth Seerah Workshop', 'Open educational session this Sunday at 10:00 AM for students and families.', false, 'active')
on conflict (announcement_id) do nothing;
