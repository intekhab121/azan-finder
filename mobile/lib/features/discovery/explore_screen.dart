import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/create_masjid_screen.dart';
import '../masjid/masjid_detail_screen.dart';
import 'directions_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  final bool initialMapMode;

  const ExploreScreen({super.key, this.initialMapMode = false});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchCtrl = TextEditingController();
  final _mapController = MapController();
  Timer? _debounce;
  late bool _mapMode;
  bool _verifiedOnly = false;
  double? _radiusMeters = 5000;
  bool _loading = true;
  String? _error;
  String? _searchedAreaLabel;
  List<DiscoveryMosqueItem> _results = const [];
  List<String> _suggestions = const [];
  DiscoveryMosqueItem? _selectedMapItem;

  @override
  void initState() {
    super.initState();
    _mapMode = widget.initialMapMode;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAllOnGoogleMaps(AppSessionState session) async {
    final q = _searchCtrl.text.trim();
    final url = q.isNotEmpty
        ? 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$q masjid near ${session.latitude},${session.longitude}')}'
        : 'https://www.google.com/maps/search/masjid/@${session.latitude},${session.longitude},15z';
    final uri = Uri.parse(url);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  Future<void> _searchByAreaOrQuery() async {
    final q = _searchCtrl.text.trim();
    if (q.length >= 3) {
      final place =
          await ref.read(repositoryProvider).geocodePlaceQuery(q);
      if (place != null && mounted) {
        await ref
            .read(appSessionProvider.notifier)
            .setCityLocation(place.displayName, place.latitude, place.longitude);
        setState(() => _searchedAreaLabel = place.displayName);
        if (_mapMode) {
          try {
            _mapController.move(
              LatLng(place.latitude, place.longitude),
              13.5,
            );
          } catch (_) {}
        }
      }
    }
    await _runSearch();
  }

  Future<void> _runSearch() async {
    if (!mounted) return;
    final session = ref.read(appSessionProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await ref.read(repositoryProvider).searchMasjids(
            query: _searchCtrl.text.trim(),
            latitude: session.latitude,
            longitude: session.longitude,
          );
      if (!mounted) return;
      setState(() {
        _results = out.items;
        _suggestions = out.suggestions;
        if (out.items.isNotEmpty) {
          _selectedMapItem = out.items.first;
        } else {
          _selectedMapItem = null;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final timings = session.activeMasjid?.timings;
    final nextPrayer =
        timings != null ? TimeUtils.computeNextJamaat(timings) : null;

    var visibleItems = _verifiedOnly
        ? _results.where((r) => r.isVerified).toList()
        : _results.toList();

    if (_radiusMeters != null && _searchCtrl.text.trim().isEmpty) {
      final within = visibleItems
          .where((r) => r.distanceMeters <= _radiusMeters!)
          .toList();
      if (within.isNotEmpty) visibleItems = within;
    }

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 144,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (Navigator.canPop(context))
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        )
                      else
                        const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _searchedAreaLabel ?? session.cityName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Use GPS Location',
                        onPressed: () async {
                          final ok = await ref
                              .read(appSessionProvider.notifier)
                              .requestDeviceLocation();
                          if (ok) {
                            setState(() => _searchedAreaLabel = 'Near Me');
                            await _runSearch();
                          }
                        },
                        icon: const Icon(Icons.my_location_rounded,
                            color: Colors.white),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nextPrayer != null
                              ? '${nextPrayer.prayerName}  •  ${TimeUtils.formatTime(nextPrayer.jamaat24h, use24Hour: session.resolveUse24Hour(context))}'
                              : 'Smart Masjid Discovery',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          nextPrayer != null
                              ? 'Next prayer in ${TimeUtils.formatCountdown(nextPrayer.timeRemaining)}'
                              : 'Green = Verified Mosque  •  Red = Unlisted on App',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Column(
              children: [
                // List | Map toggle
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTab(
                          icon: Icons.list_rounded,
                          label: 'List',
                          selected: !_mapMode,
                          onTap: () => setState(() => _mapMode = false),
                        ),
                      ),
                      Expanded(
                        child: _ModeTab(
                          icon: Icons.map_outlined,
                          label: 'Map',
                          selected: _mapMode,
                          onTap: () => setState(() => _mapMode = true),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _searchByAreaOrQuery(),
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce =
                        Timer(const Duration(milliseconds: 280), _runSearch);
                  },
                  decoration: InputDecoration(
                    hintText: 'Search masjid name or city / locality...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchCtrl.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchedAreaLabel = null);
                              _runSearch();
                            },
                          ),
                        IconButton(
                          tooltip: 'Search Locality / Area on Map',
                          icon: const Icon(Icons.travel_explore_rounded,
                              color: AppColors.primarySage),
                          onPressed: _searchByAreaOrQuery,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final opt in [
                        (label: '2 km', meters: 2000.0),
                        (label: '5 km', meters: 5000.0),
                        (label: '10 km', meters: 10000.0),
                        (label: 'All', meters: null),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(opt.label),
                            selected: _radiusMeters == opt.meters,
                            onSelected: (_) =>
                                setState(() => _radiusMeters = opt.meters),
                          ),
                        ),
                      FilterChip(
                        avatar: const Icon(Icons.verified_rounded,
                            size: 16, color: AppColors.verifiedGreen),
                        label: const Text('Verified'),
                        selected: _verifiedOnly,
                        onSelected: (v) => setState(() => _verifiedOnly = v),
                      ),
                    ],
                  ),
                ),
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Did you mean:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                        for (final s in _suggestions)
                          ActionChip(
                            label: Text(s),
                            onPressed: () {
                              _searchCtrl.text = s;
                              _runSearch();
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_loading)
            const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.unlistedRed),
              ),
            ),
          Expanded(
            child: _mapMode
                ? _buildMapView(session, visibleItems)
                : _buildListView(session, visibleItems),
          ),
        ],
      ),
    );
  }

  Widget _buildListView(
    AppSessionState session,
    List<DiscoveryMosqueItem> items,
  ) {
    if (!_loading && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.mosque_outlined,
                  size: 46, color: AppColors.secondaryJade),
              const SizedBox(height: 10),
              const Text(
                'No matching mosques found.',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 6),
              const Text(
                'You can view every nearby masjid on Google Maps, or suggest adding a missing masjid here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _openAllOnGoogleMaps(session),
                icon: const Icon(Icons.map_rounded),
                label: const Text('View All on Google Maps'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateMasjidScreen()),
                ),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Suggest a Mosque'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: items.length + 1,
      itemBuilder: (_, i) {
        if (i == items.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              onPressed: () => _openAllOnGoogleMaps(session),
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.softMintTint,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('View All Nearby on Google Maps'),
            ),
          );
        }
        final item = items[i];
        return _MosqueResultCard(item: item);
      },
    );
  }

  Widget _buildMapView(
    AppSessionState session,
    List<DiscoveryMosqueItem> items,
  ) {
    final center = LatLng(session.latitude, session.longitude);
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 13.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.smartmasjid.smart_masjid_network',
            ),
            MarkerLayer(
              markers: [
                // User Blue Location Dot
                Marker(
                  point: center,
                  width: 34,
                  height: 34,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.blueAccent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ),
                ),
                // Green Verified & Red Unlisted Mosque Sign Markers
                for (final item in items)
                  Marker(
                    point: LatLng(item.latitude, item.longitude),
                    width: 48,
                    height: 54,
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedMapItem = item),
                      child: Column(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: item.isVerified
                                  ? AppColors.verifiedGreen
                                  : AppColors.unlistedRed,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.mosque_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: item.isVerified
                                  ? AppColors.verifiedGreen
                                  : AppColors.unlistedRed,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 10,
          left: 10,
          child: ActionChip(
            avatar: const Icon(Icons.open_in_new_rounded,
                size: 15, color: AppColors.primarySage),
            label: const Text(
              'Google Maps',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
            backgroundColor: Colors.white.withValues(alpha: 0.94),
            onPressed: () => _openAllOnGoogleMaps(session),
          ),
        ),
        Positioned(
          top: 10,
          right: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.softBorder),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.mosque_rounded,
                    size: 14, color: AppColors.verifiedGreen),
                SizedBox(width: 4),
                Text('Verified', style: TextStyle(fontSize: 11.5)),
                SizedBox(width: 10),
                Icon(Icons.mosque_rounded,
                    size: 14, color: AppColors.unlistedRed),
                SizedBox(width: 4),
                Text('Unlisted', style: TextStyle(fontSize: 11.5)),
              ],
            ),
          ),
        ),
        if (_selectedMapItem != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: _MosqueResultCard(item: _selectedMapItem!),
          ),
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySage : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MosqueResultCard extends ConsumerWidget {
  final DiscoveryMosqueItem item;
  const _MosqueResultCard({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appSessionProvider);
    final next = item.isVerified && item.masjid?.timings != null
        ? TimeUtils.computeNextJamaat(item.masjid!.timings!)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (item.isVerified && item.masjid != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    MasjidDetailScreen(masjidId: item.masjid!.masjidId),
              ),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateMasjidScreen(
                  prefillName: item.name,
                  prefillAddress: item.address,
                  prefillLat: item.latitude,
                  prefillLng: item.longitude,
                  prefillGooglePlaceId: item.googlePlaceId,
                ),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              MosqueThumbnail(
                photoUrl: item.masjid?.displayPhotoUrl,
                size: 58,
                isVerified: item.isVerified,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        VerificationDotBadge(isVerified: item.isVerified),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${GeoUtils.formatDistance(item.distanceMeters)} • ${item.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (next != null)
                      Text(
                        'Next: ${next.prayerName} ${TimeUtils.formatTime(next.jamaat24h, use24Hour: session.resolveUse24Hour(context))}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primarySage,
                        ),
                      )
                    else
                      const Text(
                        'Not listed yet • Tap to suggest or claim',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.unlistedRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 2),
                      IconButton(
                        tooltip: 'Directions',
                        icon: const Icon(
                          Icons.directions_rounded,
                          color: AppColors.primarySage,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DirectionsScreen(
                              name: item.name,
                              address: item.address,
                              latitude: item.latitude,
                              longitude: item.longitude,
                              photoUrl: item.masjid?.displayPhotoUrl,
                              isVerified: item.isVerified,
                            ),
                          ),
                        ),
                      ),
            ],
          ),
        ),
      ),
    );
  }
}
