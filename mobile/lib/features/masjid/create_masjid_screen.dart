import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';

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
  final _stateCtrl = TextEditingController(text: 'Bihar');
  final _districtCtrl = TextEditingController(text: 'Patna');
  final _cityCtrl = TextEditingController(text: 'Patna');
  final _localityCtrl = TextEditingController();
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  final _adminNameCtrl = TextEditingController();
  final _adminPhoneCtrl = TextEditingController();
  final _fajrJCtrl = TextEditingController(text: '05:00');
  final _dhuhrJCtrl = TextEditingController(text: '13:00');
  final _asrJCtrl = TextEditingController(text: '16:45');
  final _maghribJCtrl = TextEditingController(text: '18:15');
  final _ishaJCtrl = TextEditingController(text: '20:15');
  final _jumuahJCtrl = TextEditingController(text: '13:15');
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.prefillName ?? '');
    _addressCtrl = TextEditingController(text: widget.prefillAddress ?? '');
    _latCtrl = TextEditingController(
      text: (widget.prefillLat ?? 25.6110).toStringAsFixed(6),
    );
    _lngCtrl = TextEditingController(
      text: (widget.prefillLng ?? 85.1570).toStringAsFixed(6),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _localNameCtrl,
      _addressCtrl,
      _stateCtrl,
      _districtCtrl,
      _cityCtrl,
      _localityCtrl,
      _latCtrl,
      _lngCtrl,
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final masjid = await ref.read(repositoryProvider).registerMasjid(
            name: _nameCtrl.text,
            localName:
                _localNameCtrl.text.isEmpty ? null : _localNameCtrl.text,
            address: _addressCtrl.text,
            state: _stateCtrl.text,
            district: _districtCtrl.text,
            city: _cityCtrl.text,
            locality: _localityCtrl.text,
            latitude: double.parse(_latCtrl.text),
            longitude: double.parse(_lngCtrl.text),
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
              'Registered "${masjid.name}" (Status: Pending Super Admin Verification).',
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
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register a Masjid')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: AppColors.softContainer,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Every physical mosque receives a unique canonical ID. Super Administrators review submitted verification documents before granting Verified status.',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Mosque Name *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _localNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Local / Alternative Name (Urdu/Hindi)',
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(labelText: 'Full Address *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stateCtrl,
                    decoration: const InputDecoration(labelText: 'State *'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _districtCtrl,
                    decoration: const InputDecoration(labelText: 'District *'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _cityCtrl,
                    decoration: const InputDecoration(labelText: 'City *'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _localityCtrl,
                    decoration: const InputDecoration(labelText: 'Locality *'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latCtrl,
                    decoration: const InputDecoration(labelText: 'Latitude *'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _lngCtrl,
                    decoration: const InputDecoration(labelText: 'Longitude *'),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _adminNameCtrl,
              decoration:
                  const InputDecoration(labelText: 'Administrator Name *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _adminPhoneCtrl,
              decoration:
                  const InputDecoration(labelText: 'Administrator Phone *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            const Text(
              'Initial Jamaat Timetable (24h HH:mm)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _fajrJCtrl,
                    decoration: const InputDecoration(labelText: 'Fajr Jamaat'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _dhuhrJCtrl,
                    decoration: const InputDecoration(labelText: 'Dhuhr Jamaat'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _asrJCtrl,
                    decoration: const InputDecoration(labelText: 'Asr Jamaat'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _maghribJCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Maghrib Jamaat'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _ishaJCtrl,
                    decoration: const InputDecoration(labelText: 'Isha Jamaat'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _jumuahJCtrl,
                    decoration:
                        const InputDecoration(labelText: "Jumu'ah Jamaat"),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(
                _submitting ? 'Submitting...' : 'Submit for Verification',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
