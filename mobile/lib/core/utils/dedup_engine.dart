import '../models/domain_models.dart';
import 'geo_utils.dart';

class DedupOutput {
  final List<DiscoveryMosqueItem> items;
  final List<DuplicateCandidateItem> uncertainCandidates;

  const DedupOutput({
    required this.items,
    required this.uncertainCandidates,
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
