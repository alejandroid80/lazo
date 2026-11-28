import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:foto_sync_core/foto_sync_core.dart';

void main() {
  test('Lazo uses Dracula colors in a Material 3 dark theme', () {
    final theme = LazoTheme.dracula;

    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, LazoPalette.primary);
    expect(theme.colorScheme.error, LazoPalette.errorText);
    expect(theme.scaffoldBackgroundColor, LazoPalette.background);
    expect(theme.cardTheme.color, LazoPalette.surface);
  });

  test('error text remains readable on a photo-card surface', () {
    final textLuminance = LazoPalette.errorText.computeLuminance();
    final surfaceLuminance = LazoPalette.surface.computeLuminance();
    final brighter = textLuminance > surfaceLuminance
        ? textLuminance
        : surfaceLuminance;
    final darker = textLuminance > surfaceLuminance
        ? surfaceLuminance
        : textLuminance;

    expect((brighter + 0.05) / (darker + 0.05), greaterThanOrEqualTo(4.5));
  });
}
