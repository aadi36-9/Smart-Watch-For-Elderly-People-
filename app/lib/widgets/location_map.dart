import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/links.dart';
import '../theme/carewatch_theme.dart';
import 'alert_tile.dart';
import 'theme_picker.dart';

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'com.team.elderwatch.elder_watch';

/// Interactive in-app map (OpenStreetMap tiles: free, no API key). Docs: D25, D26.
/// Inline card: pinch to zoom, two fingers to move, +/- buttons, fullscreen button.
/// Fullscreen page: one-finger drag, pinch, double-tap, recenter, open in Google Maps.
class LocationMap extends StatefulWidget {
  const LocationMap({super.key, required this.lat, required this.lon, this.framed = true});
  final double lat, lon;

  /// false when already inside a card.
  final bool framed;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  final _controller = MapController();

  @override
  void didUpdateWidget(LocationMap old) {
    super.didUpdateWidget(old);
    if (old.lat != widget.lat || old.lon != widget.lon) {
      try {
        _controller.move(LatLng(widget.lat, widget.lon), _controller.camera.zoom);
      } catch (_) {
        // Map not ready yet; it starts at the right place anyway.
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoomBy(double d) {
    try {
      final cam = _controller.camera;
      _controller.move(cam.center, (cam.zoom + d).clamp(3.0, 19.0));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final point = LatLng(widget.lat, widget.lon);
    final map = SizedBox(
        height: 220,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: point,
                initialZoom: 16,
                minZoom: 3,
                maxZoom: 19,
                // One-finger drag is left out on purpose: it would fight with
                // the page scroll. Fullscreen has full gestures.
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.pinchZoom |
                      InteractiveFlag.pinchMove |
                      InteractiveFlag.doubleTapZoom,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: _tileUrl,
                  userAgentPackageName: _userAgent,
                ),
                MarkerLayer(markers: [_pin(point)]),
              ],
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Column(
                children: [
                  _MapButton(
                      icon: Icons.add, tooltip: 'Zoom in', onTap: () => _zoomBy(1)),
                  const SizedBox(height: 6),
                  _MapButton(
                      icon: Icons.remove,
                      tooltip: 'Zoom out',
                      onTap: () => _zoomBy(-1)),
                ],
              ),
            ),
            const _Attribution(),
          ],
        ),
      );
    return widget.framed
        ? Card(clipBehavior: Clip.antiAlias, child: map)
        : map;
  }
}

class FullscreenMapPage extends StatefulWidget {
  const FullscreenMapPage({
    super.key,
    required this.lat,
    required this.lon,
    this.updatedAt,
    this.onEmergency,
  });
  final double lat, lon;
  final DateTime? updatedAt;

  /// Elder side: opens the emergency info. Null on the family side.
  final VoidCallback? onEmergency;

  @override
  State<FullscreenMapPage> createState() => _FullscreenMapPageState();
}

class _FullscreenMapPageState extends State<FullscreenMapPage> {
  final _controller = MapController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoomBy(double d) {
    try {
      final cam = _controller.camera;
      _controller.move(cam.center, (cam.zoom + d).clamp(3.0, 19.0));
    } catch (_) {}
  }

  void _recenter() {
    try {
      _controller.move(LatLng(widget.lat, widget.lon), 16);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final point = LatLng(widget.lat, widget.lon);
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final updated = widget.updatedAt == null
        ? 'Live'
        : 'Updated ${timeAgo(widget.updatedAt!)}';
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: point,
              initialZoom: 16,
              minZoom: 3,
              maxZoom: 19,
            ),
            children: [
              TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
              MarkerLayer(markers: [_pin(point)]),
            ],
          ),
          // Floating top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Material(
                    color: s.surfaceContainerLowest,
                    elevation: 3,
                    shape: StadiumBorder(side: BorderSide(color: s.outlineVariant)),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SizedBox(
                          height: 48,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.arrow_back, color: s.onSurface),
                            const SizedBox(width: 4),
                            Text('Back', style: t.labelLarge?.copyWith(color: s.onSurface)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  Material(
                    color: s.surfaceContainerLowest,
                    elevation: 3,
                    shape: CircleBorder(side: BorderSide(color: s.outlineVariant)),
                    child: const ThemeButton(),
                  ),
                ],
              ),
            ),
          ),
          // Zoom and recenter
          Positioned(
            right: CareWatchTokens.spaceLg,
            top: MediaQuery.of(context).size.height * 0.35,
            child: Column(
              children: [
                _MapButton(icon: Icons.add, tooltip: 'Zoom in', onTap: () => _zoomBy(1)),
                const SizedBox(height: 8),
                _MapButton(icon: Icons.remove, tooltip: 'Zoom out', onTap: () => _zoomBy(-1)),
                const SizedBox(height: 8),
                _MapButton(icon: Icons.my_location, tooltip: 'Recenter', onTap: _recenter),
              ],
            ),
          ),
          // Bottom location card
          Positioned(
            left: CareWatchTokens.spaceLg,
            right: CareWatchTokens.spaceLg,
            bottom: CareWatchTokens.spaceLg,
            child: SafeArea(
              child: Card(
                margin: EdgeInsets.zero,
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Current location', style: t.titleLarge),
                            Text(
                                '${widget.lat.toStringAsFixed(4)}, ${widget.lon.toStringAsFixed(4)}',
                                style: careWatchMono(t.bodyMedium)),
                            const SizedBox(height: 4),
                            Text('$updated · © OpenStreetMap contributors',
                                style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                          ]),
                        ),
                        Icon(Icons.location_on, color: s.error, size: 28),
                      ]),
                      const SizedBox(height: CareWatchTokens.spaceMd),
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => openInMaps(widget.lat, widget.lon),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Google Maps'),
                          ),
                        ),
                        if (widget.onEmergency != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: widget.onEmergency,
                              icon: const Icon(Icons.medical_services),
                              label: const Text('Emergency'),
                            ),
                          ),
                        ],
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stitch location card: place header, small map with zoom, full-screen button.
class LocationCard extends StatelessWidget {
  const LocationCard({
    super.key,
    required this.lat,
    required this.lon,
    this.updatedAt,
    this.onEmergency,
  });
  final double lat, lon;
  final DateTime? updatedAt;
  final VoidCallback? onEmergency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Current location', style: t.titleMedium),
                  Text('${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}',
                      style: careWatchMono(t.bodyMedium?.copyWith(color: s.onSurfaceVariant))),
                ]),
              ),
              Icon(Icons.location_on, color: s.error, size: 28),
            ]),
          ),
          LocationMap(lat: lat, lon: lon, framed: false),
          Padding(
            padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => FullscreenMapPage(
                    lat: lat, lon: lon, updatedAt: updatedAt, onEmergency: onEmergency),
              )),
              icon: const Icon(Icons.fullscreen),
              label: const Text('Open full-screen map'),
            ),
          ),
        ],
      ),
    );
  }
}

Marker _pin(LatLng p) => Marker(
      point: p,
      width: 40,
      height: 40,
      alignment: Alignment.topCenter,
      child: const Icon(Icons.location_on, color: Colors.red, size: 40),
    );

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: Colors.black87),
          ),
        ),
      ),
    );
  }
}

/// Licence requirement: must stay visible.
class _Attribution extends StatelessWidget {
  const _Attribution();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 4,
      bottom: 2,
      child: Container(
        color: Colors.white70,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: const Text('© OpenStreetMap contributors',
            style: TextStyle(fontSize: 10, color: Colors.black87)),
      ),
    );
  }
}
