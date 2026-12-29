import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:latlong2/latlong.dart';

/// Sri Lanka's middle, where a map starts when a place has no point yet.
const sriLanka = LatLng(7.87, 80.70);

LatLng latLng(GeoPoint point) => LatLng(point.lat, point.lon);

GeoPoint geoPoint(LatLng point) => (lat: point.latitude, lon: point.longitude);

/// Switches map tiles off below it. Tests use it so nothing is fetched over
/// the network.
class NoMapTiles extends InheritedWidget {
  const NoMapTiles({required super.child, super.key});

  static bool _isAbove(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NoMapTiles>() != null;

  @override
  bool updateShouldNotify(NoMapTiles oldWidget) => false;
}

/// OpenStreetMap's standard tiles. Its tile policy asks for an identifying
/// user agent and visible attribution, see [OsmAttribution].
class OsmTileLayer extends StatelessWidget {
  const OsmTileLayer({super.key});

  @override
  Widget build(BuildContext context) {
    if (NoMapTiles._isAbove(context)) {
      return const SizedBox.shrink();
    }
    final tiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'app.lankaradar',
    );
    // There is only a light map; at night it is turned dark.
    return Theme.of(context).brightness == Brightness.dark
        ? darkModeTilesContainerBuilder(context, tiles)
        : tiles;
  }
}

/// The OpenStreetMap credit its license requires, linking to the license.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(8);
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
          borderRadius: shape,
          child: InkWell(
            borderRadius: shape,
            onTap: () => openExternally(
              Uri.parse('https://www.openstreetmap.org/copyright'),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              child: Text(
                '\u00a9 OpenStreetMap contributors',
                style: AppText.detail(context).copyWith(fontSize: 11),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
