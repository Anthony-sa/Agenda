import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';

class CalendarStyleDialog extends StatefulWidget {
  const CalendarStyleDialog({
    super.key,
    required this.initialSettings,
    required this.onSave,
    required this.onReset,
  });

  final CalendarStyleSetting? initialSettings;
  final Future<void> Function({
    int? textColor,
    int? numberColor,
    int? gridLineColor,
  }) onSave;
  final Future<void> Function() onReset;

  @override
  State<CalendarStyleDialog> createState() => _CalendarStyleDialogState();
}

class _CalendarStyleDialogState extends State<CalendarStyleDialog> {
  static const List<Color> _palette = [
    Color(0xFF111827), // Negro carbón
    Color(0xFFFFFFFF), // Blanco puro
    Color(0xFF4B5563), // Gris pizarra
    Color(0xFF9CA3AF), // Gris claro
    Color(0xFF4F46E5), // Índigo
    Color(0xFF2563EB), // Azul
    Color(0xFF0891B2), // Cian
    Color(0xFF0D9488), // Verde azulado
    Color(0xFF16A34A), // Verde
    Color(0xFFCA8A04), // Dorado
    Color(0xFFEA580C), // Naranja
    Color(0xFFDC2626), // Rojo
    Color(0xFFDB2777), // Rosa
    Color(0xFF9333EA), // Morado
  ];

  int? _numberColor;
  int? _textColor;
  int? _gridLineColor;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _numberColor = widget.initialSettings?.numberColor;
    _textColor = widget.initialSettings?.textColor;
    _gridLineColor = widget.initialSettings?.gridLineColor;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final previewNumber =
        _numberColor != null ? Color(_numberColor!) : cs.onSurface;
    final previewText =
        _textColor != null ? Color(_textColor!) : cs.onSurface;
    final previewGrid = _gridLineColor != null
        ? Color(_gridLineColor!)
        : cs.outlineVariant;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.palette_outlined),
          SizedBox(width: 10),
          Expanded(child: Text('Colores del calendario')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Vista previa en vivo de una celda del calendario
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: previewGrid, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lun · Diciembre',
                          style: TextStyle(
                            color: previewText,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '09:00',
                          style: TextStyle(
                            color: previewText.withValues(alpha: 0.8),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    Divider(color: previewGrid, height: 14, thickness: 1.1),
                    Row(
                      children: [
                        Text(
                          '23',
                          style: TextStyle(
                            color: previewNumber,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: cs.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Evento de ejemplo',
                              style: TextStyle(
                                color: cs.onPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _ColorSelectorSection(
                label: 'Color de números de días',
                selectedColor: _numberColor,
                palette: _palette,
                onChanged: (c) => setState(() => _numberColor = c),
              ),
              const SizedBox(height: 14),
              _ColorSelectorSection(
                label: 'Color de letras y textos (mes, días, horas)',
                selectedColor: _textColor,
                palette: _palette,
                onChanged: (c) => setState(() => _textColor = c),
              ),
              const SizedBox(height: 14),
              _ColorSelectorSection(
                label: 'Color de líneas y bordes de celdas',
                selectedColor: _gridLineColor,
                palette: _palette,
                onChanged: (c) => setState(() => _gridLineColor = c),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  await widget.onReset();
                  if (context.mounted) Navigator.of(context).pop();
                },
          icon: const Icon(Icons.restart_alt),
          label: const Text('Restablecer'),
        ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  await widget.onSave(
                    textColor: _textColor,
                    numberColor: _numberColor,
                    gridLineColor: _gridLineColor,
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _ColorSelectorSection extends StatelessWidget {
  const _ColorSelectorSection({
    required this.label,
    required this.selectedColor,
    required this.palette,
    required this.onChanged,
  });

  final String label;
  final int? selectedColor;
  final List<Color> palette;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Opción "Automático (tema)"
            Tooltip(
              message: 'Automático (tema)',
              child: InkWell(
                onTap: () => onChanged(null),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cs.surfaceContainerHighest,
                    border: Border.all(
                      color: selectedColor == null
                          ? cs.primary
                          : cs.outlineVariant,
                      width: selectedColor == null ? 2.5 : 1,
                    ),
                  ),
                  child: Icon(
                    Icons.auto_awesome,
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            for (final color in palette)
              InkWell(
                onTap: () => onChanged(color.toARGB32()),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(
                      color: selectedColor == color.toARGB32()
                          ? cs.primary
                          : cs.outlineVariant,
                      width: selectedColor == color.toARGB32() ? 2.8 : 1,
                    ),
                  ),
                  child: selectedColor == color.toARGB32()
                      ? Icon(
                          Icons.check,
                          size: 15,
                          color: ThemeData.estimateBrightnessForColor(color) ==
                                  Brightness.dark
                              ? Colors.white
                              : Colors.black,
                        )
                      : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
