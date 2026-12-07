import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/location_service.dart';
import '../services/offline_map_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Offline mapa sa najbližom bolnicom, policijom i apotekom.
/// Mapa zauzima cijeli ekran, a lista je u donjem listu koji se može povući.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _mapController = MapController();
  final _tileProvider = NetworkTileProvider(silenceExceptions: true);
  final _sheet = DraggableScrollableController();
  GeoPoint? _me;
  HelpCategory? _filter;
  HelpPlace? _selected;
  CachedRoute? _route;
  bool _loadingRoute = false;
  bool _downloading = false;
  String _stage = '';
  double _progress = 0;
  bool _mapReady = false;

  static const _fallbackCenter = LatLng(43.8563, 18.4131); // Sarajevo
  static const _sheetMin = 0.2;
  static const _sheetInitial = 0.42;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final p = await LocationService.getPosition(timeout: const Duration(seconds: 10), requestPermission: true);
    if (!mounted) return;
    setState(() => _me = p);
    if (p != null && _mapReady) {
      _mapController.move(LatLng(p.lat, p.lng), 14);
    }
  }

  Future<void> _download() async {
    final me = _me ?? await LocationService.getPosition(requestPermission: true);
    if (me == null) {
      if (mounted) showFeedback(context, 'Lokacija nije dostupna. Uključite GPS.', isError: true);
      return;
    }
    setState(() {
      _downloading = true;
      _progress = 0;
      _stage = 'Pripremam...';
    });
    try {
      final info = await OfflineMapService.downloadPack(me.lat, me.lng, onProgress: (stage, p) {
        if (mounted) {
          setState(() {
            _stage = stage;
            _progress = p;
          });
        }
      });
      if (mounted) {
        showFeedback(context,
            'Offline paket je spreman: ${info.places} mjesta i ${info.tiles} dijelova mape u krugu od 15 km.');
      }
    } catch (e) {
      debugPrint('Preuzimanje offline paketa nije uspjelo: $e');
      if (mounted) {
        showFeedback(context, 'Preuzimanje nije uspjelo. Provjerite internet vezu i pokušajte ponovo.',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _select(HelpPlace place) async {
    setState(() {
      _selected = place;
      _route = null;
      _loadingRoute = true;
    });
    if (_sheet.isAttached && _sheet.size < _sheetInitial) {
      _sheet.animateTo(_sheetInitial, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    final me = _me;
    if (me != null) {
      var route = OfflineMapService.cachedRouteFor(place.id, me.lat, me.lng);
      route ??= await OfflineMapService.fetchRoute(me.lat, me.lng, place);
      if (!mounted) return;
      setState(() => _route = route);
      final pts = <LatLng>[LatLng(me.lat, me.lng), place.point, ...?route?.points];
      final bottom = MediaQuery.sizeOf(context).height * _sheetInitial;
      _mapController.fitCamera(CameraFit.coordinates(
          coordinates: pts, padding: EdgeInsets.fromLTRB(50, 50, 50, bottom + 20), maxZoom: 17));
    } else {
      _mapController.move(place.point, 16);
    }
    if (mounted) setState(() => _loadingRoute = false);
  }

  /// Pješačka navigacija u sistemskoj aplikaciji za mape
  /// (Apple Mape na iOS-u, Google Mape na Androidu).
  Future<void> _navigate(HelpPlace place) async {
    final uri = context.isCupertino
        ? Uri.parse('https://maps.apple.com/?daddr=${place.lat},${place.lng}&dirflg=w')
        : Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=${place.lat},${place.lng}&travelmode=walking');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  IconData _icon(HelpCategory c) => switch (c) {
        HelpCategory.hospital => Icons.local_hospital,
        HelpCategory.police => Icons.local_police,
        HelpCategory.pharmacy => Icons.local_pharmacy,
      };

  // Boje kategorija na mapi (uobičajene konvencije: bolnica crvena, policija plava, apoteka zelena).
  Color _color(HelpCategory c) => switch (c) {
        HelpCategory.hospital => const Color(0xFFC62828),
        HelpCategory.police => const Color(0xFF1565C0),
        HelpCategory.pharmacy => const Color(0xFF2E7D32),
      };

  List<(HelpPlace, double)> _nearestList() {
    final me = _me;
    if (me == null) return [];
    if (_filter != null) {
      return OfflineMapService.nearest(me.lat, me.lng, category: _filter, limit: 8);
    }
    return [
      for (final c in HelpCategory.values) ...OfflineMapService.nearest(me.lat, me.lng, category: c, limit: 2)
    ];
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final visible = OfflineMapService.places.where((p) => _filter == null || p.category == _filter).toList();

    final lines = <Polyline>[];
    final routeColor = context.colors.primary;
    if (_selected != null && me != null) {
      if (_route != null) {
        lines.add(Polyline(points: _route!.points, color: routeColor, strokeWidth: 5));
        lines.add(Polyline(
          points: [LatLng(me.lat, me.lng), _route!.points.first],
          color: routeColor.withValues(alpha: 0.6),
          strokeWidth: 3,
          pattern: const StrokePattern.dotted(),
        ));
      } else {
        lines.add(Polyline(
          points: [LatLng(me.lat, me.lng), _selected!.point],
          color: routeColor,
          strokeWidth: 4,
          pattern: StrokePattern.dashed(segments: const [12, 8]),
        ));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Najbliža pomoć'),
        actions: [
          IconButton(tooltip: 'Moja lokacija', icon: const Icon(Icons.my_location), onPressed: _locate),
          IconButton(
            tooltip: 'Preuzmi mapu za offline',
            icon: const Icon(Icons.download_for_offline_outlined),
            onPressed: _downloading ? null : _download,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: me != null ? LatLng(me.lat, me.lng) : _fallbackCenter,
                initialZoom: me != null ? 14 : 12,
                minZoom: 3,
                maxZoom: 18,
                onMapReady: () {
                  _mapReady = true;
                  final m = _me;
                  if (m != null) _mapController.move(LatLng(m.lat, m.lng), 14);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: OfflineMapService.tileUrl,
                  userAgentPackageName: OfflineMapService.userAgentPackage,
                  maxNativeZoom: 19,
                  tileProvider: _tileProvider,
                ),
                if (lines.isNotEmpty) PolylineLayer(polylines: lines),
                MarkerLayer(
                  markers: [
                    for (final p in visible)
                      Marker(
                        point: p.point,
                        width: 48,
                        height: 48,
                        child: Semantics(
                          button: true,
                          label: '${p.category.singular}: ${p.name}',
                          child: GestureDetector(
                            onTap: () => _select(p),
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: _color(p.category), width: _selected?.id == p.id ? 4 : 2),
                                ),
                                child: Icon(_icon(p.category), color: _color(p.category), size: 22),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (me != null)
                      Marker(
                        point: LatLng(me.lat, me.lng),
                        width: 26,
                        height: 26,
                        child: Semantics(
                          label: 'Vaša lokacija',
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E88E5),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SimpleAttributionWidget(source: Text('OpenStreetMap')),
              ],
            ),
          ),
          DraggableScrollableSheet(
            controller: _sheet,
            initialChildSize: _sheetInitial,
            minChildSize: _sheetMin,
            maxChildSize: 0.88,
            snap: true,
            snapSizes: const [_sheetInitial],
            builder: (context, scroll) => Material(
              color: context.colors.surfaceContainerLow,
              elevation: 3,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              clipBehavior: Clip.antiAlias,
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.colors.onSurfaceVariant.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  _emergencyNumbers(),
                  const SizedBox(height: 4),
                  _filters(),
                  if (_downloading)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Column(
                        children: [
                          LinearProgressIndicator(value: _progress),
                          const SizedBox(height: 4),
                          Text(_stage, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  ..._panel(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emergencyNumbers() {
    Widget chip(String number, String label) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            avatar: Icon(Icons.call, size: 16, color: context.palette.emergency),
            label: Text('$number $label'),
            tooltip: 'Pozovi $label ($number)',
            onPressed: () => launchUrl(Uri.parse('tel:$number')),
          ),
        );
    // Wrap umjesto horizontalnog skrola, da nijedan broj ne bude sakriven.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        runSpacing: 4,
        children: [
          chip('122', 'Policija'),
          chip('124', 'Hitna'),
          chip('123', 'Vatrogasci'),
          chip('1265', 'SOS FBiH'),
          chip('1264', 'SOS RS'),
        ],
      ),
    );
  }

  Widget _filters() {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Sve'),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
          ),
          for (final c in HelpCategory.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(_icon(c), size: 18, color: _color(c)),
                label: Text(c.label),
                selected: _filter == c,
                onSelected: (_) => setState(() => _filter = c),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _panel() {
    final me = _me;
    if (_selected != null) return [_selectedPanel(_selected!)];

    if (OfflineMapService.places.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionCard(
            color: context.colors.secondaryContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionTitle(
                  icon: Icons.download_for_offline_outlined,
                  title: 'Pripremite mapu za offline',
                  iconColor: context.colors.onSecondaryContainer,
                ),
                const SizedBox(height: 6),
                Text(
                  'Dok imate internet, preuzmite paket za svoju okolinu (oko 15 km). Bolnice, policija, apoteke, '
                  'mapa i rute do najbližih mjesta tada rade i bez mobilnog interneta.',
                  style: context.text.bodyMedium?.copyWith(color: context.colors.onSecondaryContainer),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.download),
                    label: const Text('Preuzmi offline paket'),
                    onPressed: _downloading ? null : _download,
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final list = _nearestList();
    final info = OfflineMapService.packInfo;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return [
      if (info != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text(
            'Offline paket: ${info.places} mjesta • preuzeto '
            '${info.downloadedAt.day}.${info.downloadedAt.month}.${info.downloadedAt.year}.',
            style: muted,
          ),
        ),
      if (me == null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('Čekam lokaciju...', style: muted),
        ),
      for (final (place, dist) in list)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Icon(_icon(place.category), color: _color(place.category), size: 30),
          title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${LocationService.formatDistance(dist)} • '
            '${LocationService.bearingName(LocationService.bearing(me!.lat, me.lng, place.lat, place.lng))}'
            '${place.address != null ? '\n${place.address}' : ''}',
          ),
          isThreeLine: place.address != null,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _select(place),
        ),
    ];
  }

  Widget _selectedPanel(HelpPlace place) {
    final me = _me;
    final straight = me != null ? LocationService.distance(me.lat, me.lng, place.lat, place.lng) : null;
    final dir = me != null
        ? LocationService.bearingName(LocationService.bearing(me.lat, me.lng, place.lat, place.lng))
        : null;

    String routeText;
    if (_loadingRoute) {
      routeText = 'Tražim rutu...';
    } else if (_route != null) {
      final min = (_route!.durationSeconds / 60).ceil();
      routeText = 'Pješke: ${LocationService.formatDistance(_route!.distanceMeters)}, oko $min min';
    } else if (straight != null) {
      routeText =
          'Bez interneta: ${LocationService.formatDistance(straight)} zračne linije prema $dir. Pratite isprekidanu liniju.';
    } else {
      routeText = 'Lokacija nije dostupna.';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon(place.category), color: _color(place.category), size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.name, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text(place.category.singular,
                        style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Zatvori',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _selected = null;
                  _route = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(routeText, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          if (place.address != null) Text(place.address!, style: context.text.bodyMedium),
          if (place.openingHours != null)
            Text('Radno vrijeme: ${place.openingHours}', style: context.text.bodyMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (place.phone != null)
                FilledButton.icon(
                  icon: const Icon(Icons.call),
                  label: const Text('Pozovi'),
                  onPressed: () =>
                      launchUrl(Uri.parse('tel:${place.phone!.split(';').first.replaceAll(' ', '')}')),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.directions_walk),
                label: const Text('Navigacija'),
                onPressed: () => _navigate(place),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
