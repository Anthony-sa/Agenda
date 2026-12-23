import 'dart:io';

import 'package:material_ui/material_ui.dart';

enum AppSection {
  calendar('calendar', 'Calendario', Icons.calendar_month_outlined, Icons.calendar_month),
  notes('notes', 'Notas', Icons.note_alt_outlined, Icons.note_alt),
  wheel('wheel', 'Ruleta', Icons.casino_outlined, Icons.casino);

  const AppSection(this.keyName, this.label, this.icon, this.selectedIcon);

  final String keyName;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class SectionBackgroundConfig {
  const SectionBackgroundConfig({
    this.imagePath,
    this.overlayOpacity = 0.45,
  });

  final String? imagePath;
  final double overlayOpacity;

  bool get hasImage => imagePath != null && imagePath!.isNotEmpty;
}

/// Contenedor reutilizable que dibuja el fondo personalizado (global o por sección)
/// con una capa semitransparente (scrim) para preservar la legibilidad.
class SectionBackground extends StatelessWidget {
  const SectionBackground({
    super.key,
    required this.child,
    this.config = const SectionBackgroundConfig(),
  });

  final Widget child;
  final SectionBackgroundConfig config;

  @override
  Widget build(BuildContext context) {
    final path = config.imagePath;
    if (path == null || path.isEmpty) {
      return child;
    }

    final file = File(path);
    if (!file.existsSync()) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scrimColor = (isDark ? Colors.black : Colors.white)
        .withValues(alpha: config.overlayOpacity.clamp(0.0, 0.85));

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        ColoredBox(color: scrimColor),
        child,
      ],
    );
  }
}
