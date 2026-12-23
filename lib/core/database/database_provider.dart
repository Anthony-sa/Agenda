import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/section_background.dart';
import 'app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final localBackgroundsStreamProvider =
    StreamProvider<List<LocalSectionBackground>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchLocalBackgrounds();
});

/// Resuelve el fondo efectivo de una sección: prioridad al fondo propio de la
/// sección y, si no está configurado, hereda el fondo global ('global').
final sectionBackgroundProvider =
    Provider.family<SectionBackgroundConfig, AppSection>((ref, section) {
  final rows = ref.watch(localBackgroundsStreamProvider).asData?.value ?? [];
  LocalSectionBackground? specific;
  LocalSectionBackground? global;

  for (final row in rows) {
    if (row.sectionKey == section.keyName) {
      specific = row;
    } else if (row.sectionKey == 'global') {
      global = row;
    }
  }

  if (specific != null &&
      specific.imagePath != null &&
      specific.imagePath!.isNotEmpty) {
    return SectionBackgroundConfig(
      imagePath: specific.imagePath,
      overlayOpacity: specific.overlayOpacity,
    );
  }

  if (global != null &&
      global.imagePath != null &&
      global.imagePath!.isNotEmpty) {
    return SectionBackgroundConfig(
      imagePath: global.imagePath,
      overlayOpacity: global.overlayOpacity,
    );
  }

  return const SectionBackgroundConfig();
});
