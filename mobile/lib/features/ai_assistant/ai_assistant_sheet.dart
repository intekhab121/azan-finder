import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/repositories/smart_masjid_repository.dart';
import '../../core/utils/geo_utils.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/masjid_detail_screen.dart';

class AiAssistantSheet extends ConsumerStatefulWidget {
  const AiAssistantSheet({super.key});

  @override
  ConsumerState<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends ConsumerState<AiAssistantSheet> {
  final _queryCtrl = TextEditingController();
  AiQueryResult? _result;
  bool _loading = false;

  Future<void> _ask(String text) async {
    if (text.trim().isEmpty) return;
    setState(() => _loading = true);
    final session = ref.read(appSessionProvider);
    final res = await ref.read(repositoryProvider).askAssistant(
          query: text,
          latitude: session.latitude,
          longitude: session.longitude,
        );
    if (mounted) {
      setState(() {
        _result = res;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.primarySage),
              SizedBox(width: 8),
              Text(
                'Masjid AI Assistant (Read-Only)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              'Find Lal Masjid',
              'Show nearest verified mosque',
              'Which mosque is active?',
              'When is the next Jamaat?',
            ]
                .map(
                  (q) => ActionChip(
                    label: Text(q),
                    onPressed: () {
                      _queryCtrl.text = q;
                      _ask(q);
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _queryCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Ask about nearby mosques or timings...',
                  ),
                  onSubmitted: _ask,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loading ? null : () => _ask(_queryCtrl.text),
                child: const Icon(Icons.send),
              ),
            ],
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_result != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _result!.safeReadOnly
                    ? AppColors.softContainer
                    : AppColors.unlistedBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _result!.answer,
                style: const TextStyle(color: AppColors.textPrimary),
              ),
            ),
            if (_result!.matchingMosques.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final m in _result!.matchingMosques.take(3))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(m.name),
                  subtitle: Text(
                    '${GeoUtils.formatDistance(m.distanceMeters)} • ${m.address}',
                  ),
                  trailing: VerificationDotBadge(isVerified: m.isVerified),
                  onTap: m.canonicalMasjidId != null
                      ? () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MasjidDetailScreen(
                                masjidId: m.canonicalMasjidId!,
                              ),
                            ),
                          );
                        }
                      : null,
                ),
            ],
          ],
        ],
      ),
    );
  }
}
