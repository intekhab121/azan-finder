import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/config/maps_config.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/widgets/mosque_artwork.dart';

/// In-app Directions screen showing road route polyline, distance, ETA,
/// masjid image & address card, and a Start Navigation button.
class DirectionsScreen extends ConsumerStatefulWidget {
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final String? photoUrl;
  final bool isVerified;

  const DirectionsScreen({
    super.key,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.photoUrl,
    this.isVerified = true,
  });

  @override
  ConsumerState<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends ConsumerState<DirectionsScreen> {
  final _mapController = MapController();
  bool _loadingRoute = true;
  bool _navigationStarted = false;
  List<LatLng> _routePoints = const [];
  double? _routeDistanceMeters;
  int? _routeDurationMinutes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRoute());
  }

  Future<void> _loadRoute() async {
    final session = ref.read(appSessionProvider);
    final startLat = session.latitude;
    final startLng = session.longitude;
    final endLat = widget.latitude;
    final endLng = widget.longitude;

    List<LatLng> pts = [LatLng(startLat, startLng), LatLng(endLat, endLng)];
    double dist = GeoUtils.haversineMeters(startLat, startLng, endLat, endLng);
    int? mins;

    // Optional Google Routes API v2 + Legacy Directions API if key provided
    if (MapsConfig.hasGoogleKey) {
      try {
        final uri =
            Uri.https('routes.googleapis.com', '/directions/v2:computeRoutes');
        final res = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': MapsConfig.googleMapsApiKey,
                'X-Goog-FieldMask':
                    'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline',
              },
              body: jsonEncode({
                'origin': {
                  'location': {
                    'latLng': {'latitude': startLat, 'longitude': startLng},
                  },
                },
                'destination': {
                  'location': {
                    'latLng': {'latitude': endLat, 'longitude': endLng},
                  },
                },
                'travelMode': 'DRIVE',
              }),
            )
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final routes = (data['routes'] as List?) ?? const [];
          if (routes.isNotEmpty) {
            final route = routes.first as Map<String, dynamic>;
            dist = (route['distanceMeters'] as num?)?.toDouble() ?? dist;
            final durStr = (route['duration'] ?? '').toString();
            final sec = int.tryParse(durStr.replaceAll('s', ''));
            if (sec != null) mins = (sec / 60).ceil().clamp(1, 999);
            final encoded = route['polyline']?['encodedPolyline'] as String?;
            if (encoded != null && encoded.isNotEmpty) {
              pts = _decodePolyline(encoded);
            }
          }
        }
      } catch (_) {}

      if (mins == null) {
        try {
          final uri =
              Uri.https('maps.googleapis.com', '/maps/api/directions/json', {
            'origin': '$startLat,$startLng',
            'destination': '$endLat,$endLng',
            'mode': 'driving',
            'key': MapsConfig.googleMapsApiKey,
          });
          final res = await http.get(uri).timeout(const Duration(seconds: 5));
          if (res.statusCode == 200) {
            final json = jsonDecode(res.body) as Map<String, dynamic>;
            final routes = (json['routes'] as List?) ?? const [];
            if (routes.isNotEmpty) {
              final leg = routes.first['legs']?[0];
              dist = ((leg?['distance']?['value'] as num?)?.toDouble()) ?? dist;
              final sec = (leg?['duration']?['value'] as num?)?.toInt();
              if (sec != null) mins = (sec / 60).ceil();
              final encoded =
                  routes.first['overview_polyline']?['points'] as String?;
              if (encoded != null && encoded.isNotEmpty) {
                pts = _decodePolyline(encoded);
              }
            }
          }
        } catch (_) {}
      }
    }

    // Free OSRM road route fallback
    if (mins == null) {
      try {
        final uri = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/$startLng,$startLat;$endLng,$endLat?overview=full&geometries=geojson',
        );
        final res = await http
            .get(uri, headers: {'User-Agent': 'AzanFinderApp/1.0'})
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final json = jsonDecode(res.body) as Map<String, dynamic>;
          final routes = (json['routes'] as List?) ?? const [];
          if (routes.isNotEmpty) {
            final route = routes.first as Map<String, dynamic>;
            dist = (route['distance'] as num?)?.toDouble() ?? dist;
            final sec = (route['duration'] as num?)?.toDouble();
            if (sec != null) mins = (sec / 60).ceil().clamp(1, 999);
            final coords =
                (route['geometry']?['coordinates'] as List?) ?? const [];
            if (coords.isNotEmpty) {
              pts = [
                for (final c in coords)
                  LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
              ];
            }
          }
        }
      } catch (_) {}
    }

    mins ??= (dist / 450).ceil().clamp(1, 999);
    if (!mounted) return;
    setState(() {
      _routePoints = pts;
      _routeDistanceMeters = dist;
      _routeDurationMinutes = mins;
      _loadingRoute = false;
    });
  }

  List<LatLng> _decodePolyline(String encoded) {
    final pts = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;
    while (index < encoded.length) {
      var b = 0;
      var shift = 0;
      var result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      pts.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return pts;
  }

  Future<void> _startTurnByTurn() async {
    setState(() => _navigationStarted = true);
    try {
      _mapController.move(
        LatLng(widget.latitude, widget.longitude),
        16.0,
      );
    } catch (_) {}
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${widget.latitude},${widget.longitude}&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final midLat = (session.latitude + widget.latitude) / 2;
    final midLng = (session.longitude + widget.longitude) / 2;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 108,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 14),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Directions',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          widget.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(midLat, midLng),
                    initialZoom: 13.5,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.smartmasjid.smart_masjid_network',
                    ),
                    if (_routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _routePoints,
                            strokeWidth: 5.5,
                            color: AppColors.primarySage,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(session.latitude, session.longitude),
                          width: 28,
                          height: 28,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.blueAccent,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 2.5),
                            ),
                          ),
                        ),
                        Marker(
                          point: LatLng(widget.latitude, widget.longitude),
                          width: 44,
                          height: 44,
                          child: Container(
                            decoration: BoxDecoration(
                              color: widget.isVerified
                                  ? AppColors.verifiedGreen
                                  : AppColors.unlistedRed,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                            ),
                            child: const Icon(
                              Icons.mosque_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_loadingRoute)
                  const Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text('Calculating shortest road route...'),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.softBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              MosqueThumbnail(
                                photoUrl: widget.photoUrl,
                                size: 64,
                                isVerified: widget.isVerified,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      widget.address,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    if (_routeDistanceMeters != null)
                                      Text(
                                        '${_routeDurationMinutes ?? 5} min (${GeoUtils.formatDistance(_routeDistanceMeters!)})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primarySage,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _startTurnByTurn,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primarySage,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                              ),
                              icon: const Icon(Icons.navigation_rounded),
                              label: Text(
                                _navigationStarted
                                    ? 'Navigation Active • Open Maps'
                                    : 'Start Navigation',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
