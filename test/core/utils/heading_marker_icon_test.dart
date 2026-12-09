import 'package:flutter_test/flutter_test.dart';
import 'package:hudhud_delivery/core/utils/heading_marker_icon.dart';

void main() {
  testWidgets('draws a square PNG with room around the 46dp rider',
      (tester) async {
    final png = await tester.runAsync(() => HeadingMarkerIcon.renderPng());
    expect(png, isNotNull);
    final (bytes, width) = png!;
    // PNG signature.
    expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    // 46dp at 2x, plus a fifth for the shadow and halo.
    expect(width, (46 * 2 * 1.2).round());
  });
}
