import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

/// The courier's map marker: a disc with an arrow pointing north.
///
/// Why drawn here and not an image: a marker that has to face the way it is
/// moving must be drawn from ABOVE, pointing north at rotation 0, so that
/// `Marker.rotation = bearing` turns it onto its line of travel. Every
/// vehicle picture in these apps is a side view - rotated, a side-view rider
/// heading north points east, and heading west rides upside down.
///
/// Use it with `flat: true` (rotation is then relative to the map, so the
/// arrow stays on the road when the map is rotated) and
/// `anchor: Offset(0.5, 0.5)` (it turns about its centre, which is the
/// vehicle's position).
///
/// DELIBERATELY IDENTICAL to the copy in the driver app. Change both, or
/// neither.
class HeadingMarkerIcon {
  HeadingMarkerIcon._();

  /// Brand orange, the colour of every primary action in both apps.
  static const Color defaultColor = Color(0xFFF55905);

  /// On-map diameter of the white ring, in logical pixels.
  static const double defaultDiameter = 40;

  static final Map<String, Future<gmaps.BitmapDescriptor>> _cache = {};

  /// The marker in [color], [diameter] dp across. Cached: drawing it is a
  /// few milliseconds, but a map rebuilds every frame while the courier
  /// moves.
  static Future<gmaps.BitmapDescriptor> load({
    Color color = defaultColor,
    double diameter = defaultDiameter,
  }) {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final dpr = (views.isEmpty ? 2.0 : views.first.devicePixelRatio)
        .clamp(1.0, 4.0);
    final key = '${color.toARGB32()}@$diameter@$dpr';
    return _cache[key] ??= _draw(color, diameter, dpr).catchError((Object _) {
      _cache.remove(key);
      return gmaps.BitmapDescriptor.defaultMarkerWithHue(
        gmaps.BitmapDescriptor.hueOrange,
      );
    });
  }

  static Future<gmaps.BitmapDescriptor> _draw(
    Color color,
    double diameter,
    double dpr,
  ) async {
    // Room around the ring for its shadow. The shadow is centred, not
    // offset: the whole bitmap rotates with the heading, and an offset
    // shadow would swing round the marker as it turns.
    final shadowBlur = diameter * 0.12;
    final logicalSize = diameter + shadowBlur * 4;
    final px = logicalSize * dpr;
    final centre = Offset(px / 2, px / 2);
    final r = diameter * dpr / 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..color = const Color(0x52000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur * dpr),
    );
    canvas.drawCircle(centre, r, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(centre, r * 0.8, Paint()..color = color);

    // The arrow: a navigation chevron, tip at north. Its notch puts the
    // visual weight behind the centre so it reads as "going that way".
    final a = r * 0.8;
    final arrow = Path()
      ..moveTo(centre.dx, centre.dy - a * 0.62)
      ..lineTo(centre.dx + a * 0.46, centre.dy + a * 0.5)
      ..lineTo(centre.dx, centre.dy + a * 0.24)
      ..lineTo(centre.dx - a * 0.46, centre.dy + a * 0.5)
      ..close();
    canvas.drawPath(
      arrow,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..isAntiAlias = true,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(px.round(), px.round());
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw StateError('Heading marker failed to encode');
    }

    return gmaps.BitmapDescriptor.bytes(
      bytes.buffer.asUint8List(),
      width: logicalSize,
      height: logicalSize,
    );
  }
}
