import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../config/maps_config.dart';
import '../models/domain_models.dart';
import '../services/media_compression_service.dart';
import '../utils/dedup_engine.dart';
import '../utils/error_formatter.dart';
import '../utils/geo_utils.dart';
import 'smart_masjid_repository.dart';

class SupabaseSmartMasjidRepository implements SmartMasjidRepository {
  final SupabaseClient _client;
  final _uuid = const Uuid();

  // 15-minute tile cache for free OpenStreetMap Overpass API queries
  final Map<String, ({DateTime fetchedAt, List<ExternalPlace> places})>
      _osmTileCache = {};
  // Single-flight deduplication so parallel cold-tile requests share 1 external call
  final Map<String, Future<List<ExternalPlace>>> _inflightTileFetches = {};
  // In-memory TTL read cache to cut redundant Postgres SELECTs at high concurrency
  final Map<String, ({DateTime fetchedAt, Object data})> _readCache = {};
  DateTime? _lastNoticePurgeAt;

  Future<T> _cachedRead<T>(
    String key,
    Duration ttl,
    Future<T> Function() loader,
  ) async {
    final hit = _readCache[key];
    if (hit != null && DateTime.now().difference(hit.fetchedAt) < ttl) {
      return hit.data as T;
    }
    final fresh = await loader();
    _readCache[key] = (fetchedAt: DateTime.now(), data: fresh as Object);
    return fresh;
  }

  void _invalidateReadCache(String prefix) {
    _readCache.removeWhere((k, _) => k.startsWith(prefix));
  }

  SupabaseSmartMasjidRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<T> _withTlsRetry<T>(Future<T> Function() fn) async {
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await fn();
      } on HandshakeException catch (e) {
        lastError = e;
      } on SocketException catch (e) {
        lastError = e;
      } on http.ClientException catch (e) {
        lastError = e;
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('handshake') ||
            msg.contains('connection terminated') ||
            msg.contains('connection reset')) {
          lastError = e;
        } else {
          rethrow;
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 350 * (attempt + 1)));
    }
    throw StateError(
      'Secure connection was interrupted (${lastError ?? 'network error'}). Please check internet and try again.',
    );
  }

  @override
  Stream<AppUser?> watchCurrentUser() {
    return _client.auth.onAuthStateChange.asyncMap((state) async {
      final user = state.session?.user;
      if (user == null) return null;
      return getCurrentUser();
    });
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    final row = await _client
        .from('users')
        .select()
        .eq('uid', authUser.id)
        .maybeSingle();
    if (row == null) {
      return AppUser(
        uid: authUser.id,
        displayName:
            authUser.userMetadata?['display_name'] as String? ?? 'Namazi',
        email: authUser.email,
      );
    }
    return _userFromRow(row);
  }

  @override
  Future<AppUser> signInWithEmail(String email, String password) async {
    final cleanEmail = ErrorFormatter.normalizeEmail(email);
    try {
      final res = await _withTlsRetry(
        () => _client.auth.signInWithPassword(
          email: cleanEmail,
          password: password,
        ),
      );
      if (res.user == null) {
        throw StateError('Sign in failed. Please check your email and password.');
      }
      return (await getCurrentUser()) ??
          AppUser(uid: res.user!.id, displayName: 'Namazi', email: cleanEmail);
    } on AuthException catch (e) {
      if (e.code == 'email_not_confirmed' ||
          e.message.toLowerCase().contains('email not confirmed')) {
        throw EmailConfirmationRequiredException(
          cleanEmail,
          'Your email is not confirmed yet. Check your inbox for the verification link, or tap "Resend Confirmation Email" below.',
        );
      }
      throw StateError(e.message);
    }
  }

  @override
  Future<AppUser> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    final cleanEmail = ErrorFormatter.normalizeEmail(email);
    try {
      final res = await _withTlsRetry(
        () => _client.auth.signUp(
          email: cleanEmail,
          password: password,
          data: {'display_name': name.trim()},
        ),
      );
      if (res.user == null) {
        throw StateError('Registration failed.');
      }
      if (res.session == null) {
        // Trigger 0007 auto-confirmed email on insert -> sign in immediately!
        await _withTlsRetry(
          () => _client.auth.signInWithPassword(
            email: cleanEmail,
            password: password,
          ),
        );
      }
      return (await getCurrentUser()) ??
          AppUser(
            uid: res.user!.id,
            displayName: name.trim(),
            email: cleanEmail,
          );
    } on AuthException catch (e) {
      throw StateError(e.message);
    }
  }

  @override
  Future<void> resendConfirmationEmail(String email) async {
    await _withTlsRetry(
      () => _client.auth.resend(
        type: OtpType.signup,
        email: ErrorFormatter.normalizeEmail(email),
      ),
    );
  }

  static const String _publicMasjidSelect =
      'masjid_id, name, local_name, photo_url, gallery_urls, address, state, district, city, locality, latitude, longitude, geohash, timezone, verification_status, google_place_id, primary_admin_uid, follower_count, prayer_timings(*)';

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Ensure local sign-out never fails on stale sockets during account switching.
    }
  }

  @override
  Future<void> deleteAccount() async {
    final res = await _client.functions.invoke(
      'cloudinary-sign',
      body: {'action': 'delete_account'},
    );
    if (res.status != 200) {
      throw StateError('Unable to delete account right now. Please try again.');
    }
    await signOut();
  }

  @override
  Future<void> updateUserPreferences({
    String? preferredLanguage,
    String? timeFormat,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (preferredLanguage != null) {
      updates['preferred_language'] = preferredLanguage;
    }
    if (timeFormat != null) updates['time_format'] = timeFormat;
    await _client.from('users').update(updates).eq('uid', uid);
  }

  @override
  Future<void> updateUserProfile({
    String? displayName,
    String? avatarUrl,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');
    final res = await _client.rpc('update_own_profile', params: {
      'p_display_name':
          (displayName != null && displayName.trim().isNotEmpty)
              ? displayName.trim()
              : null,
      'p_avatar_url':
          (avatarUrl != null && avatarUrl.trim().isNotEmpty)
              ? avatarUrl.trim()
              : null,
    });
    if (avatarUrl != null &&
        avatarUrl.trim().isNotEmpty &&
        res is Map &&
        res['old_avatar_url'] is String) {
      final oldUrl = (res['old_avatar_url'] as String).trim();
      if (oldUrl.isNotEmpty &&
          oldUrl != avatarUrl.trim() &&
          oldUrl.contains('res.cloudinary.com')) {
        unawaited(
          _client.functions
              .invoke(
                'cloudinary-sign',
                body: {'action': 'delete', 'url': oldUrl},
              )
              .then((_) {})
              .catchError((_) {}),
        );
      }
    }
  }

  @override
  Future<String> uploadMediaBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.05);
    final lower = path.toLowerCase().trim();
    const blockedExts = [
      '.svg',
      '.html',
      '.htm',
      '.js',
      '.mjs',
      '.exe',
      '.apk',
      '.sh',
      '.bat',
      '.php',
      '.xml',
    ];
    if (blockedExts.any(lower.endsWith)) {
      throw StateError('Unsupported or unsafe file type blocked.');
    }
    var resolvedMime = contentType.toLowerCase().trim();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      resolvedMime = 'image/jpeg';
    }
    if (lower.endsWith('.png')) resolvedMime = 'image/png';
    if (lower.endsWith('.webp')) resolvedMime = 'image/webp';
    if (lower.endsWith('.gif')) resolvedMime = 'image/gif';
    if (lower.endsWith('.mp3')) resolvedMime = 'audio/mpeg';
    if (lower.endsWith('.wav')) resolvedMime = 'audio/wav';
    if (lower.endsWith('.m4a') || lower.endsWith('.aac')) {
      resolvedMime = 'audio/mp4';
    }
    if (lower.endsWith('.ogg')) resolvedMime = 'audio/ogg';
    if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) {
      resolvedMime = 'video/mp4';
    }
    if (lower.endsWith('.mov')) resolvedMime = 'video/quicktime';
    if (lower.endsWith('.webm')) resolvedMime = 'video/webm';
    if (lower.endsWith('.pdf')) resolvedMime = 'application/pdf';

    const allowedMimes = {
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/gif',
      'audio/mpeg',
      'audio/wav',
      'audio/mp4',
      'audio/ogg',
      'audio/aac',
      'video/mp4',
      'video/quicktime',
      'video/webm',
      'application/pdf',
    };
    if (!allowedMimes.contains(resolvedMime)) {
      throw StateError('Unsupported file format ($resolvedMime).');
    }

    var payload = bytes;
    final isImage = resolvedMime.startsWith('image/');
    if (isImage) {
      payload = await MediaCompressionService.compressImageBytes(
        bytes,
        isPng: resolvedMime == 'image/png',
      );
    }
    onProgress?.call(0.15);

    if (isImage && payload.length > 10 * 1024 * 1024) {
      throw StateError('Image is too large (max 10 MB after compression).');
    }
    if (resolvedMime.startsWith('audio/') && payload.length > 15 * 1024 * 1024) {
      throw StateError('Audio file is too large (max 15 MB).');
    }
    if (resolvedMime.startsWith('video/') && payload.length > 48 * 1024 * 1024) {
      throw StateError('Video clip is too large (max 48 MB).');
    }

    // Cloudinary Free caps raw/PDF at 10 MB and Supabase Storage caps at 50 MB.
    final isPdf = resolvedMime == 'application/pdf';
    if (isPdf && payload.length > 48 * 1024 * 1024) {
      final mb = (payload.length / 1048576).toStringAsFixed(1);
      throw StateError(
        'PDF is $mb MB. Direct upload supports up to 48 MB (10 MB on Cloudinary). Host huge books on GitHub Releases / Archive.org and paste the HTTPS PDF link.',
      );
    }
    final skipCloudinaryForLargePdf = isPdf && payload.length > 9500 * 1024;

    // 1. Primary Large Cloud Storage: Cloudinary signed direct upload via Edge Function
    if (!skipCloudinaryForLargePdf) {
      final resourceType = isImage
          ? 'image'
          : (resolvedMime.startsWith('video/') ||
                  resolvedMime.startsWith('audio/'))
              ? 'video'
              : 'raw';
      final normalizedPath = path.replaceAll('\\', '/');
      final slashIdx = normalizedPath.lastIndexOf('/');
      final subDir = slashIdx > 0 ? normalizedPath.substring(0, slashIdx) : '';
      final fileName = slashIdx >= 0
          ? normalizedPath.substring(slashIdx + 1)
          : normalizedPath;
      final publicIdBase = fileName.contains('.')
          ? fileName.substring(0, fileName.lastIndexOf('.'))
          : fileName;
      final folder = subDir.isNotEmpty
          ? 'azan_finder/$bucket/$subDir'
          : 'azan_finder/$bucket';

      try {
        final signRes = await _client.functions.invoke(
          'cloudinary-sign',
          body: {
            'folder': folder,
            'publicId': '${publicIdBase}_${_uuid.v4().substring(0, 6)}',
            'resourceType': resourceType,
          },
        );
        final rawSign = signRes.data;
        final Map<String, dynamic>? signData = rawSign is Map
            ? Map<String, dynamic>.from(rawSign)
            : (rawSign is String
                ? Map<String, dynamic>.from(jsonDecode(rawSign) as Map)
                : null);
        if (signRes.status == 200 &&
            signData != null &&
            signData['configured'] == true &&
            signData['uploadUrl'] != null) {
          onProgress?.call(0.22);
          final req = http.MultipartRequest(
            'POST',
            Uri.parse(signData['uploadUrl'] as String),
          )
            ..fields['api_key'] = '${signData['apiKey']}'
            ..fields['timestamp'] = '${signData['timestamp']}'
            ..fields['signature'] = '${signData['signature']}'
            ..fields['folder'] = '${signData['folder']}'
            ..fields['public_id'] = '${signData['publicId']}'
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                payload,
                filename: fileName.isEmpty ? 'upload.bin' : fileName,
              ),
            );

          final totalBytes = req.contentLength;
          final bodyBytes = await req.finalize().toBytes();
          final streamedReq = http.StreamedRequest(
            'POST',
            Uri.parse(signData['uploadUrl'] as String),
          );
          streamedReq.headers.addAll(req.headers);
          streamedReq.contentLength = bodyBytes.length;

          const chunkSize = 32768;
          unawaited(() async {
            var sent = 0;
            while (sent < bodyBytes.length) {
              final end = (sent + chunkSize < bodyBytes.length)
                  ? sent + chunkSize
                  : bodyBytes.length;
              streamedReq.sink.add(bodyBytes.sublist(sent, end));
              sent = end;
              if (totalBytes > 0) {
                final pct = 0.22 + (sent / totalBytes) * 0.74;
                onProgress?.call(pct.clamp(0.22, 0.96));
              }
            }
            await streamedReq.sink.close();
          }());

          final streamed = await streamedReq.send().timeout(
                Duration(seconds: resourceType == 'video' ? 180 : 90),
              );
          final bodyStr = await streamed.stream.bytesToString();
          if (streamed.statusCode == 200 || streamed.statusCode == 201) {
            final parsed = jsonDecode(bodyStr) as Map<String, dynamic>;
            final secureUrl = (parsed['secure_url'] ?? parsed['url'] ?? '')
                .toString()
                .trim();
            if (secureUrl.isNotEmpty) {
              onProgress?.call(1.0);
              return secureUrl;
            }
          }
          throw StateError(
            'Cloud media upload failed (${streamed.statusCode}).',
          );
        }
      } on FunctionException catch (e) {
        if (e.status != 503) {
          rethrow;
        }
      }
    }

    onProgress?.call(0.5);
    await _client.storage.from(bucket).uploadBinary(
          path,
          payload,
          fileOptions: FileOptions(contentType: resolvedMime, upsert: false),
        );
    onProgress?.call(1.0);
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  @override
  Future<DedupOutput> searchMasjids({
    required String query,
    required double latitude,
    required double longitude,
    bool simulatePlacesUnavailable = false,
    int limit = 60,
    int offset = 0,
  }) async {
    final qLower = query.trim().toLowerCase();
    List<Masjid> allVerified = [];
    try {
      final rpcRows = await _withTlsRetry(
        () => _client.rpc(
          'search_masjids_near',
          params: {
            'p_lat': latitude,
            'p_lng': longitude,
            'p_radius_km': qLower.isEmpty ? 50.0 : 500.0,
            'p_query': query.trim(),
            'p_limit': limit,
            'p_offset': offset,
          },
        ),
      );
      if (rpcRows is List) {
        for (final raw in rpcRows) {
          final row = Map<String, dynamic>.from(raw as Map);
          final mMap = row['masjid'] as Map?;
          if (mMap == null) continue;
          final combined = Map<String, dynamic>.from(mMap);
          if (row['timings'] != null) {
            combined['prayer_timings'] = row['timings'];
          }
          allVerified.add(_masjidFromRow(combined));
        }
      }
    } catch (_) {
      final rows = await _withTlsRetry(
        () => _client
            .from('masjids')
            .select(_publicMasjidSelect)
            .eq('verification_status', 'verified')
            .limit(60),
      );
      allVerified = [for (final raw in rows) _masjidFromRow(raw)];
    }

    final internalMasjids = <Masjid>[];
    final fuzzyMatchedIds = <String>{};

    if (qLower.isEmpty) {
      internalMasjids.addAll(allVerified);
    } else {
      for (final m in allVerified) {
        final haystack = '${m.name} ${m.locality} ${m.city} ${m.address}';
        if (haystack.toLowerCase().contains(qLower) ||
            DedupEngine.fuzzySearchScore(qLower, haystack) >= 0.56) {
          internalMasjids.add(m);
          fuzzyMatchedIds.add(m.masjidId);
        }
      }

      // Server-side pg_trgm fuzzy RPC fallback for misspelt queries
      if (internalMasjids.isEmpty) {
        try {
          final rpcRows = await _client.rpc(
            'fuzzy_search_masjids',
            params: {'p_query': query.trim()},
          );
          if (rpcRows is List) {
            for (final r in rpcRows) {
              final id = r['masjid_id'] as String?;
              if (id == null || fuzzyMatchedIds.contains(id)) continue;
              final full = allVerified.where((m) => m.masjidId == id).firstOrNull;
              if (full != null) {
                internalMasjids.add(full);
                fuzzyMatchedIds.add(id);
              } else {
                final single = await getMasjidById(id);
                if (single != null && single.isVerified) {
                  internalMasjids.add(single);
                  fuzzyMatchedIds.add(id);
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    final verifiedIds = [for (final m in internalMasjids) m.masjidId];
    final extMap = <String, String>{};
    if (verifiedIds.isNotEmpty) {
      try {
        final extRows = await _client
            .from('masjid_external_places')
            .select('google_place_id, masjid_id')
            .inFilter('masjid_id', verifiedIds);
        for (final r in extRows) {
          extMap[r['google_place_id'] as String] = r['masjid_id'] as String;
        }
      } catch (_) {}
    }

    var externalPlaces = simulatePlacesUnavailable
        ? const <ExternalPlace>[]
        : await _fetchNearbyOsmMasjids(latitude, longitude, qLower);

    // If user searched a place/locality name and OSM/direct results are sparse,
    // geocode the area and load real unlisted & listed mosques around that location.
    if (!simulatePlacesUnavailable && qLower.length >= 3 && externalPlaces.isEmpty) {
      final place = await geocodePlaceQuery(query);
      if (place != null) {
        externalPlaces =
            await _fetchNearbyOsmMasjids(place.latitude, place.longitude, '');
      }
    }

    final dedup = DedupEngine.mergeAndDeduplicate(
      internalMasjids: internalMasjids,
      externalPlaces: externalPlaces,
      externalPlaceMapping: extMap,
      userLat: latitude,
      userLng: longitude,
    );

    final suggestions = <String>[];
    if (qLower.isNotEmpty) {
      final hasExact =
          dedup.items.any((i) => i.name.toLowerCase().contains(qLower));
      if (!hasExact) {
        final scored = allVerified
            .map((m) => (
                  name: m.name,
                  score: DedupEngine.fuzzySearchScore(qLower, m.name),
                ))
            .where((e) => e.score >= 0.40)
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score));
        for (final s in scored.take(3)) {
          if (!suggestions.contains(s.name)) suggestions.add(s.name);
        }
      }
    }

    return DedupOutput(
      items: dedup.items,
      uncertainCandidates: dedup.uncertainCandidates,
      suggestions: suggestions,
    );
  }

  @override
  Future<GeoPlaceMatch?> geocodePlaceQuery(String query) async {
    final list = await autocompletePlaces(query);
    return list.firstOrNull;
  }

  @override
  Future<List<GeoPlaceMatch>> autocompletePlaces(
    String query, {
    double? nearLat,
    double? nearLng,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    final results = <GeoPlaceMatch>[];

    // 1. Google Places API (New) Text Search + Legacy fallback if key is configured
    if (MapsConfig.hasGoogleKey) {
      try {
        final uri = Uri.https('places.googleapis.com', '/v1/places:searchText');
        final res = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': MapsConfig.googleMapsApiKey,
                'X-Goog-FieldMask':
                    'places.id,places.displayName,places.formattedAddress,places.location',
              },
              body: jsonEncode({
                'textQuery': trimmed,
                'maxResultCount': 8,
                if (nearLat != null && nearLng != null)
                  'locationBias': {
                    'circle': {
                      'center': {'latitude': nearLat, 'longitude': nearLng},
                      'radius': 25000.0,
                    },
                  },
              }),
            )
            .timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          for (final item in (data['places'] as List? ?? const [])) {
            final loc = item['location'] as Map?;
            final lat = (loc?['latitude'] as num?)?.toDouble();
            final lng = (loc?['longitude'] as num?)?.toDouble();
            if (lat == null || lng == null) continue;
            final name = item['displayName']?['text'] ?? trimmed;
            final addr = item['formattedAddress'] ?? '';
            results.add(GeoPlaceMatch(
              latitude: lat,
              longitude: lng,
              displayName: addr.toString().isNotEmpty ? '$name • $addr' : '$name',
            ));
          }
          if (results.isNotEmpty) return results;
        }
      } catch (_) {}

      try {
        final uri = Uri.https(
          'maps.googleapis.com',
          '/maps/api/place/textsearch/json',
          {
            'query': trimmed,
            if (nearLat != null && nearLng != null)
              'location': '$nearLat,$nearLng',
            'radius': '25000',
            'key': MapsConfig.googleMapsApiKey,
          },
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          for (final item in (data['results'] as List? ?? const []).take(6)) {
            final loc = item['geometry']?['location'] as Map?;
            final lat = (loc?['lat'] as num?)?.toDouble();
            final lng = (loc?['lng'] as num?)?.toDouble();
            if (lat == null || lng == null) continue;
            results.add(GeoPlaceMatch(
              latitude: lat,
              longitude: lng,
              displayName: '${item['name'] ?? trimmed} • ${item['formatted_address'] ?? ''}',
            ));
          }
          if (results.isNotEmpty) return results;
        }
      } catch (_) {}
    }

    // 2. Fast free Photon geocoder (great Indian city/masjid autocomplete)
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': trimmed,
        'limit': '6',
        if (nearLat != null) 'lat': nearLat.toString(),
        if (nearLng != null) 'lon': nearLng.toString(),
      });
      final res = await http
          .get(uri, headers: {'User-Agent': 'AzanFinderApp/1.0'})
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final features = (json['features'] as List?) ?? const [];
        for (final f in features) {
          final coords = f['geometry']?['coordinates'] as List?;
          final props = f['properties'] as Map<String, dynamic>? ?? const {};
          if (coords == null || coords.length < 2) continue;
          final lon = (coords[0] as num).toDouble();
          final lat = (coords[1] as num).toDouble();
          final parts = [
            props['name'],
            props['street'],
            props['city'] ?? props['district'],
            props['state'],
          ].where((e) => e != null && e.toString().isNotEmpty).take(3).join(', ');
          results.add(GeoPlaceMatch(
            latitude: lat,
            longitude: lon,
            displayName: parts.isEmpty ? trimmed : parts,
          ));
        }
        if (results.isNotEmpty) return results;
      }
    } catch (_) {}

    // 3. Fallback Nominatim geocoder
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': trimmed,
        'format': 'json',
        'limit': '4',
      });
      final res = await http
          .get(uri, headers: {'User-Agent': 'AzanFinderApp/1.0 (smart-masjid)'})
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        for (final first in list) {
          final lat = double.tryParse((first['lat'] ?? '').toString());
          final lon = double.tryParse((first['lon'] ?? '').toString());
          if (lat == null || lon == null) continue;
          results.add(GeoPlaceMatch(
            latitude: lat,
            longitude: lon,
            displayName: (first['display_name'] ?? trimmed)
                .toString()
                .split(',')
                .take(3)
                .join(', '),
          ));
        }
      }
    } catch (_) {}
    return results;
  }

  Future<List<ExternalPlace>> _fetchNearbyOsmMasjids(
    double lat,
    double lng,
    String queryLower,
  ) async {
    final tileKey =
        '${(lat * 20).round()}_${(lng * 20).round()}'; // ~5km shared grid tile
    final cached = _osmTileCache[tileKey];
    List<ExternalPlace> places = const [];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt).inMinutes < 15 &&
        cached.places.isNotEmpty) {
      places = cached.places;
    } else {
      // Check Supabase shared 7-day OSM cache first so 20K concurrent users share 1 tile
      try {
        final dbTile = await _client
            .from('osm_tile_cache')
            .select('places, updated_at')
            .eq('tile_key', tileKey)
            .maybeSingle()
            .timeout(const Duration(seconds: 3));
        if (dbTile != null) {
          final updated = DateTime.tryParse((dbTile['updated_at'] ?? '').toString());
          if (updated != null &&
              DateTime.now().difference(updated).inDays < 14) {
            final rawList = (dbTile['places'] as List?) ?? const [];
            if (rawList.isNotEmpty) {
              places = [
                for (final item in rawList)
                  ExternalPlace(
                    googlePlaceId: (item['id'] ?? '').toString(),
                    name: (item['name'] ?? 'Masjid').toString(),
                    address: (item['address'] ?? 'Map Location').toString(),
                    latitude: (item['lat'] as num).toDouble(),
                    longitude: (item['lng'] as num).toDouble(),
                  ),
              ];
              _osmTileCache[tileKey] = (fetchedAt: DateTime.now(), places: places);
            }
          }
        }
      } catch (_) {}
    }

    if (places.isEmpty) {
      final flight = _inflightTileFetches[tileKey] ??
          (_inflightTileFetches[tileKey] =
              _fetchFreshExternalTile(tileKey, lat, lng));
      try {
        places = await flight;
      } finally {
        if (identical(_inflightTileFetches[tileKey], flight)) {
          _inflightTileFetches.remove(tileKey);
        }
      }
    }

    if (queryLower.isEmpty) return places;
    return places
        .where(
          (p) =>
              p.name.toLowerCase().contains(queryLower) ||
              p.address.toLowerCase().contains(queryLower) ||
              DedupEngine.fuzzySearchScore(queryLower, p.name) >= 0.50,
        )
        .toList();
  }

  Future<List<ExternalPlace>> _fetchFreshExternalTile(
    String tileKey,
    double lat,
    double lng,
  ) async {
    final fetched = <String, ExternalPlace>{};

      // A. Google Places API (New) Nearby Search + Legacy fallback when key is configured
      if (MapsConfig.hasGoogleKey) {
        try {
          final uri =
              Uri.https('places.googleapis.com', '/v1/places:searchNearby');
          final res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'X-Goog-Api-Key': MapsConfig.googleMapsApiKey,
                  'X-Goog-FieldMask':
                      'places.id,places.displayName,places.formattedAddress,places.location',
                },
                body: jsonEncode({
                  'includedTypes': ['mosque'],
                  'maxResultCount': 20,
                  'locationRestriction': {
                    'circle': {
                      'center': {'latitude': lat, 'longitude': lng},
                      'radius': 10000.0,
                    },
                  },
                }),
              )
              .timeout(const Duration(seconds: 6));
          if (res.statusCode == 200) {
            final data = jsonDecode(res.body) as Map<String, dynamic>;
            for (final raw in (data['places'] as List? ?? const [])) {
              final pid = (raw['id'] ?? '').toString();
              final loc = raw['location'] as Map?;
              final pLat = (loc?['latitude'] as num?)?.toDouble();
              final pLng = (loc?['longitude'] as num?)?.toDouble();
              if (pid.isEmpty || pLat == null || pLng == null) continue;
              fetched[pid] = ExternalPlace(
                googlePlaceId: pid,
                name: (raw['displayName']?['text'] ?? 'Masjid').toString(),
                address:
                    (raw['formattedAddress'] ?? 'Nearby Masjid').toString(),
                latitude: pLat,
                longitude: pLng,
              );
            }
          }
        } catch (_) {}

        if (fetched.isEmpty) {
          try {
            final uri = Uri.https(
              'maps.googleapis.com',
              '/maps/api/place/nearbysearch/json',
              {
                'location': '$lat,$lng',
                'radius': '10000',
                'type': 'mosque',
                'key': MapsConfig.googleMapsApiKey,
              },
            );
            final res = await http.get(uri).timeout(const Duration(seconds: 5));
            if (res.statusCode == 200) {
              final data = jsonDecode(res.body) as Map<String, dynamic>;
              for (final raw in (data['results'] as List? ?? const [])) {
                final pid = (raw['place_id'] ?? '').toString();
                final loc = raw['geometry']?['location'] as Map?;
                final pLat = (loc?['lat'] as num?)?.toDouble();
                final pLng = (loc?['lng'] as num?)?.toDouble();
                if (pid.isEmpty || pLat == null || pLng == null) continue;
                fetched[pid] = ExternalPlace(
                  googlePlaceId: pid,
                  name: (raw['name'] ?? 'Masjid').toString(),
                  address: (raw['vicinity'] ?? 'Nearby Masjid').toString(),
                  latitude: pLat,
                  longitude: pLng,
                );
              }
            }
          } catch (_) {}
        }
      }

      // B. Multi-mirror fast indexed Overpass + Photon merged together (100% free, zero billing)
      if (fetched.length < 10) {
        final overpass =
            '[out:json][timeout:10];('
            'nwr["amenity"="place_of_worship"]["religion"="muslim"](around:20000,$lat,$lng);'
            'nwr["building"="mosque"](around:20000,$lat,$lng);'
            ');out center 100;';

        const mirrors = [
          'https://overpass-api.de/api/interpreter',
          'https://overpass.kumi.systems/api/interpreter',
          'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
        ];
        for (final mirror in mirrors) {
          try {
            final res = await http
                .post(
                  Uri.parse(mirror),
                  headers: const {
                    'User-Agent': 'MajlisApp/1.0 (https://smartmasjid.app)',
                    'Accept': 'application/json',
                  },
                  body: {'data': overpass},
                )
                .timeout(const Duration(seconds: 7));
            if (res.statusCode != 200) continue;
            final json = jsonDecode(res.body) as Map<String, dynamic>;
            final elements = (json['elements'] as List?) ?? const [];
            var addedOsm = false;
            for (final raw in elements) {
              final el = raw as Map<String, dynamic>;
              final tags =
                  (el['tags'] as Map<String, dynamic>?) ?? const {};
              final center = el['center'] as Map<String, dynamic>?;
              final pLat = (el['lat'] ?? center?['lat'] ?? 0.0) as num;
              final pLng = (el['lon'] ?? center?['lon'] ?? 0.0) as num;
              if (pLat == 0.0 || pLng == 0.0) continue;
              final id = 'osm_${el['type']}_${el['id']}';
              final name = (tags['name'] ??
                      tags['name:en'] ??
                      tags['name:hi'] ??
                      'Unlisted Local Masjid')
                  .toString();
              final addr = (tags['addr:full'] ??
                      tags['addr:street'] ??
                      tags['addr:suburb'] ??
                      tags['addr:city'] ??
                      'Map Location (Not Listed)')
                  .toString();
              fetched.putIfAbsent(
                id,
                () => ExternalPlace(
                  googlePlaceId: id,
                  name: name,
                  address: addr,
                  latitude: pLat.toDouble(),
                  longitude: pLng.toDouble(),
                ),
              );
              addedOsm = true;
            }
            if (addedOsm) break;
          } catch (_) {}
        }

        // C. Query Photon fallback only when Overpass yielded < 5 results
        if (fetched.length < 5) {
          await Future.wait([
            for (final term in const ['masjid', 'jama masjid'])
            () async {
              try {
                final uri = Uri.https('photon.komoot.io', '/api/', {
                  'q': term,
                  'lat': lat.toString(),
                  'lon': lng.toString(),
                  'limit': '25',
                });
                final res = await http
                    .get(uri, headers: const {'User-Agent': 'AzanFinderApp/1.0'})
                    .timeout(const Duration(seconds: 5));
                if (res.statusCode == 200) {
                  final data = jsonDecode(res.body) as Map<String, dynamic>;
                  for (final f in (data['features'] as List? ?? const [])) {
                    final coords = f['geometry']?['coordinates'] as List?;
                    final props = f['properties'] as Map<String, dynamic>? ?? {};
                    if (coords == null || coords.length < 2) continue;
                    if (props['osm_key'] == 'highway') continue;
                    final pLng = (coords[0] as num).toDouble();
                    final pLat = (coords[1] as num).toDouble();
                    if (GeoUtils.haversineMeters(lat, lng, pLat, pLng) > 25000) {
                      continue;
                    }
                    final alreadyNear = fetched.values.any(
                      (e) =>
                          GeoUtils.haversineMeters(
                            e.latitude,
                            e.longitude,
                            pLat,
                            pLng,
                          ) <
                          60,
                    );
                    if (alreadyNear) continue;
                    final id = 'photon_${props['osm_id'] ?? '${pLat}_$pLng'}';
                    fetched.putIfAbsent(
                      id,
                      () => ExternalPlace(
                        googlePlaceId: id,
                        name: (props['name'] ?? 'Unlisted Masjid').toString(),
                        address: [
                          props['street'],
                          props['city'] ?? props['district'],
                          props['state'],
                        ]
                            .where((e) => e != null && e.toString().isNotEmpty)
                            .join(', '),
                        latitude: pLat,
                        longitude: pLng,
                      ),
                    );
                  }
                }
                  } catch (_) {}
                }(),
          ]);
        }
      }

      final places = fetched.values.toList();
      if (places.isNotEmpty) {
        _osmTileCache[tileKey] = (fetchedAt: DateTime.now(), places: places);
        try {
          await _client.rpc(
            'upsert_osm_tile_cache',
            params: {
              'p_tile_key': tileKey,
              'p_places': [
                for (final p in places.take(120))
                  {
                    'id': p.googlePlaceId,
                    'name': p.name,
                    'address': p.address,
                    'lat': p.latitude,
                    'lng': p.longitude,
                  },
              ],
            },
          );
        } catch (_) {}
      }
      return places;
    }

  @override
  Future<Masjid?> getMasjidById(String masjidId) async {
    final row = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .eq('masjid_id', masjidId)
        .maybeSingle();
    if (row == null) return null;
    return _masjidFromRow(row);
  }

  @override
  Future<Masjid> registerMasjid({
    required String name,
    String? localName,
    String? photoUrl,
    required String address,
    required String state,
    required String district,
    required String city,
    required String locality,
    required double latitude,
    required double longitude,
    required String contactName,
    required String contactPhone,
    String? googlePlaceId,
    required PrayerTimings initialTimings,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required to register a masjid.');
    final masjidId = 'msj_${_uuid.v4().substring(0, 8)}';
    final geohash = GeoUtils.encodeGeohash(latitude, longitude);

    await _client.from('masjids').insert({
      'masjid_id': masjidId,
      'name': name.trim(),
      'name_normalized': name.trim().toLowerCase(),
      'local_name': localName?.trim(),
      'photo_url': photoUrl,
      'address': address.trim(),
      'state': state.trim(),
      'district': district.trim(),
      'city': city.trim(),
      'locality': locality.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'geohash': geohash,
      'verification_status': 'pending',
      'google_place_id': googlePlaceId,
      'primary_admin_uid': uid,
      'contact_name': contactName.trim(),
      'contact_phone': contactPhone.trim(),
    });

    await _client.from('masjid_verifications').insert({
      'verification_id': 'ver_$masjidId',
      'masjid_id': masjidId,
      'submitted_by_uid': uid,
      'applicant_name': contactName.trim(),
      'applicant_phone': contactPhone.trim(),
      'status': 'pending',
    });

    await _client.from('prayer_timings').insert({
      'masjid_id': masjidId,
      'timezone': initialTimings.timezone,
      'fajr_adhan': initialTimings.fajrAdhan,
      'fajr_jamaat': initialTimings.fajrJamaat,
      'dhuhr_adhan': initialTimings.dhuhrAdhan,
      'dhuhr_jamaat': initialTimings.dhuhrJamaat,
      'asr_adhan': initialTimings.asrAdhan,
      'asr_jamaat': initialTimings.asrJamaat,
      'maghrib_adhan': initialTimings.maghribAdhan,
      'maghrib_jamaat': initialTimings.maghribJamaat,
      'isha_adhan': initialTimings.ishaAdhan,
      'isha_jamaat': initialTimings.ishaJamaat,
      'jumuah_adhan': initialTimings.jumuahAdhan,
      'jumuah_jamaat': initialTimings.jumuahJamaat,
      'schedule_type': initialTimings.scheduleType.name,
      'updated_by_uid': uid,
    });

    return (await getMasjidById(masjidId))!;
  }

  @override
  Future<Masjid> updateMasjidMedia({
    required String masjidId,
    String? photoUrl,
    List<String>? galleryUrls,
  }) async {
    await _client.rpc('update_masjid_media_rpc', params: {
      'p_masjid_id': masjidId,
      'p_photo_url': photoUrl,
      'p_gallery_urls': galleryUrls,
    });
    return (await getMasjidById(masjidId))!;
  }

  @override
  Future<List<Masjid>> getManagedMasjids(String uid) async {
    final currentUser = await getCurrentUser();
    if (currentUser?.role == UserRole.superAdmin) {
      final rows = await _client
          .from('masjids')
          .select('*, prayer_timings(*)')
          .order('created_at', ascending: false)
          .limit(60);
      return rows.map(_masjidFromRow).toList();
    }

    final adminRows = await _client
        .from('masjid_admins')
        .select('masjid_id')
        .eq('uid', uid)
        .eq('is_active', true);
    final ownedRows = await _client
        .from('masjids')
        .select('masjid_id')
        .eq('primary_admin_uid', uid);

    final ids = <String>{
      for (final r in adminRows) r['masjid_id'] as String,
      for (final r in ownedRows) r['masjid_id'] as String,
    };
    final result = <Masjid>[];
    for (final id in ids) {
      final m = await getMasjidById(id);
      if (m != null) result.add(m);
    }
    return result;
  }

  @override
  Future<PrayerTimings> updateTimetable({
    required String masjidId,
    required PrayerTimings timings,
    bool confirmUnusualChange = false,
    String? changeSummary,
  }) async {
    final res = await _client.rpc('update_masjid_timetable', params: {
      'p_masjid_id': masjidId,
      'p_timezone': timings.timezone,
      'p_fajr_adhan': timings.fajrAdhan,
      'p_fajr_jamaat': timings.fajrJamaat,
      'p_dhuhr_adhan': timings.dhuhrAdhan,
      'p_dhuhr_jamaat': timings.dhuhrJamaat,
      'p_asr_adhan': timings.asrAdhan,
      'p_asr_jamaat': timings.asrJamaat,
      'p_maghrib_adhan': timings.maghribAdhan,
      'p_maghrib_jamaat': timings.maghribJamaat,
      'p_isha_adhan': timings.ishaAdhan,
      'p_isha_jamaat': timings.ishaJamaat,
      'p_jumuah_adhan': timings.jumuahAdhan,
      'p_jumuah_jamaat': timings.jumuahJamaat,
      'p_schedule_type': timings.scheduleType.name,
      'p_confirm_unusual': confirmUnusualChange,
      'p_change_summary': changeSummary,
    });
    return _timingsFromRow(Map<String, dynamic>.from(res as Map));
  }

  @override
  Future<List<Map<String, dynamic>>> getTimetableHistory(String masjidId) async {
    final rows = await _client
        .from('timetable_history')
        .select('version, change_summary, changed_at')
        .eq('masjid_id', masjidId)
        .order('changed_at', ascending: false)
        .limit(20);
    return rows
        .map((r) => {
              'version': r['version'],
              'changeSummary': r['change_summary'],
            })
        .toList();
  }

  @override
  Future<List<Masjid>> getFollowedMasjids(String uid) async {
    try {
      final rpcRows = await _client.rpc(
        'get_followed_masjids_batch',
        params: {'p_uid': uid},
      );
      if (rpcRows is List) {
        final result = <Masjid>[];
        for (final raw in rpcRows) {
          final row = Map<String, dynamic>.from(raw as Map);
          final mMap = row['masjid'] as Map?;
          if (mMap == null) continue;
          final combined = Map<String, dynamic>.from(mMap);
          if (row['timings'] != null) {
            combined['prayer_timings'] = row['timings'];
          }
          result.add(_masjidFromRow(combined));
        }
        return result;
      }
    } catch (_) {}

    final rows = await _client
        .from('user_followed_masjids')
        .select('masjid_id')
        .eq('uid', uid);
    final ids = [
      for (final r in rows) r['masjid_id'] as String,
    ];
    if (ids.isEmpty) return const [];
    final mRows = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .inFilter('masjid_id', ids);
    return [for (final raw in mRows) _masjidFromRow(raw)];
  }

  @override
  Future<void> followMasjid(String uid, String masjidId) async {
    await _client.from('user_followed_masjids').upsert({
      'uid': uid,
      'masjid_id': masjidId,
    });
  }

  @override
  Future<void> unfollowMasjid(String uid, String masjidId) async {
    await _client
        .from('user_followed_masjids')
        .delete()
        .eq('uid', uid)
        .eq('masjid_id', masjidId);
    final active = await getActivePrayerSettings(uid);
    if (active.activeMasjidId == masjidId) {
      await setActivePrayerMosque(
        uid: uid,
        masjidId: null,
        alertsEnabled: false,
        reminderOffsetsMinutes: active.reminderOffsetsMinutes,
        enabledPrayers: active.enabledPrayers,
      );
    }
  }

  @override
  Future<ActivePrayerSettings> getActivePrayerSettings(String uid) async {
    final row = await _client
        .from('user_active_prayer_masjid')
        .select()
        .eq('uid', uid)
        .maybeSingle();
    if (row == null) return ActivePrayerSettings(uid: uid);
    return ActivePrayerSettings(
      uid: uid,
      activeMasjidId: row['active_masjid_id'] as String?,
      alertsEnabled: row['alerts_enabled'] as bool? ?? false,
      reminderOffsetsMinutes:
          (row['reminder_offsets_minutes'] as List?)?.cast<int>() ?? const [15],
      enabledPrayers: (row['enabled_prayers'] as List?)?.cast<String>() ??
          const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah'],
    );
  }

  @override
  Future<ActivePrayerSettings> setActivePrayerMosque({
    required String uid,
    required String? masjidId,
    required bool alertsEnabled,
    required List<int> reminderOffsetsMinutes,
    required List<String> enabledPrayers,
  }) async {
    final effectiveId = alertsEnabled ? masjidId : null;
    final effectiveEnabled = alertsEnabled && masjidId != null;
    await _client.from('user_active_prayer_masjid').upsert({
      'uid': uid,
      'active_masjid_id': effectiveId,
      'alerts_enabled': effectiveEnabled,
      'reminder_offsets_minutes': reminderOffsetsMinutes,
      'enabled_prayers': enabledPrayers,
      'updated_at': DateTime.now().toIso8601String(),
    });
    return ActivePrayerSettings(
      uid: uid,
      activeMasjidId: effectiveId,
      alertsEnabled: effectiveEnabled,
      reminderOffsetsMinutes: reminderOffsetsMinutes,
      enabledPrayers: enabledPrayers,
    );
  }

  @override
  Future<NotificationPreferences> getNotificationPreferences(String uid) async {
    final row = await _client
        .from('notification_preferences')
        .select()
        .eq('uid', uid)
        .maybeSingle();
    if (row == null) return const NotificationPreferences();
    return NotificationPreferences(
      prayerRemindersEnabled:
          row['prayer_reminders_enabled'] as bool? ?? true,
      mosqueAnnouncementsEnabled:
          row['mosque_announcements_enabled'] as bool? ?? true,
      foundationAnnouncementsEnabled:
          row['foundation_announcements_enabled'] as bool? ?? true,
      generalNotificationsEnabled:
          row['general_notifications_enabled'] as bool? ?? true,
    );
  }

  @override
  Future<void> updateNotificationPreferences(
    String uid,
    NotificationPreferences prefs,
  ) async {
    await _client.from('notification_preferences').upsert({
      'uid': uid,
      'prayer_reminders_enabled': prefs.prayerRemindersEnabled,
      'mosque_announcements_enabled': prefs.mosqueAnnouncementsEnabled,
      'foundation_announcements_enabled': prefs.foundationAnnouncementsEnabled,
      'general_notifications_enabled': prefs.generalNotificationsEnabled,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> registerPushToken(
    String token, {
    String platform = 'android',
  }) async {
    final uid = _client.auth.currentUser?.id;
    final clean = token.trim();
    if (uid == null || clean.isEmpty) return;
    await _client.from('user_fcm_tokens').upsert({
      'uid': uid,
      'token': clean,
      'platform': platform,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
    int limit = 40,
    int offset = 0,
  }) async {
    // Lazily trigger server cleanup of >15-day expired notices & Cloudinary files at most once every 6 hours
    final uid = _client.auth.currentUser?.id;
    if (uid != null &&
        (_lastNoticePurgeAt == null ||
            DateTime.now().difference(_lastNoticePurgeAt!).inHours >= 6)) {
      _lastNoticePurgeAt = DateTime.now();
      unawaited(
        _client.functions
            .invoke('cloudinary-sign', body: {'action': 'purge_expired'})
            .then((_) {})
            .catchError((_) {}),
      );
    }

    final cacheKey = 'ann:${sourceType ?? 'all'}:${sourceId ?? 'all'}:$offset:$limit';
    return _cachedRead(cacheKey, const Duration(seconds: 90), () async {
      final cutoffIso = DateTime.now()
          .subtract(const Duration(days: 15))
          .toIso8601String();
      var q = _client
          .from('announcements')
          .select()
          .eq('status', 'active')
          .gte('created_at', cutoffIso);
      if (sourceType != null) q = q.eq('source_type', sourceType);
      if (sourceId != null) q = q.eq('source_id', sourceId);
      final rows = await q
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);
      final raw = rows.map(_announcementFromRow).toList();

      final ids = [for (final a in raw) a.announcementId];
      final likeCounts = <String, int>{};
      final commentCounts = <String, int>{};
      final likedByMe = <String>{};
      if (ids.isNotEmpty) {
        try {
          final likeRows = await _client
              .from('announcement_likes')
              .select('announcement_id, uid')
              .inFilter('announcement_id', ids);
          for (final lr in likeRows) {
            final aid = lr['announcement_id'] as String;
            likeCounts[aid] = (likeCounts[aid] ?? 0) + 1;
            if (uid != null && lr['uid'] == uid) likedByMe.add(aid);
          }
          final cRows = await _client
              .from('announcement_comments')
              .select('announcement_id')
              .inFilter('announcement_id', ids);
          for (final cr in cRows) {
            final aid = cr['announcement_id'] as String;
            commentCounts[aid] = (commentCounts[aid] ?? 0) + 1;
          }
        } catch (_) {}
      }

    // Backfill sourceAvatarUrl for any posts that lack a stored avatar URL
    final missingMasjidIds = raw
        .where((a) =>
            a.sourceType == 'masjid' &&
            (a.sourceAvatarUrl == null || a.sourceAvatarUrl!.isEmpty))
        .map((a) => a.sourceId)
        .toSet()
        .toList();
    final missingOrgIds = raw
        .where((a) =>
            a.sourceType == 'organization' &&
            (a.sourceAvatarUrl == null || a.sourceAvatarUrl!.isEmpty))
        .map((a) => a.sourceId)
        .toSet()
        .toList();

    final avatarMap = <String, String>{};
    if (missingMasjidIds.isNotEmpty) {
      try {
        final mRows = await _client
            .from('masjids')
            .select('masjid_id, photo_url, gallery_urls')
            .inFilter('masjid_id', missingMasjidIds);
        for (final r in mRows) {
          final p = r['photo_url'] as String?;
          final g = (r['gallery_urls'] as List?)?.cast<String>() ?? const [];
          final url = (p != null && p.isNotEmpty)
              ? p
              : (g.isNotEmpty ? g.first : '');
          if (url.isNotEmpty) {
            avatarMap['masjid:${r['masjid_id']}'] = url;
          }
        }
      } catch (_) {}
    }
    if (missingOrgIds.isNotEmpty) {
      try {
        final oRows = await _client
            .from('organizations')
            .select('organization_id, logo_url')
            .inFilter('organization_id', missingOrgIds);
        for (final r in oRows) {
          final l = r['logo_url'] as String?;
          if (l != null && l.isNotEmpty) {
            avatarMap['organization:${r['organization_id']}'] = l;
          }
        }
      } catch (_) {}
    }

    return [
      for (final a in raw)
        Announcement(
          announcementId: a.announcementId,
          sourceType: a.sourceType,
          sourceId: a.sourceId,
          sourceName: a.sourceName,
          sourceAvatarUrl: (a.sourceAvatarUrl == null ||
                  a.sourceAvatarUrl!.isEmpty)
              ? avatarMap['${a.sourceType}:${a.sourceId}']
              : a.sourceAvatarUrl,
          authorUid: a.authorUid,
          category: a.category,
          title: a.title,
          description: a.description,
          mediaUrls: a.mediaUrls,
          isImportantPush: a.isImportantPush,
          createdAt: a.createdAt,
          likeCount: likeCounts[a.announcementId] ?? 0,
          commentCount: commentCounts[a.announcementId] ?? 0,
          isLikedByMe: likedByMe.contains(a.announcementId),
        ),
    ];
    });
  }

  @override
  Future<Announcement> publishAnnouncement({
    required String sourceType,
    required String sourceId,
    required String category,
    required String title,
    required String description,
    List<String> mediaUrls = const [],
    bool isImportantPush = false,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');

    String sourceName = sourceId;
    String? sourceAvatarUrl;
    if (sourceType == 'platform') {
      final user = await getCurrentUser();
      if (user?.role != UserRole.superAdmin) {
        throw StateError('Only Super Admin can publish global broadcasts.');
      }
      sourceName = 'Majlis Official';
      sourceAvatarUrl = null;
    } else if (sourceType == 'masjid') {
      final m = await _client
          .from('masjids')
          .select('name, photo_url, gallery_urls')
          .eq('masjid_id', sourceId)
          .single();
      sourceName = m['name'] as String;
      final p = m['photo_url'] as String?;
      final g = (m['gallery_urls'] as List?)?.cast<String>() ?? const [];
      sourceAvatarUrl =
          (p != null && p.isNotEmpty) ? p : (g.isNotEmpty ? g.first : null);
    } else {
      final o = await _client
          .from('organizations')
          .select('name, logo_url')
          .eq('organization_id', sourceId)
          .single();
      sourceName = o['name'] as String;
      final l = o['logo_url'] as String?;
      sourceAvatarUrl = (l != null && l.isNotEmpty) ? l : null;
    }

    final id = 'ann_${_uuid.v4().substring(0, 8)}';
    final inserted = await _client
        .from('announcements')
        .insert({
          'announcement_id': id,
          'source_type': sourceType,
          'source_id': sourceId,
          'source_name': sourceName,
          if (sourceAvatarUrl != null) 'source_avatar_url': sourceAvatarUrl,
          'author_uid': uid,
          'category': category,
          'title': title.trim(),
          'description': description.trim(),
          'media_urls': mediaUrls,
          'is_important_push': isImportantPush,
          'status': 'active',
        })
        .select()
        .single();
    _invalidateReadCache('ann:');
    final created = _announcementFromRow(inserted);
    if (isImportantPush) {
      unawaited(
        _client.functions
            .invoke(
              'send-fcm-push',
              body: {
                'sourceType': sourceType,
                'sourceId': sourceId,
                'announcementId': created.announcementId,
                'title': sourceName,
                'body': description.trim().isNotEmpty
                    ? description.trim()
                    : title.trim(),
              },
            )
            .then((_) {})
            .catchError((_) {}),
      );
    }
    return created;
  }

  @override
  Future<void> deleteAnnouncement(String announcementId) async {
    await _withTlsRetry(
      () => _client
          .from('announcements')
          .delete()
          .eq('announcement_id', announcementId),
    );
    _invalidateReadCache('ann:');
  }

  @override
  Future<bool> toggleAnnouncementLike(String announcementId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required to like posts.');
    final existing = await _client
        .from('announcement_likes')
        .select('announcement_id')
        .eq('announcement_id', announcementId)
        .eq('uid', uid)
        .maybeSingle();
    if (existing != null) {
      await _client
          .from('announcement_likes')
          .delete()
          .eq('announcement_id', announcementId)
          .eq('uid', uid);
      _invalidateReadCache('ann:');
      return false;
    }
    await _client.from('announcement_likes').insert({
      'announcement_id': announcementId,
      'uid': uid,
    });
    _invalidateReadCache('ann:');
    return true;
  }

  @override
  Future<List<AnnouncementComment>> getAnnouncementComments(
    String announcementId,
  ) async {
    final rows = await _withTlsRetry(
      () => _client
          .from('announcement_comments')
          .select()
          .eq('announcement_id', announcementId)
          .order('created_at', ascending: true),
    );
    return [for (final r in rows) AnnouncementComment.fromMap(r)];
  }

  @override
  Future<AnnouncementComment> addAnnouncementComment({
    required String announcementId,
    required String body,
  }) async {
    final user = await getCurrentUser();
    if (user == null) throw StateError('Sign in required to comment.');
    final id = 'cmt_${_uuid.v4().substring(0, 8)}';
    final row = await _client
        .from('announcement_comments')
        .insert({
          'comment_id': id,
          'announcement_id': announcementId,
          'uid': user.uid,
          'author_name': user.displayName,
          if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
            'author_avatar_url': user.avatarUrl,
          'body': body.trim(),
        })
        .select()
        .single();
    _invalidateReadCache('ann:');
    return AnnouncementComment.fromMap(row);
  }

  @override
  Future<List<Organization>> getOrganizations({
    int limit = 40,
    int offset = 0,
  }) async {
    return _cachedRead('orgs:$offset:$limit', const Duration(minutes: 5),
        () async {
      final rows = await _client
          .from('organizations')
          .select()
          .eq('verification_status', 'verified')
          .order('follower_count', ascending: false)
          .range(offset, offset + limit - 1);
      return rows.map(_orgFromRow).toList();
    });
  }

  @override
  Future<List<Organization>> getManagedOrganizations(String uid) async {
    if (uid.isEmpty) return const [];
    final rows = await _client
        .from('organization_admins')
        .select('organization_id, organizations(*)')
        .eq('uid', uid)
        .eq('is_active', true);
    final result = <Organization>[];
    for (final r in rows) {
      final orgRaw = r['organizations'];
      if (orgRaw is Map<String, dynamic>) {
        result.add(_orgFromRow(orgRaw));
      }
    }
    return result;
  }

  @override
  Future<Organization> registerOrganization({
    required String name,
    required String category,
    required String description,
    String? logoUrl,
    required String address,
    required String city,
    required String state,
    required String contactEmail,
    required String contactPhone,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');
    final row = await _withTlsRetry(
      () => _client.rpc('register_organization_rpc', params: {
        'p_name': name.trim(),
        'p_category': category,
        'p_description': description.trim(),
        'p_address': address.trim(),
        'p_city': city.trim(),
        'p_state': state.trim(),
        'p_contact_email': contactEmail.trim(),
        'p_contact_phone': contactPhone.trim(),
        'p_logo_url': logoUrl,
      }),
    );
    return _orgFromRow(Map<String, dynamic>.from(row as Map));
  }

  @override
  Future<Organization> updateOrganizationProfile({
    required String organizationId,
    String? logoUrl,
    String? description,
    String? contactPhone,
  }) async {
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (logoUrl != null) updates['logo_url'] = logoUrl;
    if (description != null) updates['description'] = description.trim();
    if (contactPhone != null) updates['contact_phone'] = contactPhone.trim();
    final row = await _client
        .from('organizations')
        .update(updates)
        .eq('organization_id', organizationId)
        .select()
        .single();
    _invalidateReadCache('orgs:');
    return _orgFromRow(row);
  }

  @override
  Future<Set<String>> getFollowedOrganizationIds(String uid) async {
    final rows = await _client
        .from('organization_followers')
        .select('organization_id')
        .eq('uid', uid);
    return rows.map((r) => r['organization_id'] as String).toSet();
  }

  @override
  Future<void> toggleFollowOrganization(
    String uid,
    String organizationId,
  ) async {
    final existing = await _client
        .from('organization_followers')
        .select('organization_id')
        .eq('uid', uid)
        .eq('organization_id', organizationId)
        .maybeSingle();
    if (existing != null) {
      await _client
          .from('organization_followers')
          .delete()
          .eq('uid', uid)
          .eq('organization_id', organizationId);
    } else {
      await _client.from('organization_followers').insert({
        'uid': uid,
        'organization_id': organizationId,
      });
    }
  }

  @override
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String details,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required to submit a report.');
    await _client.from('reports').insert({
      'report_id': 'rep_${_uuid.v4().substring(0, 8)}',
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      'details': details,
      'reporter_uid': uid,
      'status': 'open',
    });
  }

  @override
  Future<List<Masjid>> getPendingMasjids() async {
    final rows = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .eq('verification_status', 'pending');
    return rows.map(_masjidFromRow).toList();
  }

  @override
  Future<List<Masjid>> getAllVerifiedMasjids() async {
    final rows = await _client
        .from('masjids')
        .select(_publicMasjidSelect)
        .eq('verification_status', 'verified')
        .order('created_at', ascending: false)
        .limit(80);
    return rows.map(_masjidFromRow).toList();
  }

  @override
  Future<List<Organization>> getPendingOrganizations() async {
    final rows = await _client
        .from('organizations')
        .select()
        .eq('verification_status', 'pending');
    return rows.map(_orgFromRow).toList();
  }

  @override
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates() async {
    final rows = await _client
        .from('duplicate_candidates')
        .select()
        .eq('status', 'open');
    return rows
        .map(
          (r) => DuplicateCandidateItem(
            candidateId: r['candidate_id'] as String,
            existingMasjidId: r['existing_masjid_id'] as String,
            googlePlaceId: r['google_place_id'] as String?,
            candidateName: r['candidate_name'] as String,
            distanceMeters: (r['distance_meters'] as num).toDouble(),
            nameSimilarity: (r['name_similarity'] as num).toDouble(),
          ),
        )
        .toList();
  }

  @override
  Future<List<ReportTicket>> getOpenReports() async {
    final cutoff =
        DateTime.now().subtract(const Duration(days: 7)).toIso8601String();
    try {
      await _client.from('reports').delete().lt('created_at', cutoff);
    } catch (_) {}
    final rows = await _client
        .from('reports')
        .select()
        .eq('status', 'open')
        .gte('created_at', cutoff)
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => ReportTicket(
            reportId: r['report_id'] as String,
            targetType: r['target_type'] as String,
            targetId: r['target_id'] as String,
            reason: r['reason'] as String,
            details: r['details'] as String,
            reporterUid: (r['reporter_uid'] ?? '') as String,
            createdAt: DateTime.tryParse((r['created_at'] ?? '').toString()) ??
                DateTime.now(),
          ),
        )
        .toList();
  }

  @override
  Future<void> verifyMasjid(String masjidId, VerificationStatus decision) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'masjid',
      'p_target_id': masjidId,
      'p_decision': decision.name,
    });
  }

  @override
  Future<void> deleteMasjid(String masjidId) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'masjid',
      'p_target_id': masjidId,
      'p_decision': 'deleted',
    });
  }

  @override
  Future<void> verifyOrganization(
    String orgId,
    VerificationStatus decision,
  ) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'organization',
      'p_target_id': orgId,
      'p_decision': decision.name,
    });
    _invalidateReadCache('orgs:');
  }

  @override
  Future<void> resolveDuplicate(String candidateId, String resolution) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'duplicate',
      'p_target_id': candidateId,
      'p_decision': resolution,
    });
  }

  @override
  Future<void> resolveReport(String reportId, String action) async {
    await _client.rpc('admin_resolve_report', params: {
      'p_report_id': reportId,
      'p_action': action,
    });
  }

  @override
  Future<List<Hadith>> getHadiths({String? bookName}) async {
    var query = _client.from('hadiths').select();
    if (bookName != null && bookName.isNotEmpty && bookName != 'All') {
      query = query.eq('book_name', bookName);
    }
    final rows = await _withTlsRetry(
      () => query.order('created_at', ascending: false).limit(100),
    );
    return [for (final r in rows) Hadith.fromMap(r)];
  }

  @override
  Future<Hadith?> getHomeHadith() async {
    final rows = await _withTlsRetry(
      () => _client
          .from('hadiths')
          .select()
          .eq('show_on_home', true)
          .order('updated_at', ascending: false)
          .limit(1),
    );
    if (rows.isNotEmpty) return Hadith.fromMap(rows.first);
    final anyRows = await _client.from('hadiths').select().limit(1);
    return anyRows.isNotEmpty ? Hadith.fromMap(anyRows.first) : null;
  }

  @override
  Future<Hadith> upsertHadith(Hadith hadith) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add or edit Hadiths.');
    }
    if (hadith.showOnHome) {
      await _client
          .from('hadiths')
          .update({'show_on_home': false}).neq('hadith_id', hadith.hadithId);
    }
    final payload = {
      ...hadith.toMap(),
      'created_by_uid': user!.uid,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final res = await _client
        .from('hadiths')
        .upsert(payload, onConflict: 'hadith_id')
        .select()
        .single();
    return Hadith.fromMap(res);
  }

  @override
  Future<void> setHomeHadith(String hadithId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can feature Home Hadith.');
    }
    await _client
        .from('hadiths')
        .update({'show_on_home': false}).neq('hadith_id', hadithId);
    await _client.from('hadiths').update({
      'show_on_home': true,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('hadith_id', hadithId);
  }

  @override
  Future<void> deleteHadith(String hadithId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Hadiths.');
    }
    await _client.from('hadiths').delete().eq('hadith_id', hadithId);
  }

  @override
  Future<List<QuranBookmark>> getQuranBookmarks(String uid) async {
    final rows = await _client
        .from('quran_bookmarks')
        .select()
        .eq('uid', uid)
        .order('created_at', ascending: false);
    return [for (final r in rows) QuranBookmark.fromMap(r)];
  }

  @override
  Future<QuranBookmark> addQuranBookmark(QuranBookmark bookmark) async {
    final res = await _client
        .from('quran_bookmarks')
        .insert(bookmark.toMap())
        .select()
        .single();
    return QuranBookmark.fromMap(res);
  }

  @override
  Future<void> deleteQuranBookmark(String bookmarkId) async {
    await _client
        .from('quran_bookmarks')
        .delete()
        .eq('bookmark_id', bookmarkId);
  }

  @override
  Future<List<HadithBook>> getHadithBooks({
    int limit = 30,
    int offset = 0,
  }) async {
    return _cachedRead('books:$offset:$limit', const Duration(minutes: 10),
        () async {
      final rows = await _withTlsRetry(
        () => _client
            .from('hadith_books')
            .select()
            .order('created_at', ascending: false)
            .range(offset, offset + limit - 1),
      );
      return [for (final r in rows) HadithBook.fromMap(r)];
    });
  }

  @override
  Future<HadithBook> upsertHadithBook(HadithBook book) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add Hadith Books.');
    }
    final res = await _client
        .from('hadith_books')
        .upsert({
          ...book.toMap(),
          'created_by_uid': user!.uid,
        }, onConflict: 'book_id')
        .select()
        .single();
    _invalidateReadCache('books:');
    return HadithBook.fromMap(res);
  }

  @override
  Future<void> deleteHadithBook(String bookId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Hadith Books.');
    }
    await _client.from('hadith_books').delete().eq('book_id', bookId);
    _invalidateReadCache('books:');
  }

  @override
  Future<List<TasbihDua>> getTasbihDuas() async {
    return _cachedRead('duas', const Duration(minutes: 30), () async {
      final rows = await _withTlsRetry(
        () => _client
            .from('tasbih_duas')
            .select()
            .order('sort_order', ascending: true),
      );
      return [for (final r in rows) TasbihDua.fromMap(r)];
    });
  }

  @override
  Future<TasbihDua> upsertTasbihDua(TasbihDua dua) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add Duas.');
    }
    final res = await _client
        .from('tasbih_duas')
        .upsert({
          ...dua.toMap(),
          'created_by_uid': user!.uid,
        }, onConflict: 'dua_id')
        .select()
        .single();
    _invalidateReadCache('duas');
    return TasbihDua.fromMap(res);
  }

  @override
  Future<void> deleteTasbihDua(String duaId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Duas.');
    }
    await _client.from('tasbih_duas').delete().eq('dua_id', duaId);
    _invalidateReadCache('duas');
  }

  @override
  Future<List<AlertAsset>> getAlertAssets({String? assetType}) async {
    var query = _client.from('alert_assets').select();
    if (assetType != null && assetType.isNotEmpty) {
      query = query.eq('asset_type', assetType);
    }
    final rows = await _withTlsRetry(
      () => query.order('created_at', ascending: false),
    );
    return [for (final r in rows) AlertAsset.fromMap(r)];
  }

  @override
  Future<AlertAsset> upsertAlertAsset(AlertAsset asset) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add alert tones or images.');
    }
    if (asset.isDefault) {
      await _client
          .from('alert_assets')
          .update({'is_default': false})
          .eq('asset_type', asset.assetType)
          .neq('asset_id', asset.assetId);
    }
    final res = await _client
        .from('alert_assets')
        .upsert({
          ...asset.toMap(),
          'created_by_uid': user!.uid,
        }, onConflict: 'asset_id')
        .select()
        .single();
    return AlertAsset.fromMap(res);
  }

  @override
  Future<void> deleteAlertAsset(String assetId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete alert assets.');
    }
    await _client.from('alert_assets').delete().eq('asset_id', assetId);
  }

  @override
  Future<List<SkillCategory>> getSkillCategories() async {
    return _cachedRead('skills_cats', const Duration(minutes: 15), () async {
      final rows = await _withTlsRetry(
        () => _client
            .from('skills_categories')
            .select()
            .order('sort_order', ascending: true),
      );
      return [for (final r in rows) SkillCategory.fromMap(r)];
    });
  }

  @override
  Future<SkillCategory> upsertSkillCategory(SkillCategory category) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can manage skill categories.');
    }
    final res = await _client
        .from('skills_categories')
        .upsert({
          ...category.toMap(),
          'created_by_uid': user!.uid,
        }, onConflict: 'category_id')
        .select()
        .single();
    _invalidateReadCache('skills_cats');
    final saved = SkillCategory.fromMap(res);
    unawaited(
      _client.functions
          .invoke(
            'send-fcm-push',
            body: {
              'sourceType': 'academic',
              'sourceId': saved.categoryId,
              'title': 'New Academic Skill • Majlis',
              'body': saved.subtitle.trim().isNotEmpty
                  ? '${saved.title} — ${saved.subtitle}'
                  : saved.title,
            },
          )
          .then((_) {})
          .catchError((_) {}),
    );
    return saved;
  }

  @override
  Future<void> deleteSkillCategory(String categoryId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete skill categories.');
    }
    await _client
        .from('skills_categories')
        .delete()
        .eq('category_id', categoryId);
    _invalidateReadCache('skills_cats');
  }

  @override
  Future<List<SkillVideo>> getSkillVideos(String categoryId) async {
    return _cachedRead('skills_vids:$categoryId', const Duration(minutes: 10),
        () async {
      final rows = await _withTlsRetry(
        () => _client
            .from('skills_videos')
            .select()
            .eq('category_id', categoryId)
            .order('created_at', ascending: false),
      );
      return [for (final r in rows) SkillVideo.fromMap(r)];
    });
  }

  @override
  Future<SkillVideo> upsertSkillVideo(SkillVideo video) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add skill links.');
    }
    final res = await _client
        .from('skills_videos')
        .upsert({
          ...video.toMap(),
          'created_by_uid': user!.uid,
        }, onConflict: 'video_id')
        .select()
        .single();
    _invalidateReadCache('skills_vids:');
    final saved = SkillVideo.fromMap(res);
    unawaited(
      _client.functions
          .invoke(
            'send-fcm-push',
            body: {
              'sourceType': 'academic',
              'sourceId': saved.categoryId,
              'title': saved.isLive
                  ? 'Live Class Started • Majlis'
                  : 'New Academic Class • Majlis',
              'body': saved.title,
            },
          )
          .then((_) {})
          .catchError((_) {}),
    );
    return saved;
  }

  @override
  Future<void> deleteSkillVideo(String videoId) async {
    final user = await getCurrentUser();
    if (user?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete skill links.');
    }
    await _client.from('skills_videos').delete().eq('video_id', videoId);
    _invalidateReadCache('skills_vids:');
  }

  AppUser _userFromRow(Map<String, dynamic> r) => AppUser.fromMap({
        'uid': r['uid'],
        'displayName': r['display_name'],
        'email': r['email'],
        'phoneNumber': r['phone_number'],
        'avatarUrl': r['avatar_url'],
        'role': r['role'],
        'preferredLanguage': r['preferred_language'],
        'timeFormat': r['time_format'],
        'isSuspended': r['is_suspended'],
      });

  Masjid _masjidFromRow(Map<String, dynamic> r) {
    final ptRaw = r['prayer_timings'];
    PrayerTimings? timings;
    if (ptRaw is Map<String, dynamic>) {
      timings = _timingsFromRow(ptRaw);
    } else if (ptRaw is List && ptRaw.isNotEmpty) {
      timings = _timingsFromRow(Map<String, dynamic>.from(ptRaw.first as Map));
    }
    return Masjid.fromMap({
      'masjidId': r['masjid_id'],
      'name': r['name'],
      'localName': r['local_name'],
      'photoUrl': r['photo_url'],
      'galleryUrls': (r['gallery_urls'] as List?)?.cast<String>() ?? const [],
      'address': r['address'],
      'state': r['state'],
      'district': r['district'],
      'city': r['city'],
      'locality': r['locality'],
      'latitude': r['latitude'],
      'longitude': r['longitude'],
      'geohash': r['geohash'],
      'timezone': r['timezone'],
      'verificationStatus': r['verification_status'],
      'googlePlaceId': r['google_place_id'],
      'primaryAdminUid': r['primary_admin_uid'] ?? '',
      'contactName': r['contact_name'],
      'contactPhone': r['contact_phone'],
      'followerCount': r['follower_count'],
    }, timings: timings);
  }

  PrayerTimings _timingsFromRow(Map<String, dynamic> r) =>
      PrayerTimings.fromMap({
        'masjidId': r['masjid_id'],
        'timezone': r['timezone'],
        'fajrAdhan': r['fajr_adhan'],
        'fajrJamaat': r['fajr_jamaat'],
        'dhuhrAdhan': r['dhuhr_adhan'],
        'dhuhrJamaat': r['dhuhr_jamaat'],
        'asrAdhan': r['asr_adhan'],
        'asrJamaat': r['asr_jamaat'],
        'maghribAdhan': r['maghrib_adhan'],
        'maghribJamaat': r['maghrib_jamaat'],
        'ishaAdhan': r['isha_adhan'],
        'ishaJamaat': r['isha_jamaat'],
        'jumuahAdhan': r['jumuah_adhan'],
        'jumuahJamaat': r['jumuah_jamaat'],
        'scheduleType': r['schedule_type'],
        'version': r['version'],
      });

  Announcement _announcementFromRow(Map<String, dynamic> r) => Announcement(
        announcementId: r['announcement_id'] as String,
        sourceType: r['source_type'] as String,
        sourceId: r['source_id'] as String,
        sourceName: r['source_name'] as String,
        sourceAvatarUrl: r['source_avatar_url'] as String?,
        authorUid: (r['author_uid'] ?? '') as String,
        category: r['category'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        mediaUrls: (r['media_urls'] as List?)?.cast<String>() ?? const [],
        isImportantPush: r['is_important_push'] as bool? ?? false,
        createdAt: DateTime.tryParse((r['created_at'] ?? '').toString()) ??
            DateTime.now(),
      );

  Organization _orgFromRow(Map<String, dynamic> r) => Organization.fromMap({
        'organizationId': r['organization_id'],
        'name': r['name'],
        'category': r['category'],
        'description': r['description'],
        'logoUrl': r['logo_url'],
        'address': r['address'],
        'city': r['city'],
        'state': r['state'],
        'contactEmail': r['contact_email'],
        'contactPhone': r['contact_phone'],
        'verificationStatus': r['verification_status'],
        'followerCount': r['follower_count'],
      });
}
