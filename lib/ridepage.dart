import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const String kGoogleApiKey = 'AIzaSyASbkK6G_4G7o1mraymQY1z0jXvWLj31z4'; // TODO: replace

// ---------------------------
// Example entry: CabDetailsPage
// ---------------------------
class CabDetailsPage extends StatelessWidget {
  final String vehicleName;
  final String vehicleNumber;
  final String driverName;
  final String driverPhone;
  final double rating;
  final String? driverAvatarUrl;

  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final String pickupAddress;
  final String destinationAddress;

  // Where the driver starts (you can use driver’s latest server location)
  final LatLng driverStartLatLng;

  const CabDetailsPage({
    super.key,
    required this.vehicleName,
    required this.vehicleNumber,
    required this.driverName,
    required this.driverPhone,
    required this.rating,
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.driverStartLatLng,
    this.driverAvatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cab details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _driverCard(),
          const SizedBox(height: 12),
          _vehicleCard(),
          const SizedBox(height: 12),
          _routeSummaryCard(),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _call(driverPhone),
                  icon: const Icon(Icons.call),
                  label: const Text('Call driver'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    // Navigate to tracking page
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => InRideWaitScreen(
                          googleApiKey: kGoogleApiKey,
                          pickup: pickupLatLng,
                          destination: destinationLatLng,
                          driverStart: driverStartLatLng,
                          pickupAddress: pickupAddress,
                          destinationAddress: destinationAddress,
                          driverName: driverName,
                          driverPhone: driverPhone,
                          vehicleModel: vehicleName,
                          vehicleNumber: vehicleNumber,
                          rating: rating,
                          driverAvatarUrl: driverAvatarUrl,
                        ),
                      ),
                    );
                  },
                  child: const Text('Book Ride'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _driverCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundImage: driverAvatarUrl != null ? NetworkImage(driverAvatarUrl!) : null,
          radius: 26,
          child: driverAvatarUrl == null ? const Icon(Icons.person) : null,
        ),
        title: Text(driverName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Row(
          children: [
            const Icon(Icons.star, color: Colors.amber, size: 16),
            const SizedBox(width: 4),
            Text(rating.toStringAsFixed(1)),
            const SizedBox(width: 8),
            const Text('•'),
            const SizedBox(width: 8),
            Text(driverPhone),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.call),
          onPressed: () => _call(driverPhone),
          tooltip: 'Call',
        ),
      ),
    );
  }

  Widget _vehicleCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: const Icon(Icons.directions_car, size: 40),
        title: Text(vehicleName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('Reg: $vehicleNumber'),
      ),
    );
  }

  Widget _routeSummaryCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Trip summary', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.my_location, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(child: Text(pickupAddress)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.flag, color: Colors.red),
                const SizedBox(width: 8),
                Expanded(child: Text(destinationAddress)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _call(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri)) {
      // ignore: use_build_context_synchronously
      // You can show a snackbar if needed
    }
  }
}

// ----------------------------------------
// Live tracking screen: InRideWaitScreen
// Draws route and simulates live driver movement
// ----------------------------------------
class InRideWaitScreen extends StatefulWidget {
  final String googleApiKey;

  final LatLng pickup;
  final LatLng destination;
  final LatLng driverStart;

  final String pickupAddress;
  final String destinationAddress;

  final String driverName;
  final String driverPhone;
  final String vehicleModel;
  final String vehicleNumber;
  final double rating;
  final String? driverAvatarUrl;

  /// Optional: meters/second to simulate driver speed (default ~40 km/h)
  final double simulationSpeedMps;

  const InRideWaitScreen({
    super.key,
    required this.googleApiKey,
    required this.pickup,
    required this.destination,
    required this.driverStart,
    required this.pickupAddress,
    required this.destinationAddress,
    required this.driverName,
    required this.driverPhone,
    required this.vehicleModel,
    required this.vehicleNumber,
    required this.rating,
    this.driverAvatarUrl,
    this.simulationSpeedMps = 11.0, // ~40 km/h
  });

  @override
  State<InRideWaitScreen> createState() => _InRideWaitScreenState();
}

class _InRideWaitScreenState extends State<InRideWaitScreen> {
  GoogleMapController? _mapController;

  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  BitmapDescriptor? _driverIcon;

  // Route points from pickup to destination
  List<LatLng> _routePoints = [];
  double _routeTotalMeters = 0;
  double _routeDurationSeconds = 0;

  // Live driver state
  late LatLng _driverPos;
  int _segmentIndex = 0; // index along routePoints
  Timer? _tick;
  DateTime? _lastTick;

  // UI
  double _remainingMeters = 0;
  double _etaMinutes = 0;
  bool _loading = true;

  static const _driverMarkerId = MarkerId('driver');
  static const _pickupMarkerId = MarkerId('pickup');
  static const _destMarkerId = MarkerId('dest');
  static const _routePolylineId = PolylineId('route');

  @override
  void initState() {
    super.initState();
    _driverPos = widget.driverStart;
    _init();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _loadDriverIcon();
    await _setupMarkers();
    await _fetchRoute(widget.pickup, widget.destination);
    _fitToAll();
    _startSimulation();
  }

  Future<void> _loadDriverIcon() async {
    try {
      _driverIcon = await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: Size(48, 48)),
        'assets/car_marker.png',
      );
    } catch (_) {
      _driverIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
    }
  }

  Future<void> _setupMarkers() async {
    setState(() {
      _markers
        ..clear()
        ..addAll([
          Marker(
            markerId: _pickupMarkerId,
            position: widget.pickup,
            infoWindow: InfoWindow(title: 'Pickup', snippet: widget.pickupAddress),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            zIndex: 5,
          ),
          Marker(
            markerId: _destMarkerId,
            position: widget.destination,
            infoWindow: InfoWindow(title: 'Destination', snippet: widget.destinationAddress),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            zIndex: 5,
          ),
          Marker(
            markerId: _driverMarkerId,
            position: _driverPos,
            infoWindow: InfoWindow(title: 'Driver: ${widget.driverName}'),
            icon: _driverIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
            zIndex: 10,
          ),
        ]);
    });
  }

  Future<void> _fetchRoute(LatLng origin, LatLng dest) async {
    try {
      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json'
        '?origin=${origin.latitude},${origin.longitude}'
        '&destination=${dest.latitude},${dest.longitude}'
        '&mode=driving'
        '&alternatives=false'
        '&key=${widget.googleApiKey}',
      );

      final res = await http.get(url);
      final data = jsonDecode(res.body);
      final routes = (data['routes'] as List?) ?? [];
      if (data['status'] != 'OK' || routes.isEmpty) {
        throw Exception('No route found');
      }

      final route = routes.first;
      final poly = route['overview_polyline']?['points'] as String?;
      final legs = (route['legs'] as List?) ?? [];
      if (poly == null || legs.isEmpty) {
        throw Exception('No polyline/legs');
      }

      final leg = legs.first;
      final meters = (leg['distance']?['value'] as num?)?.toDouble() ?? 0.0;
      final secs = (leg['duration']?['value'] as num?)?.toDouble() ?? 0.0;

      final points = _decodePolyline(poly);

      setState(() {
        _routePoints = points;
        _routeTotalMeters = meters;
        _routeDurationSeconds = secs;
        _remainingMeters = meters;
        _etaMinutes = secs / 60.0;
        _loading = false;

        _polylines
          ..clear()
          ..add(
            Polyline(
              polylineId: _routePolylineId,
              points: points,
              color: Colors.blue,
              width: 7,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              jointType: JointType.round,
            ),
          );
      });

      // If driver not exactly at pickup, start near closest point on route
      _segmentIndex = _nearestIndexOnRoute(_driverPos, _routePoints);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Directions error: $e')),
        );
      }
    }
  }

  void _startSimulation() {
    _tick?.cancel();
    _lastTick = DateTime.now();
    _tick = Timer.periodic(const Duration(milliseconds: 900), (_) => _onTick());
  }

  void _onTick() {
    if (_routePoints.isEmpty || _segmentIndex >= _routePoints.length - 1) {
      _tick?.cancel();
      return;
    }

    final now = DateTime.now();
    final dt = (_lastTick == null) ? 1.0 : now.difference(_lastTick!).inMilliseconds / 1000.0;
    _lastTick = now;

    double remainingStep = widget.simulationSpeedMps * dt;

    LatLng cur = _driverPos;

    while (remainingStep > 0 && _segmentIndex < _routePoints.length - 1) {
      final next = _routePoints[_segmentIndex + 1];
      final segLen = _haversineMeters(cur, next);

      if (segLen <= 0.0001) {
        _segmentIndex++;
        cur = next;
        continue;
      }

      if (remainingStep >= segLen) {
        remainingStep -= segLen;
        _segmentIndex++;
        cur = next;
      } else {
        final t = remainingStep / segLen;
        cur = _lerpLatLng(cur, next, t);
        remainingStep = 0;
      }
    }

    _driverPos = cur;

    // Update driver marker + remaining
    _updateDriverMarker(cur);
    _updateRemainingStats();

    if (_segmentIndex >= _routePoints.length - 1) {
      // Arrived
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Arrived at destination 🎉')),
      );
      _tick?.cancel();
    }
  }

  void _updateDriverMarker(LatLng pos) {
    // Bearing for rotation (optional)
    double rotation = 0;
    if (_segmentIndex < _routePoints.length - 1) {
      rotation = _bearing(_routePoints[_segmentIndex], _routePoints[_segmentIndex + 1]);
    }

    final updated = Marker(
      markerId: _driverMarkerId,
      position: pos,
      icon: _driverIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      rotation: rotation,
      anchor: const Offset(0.5, 0.5),
      zIndex: 12,
      infoWindow: InfoWindow(title: 'Driver: ${widget.driverName}'),
    );

    setState(() {
      _markers
        ..removeWhere((m) => m.markerId == _driverMarkerId)
        ..add(updated);
    });
  }

  void _updateRemainingStats() {
    double rem = 0;
    if (_segmentIndex < _routePoints.length - 1) {
      // Distance from current position to next point
      rem += _haversineMeters(_driverPos, _routePoints[_segmentIndex + 1]);

      // Remaining segments
      for (int i = _segmentIndex + 1; i < _routePoints.length - 1; i++) {
        rem += _haversineMeters(_routePoints[i], _routePoints[i + 1]);
      }
    }

    final etaSec = (widget.simulationSpeedMps > 0) ? (rem / widget.simulationSpeedMps) : 0;

    setState(() {
      _remainingMeters = rem;
      _etaMinutes = etaSec / 60.0;
    });
  }

  Future<void> _fitToAll() async {
    if (_mapController == null) return;
    final positions = [
      widget.pickup,
      widget.destination,
      _driverPos,
      if (_routePoints.isNotEmpty) ..._routePoints,
    ];
    double minLat = positions.first.latitude, maxLat = positions.first.latitude;
    double minLng = positions.first.longitude, maxLng = positions.first.longitude;
    for (final p in positions) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    await _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
  }

  // --- Utilities ---

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> poly = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      poly.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return poly;
  }

  // Haversine in meters
  double _haversineMeters(LatLng a, LatLng b) {
    const double R = 6371000; // meters
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLng = _degToRad(b.longitude - a.longitude);
    final la1 = _degToRad(a.latitude);
    final la2 = _degToRad(b.latitude);

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(la1) * math.cos(la2) * math.sin(dLng / 2) * math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return R * c;
  }

  double _degToRad(double d) => d * (math.pi / 180.0);

  double _bearing(LatLng a, LatLng b) {
    final lat1 = _degToRad(a.latitude);
    final lat2 = _degToRad(b.latitude);
    final dLon = _degToRad(b.longitude - a.longitude);

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    final brng = math.atan2(y, x);
    return (brng * 180.0 / math.pi + 360.0) % 360.0;
  }

  LatLng _lerpLatLng(LatLng a, LatLng b, double t) {
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  int _nearestIndexOnRoute(LatLng p, List<LatLng> pts) {
    if (pts.isEmpty) return 0;
    int idx = 0;
    double best = double.infinity;
    for (int i = 0; i < pts.length; i++) {
      final d = _haversineMeters(p, pts[i]);
      if (d < best) {
        best = d;
        idx = i;
      }
    }
    return idx;
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    final double sheetHeight = screenHeight * 0.60;
    final kmLeft = (_remainingMeters / 1000).clamp(0, 99999).toStringAsFixed(2);
    final etaText = (_etaMinutes.isFinite ? _etaMinutes : 0).clamp(0, 999).toStringAsFixed(0);

    return Scaffold(
      body: Stack(
        children: <Widget>[
          // Map
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: widget.pickup,
                zoom: 14.5,
              ),
              mapType: MapType.normal,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
                // Fit once route is ready
                if (!_loading) {
                  _fitToAll();
                }
              },
              markers: _markers,
              polylines: _polylines,
            ),
          ),

          // Top ETA chips
          Positioned(
            top: 60,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Center(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      Chip(
                        backgroundColor: Colors.white,
                        label: Text('ETA: $etaText min'),
                      ),
                      Chip(
                        backgroundColor: Colors.white,
                        label: Text('Left: $kmLeft km'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (_loading)
                  const Center(
                    child: Card(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Loading route...'),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Bottom sheet
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: sheetHeight,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 20,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Text(
                              'On the way to destination',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _driverInfoRow(),
                          const SizedBox(height: 16),
                          _callButtons(),
                          const SizedBox(height: 16),
                          const Text('Pickup', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          _locTile(Icons.my_location, Colors.green, widget.pickupAddress),
                          const SizedBox(height: 10),
                          const Text('Destination', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          _locTile(Icons.flag, Colors.red, widget.destinationAddress),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Chip(label: Text('ETA: $etaText min')),
                              const SizedBox(width: 8),
                              Chip(label: Text('Distance left: $kmLeft km')),
                            ],
                          ),
                          const SizedBox(height: 24),
                          // Optional: Cancel button (implement as needed)
                          // Center(
                          //   child: TextButton(
                          //     onPressed: () {},
                          //     child: const Text('Cancel ride'),
                          //   ),
                          // ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _driverInfoRow() {
    return Row(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundImage: widget.driverAvatarUrl != null ? NetworkImage(widget.driverAvatarUrl!) : null,
          child: widget.driverAvatarUrl == null ? const Icon(Icons.person) : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.driverName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.star, size: 16, color: Colors.amber),
                  const SizedBox(width: 4),
                  Text(widget.rating.toStringAsFixed(1)),
                  const SizedBox(width: 8),
                  const Text('•'),
                  const SizedBox(width: 8),
                  Text(widget.driverPhone),
                ],
              ),
            ],
          ),
        ),
        Container(
          width: 64,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.directions_car, color: Colors.blueGrey, size: 28),
        ),
      ],
    );
  }

  Widget _callButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () {}, // e.g., "Wait" or "Message"
            child: const Text('Wait'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _call(widget.driverPhone),
            icon: const Icon(Icons.call, color: Colors.white),
            label: const Text('Call'),
          ),
        ),
      ],
    );
  }

  Widget _locTile(IconData icon, Color color, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
      ],
    );
  }

  Future<void> _call(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }
}