import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/links.dart';

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'com.team.elderwatch.elder_watch';

/// Interactive in-app map (OpenStreetMap tiles: free, no API key). Docs: D25, D26.
/// Inline card: pinch to zoom, two fingers to move, +/- buttons, fullscreen button.
/// Fullscreen page: one-finger drag, pinch, double-tap, recenter, open in Google Maps.
class LocationMap extends StatefulWidget {
  const LocationMap({super.key, required this.lat, required this.lon});
  final double lat, lon;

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

  void _openFullscreen() {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => FullscreenMapPage(lat: widget.lat, lon: widget.lon),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final point = LatLng(widget.lat, widget.lon);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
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
                      icon: Icons.fullscreen,
                      tooltip: 'Full screen',
                      onTap: _openFullscreen),
                  const SizedBox(height: 6),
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
      ),
    );
  }
}

class FullscreenMapPage extends StatefulWidget {
  const FullscreenMapPage({super.key, required this.lat, required this.lon});
  final double lat, lon;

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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location'),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            tooltip: 'Open in Google Maps',
            onPressed: () => openInMaps(widget.lat, widget.lon),
          ),
        ],
      ),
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
          Positioned(
            right: 12,
            bottom: 36,
            child: Column(
              children: [
                _MapButton(
                    icon: Icons.my_location,
                    tooltip: 'Recenter',
                    onTap: _recenter),
                const SizedBox(height: 8),
                _MapButton(
                    icon: Icons.add, tooltip: 'Zoom in', onTap: () => _zoomBy(1)),
                const SizedBox(height: 8),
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
