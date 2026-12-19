import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/create_masjid_screen.dart';
import '../masjid/masjid_detail_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _mapMode = false;
  bool _verifiedOnly = false;
  bool _loading = true;
  String _cityLabel = 'Patna';
  String? _error;
  List<DiscoveryMosqueItem> _results = const [];
  DiscoveryMosqueItem? _selectedMapItem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestGpsOrPickCity() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) _showCityPickerSheet();
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      ref
          .read(appSessionProvider.notifier)
          .setManualLocation(pos.latitude, pos.longitude, gpsDenied: false);
      setState(() => _cityLabel = 'Near Me');
      await _runSearch();
    } catch (_) {
      if (mounted) _showCityPickerSheet();
    }
  }

  void _showCityPickerSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Location',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: const Text('Patna, Bihar'),
              onTap: () {
                ref
                    .read(appSessionProvider.notifier)
                    .setManualLocation(25.6110, 85.1570, gpsDenied: true);
                setState(() => _cityLabel = 'Patna');
                Navigator.pop(ctx);
                _runSearch();
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_city),
              title: const Text('Darbhanga, Bihar'),
              onTap: () {
                ref
                    .read(appSessionProvider.notifier)
                    .setManualLocation(26.1542, 85.8918, gpsDenied: true);
                setState(() => _cityLabel = 'Darbhanga');
                Navigator.pop(ctx);
                _runSearch();
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_city),
              title: const Text('New Delhi, Delhi'),
              onTap: () {
                ref
                    .read(appSessionProvider.notifier)
                    .setManualLocation(28.6507, 77.2334, gpsDenied: true);
                setState(() => _cityLabel = 'New Delhi');
                Navigator.pop(ctx);
                _runSearch();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runSearch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(appSessionProvider);
      final out = await ref.read(repositoryProvider).searchMasjids(
            query: _searchCtrl.text,
            latitude: session.latitude,
            longitude: session.longitude,
          );
      setState(() {
        _results = out.items;
        _selectedMapItem = out.items.isNotEmpty ? out.items.first : null;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(appSessionProvider);
    final visible = _verifiedOnly
        ? _results.where((i) => i.isVerified).toList()
        : _results;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('navExplore')),
        actions: [
          TextButton.icon(
            onPressed: _showCityPickerSheet,
            icon: const Icon(
              Icons.location_on,
              size: 16,
              color: AppColors.primarySage,
            ),
            label: Text(
              '$_cityLabel ▾',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Use GPS',
            icon: const Icon(Icons.my_location_outlined),
            onPressed: _requestGpsOrPickCity,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) {
                    _debounce?.cancel();
                    _debounce =
                        Timer(const Duration(milliseconds: 350), _runSearch);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.t('searchHint'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              _runSearch();
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _PillButton(
                      selected: !_mapMode,
                      icon: Icons.format_list_bulleted,
                      label: l10n.t('listView'),
                      onTap: () => setState(() => _mapMode = false),
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      selected: _mapMode,
                      icon: Icons.map_outlined,
                      label: l10n.t('mapView'),
                      onTap: () => setState(() => _mapMode = true),
                    ),
                    const Spacer(),
                    FilterChip(
                      label: Text(l10n.t('verified')),
                      selected: _verifiedOnly,
                      selectedColor: AppColors.softContainer,
                      onSelected: (v) => setState(() => _verifiedOnly = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.unlistedRed),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _mapMode
                    ? _FreeOsmMapView(
                        userLat: session.latitude,
                        userLng: session.longitude,
                        items: visible,
                        selectedItem: _selectedMapItem,
                        onSelect: (item) =>
                            setState(() => _selectedMapItem = item),
                      )
                    : _ListDiscoveryView(items: visible),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PillButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySage : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? AppColors.primarySage : AppColors.softBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FreeOsmMapView extends StatelessWidget {
  final double userLat;
  final double userLng;
  final List<DiscoveryMosqueItem> items;
  final DiscoveryMosqueItem? selectedItem;
  final ValueChanged<DiscoveryMosqueItem> onSelect;

  const _FreeOsmMapView({
    required this.userLat,
    required this.userLng,
    required this.items,
    required this.selectedItem,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(userLat, userLng),
            initialZoom: 13.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.smartmasjid.smart_masjid_network',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(userLat, userLng),
                  width: 32,
                  height: 32,
                  child: const Icon(
                    Icons.my_location,
                    color: AppColors.primaryDeep,
                    size: 26,
                  ),
                ),
                for (final item in items)
                  Marker(
                    point: LatLng(item.latitude, item.longitude),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => onSelect(item),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: item.isVerified
                              ? AppColors.verifiedGreen
                              : AppColors.unlistedRed,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [
                            BoxShadow(blurRadius: 6, color: Colors.black26),
                          ],
                        ),
                        child: const Icon(
                          Icons.mosque,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (selectedItem != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: _DiscoveryMosqueCard(item: selectedItem!),
          ),
      ],
    );
  }
}

class _ListDiscoveryView extends ConsumerWidget {
  final List<DiscoveryMosqueItem> items;

  const _ListDiscoveryView({required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.mosque_outlined,
                size: 42,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: 10),
              const Text('No mosques found for this search.'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreateMasjidScreen()),
                ),
                child: Text(l10n.t('suggestMosque')),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) =>
          _DiscoveryMosqueCard(item: items[index]),
    );
  }
}

class _DiscoveryMosqueCard extends ConsumerWidget {
  final DiscoveryMosqueItem item;
  const _DiscoveryMosqueCard({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appSessionProvider);
    final l10n = AppLocalizations.of(context);
    final isFollowed = item.canonicalMasjidId != null &&
        session.followedMasjids
            .any((m) => m.masjidId == item.canonicalMasjidId);
    final next = item.masjid?.timings != null
        ? TimeUtils.computeNextJamaat(item.masjid!.timings!)
        : null;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: item.canonicalMasjidId != null
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        MasjidDetailScreen(masjidId: item.canonicalMasjidId!),
                  ),
                )
            : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MosqueThumbnail(
                photoUrl: item.masjid?.photoUrl,
                size: 72,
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
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        VerificationDotBadge(isVerified: item.isVerified),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${GeoUtils.formatDistance(item.distanceMeters)} • ${item.address}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    if (item.isVerified && next != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${l10n.t('nextJamaat')}: ${next.prayerName} at ${TimeUtils.formatTime(next.jamaat24h, use24Hour: session.use24Hour)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
                          ),
                        ),
                      )
                    else
                      const Text(
                        'Not Listed — official timings unavailable',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.unlistedRed,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (item.isVerified && item.canonicalMasjidId != null)
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 36),
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(appSessionProvider.notifier)
                                      .toggleFollowMasjid(
                                          item.canonicalMasjidId!);
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Sign in from Profile to follow mosques.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              child: Text(
                                isFollowed
                                    ? l10n.t('following')
                                    : '+ ${l10n.t('follow')}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 36),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => CreateMasjidScreen(
                                    prefillName: item.name,
                                    prefillAddress: item.address,
                                    prefillLat: item.latitude,
                                    prefillLng: item.longitude,
                                    prefillGooglePlaceId: item.googlePlaceId,
                                  ),
                                ),
                              ),
                              child: Text(
                                l10n.t('suggestMosque'),
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () => launchDirectionsToCoordinates(
                            item.latitude,
                            item.longitude,
                          ),
                          icon: const Icon(Icons.near_me_outlined, size: 15),
                          label: Text(
                            l10n.t('directions'),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
