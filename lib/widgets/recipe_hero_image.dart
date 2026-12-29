import 'package:material_ui/material_ui.dart';

import '../theme/stew_pot_theme.dart';

/// Displays a recipe's primary photo pulled from its source URL,
/// with a warm culinary gradient fallback when offline or unavailable.
class RecipeHeroImage extends StatelessWidget {
  const RecipeHeroImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height = 160,
    this.borderRadius = 14,
    this.title,
  });

  final String? imageUrl;
  final double? width;
  final double height;
  final double borderRadius;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final hasUrl = url != null && url.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: hasUrl
            ? Image.network(
                url,
                width: width,
                height: height,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _buildFallback(showSpinner: true);
                },
                errorBuilder: (_, _, _) => _buildFallback(),
              )
            : _buildFallback(),
      ),
    );
  }

  Widget _buildFallback({bool showSpinner = false}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            StewPotColors.terracottaSoft,
            StewPotColors.saffronSoft,
            StewPotColors.sageSoft,
          ],
        ),
      ),
      child: Center(
        child: showSpinner
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: StewPotColors.terracotta,
                ),
              )
            : Icon(
                Icons.soup_kitchen_rounded,
                size: height < 80 ? 26 : 42,
                color: StewPotColors.terracotta.withValues(alpha: 0.65),
              ),
      ),
    );
  }
}
