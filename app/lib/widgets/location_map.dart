import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/links.dart';

/// Small in-app map (OpenStreetMap tiles: free, no API key). Docs: D25.
/// Tap it to open the full location in Google Maps.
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
        _controller.move(LatLng(widget.lat, widget.lon), 16);
      } catch (_) {
        // Map not ready yet; it starts at the right place anyway.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = LatLng(widget.lat, widget.lon);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 200,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: point,
                initialZoom: 16,
                interactionOptions:
                    const InteractionOptions(flags: InteractiveFlag.none),
                onTap: (_, __) => openInMaps(widget.lat, widget.lon),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.team.elderwatch.elder_watch',
                ),
                MarkerLayer(markers: [
                  Marker(
                    point: point,
                    width: 40,
                    height: 40,
                    child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                  ),
                ]),
              ],
            ),
            Positioned(
              right: 4,
              bottom: 2,
              child: Container(
                color: Colors.white70,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: const Text('© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: Colors.black87)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
