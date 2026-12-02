import 'package:flutter_map/flutter_map.dart';
import '../widgets/jomla_toast.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';

class PickedMapLocation {
  final double latitude;
  final double longitude;

  const PickedMapLocation({
    required this.latitude,
    required this.longitude,
  });

  String get googleMapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';

  String get coordsLabel =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

/// Interactive cross-platform map picker with Google Maps link parsing & launch.
class MapLocationPickerDialog extends StatefulWidget {
  final String governorate;
  final PickedMapLocation? initialLocation;

  const MapLocationPickerDialog({
    super.key,
    required this.governorate,
    this.initialLocation,
  });

  static LatLng centerForGovernorate(String city) {
    switch (city) {
      case 'إربد':
        return const LatLng(32.5568, 35.8469);
      case 'الزرقاء':
        return const LatLng(32.0728, 36.0880);
      case 'العقبة':
        return const LatLng(29.5321, 35.0063);
      case 'السلط':
        return const LatLng(32.0392, 35.7272);
      case 'المفرق':
        return const LatLng(32.3429, 36.2080);
      case 'الكرك':
        return const LatLng(31.1853, 35.7048);
      case 'معان':
        return const LatLng(30.1927, 35.7249);
      case 'الطفيلة':
        return const LatLng(30.8337, 35.6122);
      case 'مادبا':
        return const LatLng(31.7160, 35.7939);
      case 'جرش':
        return const LatLng(32.2747, 35.8961);
      case 'عجلون':
        return const LatLng(32.3326, 35.7517);
      default: // عمّان
        return const LatLng(31.9539, 35.9106);
    }
  }

  /// Extracts (lat, lng) from any pasted Google Maps URL or raw "lat,lng" string.
  static PickedMapLocation? parseGoogleMapsInput(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;

    final patterns = [
      // @31.9539,35.9106
      RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)'),
      // q=31.9539,35.9106 or query=31.9539,35.9106
      RegExp(r'(?:q|query|ll)=(-?\d+\.\d+),(-?\d+\.\d+)'),
      // !3d31.9539!4d35.9106
      RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)'),
      // Raw coordinates: 31.9539, 35.9106
      RegExp(r'^(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)$'),
    ];

    for (final reg in patterns) {
      final match = reg.firstMatch(text);
      if (match != null) {
        final lat = double.tryParse(match.group(1)!);
        final lng = double.tryParse(match.group(2)!);
        if (lat != null &&
            lng != null &&
            lat >= -90 &&
            lat <= 90 &&
            lng >= -180 &&
            lng <= 180) {
          return PickedMapLocation(latitude: lat, longitude: lng);
        }
      }
    }
    return null;
  }

  @override
  State<MapLocationPickerDialog> createState() =>
      _MapLocationPickerDialogState();
}

class _MapLocationPickerDialogState extends State<MapLocationPickerDialog> {
  final MapController _mapController = MapController();
  final TextEditingController _pasteCtrl = TextEditingController();
  late LatLng _selected;
  double _zoom = 15.0;
  bool _isSatellite = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLocation != null) {
      _selected = LatLng(
        widget.initialLocation!.latitude,
        widget.initialLocation!.longitude,
      );
    } else {
      _selected = MapLocationPickerDialog.centerForGovernorate(
        widget.governorate,
      );
    }
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  void _applyPastedLink() {
    final parsed = MapLocationPickerDialog.parseGoogleMapsInput(_pasteCtrl.text);
    if (parsed == null) {
      JomlaToast.show(context, 'لم يتم العثور على إحداثيات في الرابط. انسخ رابطاً يحتوي على الإحداثيات أو اضغط على الخريطة مباشرة.', type: JomlaToastType.warning);
      return;
    }
    final pt = LatLng(parsed.latitude, parsed.longitude);
    setState(() => _selected = pt);
    _mapController.move(pt, 16.0);
  }

  @override
  Widget build(BuildContext context) {
    final pickedObj = PickedMapLocation(
      latitude: _selected.latitude,
      longitude: _selected.longitude,
    );

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: JomlaColors.oceanBlue),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'تحديد موقع المحل على الخريطة (Google Maps)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Text(
                'اضغط على موقع محلك بدقة على الخريطة، أو الصق رابط موقعك من خرائط Google.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: JomlaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),

              // Paste Google Maps URL row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pasteCtrl,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'الصق رابط Google Maps أو إحداثيات (31.95, 35.91)',
                        prefixIcon: Icon(Icons.link_rounded, size: 19),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _applyPastedLink,
                    child: const Text('تطبيق'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Interactive Map
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _selected,
                          initialZoom: _zoom,
                          maxZoom: 20.0,
                          minZoom: 6.0,
                          onTap: (_, latLng) {
                            setState(() => _selected = latLng);
                          },
                        ),
                        children: [
                          // Google Maps Arabic Tiles (shows Jordanian shops, malls, streets & landmarks)
                          TileLayer(
                            urlTemplate: _isSatellite
                                ? 'https://mt{s}.google.com/vt/lyrs=y&hl=ar&gl=JO&x={x}&y={y}&z={z}'
                                : 'https://mt{s}.google.com/vt/lyrs=m&hl=ar&gl=JO&x={x}&y={y}&z={z}',
                            subdomains: const ['0', '1', '2', '3'],
                            maxZoom: 20,
                            userAgentPackageName: 'jo.jomla.jomla_jo',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _selected,
                                width: 46,
                                height: 46,
                                alignment: Alignment.topCenter,
                                child: const Icon(
                                  Icons.location_pin,
                                  size: 46,
                                  color: JomlaColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      // Satellite / Standard Google Maps Layer Toggle
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Material(
                          color: Colors.white,
                          elevation: 3,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                setState(() => _isSatellite = !_isSatellite),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isSatellite
                                        ? Icons.map_rounded
                                        : Icons.satellite_alt_rounded,
                                    size: 18,
                                    color: JomlaColors.oceanBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isSatellite
                                        ? 'خريطة الشوارع'
                                        : 'قمر صناعي + المحلات',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: JomlaColors.navyDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Column(
                          children: [
                            FloatingActionButton.small(
                              heroTag: 'zoom-in',
                              backgroundColor: Colors.white,
                              foregroundColor: JomlaColors.navyDark,
                              onPressed: () {
                                _zoom = (_zoom + 1).clamp(6.0, 20.0);
                                _mapController.move(_selected, _zoom);
                              },
                              child: const Icon(Icons.add),
                            ),
                            const SizedBox(height: 6),
                            FloatingActionButton.small(
                              heroTag: 'zoom-out',
                              backgroundColor: Colors.white,
                              foregroundColor: JomlaColors.navyDark,
                              onPressed: () {
                                _zoom = (_zoom - 1).clamp(6.0, 20.0);
                                _mapController.move(_selected, _zoom);
                              },
                              child: const Icon(Icons.remove),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الإحداثيات المختارة: ${pickedObj.coordsLabel}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        InkWell(
                          onTap: () => launchUrl(
                            Uri.parse(pickedObj.googleMapsUrl),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: const Text(
                            'معاينة الدبوس في خرائط Google ↗',
                            style: TextStyle(
                              color: JomlaColors.oceanBlue,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context, pickedObj),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('اعتماد الموقع'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
