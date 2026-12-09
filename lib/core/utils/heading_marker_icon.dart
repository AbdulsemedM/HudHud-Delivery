import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

/// The courier's map marker: a delivery rider on a motorbike, seen from
/// above, with the delivery box on the back and the front wheel pointing
/// north.
///
/// Why drawn here and not an image: a marker that has to face the way it is
/// moving must be drawn from ABOVE, pointing north at rotation 0, so that
/// `Marker.rotation = bearing` turns it onto its line of travel. Every
/// vehicle picture in these apps is a side view - rotated, a side-view rider
/// heading north points east, and heading west rides upside down.
///
/// Use it with `flat: true` (rotation is then relative to the map, so the
/// rider stays on the road when the map is rotated) and
/// `anchor: Offset(0.5, 0.5)` (it turns about its centre, which is the
/// vehicle's position).
///
/// DELIBERATELY IDENTICAL to the copy in the driver app. Change both, or
/// neither.
class HeadingMarkerIcon {
  HeadingMarkerIcon._();

  /// Brand orange, the colour of every primary action in both apps.
  static const Color defaultColor = Color(0xFFF55905);

  /// On-map length of the motorbike, nose to tail, in logical pixels.
  static const double defaultSize = 46;

  static final Map<String, Future<gmaps.BitmapDescriptor>> _cache = {};

  /// The marker in [color], [size] dp long. Cached: drawing it is a few
  /// milliseconds, but a map rebuilds every frame while the courier moves.
  static Future<gmaps.BitmapDescriptor> load({
    Color color = defaultColor,
    double size = defaultSize,
  }) {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final dpr =
        (views.isEmpty ? 2.0 : views.first.devicePixelRatio).clamp(1.0, 4.0);
    final key = '${color.toARGB32()}@$size@$dpr';
    return _cache[key] ??=
        _render(color, size, dpr).then<gmaps.BitmapDescriptor>((png) {
      final logical = png.$2 / dpr;
      return gmaps.BitmapDescriptor.bytes(
        png.$1,
        width: logical,
        height: logical,
      );
    }).catchError((Object _) {
      _cache.remove(key);
      return gmaps.BitmapDescriptor.defaultMarkerWithHue(
        gmaps.BitmapDescriptor.hueOrange,
      );
    });
  }

  /// The marker as PNG bytes and its pixel width (it is square). For tests,
  /// which have no map to hand a BitmapDescriptor to.
  @visibleForTesting
  static Future<(Uint8List, int)> renderPng({
    Color color = defaultColor,
    double size = defaultSize,
    double dpr = 2,
  }) =>
      _render(color, size, dpr);

  static Future<(Uint8List, int)> _render(
    Color color,
    double size,
    double dpr,
  ) async {
    // Square, so it turns about its centre without clipping, with room for
    // the shadow. The shadow is centred, not offset: the whole bitmap
    // rotates with the heading, and an offset shadow would swing round the
    // rider as they turn.
    final u = size * dpr; // one unit = the bike's length, in pixels
    final px = (u * 1.2).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(px / 2, px / 2)
      ..scale(u);

    // Shadow, then a white halo so the rider reads on any map tile, then
    // the rider.
    _paintRider(
      canvas,
      color,
      flat: const Color(0x59000000),
      blur: 0.03,
      grow: 0.035,
    );
    _paintRider(canvas, color, flat: const Color(0xFFFFFFFF), grow: 0.026);
    _paintRider(canvas, color);

    final picture = recorder.endRecording();
    final image = await picture.toImage(px, px);
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw StateError('Courier marker failed to encode');
    }
    return (bytes.buffer.asUint8List(), px);
  }

  // The rider's colours, apart from the brand colour.
  static const _tyre = Color(0xFF1F2328);
  static const _frame = Color(0xFF3A4048);
  static const _jacket = Color(0xFF2B3A4A);
  static const _glove = Color(0xFF1F2328);
  static const _visor = Color(0xFF1F2328);
  static const _light = Color(0xFFFFF4C2);
  static const _white = Color(0xFFFFFFFF);

  /// Draws the rider in unit space: the bike is 1 long, centred on the
  /// origin, front wheel at y = -0.5 (north).
  ///
  /// With [flat], every part is filled with that one colour and grown by
  /// [grow] on all sides, and the details are skipped: that is how the
  /// shadow and the white halo get the rider's exact outline.
  static void _paintRider(
    Canvas canvas,
    Color brand, {
    Color? flat,
    double blur = 0,
    double grow = 0,
  }) {
    final brandDark = Color.lerp(brand, const Color(0xFF000000), 0.25)!;
    final brandLight = Color.lerp(brand, _white, 0.22)!;
    final detail = flat == null;

    Paint paint(Color c) {
      final p = Paint()..color = flat ?? c;
      if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return p;
    }

    void rrect(Rect r, double radius, Color c) => canvas.drawRRect(
          RRect.fromRectAndRadius(
            r.inflate(grow),
            Radius.circular(radius + grow),
          ),
          paint(c),
        );

    void circle(Offset centre, double radius, Color c) =>
        canvas.drawCircle(centre, radius + grow, paint(c));

    void bar(Offset a, Offset b, double width, Color c) => canvas.drawLine(
          a,
          b,
          paint(c)
            ..strokeWidth = width + grow * 2
            ..strokeCap = StrokeCap.round,
        );

    // Wheels, front and back, peeking out past the body.
    rrect(const Rect.fromLTRB(-0.045, -0.5, 0.045, -0.3), 0.045, _tyre);
    rrect(const Rect.fromLTRB(-0.05, 0.32, 0.05, 0.5), 0.05, _tyre);

    // The bike: a narrow body from the fairing to under the box.
    rrect(const Rect.fromLTRB(-0.075, -0.4, 0.075, 0.34), 0.07, _frame);
    // Fairing, headlight at the nose.
    rrect(const Rect.fromLTRB(-0.085, -0.43, 0.085, -0.27), 0.08, _frame);
    if (detail) {
      canvas.drawOval(
        const Rect.fromLTRB(-0.045, -0.425, 0.045, -0.38),
        Paint()..color = _light,
      );
    }

    // Handlebars, with mirrors at the ends.
    bar(const Offset(-0.2, -0.27), const Offset(0.2, -0.27), 0.035, _frame);
    circle(const Offset(-0.22, -0.3), 0.032, _frame);
    circle(const Offset(0.22, -0.3), 0.032, _frame);

    // The delivery box on the back: the thing that says "courier".
    rrect(const Rect.fromLTRB(-0.21, 0.06, 0.21, 0.44), 0.05, brand);
    if (detail) {
      // The lid, a shade lighter, with a white band across it.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-0.17, 0.1, 0.17, 0.4),
          const Radius.circular(0.035),
        ),
        Paint()..color = brandLight,
      );
      canvas.drawRect(
        const Rect.fromLTRB(-0.21, 0.225, 0.21, 0.275),
        Paint()..color = _white,
      );
    }

    // Arms reaching forward from the shoulders to the grips.
    bar(const Offset(-0.16, -0.05), const Offset(-0.17, -0.25), 0.07, _jacket);
    bar(const Offset(0.16, -0.05), const Offset(0.17, -0.25), 0.07, _jacket);
    circle(const Offset(-0.17, -0.265), 0.037, _glove);
    circle(const Offset(0.17, -0.265), 0.037, _glove);

    // Shoulders and back.
    canvas.drawOval(
      const Rect.fromLTRB(-0.21, -0.11, 0.21, 0.08).inflate(grow),
      paint(_jacket),
    );

    // Helmet in the brand colour: visor at the front, a white stripe over
    // the top, a darker rim so it stands off the shoulders.
    const helmetCentre = Offset(0, -0.065);
    const helmetRadius = 0.105;
    circle(helmetCentre, helmetRadius, brand);
    if (detail) {
      // The visor: the front of the helmet, tinted, with a glint.
      canvas.save();
      canvas.clipPath(
        Path()
          ..addOval(
            Rect.fromCircle(center: helmetCentre, radius: helmetRadius),
          ),
      );
      canvas.drawRect(
        Rect.fromLTRB(
          -helmetRadius,
          helmetCentre.dy - helmetRadius,
          helmetRadius,
          helmetCentre.dy - helmetRadius * 0.35,
        ),
        Paint()..color = _visor,
      );
      canvas.restore();
      canvas.drawArc(
        Rect.fromCircle(center: helmetCentre, radius: helmetRadius * 0.72),
        math.pi * 1.28,
        math.pi * 0.22,
        false,
        Paint()
          ..color = const Color(0x99FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.018
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(0, helmetCentre.dy - helmetRadius * 0.2),
        Offset(0, helmetCentre.dy + helmetRadius * 0.85),
        Paint()
          ..color = _white
          ..strokeWidth = 0.026
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        helmetCentre,
        helmetRadius,
        Paint()
          ..color = brandDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.012,
      );
    }
  }
}
