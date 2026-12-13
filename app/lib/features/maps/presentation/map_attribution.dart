import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Credit required by the ODbL licence covering the OpenStreetMap data behind
/// the raster tiles. It must stay visible and legible wherever a map is drawn —
/// in the app, in store screenshots and in the promo video. See
/// `docs/store-assets.md` and `docs/myket-listing-fa.md`.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  /// The exact wording the OpenStreetMap Foundation asks for. Kept in Latin
  /// script and rendered left-to-right even inside the RTL shell.
  static const label = '© OpenStreetMap contributors';

  static final copyrightUri = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  Future<void> _openCopyright() async {
    try {
      await launchUrl(copyrightUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // The credit stays on screen even when no browser can take the link.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      link: true,
      label: label,
      child: GestureDetector(
        onTap: _openCopyright,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            // Opaque enough to stay readable over any tile, in both themes.
            color: scheme.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            label,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurface,
              fontSize: 11,
              height: 1.25,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
