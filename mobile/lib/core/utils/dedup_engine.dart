import '../models/domain_models.dart';
import 'geo_utils.dart';

class DedupOutput {
  final List<DiscoveryMosqueItem> items;
  final List<DuplicateCandidateItem> uncertainCandidates;
  final List<String> suggestions;

  const DedupOutput({
    required this.items,
    required this.uncertainCandidates,
    this.suggestions = const [],
  });
}

class DedupEngine {
  DedupEngine._();

  static const Set<String> _genericWords = {
    'masjid',
    'mosque',
    'masjeed',
    'jamia',
    'jama',
    'jame',
    'markaz',
    'eidgah',
    'sunni',
    'hanafi',
  };

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static double nameSimilarity(String a, String b) {
    final normA = normalize(a);
    final normB = normalize(b);
    if (normA.isEmpty || normB.isEmpty) return 0.0;
    if (normA == normB) return 1.0;

    final rawA = normA.split(' ').where((t) => t.isNotEmpty).toList();
    final rawB = normB.split(' ').where((t) => t.isNotEmpty).toList();
    final distA = rawA.where((t) => !_genericWords.contains(t)).toSet();
    final distB = rawB.where((t) => !_genericWords.contains(t)).toSet();
    final setA = distA.isNotEmpty ? distA : rawA.toSet();
    final setB = distB.isNotEmpty ? distB : rawB.toSet();

    final inter = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    return union == 0 ? 0.0 : inter / union;
  }

  /// Standard Damerau-free Levenshtein edit distance for spelling-mistake tolerance.
  static int levenshtein(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    var prev = List<int>.generate(t.length + 1, (i) => i);
    var curr = List<int>.filled(t.length + 1, 0);

    for (var i = 0; i < s.length; i++) {
      curr[0] = i + 1;
      for (var j = 0; j < t.length; j++) {
        final cost = s[i] == t[j] ? 0 : 1;
        final del = prev[j + 1] + 1;
        final ins = curr[j] + 1;
        final sub = prev[j] + cost;
        curr[j + 1] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[t.length];
  }

  /// Fuzzy score [0..1] catching vowel omissions & typos such as "lal msjid" -> "Lal Masjid".
  static double fuzzySearchScore(String query, String candidate) {
    final q = normalize(query);
    final c = normalize(candidate);
    if (q.isEmpty) return 1.0;
    if (c.isEmpty) return 0.0;
    if (c.contains(q)) return 1.0;

    final qTokens = q.split(' ').where((w) => w.isNotEmpty).toList();
    final cTokens = c.split(' ').where((w) => w.isNotEmpty).toList();

    var matchedScore = 0.0;
    for (final qt in qTokens) {
      var bestToken = 0.0;
      for (final ct in cTokens) {
        if (ct.startsWith(qt) || ct.contains(qt)) {
          bestToken = 1.0;
          break;
        }
        final maxLen = qt.length > ct.length ? qt.length : ct.length;
        if (maxLen > 0) {
          final sim = 1.0 - (levenshtein(qt, ct) / maxLen);
          if (sim > bestToken) bestToken = sim;
        }
      }
      matchedScore += bestToken;
    }
    final avgTokenScore = qTokens.isEmpty ? 0.0 : matchedScore / qTokens.length;
    final wholeLen = q.length > c.length ? q.length : c.length;
    final wholeSim = wholeLen == 0 ? 0.0 : 1.0 - (levenshtein(q, c) / wholeLen);
    return avgTokenScore > wholeSim ? avgTokenScore : wholeSim;
  }

  static DedupOutput mergeAndDeduplicate({
    required List<Masjid> internalMasjids,
    required List<ExternalPlace> externalPlaces,
    required Map<String, String> externalPlaceMapping,
    required double userLat,
    required double userLng,
  }) {
    final verified = internalMasjids.where((m) => m.isVerified).toList();
    final items = <DiscoveryMosqueItem>[
      for (final m in verified)
        DiscoveryMosqueItem(
          id: m.masjidId,
          isVerified: true,
          canonicalMasjidId: m.masjidId,
          googlePlaceId: m.googlePlaceId,
          name: m.name,
          address: m.address,
          latitude: m.latitude,
          longitude: m.longitude,
          distanceMeters: GeoUtils.haversineMeters(
            userLat,
            userLng,
            m.latitude,
            m.longitude,
          ),
          masjid: m,
        ),
    ];

    final verifiedIds = verified.map((m) => m.masjidId).toSet();
    final seenPlaceIds = <String>{};
    final uncertain = <DuplicateCandidateItem>[];

    for (final place in externalPlaces) {
      if (!seenPlaceIds.add(place.googlePlaceId)) continue;

      final mappedId = externalPlaceMapping[place.googlePlaceId];
      if (mappedId != null && verifiedIds.contains(mappedId)) {
        continue;
      }

      final directLink = verified.any(
        (m) => m.googlePlaceId != null && m.googlePlaceId == place.googlePlaceId,
      );
      if (directLink) continue;

      var matched = false;
      for (final m in verified) {
        final dist = GeoUtils.haversineMeters(
          m.latitude,
          m.longitude,
          place.latitude,
          place.longitude,
        );
        final sim = nameSimilarity(m.name, place.name);
        if (dist <= 80.0 && sim >= 0.72) {
          matched = true;
          break;
        }
        if (dist <= 150.0 && sim >= 0.40) {
          uncertain.add(
            DuplicateCandidateItem(
              candidateId: '${m.masjidId}__${place.googlePlaceId}',
              existingMasjidId: m.masjidId,
              googlePlaceId: place.googlePlaceId,
              candidateName: place.name,
              distanceMeters: dist,
              nameSimilarity: sim,
            ),
          );
        }
      }

      if (!matched) {
        items.add(
          DiscoveryMosqueItem(
            id: 'ext_${place.googlePlaceId}',
            isVerified: false,
            canonicalMasjidId: null,
            googlePlaceId: place.googlePlaceId,
            name: place.name,
            address: place.address,
            latitude: place.latitude,
            longitude: place.longitude,
            distanceMeters: GeoUtils.haversineMeters(
              userLat,
              userLng,
              place.latitude,
              place.longitude,
            ),
          ),
        );
      }
    }

    items.sort((a, b) {
      final diff = a.distanceMeters - b.distanceMeters;
      if (diff.abs() > 1.0) return diff.compareTo(0);
      if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
      return a.name.compareTo(b.name);
    });

    return DedupOutput(items: items, uncertainCandidates: uncertain);
  }
}
