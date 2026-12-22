import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/repositories/smart_masjid_repository.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';

class CreateMasjidScreen extends ConsumerStatefulWidget {
  final String? prefillName;
  final String? prefillAddress;
  final double? prefillLat;
  final double? prefillLng;
  final String? prefillGooglePlaceId;

  const CreateMasjidScreen({
    super.key,
    this.prefillName,
    this.prefillAddress,
    this.prefillLat,
    this.prefillLng,
    this.prefillGooglePlaceId,
  });

  @override
  ConsumerState<CreateMasjidScreen> createState() => _CreateMasjidScreenState();
}

class _CreateMasjidScreenState extends ConsumerState<CreateMasjidScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  final _localNameCtrl = TextEditingController();
  late final TextEditingController _addressCtrl;
  final _stateCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _placeSearchCtrl = TextEditingController();
  final _adminNameCtrl = TextEditingController();
  final _adminPhoneCtrl = TextEditingController();
  final _fajrJCtrl = TextEditingController(text: '05:00');
  final _dhuhrJCtrl = TextEditingController(text: '13:00');
  final _asrJCtrl = TextEditingController(text: '16:45');
  final _maghribJCtrl = TextEditingController(text: '18:15');
  final _ishaJCtrl = TextEditingController(text: '20:15');
  final _jumuahJCtrl = TextEditingController(text: '13:15');

  double? _pickedLat;
  double? _pickedLng;
  String? _pickedLocationLabel;
  Uint8List? _dpBytes;
  bool _locating = false;
  bool _submitting = false;
  List<GeoPlaceMatch> _placeSuggestions = const [];
  Timer? _placeDebounce;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.prefillName ?? '');
    _addressCtrl = TextEditingController(text: widget.prefillAddress ?? '');
    if (widget.prefillLat != null && widget.prefillLng != null) {
      _pickedLat = widget.prefillLat;
      _pickedLng = widget.prefillLng;
      _pickedLocationLabel = widget.prefillAddress ?? 'Map Location Selected';
    }
  }

  @override
  void dispose() {
    _placeDebounce?.cancel();
    for (final c in [
      _nameCtrl,
      _localNameCtrl,
      _addressCtrl,
      _stateCtrl,
      _districtCtrl,
      _cityCtrl,
      _placeSearchCtrl,
      _adminNameCtrl,
      _adminPhoneCtrl,
      _fajrJCtrl,
      _dhuhrJCtrl,
      _asrJCtrl,
      _maghribJCtrl,
      _ishaJCtrl,
      _jumuahJCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDpImage() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 80,
    );
    if (xfile == null) return;
    final bytes = await xfile.readAsBytes();
    if (mounted) setState(() => _dpBytes = bytes);
  }

  Future<void> _useCurrentGps() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'GPS permission denied. Use "Search Place" or "Pin on Map" instead.',
              ),
            ),
          );
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (mounted) {
        setState(() {
          _pickedLat = pos.latitude;
          _pickedLng = pos.longitude;
          _pickedLocationLabel = 'Exact GPS Location Captured';
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not acquire GPS fix. Try Map Pin.')),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openMapPinPicker() async {
    final session = ref.read(appSessionProvider);
    var tempCenter = LatLng(
      _pickedLat ?? session.latitude,
      _pickedLng ?? session.longitude,
    );
    final chosen = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tap on Map to Pin Masjid Location',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, tempCenter),
                      child: const Text('Confirm Pin'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: tempCenter,
                    initialZoom: 15.5,
                    onTap: (_, pt) => setModal(() => tempCenter = pt),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                          'com.smartmasjid.smart_masjid_network',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: tempCenter,
                          width: 48,
                          height: 48,
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.primarySage,
                            size: 44,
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

    if (chosen != null && mounted) {
      setState(() {
        _pickedLat = chosen.latitude;
        _pickedLng = chosen.longitude;
        _pickedLocationLabel = 'Pinned on Map';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pickedLat == null || _pickedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please set Masjid location using Search, GPS, or Pick Pin on Map.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      String? photoUrl;
      if (_dpBytes != null) {
        final uid = ref.read(appSessionProvider).user?.uid ?? 'anon';
        final fileName =
            'masjid_dp_${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        photoUrl = await ref.read(repositoryProvider).uploadMediaBytes(
              bucket: 'masjid-media',
              path: fileName,
              bytes: _dpBytes!,
            );
      }

      final masjid = await ref.read(repositoryProvider).registerMasjid(
            name: _nameCtrl.text,
            localName:
                _localNameCtrl.text.isEmpty ? null : _localNameCtrl.text,
            photoUrl: photoUrl,
            address: _addressCtrl.text,
            state: _stateCtrl.text,
            district: _districtCtrl.text,
            city: _cityCtrl.text,
            locality: '',
            latitude: _pickedLat!,
            longitude: _pickedLng!,
            contactName: _adminNameCtrl.text,
            contactPhone: _adminPhoneCtrl.text,
            googlePlaceId: widget.prefillGooglePlaceId,
            initialTimings: PrayerTimings(
              masjidId: 'pending',
              fajrAdhan: '04:30',
              fajrJamaat: _fajrJCtrl.text,
              dhuhrAdhan: '12:30',
              dhuhrJamaat: _dhuhrJCtrl.text,
              asrAdhan: '16:15',
              asrJamaat: _asrJCtrl.text,
              maghribAdhan: '18:10',
              maghribJamaat: _maghribJCtrl.text,
              ishaAdhan: '19:45',
              ishaJamaat: _ishaJCtrl.text,
              jumuahAdhan: '12:30',
              jumuahJamaat: _jumuahJCtrl.text,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Registered "${masjid.name}" (Pending Super Admin Verification).',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.unlistedRed,
            content: Text(ErrorFormatter.friendly(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 112,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Add Masjid',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  // Masjid Display Picture Picker
                  Center(
                    child: GestureDetector(
                      onTap: _pickDpImage,
                      child: Stack(
                        children: [
                          Container(
                            width: 108,
                            height: 108,
                            decoration: BoxDecoration(
                              color: AppColors.softMintTint,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AppColors.primarySage
                                    .withValues(alpha: 0.4),
                                width: 1.6,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: _dpBytes != null
                                ? Image.memory(_dpBytes!, fit: BoxFit.cover)
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_a_photo_rounded,
                                        color: AppColors.primarySage,
                                        size: 30,
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Masjid DP',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryDeep,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: AppColors.primarySage,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.edit_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Masjid Name *',
                      hintText: 'Enter mosque name',
                      prefixIcon: Icon(Icons.mosque_rounded),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _localNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Local / Alternative Name (optional)',
                      prefixIcon: Icon(Icons.translate_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // No manual Lat/Lng: Map Pin + Search + GPS card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _pickedLat != null
                            ? AppColors.verifiedGreen
                            : AppColors.softBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _pickedLat != null
                                  ? Icons.check_circle_rounded
                                  : Icons.location_on_outlined,
                              color: _pickedLat != null
                                  ? AppColors.verifiedGreen
                                  : AppColors.primarySage,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _pickedLocationLabel ??
                                    'Select Masjid Location on Map *',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _placeSearchCtrl,
                          onChanged: (q) {
                            _placeDebounce?.cancel();
                            _placeDebounce = Timer(
                              const Duration(milliseconds: 350),
                              () async {
                                if (q.trim().length < 3) {
                                  if (mounted) {
                                    setState(() => _placeSuggestions = const []);
                                  }
                                  return;
                                }
                                final list = await ref
                                    .read(repositoryProvider)
                                    .autocompletePlaces(
                                      q,
                                      nearLat: session.latitude,
                                      nearLng: session.longitude,
                                    );
                                if (mounted) {
                                  setState(() => _placeSuggestions = list);
                                }
                              },
                            );
                          },
                          decoration: const InputDecoration(
                            hintText: 'Search masjid name or area on map...',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        if (_placeSuggestions.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          for (final s in _placeSuggestions)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined,
                                  color: AppColors.primarySage),
                              title: Text(
                                s.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                setState(() {
                                  _pickedLat = s.latitude;
                                  _pickedLng = s.longitude;
                                  _pickedLocationLabel = s.displayName;
                                  _placeSuggestions = const [];
                                  _placeSearchCtrl.text = s.displayName;
                                  if (_addressCtrl.text.isEmpty) {
                                    _addressCtrl.text = s.displayName;
                                  }
                                });
                              },
                            ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _locating ? null : _useCurrentGps,
                                icon: _locating
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.my_location_rounded,
                                        size: 18),
                                label: const Text('Use GPS'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _openMapPinPicker,
                                icon: const Icon(Icons.pin_drop_outlined,
                                    size: 18),
                                label: const Text('Pin on Map'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Address / Street *',
                      hintText: 'House / Lane / Landmark',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cityCtrl,
                          decoration: const InputDecoration(
                            labelText: 'City / Town *',
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _districtCtrl,
                          decoration:
                              const InputDecoration(labelText: 'District *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _stateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'State *',
                      hintText: 'Enter state name',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _adminNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Administrator / Imam Name *',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _adminPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Administrator Phone (Private) *',
                      helperText:
                          'Kept strictly private — never visible to public users.',
                    ),
                    validator: (v) =>
                        v == null || v.trim().length < 8 ? 'Required' : null,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Initial Jamaat Timings (Tap to Type with AM / PM)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _miniTimeField('Fajr', _fajrJCtrl),
                      _miniTimeField('Dhuhr', _dhuhrJCtrl),
                      _miniTimeField('Asr', _asrJCtrl),
                      _miniTimeField('Maghrib', _maghribJCtrl),
                      _miniTimeField('Isha', _ishaJCtrl),
                      _miniTimeField("Jumu'ah", _jumuahJCtrl),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primarySage,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: const Text('Submit Masjid for Verification'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPrayerTimeAmPm(
    String label,
    TextEditingController ctrl,
  ) async {
    final parsed = TimeUtils.parseHHmm(ctrl.text);
    var isPm = parsed.hour >= 12;
    final h12 = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final hCtrl = TextEditingController(text: h12.toString().padLeft(2, '0'));
    final mCtrl =
        TextEditingController(text: parsed.minute.toString().padLeft(2, '0'));
    String? err;

    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('$label Jamaat Time'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: hCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 2,
                      decoration: const InputDecoration(
                        labelText: 'Hour (1-12)',
                        counterText: '',
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(':',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: mCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 2,
                      decoration: const InputDecoration(
                        labelText: 'Min (00-59)',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('AM')),
                  ButtonSegment(value: true, label: Text('PM')),
                ],
                selected: {isPm},
                onSelectionChanged: (s) => setLocal(() => isPm = s.first),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: const TextStyle(
                    color: AppColors.unlistedRed,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final h = int.tryParse(hCtrl.text.trim());
                final m = int.tryParse(mCtrl.text.trim());
                if (h == null || h < 1 || h > 12 || m == null || m < 0 || m > 59) {
                  setLocal(() => err = 'Enter hour 1-12 and minute 00-59.');
                  return;
                }
                final hour24 = isPm ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h);
                Navigator.pop(
                  ctx,
                  '${hour24.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}',
                );
              },
              child: const Text('Set'),
            ),
          ],
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() => ctrl.text = res);
    }
  }

  Widget _miniTimeField(String label, TextEditingController ctrl) {
    final display = TimeUtils.formatTime(ctrl.text, use24Hour: false);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _pickPrayerTimeAmPm(label, ctrl),
      child: Container(
        width: 108,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.softMintTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.softBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.edit_outlined,
                  size: 13,
                  color: AppColors.primarySage,
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              display,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: AppColors.primaryDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
