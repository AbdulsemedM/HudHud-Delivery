import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart';
import 'package:hudhud_delivery/app/services/google_places_service.dart';
import 'package:hudhud_delivery/app/models/place_result.dart';
import 'package:hudhud_delivery/app/services/city_scope.dart';
import 'package:hudhud_delivery/app/services/custom_location_service.dart';
import 'package:hudhud_delivery/app/services/startup_location_service.dart';
import 'package:hudhud_delivery/app/config/google_maps_api_key_provider.dart';
import 'package:hudhud_delivery/core/l10n/context_l10n.dart';
import 'package:hudhud_delivery/core/widgets/centered_pin_map.dart';
import 'package:hudhud_delivery/core/widgets/location_search_field.dart';
import 'package:hudhud_delivery/core/widgets/out_of_area_sheet.dart';
import 'package:hudhud_delivery/features/growth/data/growth_repository.dart';

/// Picks a delivery address: type to get suggestions, choose one to move the
/// pin there, drag the map to fine-tune, then confirm the pin.
///
/// Returns `{address, latitude, longitude}` to the screen that pushed it.
class MapLocationScreen extends StatefulWidget {
  final String? currentLocation;

  const MapLocationScreen({Key? key, this.currentLocation}) : super(key: key);

  @override
  State<MapLocationScreen> createState() => _MapLocationScreenState();
}

class _MapLocationScreenState extends State<MapLocationScreen> {
  gmaps.GoogleMapController? _mapController;
  final FocusNode _searchFocusNode = FocusNode();

  /// Height kept free above the map for the search field; its suggestion
  /// list floats over the map below that.
  static const double _searchBarHeight = 88;

  /// Device GPS fix only — no hardcoded city default.
  LatLng? _userPosition;
  bool _awaitingFirstLocation = true;
  String? _locationErrorMessage;
  bool _isLoadingCurrentLocation = false;
  bool? _hasGoogleMapsApiKey;

  /// A suggestion the customer chose. Once set, a late GPS fix no longer
  /// pulls the map back to where the phone is.
  LatLng? _pickedPoint;

  /// The place under the pin: a chosen suggestion, a tapped point, or the
  /// map center after a drag. "Use pin" confirms this one.
  PlaceResult? _centerPickPlace;

  /// Where the camera was last sent by code. The idle event that lands there
  /// is ours, not a drag, so it must not replace the chosen suggestion's name
  /// with a reverse-geocoded one.
  ///
  /// This was a bare "skip the next idle" flag, set even when no idle would
  /// follow (no map yet, or a move to where the camera already was). The
  /// customer's first real drag was then the one skipped, and the address
  /// did not change until they tapped the map.
  LatLng? _programmaticTarget;

  /// True from the moment the map starts moving until the place under the
  /// new center is known, so "Use pin" cannot confirm the old address.
  bool _resolvingPin = false;

  /// True while `GET /api/coverage` is in flight, so the confirm button cannot
  /// be tapped twice into two pops of the navigator.
  bool _checkingCoverage = false;

  static gmaps.LatLng _toG(LatLng p) => gmaps.LatLng(p.latitude, p.longitude);

  bool get _hasUserFix => _userPosition != null;

  @override
  void initState() {
    super.initState();
    final cached = StartupLocationService.cached;
    if (cached != null) {
      _userPosition = LatLng(cached.latitude, cached.longitude);
      _awaitingFirstLocation = false;
    }
    _loadMapsAvailability();
    _getCurrentLocation();
  }

  Future<void> _loadMapsAvailability() async {
    final key = await GoogleMapsApiKeyProvider.getKey();
    if (!mounted) return;
    setState(() {
      _hasGoogleMapsApiKey = key.trim().isNotEmpty;
    });
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  /// Moves the camera. A [quiet] move keeps the pin's current label; a loud
  /// one lets the idle event look up the place under the new center.
  void _moveCamera(LatLng target, double zoom,
      {bool quiet = true, bool animate = false}) {
    final controller = _mapController;
    if (controller == null) return; // the map opens on its initial target
    _programmaticTarget = quiet ? target : null;
    final update = gmaps.CameraUpdate.newLatLngZoom(_toG(target), zoom);
    if (animate) {
      controller.animateCamera(update);
    } else {
      controller.moveCamera(update);
    }
  }

  /// Reads GPS. [fromUserButton] recenters even after a suggestion was
  /// chosen, and names the spot; the automatic read on open does neither
  /// once the customer has picked somewhere.
  Future<void> _getCurrentLocation({bool fromUserButton = false}) async {
    final hadStartupFix = _userPosition != null;
    setState(() {
      _isLoadingCurrentLocation = !hadStartupFix || fromUserButton;
      _locationErrorMessage = null;
    });

    try {
      await CustomLocationService.requestLocationPermission();
      if (!mounted) return;

      final LocationData? position =
          await CustomLocationService.getCurrentPosition();
      if (!mounted) return;
      if (position != null) {
        final newPosition = LatLng(position.latitude, position.longitude);
        setState(() {
          _awaitingFirstLocation = false;
          _userPosition = newPosition;
          _locationErrorMessage = null;
          if (fromUserButton) _pickedPoint = null;
        });

        if (fromUserButton) {
          _moveCamera(newPosition, 16.0, animate: true);
          _namePlaceAt(newPosition);
        } else if (_pickedPoint == null) {
          _moveCamera(newPosition, 15.0);
        }
      } else {
        setState(() {
          _awaitingFirstLocation = false;
          _locationErrorMessage =
              'Location unavailable. Enable Location in Settings and allow access for this app, then try again. You can also search for a place above.';
        });
      }
    } catch (e) {
      debugPrint('Error getting current location: $e');
      if (mounted) {
        setState(() {
          _awaitingFirstLocation = false;
          _locationErrorMessage =
              'Could not read your position. Check Location permission in Settings, then try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingCurrentLocation = false;
        });
      }
    }
  }

  /// A suggestion was chosen: put the pin on it and name it, so the customer
  /// sees the address at once and can drag to the exact door.
  void _onSuggestionSelected(PlaceResult place) {
    final point = place.coordinates;
    setState(() {
      _pickedPoint = point;
      _centerPickPlace = place;
      _resolvingPin = false;
    });
    _moveCamera(point, 17.0, animate: true);
  }

  /// Bumped per pin lookup; only the newest reply may name the pin, so a slow
  /// answer for an earlier drag cannot overwrite the latest spot.
  int _lookupSeq = 0;
  bool _lookupInFlight = false;

  /// Names the place at [point] for the pin's label. Null when the lookup
  /// failed or a newer one replaced it.
  Future<PlaceResult?> _namePlaceAt(LatLng point) async {
    final seq = ++_lookupSeq;
    setState(() {
      _resolvingPin = true;
      _lookupInFlight = true;
    });
    PlaceResult? best;
    try {
      best = await GooglePlacesService.placeAtPoint(
        point.latitude,
        point.longitude,
      );
    } catch (_) {
      best = null;
    }
    if (!mounted || seq != _lookupSeq) return null;
    setState(() {
      // Unnamed means unconfirmable: keeping the old place would send its
      // coordinates, not the pin's.
      _centerPickPlace = best;
      _resolvingPin = false;
      _lookupInFlight = false;
    });
    return best;
  }

  void _onCameraMoveStarted() {
    if (!_resolvingPin) setState(() => _resolvingPin = true);
  }

  Future<void> _onMapCenterChanged(gmaps.LatLng g) async {
    final target = _programmaticTarget;
    _programmaticTarget = null;
    final center = LatLng(g.latitude, g.longitude);
    if (target != null &&
        const Distance().as(LengthUnit.Meter, target, center) < 5) {
      // The camera landed where code sent it: keep the chosen place's name.
      if (mounted && !_lookupInFlight) setState(() => _resolvingPin = false);
      return;
    }
    await _namePlaceAt(center);
  }

  Future<void> _onMapTap(gmaps.LatLng g) async {
    _searchFocusNode.unfocus();
    final point = LatLng(g.latitude, g.longitude);
    _moveCamera(point, 16.0, animate: true);
    final best = await _namePlaceAt(point);
    if (!mounted || best == null) return;
    _showPlaceDetails(best);
  }

  void _showPlaceDetails(PlaceResult place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.location_on,
                    color: Colors.red,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.shortAddress,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.displayName,
                        style: textTheme.bodyMedium?.copyWith(
                          fontSize: 14,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Colors.orange),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.orange),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _checkingCoverage
                        ? null
                        : () => _confirmLocation(place, fromSheet: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      context.l10n.selectLocationTitle,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  /// Returns [place] to the caller once the server agrees we deliver there.
  ///
  /// [fromSheet] says the place-details sheet is open and must be closed
  /// first. "Use pin" has no sheet: it used to pop twice anyway, so the first
  /// pop closed this screen with no result (the address never changed) and
  /// the second closed the checkout behind it.
  Future<void> _confirmLocation(PlaceResult place,
      {bool fromSheet = false}) async {
    if (_checkingCoverage) return;

    final lat = place.coordinates.latitude;
    final lng = place.coordinates.longitude;

    // Phase 10: no pins outside the selected city when the rule is enforced.
    // This is instant and costs no request, but it only knows geometry.
    if (!CityScope.allowsPin(lat, lng)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.p10CityNotServed)),
      );
      return;
    }

    // Then the authority. A city counts as open only when its market is
    // active AND priced, and the device has no idea about pricing zones - so
    // the check above cannot answer this, and with enforcement off (the
    // default) it answers nothing at all. Without this the customer walked
    // the whole order and met the refusal at checkout.
    setState(() => _checkingCoverage = true);
    final coverage = await GrowthRepository.create().coverageAt(
      lat: lat,
      lng: lng,
    );
    if (!mounted) return;
    setState(() => _checkingCoverage = false);

    // A null answer means "could not find out", never "not served": see
    // GrowthRepository.coverageAt. Carrying on is correct - the quote still
    // refuses if it comes to that, and a blinking network must not cost an
    // order.
    if (coverage != null && !coverage.served) {
      await OutOfAreaSheet.show(context, coverage);
      return;
    }

    if (!mounted) return;
    if (fromSheet) Navigator.pop(context);
    Navigator.pop(context, {
      'address': place.shortAddress,
      'latitude': lat,
      'longitude': lng,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(context.l10n.selectLocationTitle),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isLoadingCurrentLocation)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.my_location),
              onPressed: () => _getCurrentLocation(fromUserButton: true),
              tooltip: 'Refresh current location',
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            top: _searchBarHeight,
            child: _buildMapBody(colorScheme),
          ),
          // Last, so its suggestion list floats over the map.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: colorScheme.surface,
              padding: const EdgeInsets.all(16),
              child: LocationSearchField(
                key: const ValueKey('map_location_search'),
                focusNode: _searchFocusNode,
                hintText: 'Search for places...',
                onLocationSelected: _onSuggestionSelected,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapBody(ColorScheme colorScheme) {
    if (_hasGoogleMapsApiKey == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hasGoogleMapsApiKey == false) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Google Maps is not configured on iOS yet. Add a Google Maps API key in iOS settings to use map selection.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.75)),
          ),
        ),
      );
    }

    if (_awaitingFirstLocation && _pickedPoint == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Getting your location…',
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.85)),
              ),
            ],
          ),
        ),
      );
    }

    // Opens on the chosen suggestion, else the phone's position — never a
    // hardcoded city.
    final target = _pickedPoint ?? _userPosition;
    if (target == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.location_off_outlined,
                size: 48,
                color: colorScheme.onSurface.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 16),
              Text(
                _locationErrorMessage ??
                    'Turn on Location and allow access to show where you are on the map.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.85)),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _getCurrentLocation(fromUserButton: true),
                icon: const Icon(Icons.refresh),
                label: Text(context.l10n.actionTryAgain),
              ),
            ],
          ),
        ),
      );
    }

    final place = _centerPickPlace;
    final canConfirm = place != null && !_resolvingPin && !_checkingCoverage;

    // No key that changes with state: a rebuilt map reopens on its initial
    // target. It was keyed on the search-result count, so every search
    // snapped the map back to the phone's GPS.
    return Stack(
      fit: StackFit.expand,
      children: [
        CenteredPinMap(
          initialCameraPosition: gmaps.CameraPosition(
            target: _toG(target),
            zoom: _pickedPoint != null ? 17.0 : 15.0,
          ),
          myLocationEnabled: _hasUserFix,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          idleDebounce: const Duration(milliseconds: 400),
          onCameraMoveStarted: _onCameraMoveStarted,
          onCenterLatLngChanged: _onMapCenterChanged,
          onMapCreated: (controller) => _mapController = controller,
          onTap: _onMapTap,
        ),
        if (place != null || _resolvingPin)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              color: colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  children: [
                    Icon(Icons.location_on, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _resolvingPin
                          ? const LinearProgressIndicator(minHeight: 2)
                          : Text(
                              place!.shortAddress,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('map_location_use_pin'),
                      onPressed:
                          canConfirm ? () => _confirmLocation(place) : null,
                      child: _checkingCoverage
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(context.l10n.usePin),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
