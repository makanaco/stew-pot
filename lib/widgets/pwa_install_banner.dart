import 'package:material_ui/material_ui.dart';

import '../theme/stew_pot_theme.dart';

/// Compact, dismissible hint shown only to iPhone/iPad Safari web visitors
/// explaining how to install Stew Pot full-screen with zero App Store needed.
class PwaInstallBanner extends StatelessWidget {
  const PwaInstallBanner({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: StewPotColors.terracottaSoft,
        border: Border(
          bottom: BorderSide(color: StewPotColors.border),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.ios_share_rounded,
            size: 18,
            color: StewPotColors.terracottaDeep,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Install Stew Pot: tap Share, then Add to Home Screen.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: StewPotColors.charcoal,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: StewPotColors.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
