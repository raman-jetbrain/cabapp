// lib/main.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:geocoding/geocoding.dart' as geocoding;

// Add this if you use CabDetailsPage from ridepage.dart
import 'ridepage.dart';

// ----------------------------
// Config
// ----------------------------
// WARNING: Restrict this key in Google Cloud Console (Android app restriction + APIs).
const String kGoogleApiKey = 'AIzaSyASbkK6G_4G7o1mraymQY1z0jXvWLj31z4';
const String kApiBaseUrl = 'https://your.api'; // TODO: replace with your backend base URL

// ----------------------------
// Navigator setup (global key + routes + args)
// ----------------------------
final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

class Routes {
  static const String booking = '/';
  static const String ride = '/ride';
  static const String payment = '/payment';
}

class RideScreenArgs {
  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final String? pickupAddress;
  final String destinationAddress;
  final String? bookingId;
  final String? driverName;
  final String? vehicleNumber;

  const RideScreenArgs({
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.destinationAddress,
    this.pickupAddress,
    this.bookingId,
    this.driverName,
    this.vehicleNumber,
  });
}

class PaymentScreenArgs {
  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final String? pickupAddress;
  final String destinationAddress;

  final String vehicleName;
  final String vehicleDesc;
  final String vehicleNumber;

  final String driverName;
  final String driverPhone;
  final double driverRating;

  final double distanceKm;
  final double fareAmount;

  const PaymentScreenArgs({
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.destinationAddress,
    required this.vehicleName,
    required this.vehicleDesc,
    required this.vehicleNumber,
    required this.driverName,
    required this.driverPhone,
    required this.driverRating,
    required this.distanceKm,
    required this.fareAmount,
    this.pickupAddress,
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

// ----------------------------
// App Root
// ----------------------------
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoCab Demo',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      initialRoute: Routes.booking,
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case Routes.booking:
            return MaterialPageRoute(builder: (_) => const BookingScreen());
          case Routes.ride:
            final args = settings.arguments as RideScreenArgs;
            return MaterialPageRoute(
              builder: (_) => InRideWaitScreen(
                pickupLatLng: args.pickupLatLng,
                destinationLatLng: args.destinationLatLng,
                destinationAddress: args.destinationAddress,
                googleApiKey: kGoogleApiKey,
                pickupAddress: args.pickupAddress,
                bookingId: args.bookingId,
                driverName: args.driverName,
                vehicleNumber: args.vehicleNumber,
              ),
            );
          case Routes.payment:
            final args = settings.arguments as PaymentScreenArgs;
            return MaterialPageRoute(
              builder: (_) => PaymentsPage(args: args),
            );
          default:
            return MaterialPageRoute(
              builder: (_) => const Scaffold(
                body: Center(child: Text('Unknown route')),
              ),
            );
        }
      },
    );
  }
}

// ----------------------------
// Models
// ----------------------------
class VehicleOption {
  final String carImage; // asset path or network URL
  final String name;
  final String description;
  String price; // formatted like ₹120
  bool isSelected;

  VehicleOption({
    required this.carImage,
    required this.name,
    required this.description,
    required this.price,
    this.isSelected = false,
  });
}

class DriverInfo {
  final String name;
  final String vehicleName;
  final String vehicleNumber;
  final double rating;
  final LatLng position;
  final String avatarUrl;
  final String phone; // NEW

  DriverInfo({
    required this.name,
    required this.vehicleName,
    required this.vehicleNumber,
    required this.rating,
    required this.position,
    required this.avatarUrl,
    required this.phone,
  });
}

// ----------------------------
// Booking Screen
// ----------------------------
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  bool _loadingLocation = true;

  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  static const PolylineId _routePolylineId = PolylineId('route');

  String? _currentAddress;
  String? _destinationAddress;
  LatLng? _destinationLatLng;
  final TextEditingController _destinationController = TextEditingController();

  final List<Map<String, String>> _suggestions = []; // {desc, placeId}
  bool _fetchingSuggestions = false;
  Timer? _debounce;
  String? _placesSessionToken;

  bool _loadingOptions = false;
  final List<VehicleOption> _options = [];
  VehicleOption? _selectedVehicle;

  double? _distanceKm;
  double? _estimatedFare;
  static const double _farePerKm = 12.0;

  final List<DriverInfo> _drivers = [];
  List<DriverInfo> _nearestDrivers = [];
  DriverInfo? _selectedDriver;

  bool _destinationSheetOpened = false;
  bool _isDrawerOpen = false;
  bool _postingBooking = false;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _destinationController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _initLocation() async {
    try {
      final hasPermission = await _handleLocationPermission();
      if (!hasPermission) {
        if (mounted) setState(() => _loadingLocation = false);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) return;
      _updateLocation(pos);
    } catch (_) {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  Future<bool> _handleLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  void _updateLocation(Position pos) {
    setState(() {
      _currentPosition = pos;
      _loadingLocation = false;
      _markers.removeWhere((m) => m.markerId.value == 'current_location');
    });

    _animateTo(LatLng(pos.latitude, pos.longitude));
    _reverseGeocode(pos);
    _fetchOptions(pos);
    _generateMockDrivers(pos);

    if (!_destinationSheetOpened) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openDestinationSheet();
      });
      _destinationSheetOpened = true;
    }
  }

  Future<void> _reverseGeocode(Position pos) async {
    try {
      final places = await geocoding.placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );
      if (!mounted) return;
      if (places.isNotEmpty) {
        final p = places.first;
        final parts = <String?>[
          p.name,
          (p.street != null && p.street!.trim().isNotEmpty)
              ? p.street
              : p.thoroughfare,
          p.locality,
          p.administrativeArea,
          p.country,
        ];
        final address = parts
            .whereType<String>()
            .where((e) => e.trim().isNotEmpty)
            .join(', ');
        setState(() => _currentAddress = address);
      }
    } catch (_) {}
  }

  Future<void> _fetchOptions(Position pos) async {
    try {
      setState(() => _loadingOptions = true);

      final url = Uri.parse(
        '$kApiBaseUrl/vehicles?lat=${pos.latitude}&lng=${pos.longitude}',
      );

      final res = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer YOUR_TOKEN',
          'Content-Type': 'application/json',
        },
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        dynamic body = jsonDecode(res.body);

        List<dynamic> itemsJson;
        if (body is List) {
          itemsJson = body;
        } else if (body is Map && body['data'] is List) {
          itemsJson = body['data'] as List;
        } else {
          itemsJson = [];
        }

        final parsed = itemsJson.map((e) {
          final img = (e['image'] as String?) ?? 'assets/medium_car.png';
          final name = (e['name'] as String?) ?? 'Vehicle';
          final desc = (e['description'] as String?) ?? 'Option';
          final fare = _distanceKm == null ? 0 : (_distanceKm! * _farePerKm);
          return VehicleOption(
            carImage: img,
            name: name,
            description: desc,
            price: '₹${fare.toStringAsFixed(0)}',
          );
        }).toList();

        setState(() {
          _options
            ..clear()
            ..addAll(parsed);
          if (_options.isNotEmpty) {
            _options.first.isSelected = true;
            _selectedVehicle = _options.first;
          }
          _loadingOptions = false;
        });
      } else {
        _fallbackOptions();
      }
    } catch (_) {
      if (!mounted) return;
      _fallbackOptions();
    }
  }

  void _fallbackOptions() {
    final fare = _distanceKm == null ? 0 : (_distanceKm! * _farePerKm);
    _options
      ..clear()
      ..addAll([
        VehicleOption(
          carImage: 'assets/medium_car.png',
          name: 'GoCab Medium',
          description: 'GoCab',
          price: '₹${fare.toStringAsFixed(0)}',
          isSelected: true,
        ),
        VehicleOption(
          carImage: 'assets/small_car.png',
          name: 'GoCab Small',
          description: 'GoCab',
          price: '₹${fare.toStringAsFixed(0)}',
        ),
      ]);
    _selectedVehicle = _options.first;
    setState(() => _loadingOptions = false);
  }

  void _showDriverMarkers() {
    setState(() {
      _markers.removeWhere((m) => m.markerId.value.startsWith('driver_'));
      for (int i = 0; i < _drivers.length; i++) {
        final d = _drivers[i];
        _markers.add(
          Marker(
            markerId: MarkerId('driver_$i'),
            position: d.position,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(
              title: d.name,
              snippet: '${d.vehicleName} • ${d.vehicleNumber}',
            ),
          ),
        );
      }
    });
  }

  void _generateMockDrivers(Position pos) {
    final base = LatLng(pos.latitude, pos.longitude);
    _drivers
      ..clear()
      ..addAll([
        DriverInfo(
          name: 'Akash Verma',
          vehicleName: 'Suzuki Alto',
          vehicleNumber: 'MH 12 AB 1234',
          rating: 4.8,
          position: LatLng(base.latitude + 0.0012, base.longitude + 0.0009),
          avatarUrl: 'https://i.pravatar.cc/100?img=1',
          phone: '+91 98765 43210',
        ),
        DriverInfo(
          name: 'Priya Singh',
          vehicleName: 'Hyundai i10',
          vehicleNumber: 'MH 14 CD 9922',
          rating: 4.9,
          position: LatLng(base.latitude - 0.0011, base.longitude + 0.0016),
          avatarUrl: 'https://i.pravatar.cc/100?img=2',
          phone: '+91 98765 43211',
        ),
        DriverInfo(
          name: 'Rohan Mehta',
          vehicleName: 'Tata Tiago',
          vehicleNumber: 'MH 13 EF 4512',
          rating: 4.7,
          position: LatLng(base.latitude + 0.0018, base.longitude - 0.0008),
          avatarUrl: 'https://i.pravatar.cc/100?img=3',
          phone: '+91 98765 43212',
        ),
        DriverInfo(
          name: 'Neha Patil',
          vehicleName: 'Maruti WagonR',
          vehicleNumber: 'MH 15 GH 7788',
          rating: 4.6,
          position: LatLng(base.latitude - 0.0014, base.longitude - 0.0012),
          avatarUrl: 'https://i.pravatar.cc/100?img=4',
          phone: '+91 98765 43213',
        ),
      ]);

    _updateNearestDrivers();
    _showDriverMarkers();
  }

  void _updateNearestDrivers() {
    if (_currentPosition == null) return;
    final pos = _currentPosition!;
    final sorted = _drivers.toList()
      ..sort((a, b) {
        final da = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          a.position.latitude,
          a.position.longitude,
        );
        final db = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          b.position.latitude,
          b.position.longitude,
        );
        return da.compareTo(db);
      });
    setState(() {
      _nearestDrivers = sorted;
    });
  }

  Future<void> _animateTo(LatLng target) async {
    if (_mapController == null) return;
    await _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: 16),
      ),
    );
  }

  Future<void> _fitToPoints(List<LatLng> points) async {
    if (_mapController == null || points.isEmpty) return;
    double minLat = points.first.latitude, maxLat = points.first.latitude;
    double minLng = points.first.longitude, maxLng = points.first.longitude;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    await _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 80),
    );
  }

  // Navigate to payments page instead of immediate booking
  Future<void> _goToPaymentsFromDrawer(
    BuildContext modalCtx, {
    void Function(void Function())? setModalState,
  }) async {
    if (_currentPosition == null ||
        _destinationLatLng == null ||
        _selectedVehicle == null ||
        _selectedDriver == null ||
        _distanceKm == null ||
        _estimatedFare == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select destination, vehicle and driver first')),
      );
      return;
    }

    final args = PaymentScreenArgs(
      pickupLatLng: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      destinationLatLng: _destinationLatLng!,
      pickupAddress: _currentAddress,
      destinationAddress: _destinationAddress ?? _destinationController.text,
      vehicleName: _selectedVehicle!.name,
      vehicleDesc: _selectedVehicle!.description,
      vehicleNumber: _selectedDriver!.vehicleNumber,
      driverName: _selectedDriver!.name,
      driverPhone: _selectedDriver!.phone,
      driverRating: _selectedDriver!.rating,
      distanceKm: _distanceKm!,
      fareAmount: _estimatedFare!,
    );

    if (Navigator.of(modalCtx).canPop()) Navigator.of(modalCtx).pop(); // close drawer
    if (!mounted) return;
    Navigator.of(context).pushNamed(Routes.payment, arguments: args);
  }

  void _autoAssignDriverAndRevealSummary(void Function(void Function()) setModalState) {
    if (_nearestDrivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No drivers around you right now')),
      );
      return;
    }
    setState(() {
      _selectedDriver = _nearestDrivers.first;
    });
    setModalState(() {});
  }

  Future<void> _applyDestination(LatLng dest, String address) async {
    if (_currentPosition == null) return;

    setState(() {
      _destinationLatLng = dest;
      _destinationAddress = address;
      _destinationController.text = address;
    });

    setState(() {
      _markers
        ..removeWhere((m) => m.markerId.value == 'destination')
        ..add(
          Marker(
            markerId: const MarkerId('destination'),
            position: dest,
            infoWindow: const InfoWindow(title: 'Destination'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          ),
        );
    });

    final origin = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
    await _fetchAndDrawRoute(origin, dest);

    // Auto-select first option and nearest driver, then open drawer
    if (_options.isNotEmpty && _selectedVehicle == null) {
      setState(() {
        for (final it in _options) it.isSelected = false;
        _options.first.isSelected = true;
        _selectedVehicle = _options.first;
      });
    }
    if (_nearestDrivers.isNotEmpty && _selectedDriver == null) {
      setState(() => _selectedDriver = _nearestDrivers.first);
    }
    if (!_isDrawerOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openDestinationSheet();
      });
    }
  }

  Future<void> _setDestination() async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waiting for current location...')),
      );
      return;
    }
    final input = _destinationController.text.trim();
    if (input.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a destination address')),
      );
      return;
    }
    try {
      final result = await geocoding.locationFromAddress(input);
      if (result.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Destination not found')),
        );
        return;
      }
      final loc = result.first;
      final dest = LatLng(loc.latitude, loc.longitude);
      await _applyDestination(dest, input);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Destination error: $e')),
      );
    }
  }

  // ----- Places Autocomplete -----
  void _onDestinationChanged(String value) {
    if (value.trim().length < 2) {
      setState(() => _suggestions.clear());
    }
    setState(() {}); // refresh clear icon visibility
    _placesSessionToken ??= DateTime.now().millisecondsSinceEpoch.toString();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _fetchPlaceSuggestions(value);
    });
  }

  Future<void> _fetchPlaceSuggestions(String input) async {
    if (_currentPosition == null) return;
    setState(() => _fetchingSuggestions = true);

    final lat = _currentPosition!.latitude;
    final lng = _currentPosition!.longitude;

    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/place/autocomplete/json'
      '?input=${Uri.encodeComponent(input)}'
      '&key=$kGoogleApiKey'
      '&sessiontoken=$_placesSessionToken'
      '&types=geocode'
      '&location=$lat,$lng'
      '&radius=50000',
    );

    try {
      final res = await http.get(url);
      final data = jsonDecode(res.body);
      final preds = (data['predictions'] as List?) ?? [];
      setState(() {
        _suggestions
          ..clear()
          ..addAll(preds.map((p) => {
                'desc': (p['description'] as String?) ?? '',
                'placeId': (p['place_id'] as String?) ?? '',
              }));
        _fetchingSuggestions = false;
      });
    } catch (_) {
      setState(() => _fetchingSuggestions = false);
    }
  }

  Future<void> _selectSuggestion(Map<String, String> s) async {
    final placeId = s['placeId'] ?? '';
    if (placeId.isEmpty) return;

    final url = Uri.parse(
      'https://maps.googleapis.com/maps/api/place/details/json'
      '?place_id=$placeId'
      '&fields=geometry,formatted_address'
      '&key=$kGoogleApiKey'
      '&sessiontoken=$_placesSessionToken',
    );

    try {
      final res = await http.get(url);
      final data = jsonDecode(res.body);
      final result = data['result'];
      if (result == null) return;
      final loc = result['geometry']?['location'];
      if (loc == null) return;

      final dest = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
      final addr = (result['formatted_address'] as String?) ?? s['desc'] ?? '';
      await _applyDestination(dest, addr);

      setState(() {
        _placesSessionToken = null;
        _suggestions.clear();
      });
      FocusScope.of(context).unfocus();
    } catch (_) {}
  }

  void _openDestinationSheet() {
    if (!mounted || _isDrawerOpen) return;

    _isDrawerOpen = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.62,
              minChildSize: 0.30,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return Material(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        // Drag handle
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 4),
                          child: Container(
                            width: 44,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            children: [
                              // Destination input
                              TextField(
                                controller: _destinationController,
                                style: const TextStyle(color: Colors.black),
                                textInputAction: TextInputAction.search,
                                onChanged: _onDestinationChanged,
                                onSubmitted: (_) => _setDestination(),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Colors.grey[100],
                                  hintText: 'Enter destination',
                                  hintStyle: const TextStyle(color: Colors.black54),
                                  prefixIcon: const Icon(Icons.location_on),
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.search),
                                    onPressed: _setDestination,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),

                              if (_fetchingSuggestions)
                                const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: LinearProgressIndicator(minHeight: 2),
                                ),
                              if (_suggestions.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border.all(color: Colors.grey[300]!),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: ListView.separated(
                                    padding: EdgeInsets.zero,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: _suggestions.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1),
                                    itemBuilder: (context, i) {
                                      final s = _suggestions[i];
                                      return ListTile(
                                        leading: const Icon(Icons.place_outlined),
                                        title: Text(s['desc'] ?? '', style: const TextStyle(color: Colors.black)),
                                        onTap: () async {
                                          await _selectSuggestion(s);
                                          setModalState(() {}); // refresh UI
                                        },
                                      );
                                    },
                                  ),
                                ),

                              const SizedBox(height: 14),

                              // Pickup info
                              _buildLocationRow(
                                icon: Icons.my_location,
                                color: Colors.green,
                                title: 'Pickup',
                                subtitle: _currentAddress ?? 'Getting address...',
                              ),

                              // Destination row ONLY after selected (black text)
                              if (_destinationAddress != null) ...[
                                const SizedBox(height: 8),
                                _buildLocationRow(
                                  icon: Icons.flag,
                                  color: Colors.red,
                                  title: 'Destination',
                                  subtitle: _destinationAddress!,
                                  subtitleColor: Colors.black,
                                ),
                              ],

                              if (_distanceKm != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Chip(label: Text('Distance: ${_distanceKm!.toStringAsFixed(2)} km')),
                                    Chip(
                                      backgroundColor: Colors.blue[50],
                                      label: Text(
                                        'Fare: ₹${(_estimatedFare ?? 0).toStringAsFixed(0)} (₹$_farePerKm/km)',
                                        style: const TextStyle(color: Colors.blue),
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              const SizedBox(height: 16),
                              const Text(
                                'Available options',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 10),

                              if (_loadingOptions)
                                const Center(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                )
                              else if (_options.isEmpty)
                                const Text('No options nearby right now.')
                              else
                                Column(
                                  children: _options.map((o) {
                                    final isSelected = o == _selectedVehicle;
                                    return GestureDetector(
                                      onTap: () {
                                        if (_destinationLatLng == null || _distanceKm == null || _estimatedFare == null) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Please choose a destination first')),
                                          );
                                          return;
                                        }
                                        setState(() {
                                          for (final it in _options) it.isSelected = false;
                                          o.isSelected = true;
                                          _selectedVehicle = o;
                                        });
                                        setModalState(() {});
                                      },
                                      child: _buildVehicleOption(
                                        carImage: o.carImage,
                                        name: o.name,
                                        description: o.description,
                                        price: o.price,
                                        isSelected: isSelected,
                                      ),
                                    );
                                  }).toList(),
                                ),

                              const SizedBox(height: 16),

                              if (_nearestDrivers.isNotEmpty) ...[
                                const Text(
                                  'Nearest Drivers',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 10),
                                Column(
                                  children: _nearestDrivers.take(5).map((d) {
                                    final distanceM = _currentPosition == null
                                        ? 0.0
                                        : Geolocator.distanceBetween(
                                            _currentPosition!.latitude,
                                            _currentPosition!.longitude,
                                            d.position.latitude,
                                            d.position.longitude,
                                          );
                                    final distanceKm = (distanceM / 1000.0).toStringAsFixed(2);
                                    final selected = _selectedDriver == d;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      decoration: BoxDecoration(
                                        color: selected ? Colors.green[50] : Colors.white,
                                        border: Border.all(color: selected ? Colors.green : Colors.grey[300]!),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: ListTile(
                                        onTap: () {
                                          setState(() => _selectedDriver = d);
                                          setModalState(() {});
                                        },
                                        leading: CircleAvatar(backgroundImage: NetworkImage(d.avatarUrl)),
                                        title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                        subtitle: Text('${d.vehicleName} • ${d.vehicleNumber} • ⭐ ${d.rating.toStringAsFixed(1)}'),
                                        trailing: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text('$distanceKm km', style: const TextStyle(color: Colors.black54)),
                                            const SizedBox(height: 4),
                                            Icon(
                                              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                              color: selected ? Colors.green : Colors.grey,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _autoAssignDriverAndRevealSummary(setModalState),
                                  icon: const Icon(Icons.person_pin_circle),
                                  label: const Text('Auto-assign nearest driver'),
                                ),
                              ],

                              const SizedBox(height: 16),

                              // Summary + Actions (only when all selected and route ready)
                              if (_destinationAddress != null &&
                                  _distanceKm != null &&
                                  _selectedVehicle != null &&
                                  _selectedDriver != null)
                                Card(
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(color: Colors.grey[300]!),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Your selection', style: TextStyle(fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            const Icon(Icons.directions_car, color: Colors.blue),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(_selectedVehicle!.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                                  Text(_selectedVehicle!.description, style: TextStyle(color: Colors.grey[600])),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              '₹${(_estimatedFare ?? 0).toStringAsFixed(0)}',
                                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            const Icon(Icons.person, color: Colors.green),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(_selectedDriver!.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                                  Text('${_selectedDriver!.vehicleName} • ${_selectedDriver!.vehicleNumber} • ⭐ ${_selectedDriver!.rating.toStringAsFixed(1)}'),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            Chip(label: Text('Distance: ${_distanceKm!.toStringAsFixed(2)} km')),
                                            Chip(
                                              backgroundColor: Colors.blue[50],
                                              label: Text(
                                                'Fare: ₹${(_estimatedFare ?? 0).toStringAsFixed(0)} (₹$_farePerKm/km)',
                                                style: const TextStyle(color: Colors.blue),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                           // Start Ride -> CabDetailsPage
                                            Expanded(
                                              child: OutlinedButton(
                                                onPressed: _postingBooking ? null : () => _startRideNow(modalCtx),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                ),
                                                child: const Text('Start Ride'),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            // Confirm & Pay -> PaymentsPage
                                            Expanded(
                                              child: ElevatedButton(
                                                onPressed: _postingBooking
                                                    ? null
                                                    : () => _goToPaymentsFromDrawer(modalCtx, setModalState: setModalState),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.blue[800],
                                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                ),
                                                child: Text(
                                                  'Confirm & Pay ₹${(_estimatedFare ?? 0).toStringAsFixed(0)}',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    ).whenComplete(() {
      if (mounted) {
        setState(() {
          _isDrawerOpen = false;
        });
      } else {
        _isDrawerOpen = false;
      }
    });
  }

  // ROUTES API v2: Fetch real route and draw it
  Future<void> _fetchAndDrawRoute(LatLng origin, LatLng dest) async {
    try {
      final url = Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes');
      final body = {
        "origin": {
          "location": {
            "latLng": {"latitude": origin.latitude, "longitude": origin.longitude}
          }
        },
        "destination": {
          "location": {
            "latLng": {"latitude": dest.latitude, "longitude": dest.longitude}
          }
        },
        "travelMode": "DRIVE",
        "routingPreference": "TRAFFIC_AWARE",
        "computeAlternativeRoutes": false,
        "polylineQuality": "HIGH_QUALITY",
        "units": "METRIC"
      };

      final res = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': kGoogleApiKey,
          'X-Goog-FieldMask': 'routes.polyline.encodedPolyline,routes.legs.distanceMeters'
        },
        body: jsonEncode(body),
      );

      if (res.statusCode != 200) {
        debugPrint('Routes API status=${res.statusCode} body=${res.body}');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not fetch route (${res.statusCode})')),
        );
        return;
      }

      final data = jsonDecode(res.body);
      final routes = (data['routes'] as List?) ?? [];
      if (routes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No route found')),
        );
        return;
      }

      final route = routes[0];
      final encoded = route['polyline']?['encodedPolyline'] as String?;
      final legs = (route['legs'] as List?) ?? [];
      final meters = legs.isNotEmpty
          ? ((legs[0]['distanceMeters'] as num?)?.toDouble() ?? 0)
          : 0.0;

      if (encoded == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No route geometry available')),
        );
        return;
      }

      final points = _decodePolyline(encoded);

      setState(() {
        _distanceKm = meters / 1000.0;
        _estimatedFare = (_distanceKm ?? 0) * _farePerKm;

        if (_options.isEmpty) {
          _fallbackOptions();
        } else {
          for (final o in _options) {
            o.price = '₹${(_estimatedFare ?? 0).toStringAsFixed(0)}';
          }
        }

        _polylines
          ..clear()
          ..add(
            Polyline(
              polylineId: _routePolylineId,
              points: points,
              color: Colors.blue,
              width: 7,
              geodesic: true,
              jointType: JointType.round,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              zIndex: 10,
            ),
          );
      });

      await _fitToPoints(points);
    } catch (e) {
      debugPrint('Routes API error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Routes request failed')),
      );
    }
  }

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

  // Start Ride now goes to CabDetailsPage
  void _startRideNow(BuildContext modalCtx) {
    if (_currentPosition == null || _destinationLatLng == null || _selectedVehicle == null || _selectedDriver == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select destination, vehicle and driver first')),
      );
      return;
    }

    if (Navigator.of(modalCtx).canPop()) Navigator.of(modalCtx).pop(); // close drawer

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CabDetailsPage(
          vehicleName: _selectedVehicle!.name,
          vehicleNumber: _selectedDriver!.vehicleNumber,
          driverName: _selectedDriver!.name,
          driverPhone: _selectedDriver!.phone,
          rating: _selectedDriver!.rating,
          pickupLatLng: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
          destinationLatLng: _destinationLatLng!,
          pickupAddress: _currentAddress ?? 'My location',
          destinationAddress: _destinationAddress ?? _destinationController.text,
          driverStartLatLng: _selectedDriver!.position,
          driverAvatarUrl: _selectedDriver!.avatarUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showClear = _destinationController.text.isNotEmpty;

    return Scaffold(
      body: Stack(
        children: <Widget>[
          // Google Map
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(20.0, 0.0),
                zoom: 2,
              ),
              onMapCreated: (controller) async {
                _mapController = controller;
                if (_currentPosition != null) {
                  _animateTo(
                    LatLng(
                      _currentPosition!.latitude,
                      _currentPosition!.longitude,
                    ),
                  );
                }
              },
              myLocationEnabled: true,        // blue dot = your location
              myLocationButtonEnabled: true,
              trafficEnabled: true,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              markers: _markers,              // destination + driver markers
              polylines: _polylines,          // route polyline
              onTap: (_) => _openDestinationSheet(), // tap map to open app drawer
            ),
          ),

          // Location loading toast
          if (_loadingLocation)
            const Positioned(
              top: 100,
              left: 0,
              right: 0,
              child: Center(
                child: Card(
                  elevation: 4,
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
                        Text('Getting current location...'),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Top destination search with cancel + drawer opener
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      const Icon(Icons.search, color: Colors.black54),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _destinationController,
                          style: const TextStyle(color: Colors.black),
                          textInputAction: TextInputAction.search,
                          onChanged: _onDestinationChanged,
                          onSubmitted: (_) => _setDestination(),
                          decoration: const InputDecoration(
                            hintText: 'Enter destination',
                            hintStyle: TextStyle(color: Colors.black54),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (showClear)
                        IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () {
                            setState(() {
                              _destinationController.clear();
                              _suggestions.clear();
                            });
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.arrow_upward, color: Colors.black54),
                        tooltip: 'Open options',
                        onPressed: _openDestinationSheet,
                      )
                    ],
                  ),
                ),

                if (_fetchingSuggestions) const SizedBox(height: 6),
                if (_fetchingSuggestions) const LinearProgressIndicator(minHeight: 2),

                if (_suggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.10),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _suggestions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final s = _suggestions[i];
                        return ListTile(
                          leading: const Icon(Icons.place_outlined),
                          title: Text(s['desc'] ?? '', style: const TextStyle(color: Colors.black)),
                          onTap: () => _selectSuggestion(s),
                        );
                      },
                    ),
                  ),

                if (_drivers.isNotEmpty) const SizedBox(height: 8),
                if (_drivers.isNotEmpty)
                  GestureDetector(
                    onTap: _openDestinationSheet, // tap to pop up app drawer
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_taxi, color: Colors.green),
                          const SizedBox(width: 8),
                          Text('${_drivers.length} drivers nearby (tap to choose)'),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // On-screen FAB to open drawer
          Positioned(
            right: 16,
            bottom: 24,
            child: FloatingActionButton(
              onPressed: _openDestinationSheet,
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              child: const Icon(Icons.arrow_upward),
            ),
          ),
        ],
      ),
    );
  }

  // --- UI pieces ---
  Widget _buildLocationRow({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    Color? subtitleColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(color: subtitleColor ?? Colors.grey[700]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleOption({
    required String carImage,
    required String name,
    required String description,
    required String price,
    required bool isSelected,
  }) {
    Widget imageWidget;
    if (carImage.startsWith('http')) {
      imageWidget = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          carImage,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.directions_car,
            size: 40,
            color: Colors.blueGrey,
          ),
        ),
      );
    } else {
      imageWidget = Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(10),
          image: DecorationImage(
            image: AssetImage(carImage),
            fit: BoxFit.contain,
            onError: (_, __) {},
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected ? Colors.blue[50] : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? Colors.blue : Colors.grey[300]!,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          imageWidget,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(description, style: TextStyle(color: Colors.grey[600])),
              ],
            ),
          ),
          Text(
            price,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------
// In-ride live tracking screen
// ----------------------------
class InRideWaitScreen extends StatefulWidget {
  final LatLng pickupLatLng;
  final LatLng destinationLatLng;
  final String? pickupAddress;
  final String destinationAddress;
  final String googleApiKey;
  final String? bookingId;
  final String? driverName;
  final String? vehicleNumber;

  const InRideWaitScreen({
    super.key,
    required this.pickupLatLng,
    required this.destinationLatLng,
    required this.destinationAddress,
    required this.googleApiKey,
    this.pickupAddress,
    this.bookingId,
    this.driverName,
    this.vehicleNumber,
  });

  @override
  State<InRideWaitScreen> createState() => _InRideWaitScreenState();
}

class _InRideWaitScreenState extends State<InRideWaitScreen> {
  GoogleMapController? _mapController;

  // Map overlays
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};
  static const PolylineId _routePolylineId = PolylineId('ride_route');

  // Live location stream
  StreamSubscription<Position>? _posSub;
  LatLng? _currentLatLng;
  LatLng? _prevLatLng;
  double _currentBearing = 0;

  // Route and trip info
  List<LatLng> _routePoints = [];
  double? _distanceLeftKm;      // remaining
  String? _etaText;             // ETA text
  DateTime _lastDirectionsAt = DateTime.fromMillisecondsSinceEpoch(0);
  final int _directionsCooldownSec = 45;

  // UI state
  bool _following = true;
  bool _loading = true;
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    _setupMarkers();
    _startTracking();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _setupMarkers() {
    _markers.add(
      Marker(
        markerId: const MarkerId('destination'),
        position: widget.destinationLatLng,
        infoWindow: const InfoWindow(title: 'Destination'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
    );
  }

  Future<void> _startTracking() async {
    final hasPermission = await _ensureLocationPermission();
    if (!hasPermission) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission is required to track ride')),
      );
      return;
    }

    // Initial fix
    final first = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    if (!mounted) return;

    _applyPosition(first, initialFix: true);
    await _requestRouteAndEta(from: LatLng(first.latitude, first.longitude));

    // Subscribe to updates
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 5,
      ),
    ).listen((pos) {
      _applyPosition(pos);
      _maybeRefreshRoute();
      _checkArrival();
    }, onError: (_) {});

    setState(() => _loading = false);
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  void _applyPosition(Position pos, {bool initialFix = false}) {
    final latLng = LatLng(pos.latitude, pos.longitude);

    // Bearing from previous point (or sensor)
    double bearing = pos.heading.isFinite && pos.heading > 0 ? pos.heading : _currentBearing;
    if (_prevLatLng != null) {
      bearing = _bearingBetween(_prevLatLng!, latLng);
    }
    _prevLatLng = _currentLatLng;
    _currentLatLng = latLng;
    _currentBearing = bearing;

    // Moving car marker
    _markers
      ..removeWhere((m) => m.markerId.value == 'car')
      ..add(
        Marker(
          markerId: const MarkerId('car'),
          position: latLng,
          rotation: bearing,
          anchor: const Offset(0.5, 0.5),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
      );

    // Follow the car
    if (_following && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: latLng, zoom: 16.5, tilt: 60, bearing: bearing),
        ),
      );
    }

    // Initial fit
    if (initialFix && _mapController != null) {
      _fitToPoints([latLng, widget.destinationLatLng], padding: 80);
    }

    setState(() {});
  }

  // ROUTES API v2 for live ETA
  Future<void> _requestRouteAndEta({required LatLng from}) async {
    try {
      final url = Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes');
      final body = {
        "origin": {
          "location": {
            "latLng": {"latitude": from.latitude, "longitude": from.longitude}
          }
        },
        "destination": {
          "location": {
            "latLng": {"latitude": widget.destinationLatLng.latitude, "longitude": widget.destinationLatLng.longitude}
          }
        },
        "travelMode": "DRIVE",
        "routingPreference": "TRAFFIC_AWARE",
        "computeAlternativeRoutes": false,
        "polylineQuality": "HIGH_QUALITY",
        "units": "METRIC"
      };

      final res = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': widget.googleApiKey,
          'X-Goog-FieldMask': 'routes.polyline.encodedPolyline,routes.legs.distanceMeters,routes.legs.duration'
        },
        body: jsonEncode(body),
      );

      if (res.statusCode != 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not fetch route (${res.statusCode})')),
        );
        return;
      }

      final data = jsonDecode(res.body);
      final routes = (data['routes'] as List?) ?? [];
      if (routes.isEmpty) return;

      final route = routes[0];
      final encoded = route['polyline']?['encodedPolyline'] as String?;
      final legs = (route['legs'] as List?) ?? [];
      final meters = legs.isNotEmpty
          ? ((legs[0]['distanceMeters'] as num?)?.toDouble() ?? 0)
          : 0.0;
      final durationStr = legs.isNotEmpty ? (legs[0]['duration'] as String?) : null;

      if (encoded == null) return;

      final points = _decodePolyline(encoded);

      setState(() {
        _routePoints = points;
        _distanceLeftKm = meters / 1000.0;
        _etaText = _formatDuration(durationStr);

        _polylines
          ..clear()
          ..add(
            Polyline(
              polylineId: _routePolylineId,
              points: points,
              color: Colors.blue,
              width: 7,
              geodesic: true,
              jointType: JointType.round,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              zIndex: 10,
            ),
          );

        _lastDirectionsAt = DateTime.now();
      });

      if (_mapController != null && _routePoints.isNotEmpty && !_following) {
        await _fitToPoints(_routePoints, padding: 70);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Routes error: $e')),
      );
    }
  }

  String _formatDuration(String? duration) {
    if (duration == null) return '';
    final m = RegExp(r'^([\d\.]+)s$').firstMatch(duration);
    double secs = 0;
    if (m != null) {
      secs = double.tryParse(m.group(1)!) ?? 0;
    } else {
      // fallback if already seconds number
      secs = double.tryParse(duration) ?? 0;
    }
    final total = secs.round();
    final h = total ~/ 3600;
    final mnt = (total % 3600) ~/ 60;
    if (h > 0) return '${h} hr ${mnt} min';
    return '$mnt min';
  }

  void _maybeRefreshRoute() {
    if (_currentLatLng == null) return;
    final now = DateTime.now();
    if (now.difference(_lastDirectionsAt).inSeconds < _directionsCooldownSec) return;
    _requestRouteAndEta(from: _currentLatLng!);
  }

  void _checkArrival() {
    if (_currentLatLng == null) return;
    final distM = Geolocator.distanceBetween(
      _currentLatLng!.latitude,
      _currentLatLng!.longitude,
      widget.destinationLatLng.latitude,
      widget.destinationLatLng.longitude,
    );
    if (distM <= 40 && !_arrived) {
      _arrived = true;
      _posSub?.cancel();
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Arrived 🎉'),
          content: const Text('You’ve reached the destination.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _fitToPoints(List<LatLng> points, {double padding = 80}) async {
    if (_mapController == null || points.isEmpty) return;
    double minLat = points.first.latitude, maxLat = points.first.latitude;
    double minLng = points.first.longitude, maxLng = points.first.longitude;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
    await _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, padding));
  }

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

  double _bearingBetween(LatLng start, LatLng end) {
    final lat1 = start.latitude * (math.pi / 180.0);
    final lat2 = end.latitude * (math.pi / 180.0);
    final dLng = (end.longitude - start.longitude) * (math.pi / 180.0);

    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    final brng = math.atan2(y, x);
    return (brng * 180.0 / math.pi + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final sheetHeight = MediaQuery.of(context).size.height * 0.33;

    return Scaffold(
      body: Stack(
        children: [
          // Map
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: widget.pickupLatLng,
                zoom: 14.5,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
                if (_currentLatLng == null) {
                  _fitToPoints([widget.pickupLatLng, widget.destinationLatLng], padding: 80);
                }
              },
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              trafficEnabled: true,
              markers: _markers,
              polylines: _polylines,
              onTap: (_) => setState(() => _following = false),
            ),
          ),

          // Header
          Positioned(
            top: top + 12,
            left: 16,
            right: 16,
            child: _buildHeader(),
          ),

          // Bottom sheet (summary during ride)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: sheetHeight,
            child: _buildBottomSheet(),
          ),

          // Recenter FAB
          Positioned(
            right: 16,
            bottom: sheetHeight + 16,
            child: FloatingActionButton(
              mini: true,
              onPressed: () {
                setState(() => _following = true);
                if (_currentLatLng != null && _mapController != null) {
                  _mapController!.animateCamera(
                    CameraUpdate.newCameraPosition(
                      CameraPosition(
                        target: _currentLatLng!,
                        zoom: 16.5,
                        tilt: 60,
                        bearing: _currentBearing,
                      ),
                    ),
                  );
                }
              },
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              child: const Icon(Icons.my_location),
            ),
          ),

          if (_loading)
            const Positioned.fill(
              child: IgnorePointer(
                ignoring: true,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.navigation, color: Colors.blue),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'On the way to destination',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          if (_etaText != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('ETA $_etaText', style: const TextStyle(color: Colors.blue)),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomSheet() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -6))],
      ),
      child: Column(
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                // Driver / vehicle
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: Colors.blue[100], borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.person, color: Colors.blue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.driverName ?? 'Driver on the way',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Text(
                            widget.vehicleNumber != null ? 'Vehicle: ${widget.vehicleNumber}' : 'Ride in progress',
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                        ],
                      ),
                    ),
                    if (_distanceLeftKm != null)
                      Text(
                        '${_distanceLeftKm!.toStringAsFixed(2)} km',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Locations
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.flag, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.destinationAddress,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (widget.pickupAddress != null && widget.pickupAddress!.isNotEmpty)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.my_location, color: Colors.green),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.pickupAddress!,
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _arrived ? null : _endRideNow,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(_arrived ? 'Completed' : 'End Ride'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.call, color: Colors.white),
                        label: const Text(
                          'Call',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[800],
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _endRideNow() {
    _posSub?.cancel();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('End ride'),
        content: const Text('Do you want to end this ride?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // close dialog
              Navigator.of(context).maybePop(); // exit ride screen
            },
            child: const Text('End'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------
// Payments Page
// ----------------------------
class PaymentsPage extends StatefulWidget {
  final PaymentScreenArgs args;
  const PaymentsPage({super.key, required this.args});

  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

enum PaymentMethod { upi, card, cash }

class _PaymentsPageState extends State<PaymentsPage> {
  PaymentMethod _method = PaymentMethod.upi;
  bool _paying = false;

  Future<void> _processPayment() async {
    setState(() => _paying = true);

    String? bookingId;

    try {
      // Optional: create booking on your backend
      final url = Uri.parse('$kApiBaseUrl/bookings');
      final payload = {
        'vehicleName': widget.args.vehicleName,
        'price': '₹${widget.args.fareAmount.toStringAsFixed(0)}',
        'pickup': {
          'lat': widget.args.pickupLatLng.latitude,
          'lng': widget.args.pickupLatLng.longitude,
          'address': widget.args.pickupAddress,
        },
        'destination': {
          'lat': widget.args.destinationLatLng.latitude,
          'lng': widget.args.destinationLatLng.longitude,
          'address': widget.args.destinationAddress,
        },
        'distanceKm': widget.args.distanceKm,
        'farePerKm': 12.0,
        'paymentMethod': _method.name.toUpperCase(),
        'driver': {
          'name': widget.args.driverName,
          'vehicleName': widget.args.vehicleName,
          'vehicleNumber': widget.args.vehicleNumber,
          'rating': widget.args.driverRating,
          'phone': widget.args.driverPhone,
        },
      };

      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        try {
          final body = jsonDecode(res.body);
          bookingId = body['id']?.toString() ?? body['bookingId']?.toString();
        } catch (_) {}
      } else {
        // If backend not configured, continue to success UX anyway for demo
      }
    } catch (_) {
      // Ignore backend errors for demo UX
    } finally {
      setState(() => _paying = false);
    }

    if (!mounted) return;

    // Show "Done" sheet like booking drawer
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PaymentDoneSheet(amount: widget.args.fareAmount),
    );

    // Navigate to live ride
    final rideArgs = RideScreenArgs(
      pickupLatLng: widget.args.pickupLatLng,
      destinationLatLng: widget.args.destinationLatLng,
      pickupAddress: widget.args.pickupAddress,
      destinationAddress: widget.args.destinationAddress,
      bookingId: bookingId,
      driverName: widget.args.driverName,
      vehicleNumber: widget.args.vehicleNumber,
    );
    Navigator.of(context).pushReplacementNamed(Routes.ride, arguments: rideArgs);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.args;

    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Vehicle + driver details
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ride details', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.directions_car, color: Colors.blue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${a.vehicleName} • ${a.vehicleNumber}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(a.vehicleDesc, style: TextStyle(color: Colors.grey[700])),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.person, color: Colors.green),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.driverName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('${a.driverPhone} • ⭐ ${a.driverRating.toStringAsFixed(1)}', style: TextStyle(color: Colors.grey[700])),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(label: Text('Distance: ${a.distanceKm.toStringAsFixed(2)} km')),
                      Chip(
                        backgroundColor: Colors.blue[50],
                        label: Text(
                          'Fare: ₹${a.fareAmount.toStringAsFixed(0)}',
                          style: const TextStyle(color: Colors.blue),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Payment method
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                RadioListTile<PaymentMethod>(
                  value: PaymentMethod.upi,
                  groupValue: _method,
                  onChanged: (v) => setState(() => _method = v!),
                  title: const Text('UPI'),
                  subtitle: const Text('Google Pay / PhonePe / Paytm'),
                ),
                const Divider(height: 1),
                RadioListTile<PaymentMethod>(
                  value: PaymentMethod.card,
                  groupValue: _method,
                  onChanged: (v) => setState(() => _method = v!),
                  title: const Text('Card'),
                  subtitle: const Text('Credit or debit card'),
                ),
                const Divider(height: 1),
                RadioListTile<PaymentMethod>(
                  value: PaymentMethod.cash,
                  groupValue: _method,
                  onChanged: (v) => setState(() => _method = v!),
                  title: const Text('Cash'),
                  subtitle: const Text('Pay the driver in cash'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Pay button
          ElevatedButton(
            onPressed: _paying ? null : _processPayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue[800],
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: _paying
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(
                    'Pay ₹${a.fareAmount.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PaymentDoneSheet extends StatelessWidget {
  final double amount;
  const _PaymentDoneSheet({required this.amount});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 42, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 14),
              const Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 10),
              const Text('Payment successful', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('Paid ₹${amount.toStringAsFixed(0)}', style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[800],
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Done', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}