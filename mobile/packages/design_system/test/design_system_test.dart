import 'dart:math';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + .05) / (min(x, y) + .05);
}

void main() {
  test('text and status colours meet WCAG AA', () {
    for (final color in [MousumiColors.textPrimary, MousumiColors.textSecondary, MousumiColors.brandPrimary, for (final tone in StatusTone.values) tone.color]) {
      expect(contrast(color, MousumiColors.surface), greaterThanOrEqualTo(4.5), reason: '$color');
    }
    expect(contrast(MousumiColors.onPrimary, MousumiColors.brandPrimary), greaterThanOrEqualTo(4.5));
  });
}
