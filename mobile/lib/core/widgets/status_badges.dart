import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/theme/app_theme.dart';

class VerificationDotBadge extends StatelessWidget {
  final bool isVerified;
  final String? customLabel;

  const VerificationDotBadge({
    super.key,
    required this.isVerified,
    this.customLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fg = isVerified ? AppColors.verifiedGreen : AppColors.unlistedRed;
    final bg = isVerified ? AppColors.verifiedBg : AppColors.unlistedBg;
    final label =
        customLabel ?? (isVerified ? l10n.t('verified') : l10n.t('notListed'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVerified ? Icons.check_circle : Icons.error_outline,
            size: 13,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> launchDirectionsToCoordinates(double lat, double lng) async {
  final uri = Uri.parse(
    'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
  );
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
