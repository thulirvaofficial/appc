import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/services/routing_service.dart';
import '../../core/utils/customer_bike_marker_generator.dart';
import '../../data/models/order_model.dart';
import '../../providers/order_provider.dart';
import 'widgets/in_app_chat_sheet.dart';

class CustomerLiveTrackingScreen extends ConsumerStatefulWidget {
  final OrderModel initialOrder;

  const CustomerLiveTrackingScreen({
    super.key,
    required this.initialOrder,
  });

  @override
  ConsumerState<CustomerLiveTrackingScreen> createState() => _CustomerLiveTrackingScreenState();
}

class _CustomerLiveTrackingScreenState extends ConsumerState<CustomerLiveTrackingScreen> with TickerProviderStateMixin {
  GoogleMapController? _mapController;
  late OrderModel _order;
  Timer? _telemetryTimer;
  socket_io.Socket? _socket;

  // Camera & Perspective Settings (3D Isometric Master View)
  double _currentHeading = 45.0;
  double _currentTilt = 52.0;
  bool _is3dView = true;
  final bool _trafficEnabled = false;

  // View Mode: Real Google Maps 3D Live Delivery Tracking (Worldwide)
  MapType _currentMapType = MapType.normal;

  // Custom Markers Cache
  BitmapDescriptor? _riderMarker;
  BitmapDescriptor? _hubMarker;
  BitmapDescriptor? _customerMarker;

  // Real Road Network Polyline Coordinates
  List<LatLng> _roadPolylinePoints = [];

  // Central Distribution Hub Coordinates (Valasaravakkam, Chennai - Single Source of Truth)
  static const LatLng _valasaravakkamHubPos = LatLng(13.0403, 80.1723);

  // Smooth Road-Snapping & Movement Animation
  AnimationController? _movementAnimController;
  LatLng? _animatedRiderPos;
  double _animatedHeading = 45.0;
  LatLng? _previousSnappedPos;
  LatLng? _targetSnappedPos;
  double _previousHeading = 45.0;
  double _targetHeading = 45.0;

  // 100-Metre Customer Arrival Geofence state
  bool _hasArrivedAtGeofence = false;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;

    _movementAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(() {
        if (!mounted || _previousSnappedPos == null || _targetSnappedPos == null) return;
        final t = _movementAnimController!.value;
        final curLat = _previousSnappedPos!.latitude +
            t * (_targetSnappedPos!.latitude - _previousSnappedPos!.latitude);
        final curLng = _previousSnappedPos!.longitude +
            t * (_targetSnappedPos!.longitude - _previousSnappedPos!.longitude);

        double diff = (_targetHeading - _previousHeading + 540) % 360 - 180;
        final curHeading = (_previousHeading + t * diff + 360) % 360;

        setState(() {
          _animatedRiderPos = LatLng(curLat, curLng);
          _animatedHeading = curHeading;
        });
      });

    if (_order.partnerLatitude != null && _order.partnerLongitude != null) {
      _updateRiderPosition(
        LatLng(_order.partnerLatitude!, _order.partnerLongitude!),
        _currentHeading,
      );
    }

    _loadCustomMarkers();
    _loadRealRoadRoute();
    _initSocket();
    _startLiveTelemetrySync();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final orderId = _order.id.toString();
        final fresh = await ref.read(orderProvider.notifier).fetchOrderTrackingDetails(orderId);
        if (fresh != null && mounted) {
          setState(() {
            _order = fresh;
          });
          if (fresh.partnerLatitude != null && fresh.partnerLongitude != null) {
            _updateRiderPosition(
              LatLng(fresh.partnerLatitude!, fresh.partnerLongitude!),
              _currentHeading,
            );
          }
          _loadCustomMarkers();
          _loadRealRoadRoute();
        }
      } catch (_) {}
    });

    // Allow both portrait and landscape viewing for 3D live delivery tracking
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    _movementAnimController?.dispose();
    _telemetryTimer?.cancel();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _mapController?.dispose();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  void _initSocket() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }

    try {
      final origin = ApiEndpoints.serverRoot;
      debugPrint('[CustomerTracking] Connecting to socket server: $origin');

      _socket = socket_io.io(
        origin,
        socket_io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .enableAutoConnect()
            .enableReconnection()
            .setReconnectionAttempts(10)
            .setReconnectionDelay(2000)
            .build(),
      );

      _socket!.onConnect((_) {
        debugPrint('[CustomerTracking] Connected to socket server');
        _joinTrackingRooms();
      });

      _socket!.onReconnect((_) {
        debugPrint('[CustomerTracking] Reconnected to socket server');
        _joinTrackingRooms();
      });

      void handleLocationEvent(dynamic data) {
        if (!mounted || data is! Map) return;
        final lat = double.tryParse(data['latitude']?.toString() ?? '');
        final lng = double.tryParse(data['longitude']?.toString() ?? '');
        final heading = double.tryParse(data['heading']?.toString() ?? '') ?? _currentHeading;

        if (lat != null && lng != null) {
          _updateRiderPosition(LatLng(lat, lng), heading);

          setState(() {
            _order = _order.copyWith(
              partnerLatitude: lat,
              partnerLongitude: lng,
            );
          });

          _loadCustomMarkers();

          if (_is3dView && _mapController != null) {
            _mapController!.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: _animatedRiderPos ?? LatLng(lat, lng),
                  zoom: 17.5,
                  tilt: _currentTilt,
                  bearing: _animatedHeading,
                ),
              ),
            );
          }
        }
      }

      _socket!.on('delivery:location_updated', handleLocationEvent);
      _socket!.on('delivery:location:update', handleLocationEvent);
      _socket!.on('partner:location:updated', handleLocationEvent);

      void handleArrivalGeofence(dynamic data) {
        if (!mounted) return;
        setState(() {
          _hasArrivedAtGeofence = true;
        });
      }

      _socket!.on('order:geofence_arrival', handleArrivalGeofence);
      _socket!.on('customer:geofence_arrival', handleArrivalGeofence);

      void handleStatusEvent(dynamic data) {
        if (!mounted || data is! Map) return;
        final newStatus = data['status']?.toString() ?? data['order_status']?.toString();
        if (newStatus != null && newStatus.isNotEmpty) {
          setState(() {
            _order = _order.copyWith(orderStatus: newStatus);
          });
          if (newStatus.toLowerCase() == 'delivered') {
            _telemetryTimer?.cancel();
          }
        }
      }

      _socket!.on('order:status_updated', handleStatusEvent);
      _socket!.on('order:status', handleStatusEvent);
      _socket!.on('delivery:in_transit', (_) => handleStatusEvent({'status': 'out_for_delivery'}));
      _socket!.on('delivery:delivered', (_) => handleStatusEvent({'status': 'delivered'}));
    } catch (e) {
      debugPrint('[CustomerTracking] Socket init error: $e');
    }
  }

  void _joinTrackingRooms() {
    if (_socket != null && _socket!.connected) {
      final orderId = _order.id.toString();
      _socket!.emit('join:order', {'orderId': orderId});
      if (_order.userId != null) {
        _socket!.emit('join:customer', {'userId': _order.userId.toString()});
      }
      debugPrint('[CustomerTracking] Joined room order_$orderId');
    }
  }

  void _toggleOrientation() {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
    if (isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeRight,
        DeviceOrientation.landscapeLeft,
      ]);
    }
  }

  MapEntry<LatLng, double> _snapPointToRoad(LatLng point) {
    if (_roadPolylinePoints.isEmpty) {
      return MapEntry(point, _currentHeading);
    }
    if (_roadPolylinePoints.length == 1) {
      return MapEntry(_roadPolylinePoints.first, _currentHeading);
    }

    double minDistance = double.infinity;
    LatLng closestPoint = point;
    double roadHeading = _currentHeading;

    for (int i = 0; i < _roadPolylinePoints.length - 1; i++) {
      final a = _roadPolylinePoints[i];
      final b = _roadPolylinePoints[i + 1];

      final dx = b.longitude - a.longitude;
      final dy = b.latitude - a.latitude;
      final lengthSq = dx * dx + dy * dy;

      LatLng proj;
      if (lengthSq < 1e-12) {
        proj = a;
      } else {
        final t = (((point.longitude - a.longitude) * dx +
                    (point.latitude - a.latitude) * dy) /
                lengthSq)
            .clamp(0.0, 1.0);
        proj = LatLng(a.latitude + t * dy, a.longitude + t * dx);
      }

      final dist = _calculateDistanceKm(point, proj);
      if (dist < minDistance) {
        minDistance = dist;
        closestPoint = proj;
        if (dx.abs() > 1e-7 || dy.abs() > 1e-7) {
          final rad = math.atan2(dx, dy);
          roadHeading = (rad * 180 / math.pi + 360) % 360;
        }
      }
    }

    // Within 150m buffer, snap to road polyline
    if (minDistance <= 0.15) {
      return MapEntry(closestPoint, roadHeading);
    }
    return MapEntry(point, roadHeading);
  }

  void _updateRiderPosition(LatLng rawPos, double? reportedHeading) {
    final snapped = _snapPointToRoad(rawPos);
    final targetPos = snapped.key;
    final heading = (reportedHeading != null && reportedHeading > 0)
        ? reportedHeading
        : snapped.value;

    final customerPos = _resolvedCustomerPos;
    final distToCustomerKm = _calculateDistanceKm(targetPos, customerPos);
    if (distToCustomerKm <= 0.10) {
      _hasArrivedAtGeofence = true;
    }

    if (_animatedRiderPos == null) {
      _animatedRiderPos = targetPos;
      _previousSnappedPos = targetPos;
      _targetSnappedPos = targetPos;
      _previousHeading = heading;
      _targetHeading = heading;
      _animatedHeading = heading;
      _currentHeading = heading;
      if (mounted) setState(() {});
      return;
    }

    _previousSnappedPos = _animatedRiderPos;
    _targetSnappedPos = targetPos;
    _previousHeading = _animatedHeading;
    _targetHeading = heading;
    _currentHeading = heading;

    _movementAnimController?.stop();
    _movementAnimController?.reset();
    _movementAnimController?.forward();
  }

  Future<void> _loadCustomMarkers() async {
    try {
      final customerArea = (_order.city.isNotEmpty
              ? _order.city
              : (_order.address.isNotEmpty ? _order.address.split(',').first : 'Delivery Location'))
          .trim();

      final rider = await CustomerBikeMarkerGenerator.getRiderMarker(
        heading: _animatedHeading,
        isMoving: _order.orderStatus.toLowerCase() == 'out_for_delivery' ||
            _order.orderStatus.toLowerCase() == 'in_transit' ||
            _order.orderStatus.toLowerCase() == 'picked_up',
      );
      final hub = await CustomerBikeMarkerGenerator.getHubPin(name: 'Thulirva Central Hub');
      final customer = await CustomerBikeMarkerGenerator.getCustomerPin(area: customerArea);

      if (mounted) {
        setState(() {
          _riderMarker = rider;
          _hubMarker = hub;
          _customerMarker = customer;
        });
      }
    } catch (e) {
      debugPrint('[CustomerTracking] Error loading markers: $e');
    }
  }

  Future<void> _loadRealRoadRoute() async {
    try {
      final points = await RoutingService.getRealRoadPath(
        origin: _valasaravakkamHubPos,
        destination: _resolvedCustomerPos,
        rider: _resolvedRiderPos,
      );
      if (mounted && points.isNotEmpty) {
        setState(() {
          _roadPolylinePoints = points;
        });
        if (_resolvedRiderPos != null) {
          _updateRiderPosition(_resolvedRiderPos!, _currentHeading);
        }
      }
    } catch (e) {
      debugPrint('[CustomerTracking] Error loading real road route: $e');
    }
  }

  void _startLiveTelemetrySync() {
    // 3.5-second polling for real-time GPS telemetry from centralized backend
    _telemetryTimer = Timer.periodic(const Duration(milliseconds: 3500), (_) async {
      try {
        final orderId = _order.id.toString();
        final freshOrder = await ref.read(orderProvider.notifier).fetchOrderTrackingDetails(orderId);
        if (freshOrder != null && mounted) {
          if (freshOrder.partnerLatitude != null && freshOrder.partnerLongitude != null) {
            _updateRiderPosition(
              LatLng(freshOrder.partnerLatitude!, freshOrder.partnerLongitude!),
              _currentHeading,
            );
          }

          setState(() {
            _order = freshOrder;
          });

          // Smoothly animate camera along with rider in 3D follow mode
          if (_is3dView &&
              _mapController != null &&
              _animatedRiderPos != null) {
            _mapController!.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: _animatedRiderPos!,
                  zoom: 17.5,
                  tilt: _currentTilt,
                  bearing: _animatedHeading,
                ),
              ),
            );
          }
        }
      } catch (_) {}
    });
  }

  LatLng get _resolvedCustomerPos {
    if (_order.latitude != null &&
        _order.longitude != null &&
        _order.latitude! != 0 &&
        _order.longitude! != 0) {
      return LatLng(_order.latitude!, _order.longitude!);
    }
    return _valasaravakkamHubPos;
  }

  LatLng? get _resolvedRiderPos {
    if (_order.partnerLatitude != null &&
        _order.partnerLongitude != null &&
        _order.partnerLatitude! != 0 &&
        _order.partnerLongitude! != 0) {
      return LatLng(_order.partnerLatitude!, _order.partnerLongitude!);
    }
    return null; // Strictly genuine null when partner GPS is not streaming - NO FAKE OFFSETS!
  }

  double _calculateDistanceKm(LatLng p1, LatLng p2) {
    const p = 0.017453292519943295;
    final a = 0.5 - math.cos((p2.latitude - p1.latitude) * p) / 2 +
        math.cos(p1.latitude * p) * math.cos(p2.latitude * p) *
            (1 - math.cos((p2.longitude - p1.longitude) * p)) / 2;
    return 12742 * math.asin(math.sqrt(a));
  }

  Future<void> _callPartner(String? phone) async {
    final raw = (phone != null && phone.trim().isNotEmpty) ? phone : _order.partnerPhone;
    if (raw == null || raw.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Delivery partner phone number not assigned yet'),
            backgroundColor: Color(0xFFD97706),
          ),
        );
      }
      return;
    }
    final clean = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[CustomerTracking] Error launching dialer: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open dialer for $clean: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _openWhatsAppChat(String? phone) async {
    final raw = (phone != null && phone.trim().isNotEmpty) ? phone : _order.partnerPhone;
    if (raw == null || raw.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Delivery partner contact not available yet'),
            backgroundColor: Color(0xFFD97706),
          ),
        );
      }
      return;
    }
    final clean = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final cleanNumber = clean.length == 10 ? '91$clean' : clean;
    final uri = Uri.parse('https://wa.me/$cleanNumber?text=Hello%20Thulirva%20Partner,%20regarding%20my%20order%20#${_order.formattedOrderId}');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('[CustomerTracking] Error launching WhatsApp: $e');
    }
  }

  void _openChatSheet(BuildContext context, String partnerName, String? partnerPhone) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => InAppChatSheet(
        orderId: _order.orderId.toString(),
        partnerName: partnerName,
        partnerPhone: partnerPhone,
        socket: _socket,
        onCall: () => _callPartner(partnerPhone),
      ),
    );
  }

  void _recenterOnRider() {
    if (_mapController == null) return;
    final rider = _animatedRiderPos ?? _resolvedRiderPos;
    if (rider != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: rider,
            zoom: 17.5,
            tilt: _currentTilt,
            bearing: _animatedHeading,
          ),
        ),
      );
    } else {
      _recenterOverview();
    }
  }

  void _recenterOverview() {
    if (_mapController == null) return;
    final customer = _resolvedCustomerPos;
    final rider = _animatedRiderPos ?? _resolvedRiderPos ?? _valasaravakkamHubPos;

    final south = math.min(customer.latitude, rider.latitude);
    final north = math.max(customer.latitude, rider.latitude);
    final west = math.min(customer.longitude, rider.longitude);
    final east = math.max(customer.longitude, rider.longitude);

    final bounds = LatLngBounds(
      southwest: LatLng(south - 0.03, west - 0.03),
      northeast: LatLng(north + 0.03, east + 0.03),
    );

    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 50),
    );
  }

  void _toggle3dPerspective() {
    setState(() {
      _is3dView = !_is3dView;
      _currentTilt = _is3dView ? 52.0 : 0.0;
    });
    if (_mapController != null) {
      final target = _animatedRiderPos ?? _resolvedRiderPos ?? _resolvedCustomerPos;
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: target,
            zoom: _is3dView ? 17.5 : 15.0,
            tilt: _currentTilt,
            bearing: _is3dView ? _animatedHeading : 0.0,
          ),
        ),
      );
    }
  }

  int get _currentStageIndex {
    final s = _order.orderStatus.toLowerCase().replaceAll(' ', '_');
    if (s == 'delivered' || s == 'collected') return 3;
    if (s == 'out_for_delivery' || s == 'in_transit' || s == 'picked_up' || s == 'pickup_confirmed') return 2;
    if (s == 'preparing' || s == 'processing' || s == 'assigned') return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final partner = _order;
    final partnerName = (partner.partnerName != null && partner.partnerName!.trim().isNotEmpty)
        ? partner.partnerName!
        : 'Assigned Partner';
    final partnerPhone = partner.partnerPhone;
    final partnerVehicle = partner.partnerVehicle ?? 'Thulirva Eco-Express';
    final partnerPhoto = partner.partnerPhoto ?? '';
    final rating = partner.partnerRating ?? 5.0;

    final stageIdx = _currentStageIndex;
    final isDelivered = stageIdx >= 3;
    final isOutForDelivery = stageIdx == 2;

    final riderPos = _animatedRiderPos ?? _resolvedRiderPos;
    final customerPos = _resolvedCustomerPos;

    final double distanceKm;
    final int etaMins;
    final String etaSnippet;
    final String statusDisplay;

    if (isDelivered) {
      distanceKm = 0.0;
      etaMins = 0;
      etaSnippet = 'Delivered at Doorstep';
      statusDisplay = 'Delivered Successfully';
    } else if (isOutForDelivery && riderPos != null) {
      distanceKm = _calculateDistanceKm(riderPos, customerPos);
      etaMins = (distanceKm * 1.6).clamp(2, 120).round();
      etaSnippet = 'ETA: $etaMins min (${distanceKm.toStringAsFixed(1)} km)';
      statusDisplay = _hasArrivedAtGeofence || distanceKm <= 0.10
          ? 'Arrived at your location (Within 100m)'
          : 'On the way to your doorstep';
    } else if (isOutForDelivery) {
      distanceKm = _calculateDistanceKm(_valasaravakkamHubPos, customerPos);
      etaMins = (distanceKm * 1.6).round();
      etaSnippet = 'Out for delivery • Connecting GPS';
      statusDisplay = 'Partner en route';
    } else {
      distanceKm = _calculateDistanceKm(_valasaravakkamHubPos, customerPos);
      etaMins = (distanceKm * 1.6).round();
      etaSnippet = 'Order being packed at Central Hub';
      statusDisplay = 'Preparing Order (Valasaravakkam Hub)';
    }

    // 1. Google Map Custom Markers
    final markers = <Marker>{
      // Origin Hub (Shown during preparing and out for delivery)
      if (!isDelivered)
        Marker(
          markerId: const MarkerId('valasaravakkam_hub'),
          position: _valasaravakkamHubPos,
          icon: _hubMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          anchor: const Offset(0.5, 1.0),
          infoWindow: const InfoWindow(
            title: '🌾 Thulirva Central Hub',
            snippet: 'Valasaravakkam Hub, Chennai',
          ),
        ),
      // Destination Customer Doorstep
      Marker(
        markerId: const MarkerId('destination'),
        position: customerPos,
        icon: _customerMarker ?? BitmapDescriptor.defaultMarkerWithHue(
          isDelivered ? BitmapDescriptor.hueGreen : BitmapDescriptor.hueRose,
        ),
        anchor: const Offset(0.5, 1.0),
        infoWindow: InfoWindow(
          title: isDelivered ? '✅ Delivered to Doorstep' : '🏠 Delivery Address',
          snippet: '${_order.address}, ${_order.city}',
        ),
      ),
      // 3D Animated Scooty Rider (Displayed STRICTLY when out for delivery & riderPos != null)
      if (isOutForDelivery && riderPos != null)
        Marker(
          markerId: const MarkerId('scooty_rider'),
          position: riderPos,
          icon: _riderMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          rotation: _animatedHeading,
          flat: true,
          anchor: const Offset(0.5, 0.5),
          infoWindow: InfoWindow(
            title: '🛵 $partnerName (En Route)',
            snippet: etaSnippet,
          ),
        ),
    };

    // 2. Road Network Polylines
    final Set<Polyline> polylines;
    if (isDelivered) {
      polylines = <Polyline>{}; // No polylines once delivered
    } else if (isOutForDelivery) {
      final activeRoute = _roadPolylinePoints.isNotEmpty
          ? _roadPolylinePoints
          : (riderPos != null
              ? [_valasaravakkamHubPos, riderPos, customerPos]
              : [_valasaravakkamHubPos, customerPos]);

      polylines = <Polyline>{
        // Outer Glowing Mint Green Ribbon
        Polyline(
          polylineId: const PolylineId('route_glow'),
          points: activeRoute,
          color: const Color(0x6622C55E),
          width: 11,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
        // Core Emerald Green Road Path
        Polyline(
          polylineId: const PolylineId('route_core'),
          points: activeRoute,
          color: const Color(0xFF00A859),
          width: 5,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
      };
    } else {
      // Preparing stage: simple dotted preview from Hub to Customer
      final previewRoute = _roadPolylinePoints.isNotEmpty
          ? _roadPolylinePoints
          : [_valasaravakkamHubPos, customerPos];
      polylines = <Polyline>{
        Polyline(
          polylineId: const PolylineId('route_preview'),
          points: previewRoute,
          color: const Color(0x7794A3B8),
          width: 4,
          patterns: [PatternItem.dash(12), PatternItem.gap(6)],
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
      };
    }

    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Stack(
        children: [
          // 1. Primary Live Map Engine (Real Google Maps 3D Worldwide)
          Positioned.fill(
            child: GoogleMap(
              mapType: _currentMapType,
              initialCameraPosition: CameraPosition(
                target: riderPos ?? customerPos,
                zoom: riderPos != null ? 17.5 : 14.5,
                tilt: _currentTilt,
                bearing: _animatedHeading,
              ),
              markers: markers,
              polylines: polylines,
              circles: <Circle>{
                Circle(
                  circleId: const CircleId('customer_geofence_100m'),
                  center: customerPos,
                  radius: 100.0,
                  fillColor: const Color(0x284ADE80), // Clean cream/light-green transparent fill
                  strokeColor: const Color(0xFF22C55E), // Visible boundary
                  strokeWidth: 2,
                ),
              },
              trafficEnabled: _trafficEnabled,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: true,
              buildingsEnabled: true,
              onMapCreated: (ctrl) {
                _mapController = ctrl;
                if (riderPos != null) {
                  _recenterOnRider();
                } else {
                  _recenterOverview();
                }
              },
            ),
          ),

          // 2. Floating Top Header & Action Buttons (Unified responsive single Row)
          Positioned(
            top: MediaQuery.of(context).padding.top + (isLandscape ? 6 : 10),
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: _buildTopFloatingHeader()),
                const SizedBox(width: 8),
                _buildTopRightActions(),
              ],
            ),
          ),

          // 3. Geofence 100m Arrival Alert Banner
          if (_hasArrivedAtGeofence && isOutForDelivery)
            Positioned(
              top: MediaQuery.of(context).padding.top + (isLandscape ? 48 : 58),
              left: 16,
              right: 16,
              child: _buildArrivalGeofenceBanner(),
            ),

          // 4. Floating Delivery Partner Card (Pinned to Left Side per Reference Image)
          Positioned(
            top: MediaQuery.of(context).padding.top + (isLandscape ? 52 : (_hasArrivedAtGeofence && isOutForDelivery ? 120 : 68)),
            left: 16,
            width: isLandscape ? 250 : 240,
            child: _buildPartnerInfoCard(
              partnerName: partnerName,
              partnerPhone: partnerPhone,
              partnerVehicle: partnerVehicle,
              partnerPhoto: partnerPhoto,
              rating: rating,
              statusDisplay: statusDisplay,
              etaSnippet: etaSnippet,
              isDelivered: isDelivered,
            ),
          ),

          // 6. Floating Bottom Delivery Progress Timeline (Matching Reference Pill Card)
          Positioned(
            bottom: isLandscape ? 16 : 24,
            left: isLandscape ? 278 : 16,
            right: isLandscape ? 24 : 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_order.deliverySlot != null && _order.deliverySlot!.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFC8E6C9)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.access_time_filled_rounded, size: 14, color: Color(0xFF2E7D32)),
                        const SizedBox(width: 5),
                        Text(
                          'Schedule: ${_order.deliverySlot!}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                        ),
                      ],
                    ),
                  ),
                _buildBottomProgressCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopFloatingHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => Navigator.pop(context),
            child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A), size: 19),
          ),
          const SizedBox(width: 6),
          Image.asset(
            _order.isKcOrder ? 'assets/images/kari_and_catch_logo.png' : 'assets/images/logo/thulirva_brand_logo.png',
            width: 22,
            height: 22,
            errorBuilder: (_, __, ___) => Icon(
              _order.isKcOrder ? Icons.set_meal_outlined : Icons.eco_rounded,
              color: _order.isKcOrder ? const Color(0xFFD6A85F) : const Color(0xFF00A859),
              size: 20,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _order.isKcOrder ? 'Kari & Catch' : 'Thulirva',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _order.isKcOrder ? const Color(0xFFD6A85F) : const Color(0xFF00A859),
                  ),
                ),
                const Text(
                  'Live Delivery Tracking',
                  style: TextStyle(
                    fontSize: 9,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildTopRightActions() {
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLandscape) ...[
          _buildCircularTopBtn(
            icon: Icons.search_rounded,
            tooltip: 'Search',
            onTap: () {},
          ),
          const SizedBox(width: 6),
        ],
        _buildCircularTopBtn(
          icon: isLandscape ? Icons.stay_current_portrait_rounded : Icons.screen_rotation_rounded,
          tooltip: isLandscape ? 'Switch to Portrait' : 'Rotate to Fullscreen Landscape (Reference View)',
          onTap: _toggleOrientation,
        ),
        const SizedBox(width: 6),
        _buildCircularTopBtn(
          icon: Icons.view_in_ar_rounded,
          tooltip: 'Toggle 3D Perspective Tilt',
          onTap: _toggle3dPerspective,
          isActive: _is3dView,
        ),
        const SizedBox(width: 6),
        _buildCircularTopBtn(
          icon: Icons.my_location_rounded,
          tooltip: 'Recenter on 3D Rider',
          onTap: _recenterOnRider,
        ),
        const SizedBox(width: 6),
        _buildCircularTopBtn(
          icon: Icons.layers_outlined,
          tooltip: 'Cycle Map Style (Normal / Satellite / Terrain)',
          onTap: () {
            setState(() {
              if (_currentMapType == MapType.normal) {
                _currentMapType = MapType.hybrid;
              } else if (_currentMapType == MapType.hybrid) {
                _currentMapType = MapType.terrain;
              } else {
                _currentMapType = MapType.normal;
              }
            });
          },
          isActive: _currentMapType != MapType.normal,
        ),
      ],
    );
  }

  Widget _buildCircularTopBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: isActive ? Border.all(color: const Color(0xFF00A859), width: 1.8) : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 17,
            color: isActive ? const Color(0xFF00A859) : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  Widget _buildArrivalGeofenceBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF00A859),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00A859).withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _order.isKcOrder
                      ? 'Your Kari & Catch Partner Has Arrived!'
                      : 'Your Thulirva Delivery Partner Has Arrived!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _order.isKcOrder
                      ? 'Your Kari & Catch order has arrived near your location!'
                      : 'Your Thulirva delivery partner has arrived near your location!',
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              setState(() {
                _hasArrivedAtGeofence = false;
              });
            },
            child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerInfoCard({
    required String partnerName,
    required String? partnerPhone,
    required String partnerVehicle,
    required String partnerPhoto,
    required double rating,
    required String statusDisplay,
    required String etaSnippet,
    bool isDelivered = false,
  }) {
    final photoFullUrl = ApiEndpoints.resolveImageUrl(partnerPhoto);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Avatar + Name & Rating + Subtitle
          Row(
            children: [
              GestureDetector(
                onTap: () => photoFullUrl.isNotEmpty ? _showZoomImageDialog(photoFullUrl) : null,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF00A859),
                    border: Border.all(color: const Color(0xFF00A859), width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: photoFullUrl.isNotEmpty
                      ? Image.network(
                          photoFullUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Center(
                            child: Text(
                              partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'P',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'P',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            partnerName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, size: 11, color: Color(0xFFD97706)),
                              const SizedBox(width: 2),
                              Text(
                                rating.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFFD97706)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      partnerVehicle,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 8),

          // 1. Status
          Row(
            children: [
              Icon(
                isDelivered ? Icons.check_circle_rounded : Icons.two_wheeler_rounded,
                size: 15,
                color: const Color(0xFF00A859),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusDisplay,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDelivered ? const Color(0xFF00A859) : const Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 2. Dynamic Road ETA & Distance
          Row(
            children: [
              Icon(
                isDelivered ? Icons.task_alt_rounded : Icons.access_time_rounded,
                size: 15,
                color: const Color(0xFF00A859),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  etaSnippet,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 3. Call Partner Button (Active phone dialer launch)
          InkWell(
            onTap: isDelivered
                ? () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Order delivered. Contact customer support if you need assistance.'),
                        backgroundColor: Color(0xFF00A859),
                      ),
                    );
                  }
                : () => _callPartner(partnerPhone),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    Icons.phone_rounded,
                    size: 15,
                    color: isDelivered ? const Color(0xFF94A3B8) : const Color(0xFF00A859),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isDelivered ? 'Delivery Completed' : 'Call Partner',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isDelivered ? const Color(0xFF94A3B8) : const Color(0xFF00A859),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),

          // 4. In-App Chat Button (Direct in-app messaging modal, locked if delivered)
          InkWell(
            onTap: isDelivered
                ? null
                : () => _openChatSheet(context, partnerName, partnerPhone),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 15,
                    color: isDelivered ? const Color(0xFF94A3B8) : const Color(0xFF00A859),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isDelivered ? 'Chat Closed (Delivered)' : 'In-App Chat',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isDelivered ? const Color(0xFF94A3B8) : const Color(0xFF00A859),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),

          // 5. WhatsApp Direct Option
          if (!isDelivered)
            InkWell(
              onTap: () => _openWhatsAppChat(partnerPhone),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: const [
                    Icon(Icons.chat_outlined, size: 15, color: Color(0xFF10B981)),
                    SizedBox(width: 8),
                    Text(
                      'WhatsApp',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomProgressCard() {
    final stageIdx = _currentStageIndex;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildProgressStepNode(0, 'Order Confirmed', stageIdx >= 0, stageIdx == 0),
          _buildProgressDivider(stageIdx >= 1),
          _buildProgressStepNode(1, 'Preparing', stageIdx >= 1, stageIdx == 1),
          _buildProgressDivider(stageIdx >= 2),
          _buildProgressStepNode(2, 'Out for Delivery', stageIdx >= 2, stageIdx == 2),
          _buildProgressDivider(stageIdx >= 3),
          _buildProgressStepNode(3, 'Delivered', stageIdx >= 3, stageIdx == 3),
        ],
      ),
    );
  }

  Widget _buildProgressStepNode(int index, String label, bool isReached, bool isCurrent) {
    IconData icon;
    if (index == 0 || index == 1) {
      icon = Icons.check_rounded;
    } else if (index == 2) {
      icon = Icons.delivery_dining_rounded;
    } else {
      icon = Icons.inventory_2_outlined;
    }

    final isCompletedOrActive = isReached;
    final bgColor = isCompletedOrActive ? const Color(0xFF00A859) : const Color(0xFFE2E8F0);
    final iconColor = isCompletedOrActive ? Colors.white : const Color(0xFF94A3B8);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: const Color(0xFF00A859).withValues(alpha: 0.35),
                      blurRadius: 8,
                      spreadRadius: 2,
                    )
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: iconColor, size: index == 2 ? 18 : 16),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: isCompletedOrActive ? FontWeight.w800 : FontWeight.w600,
              color: isCompletedOrActive ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressDivider(bool isActive) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 14),
        color: isActive ? const Color(0xFF00A859) : const Color(0xFFCBD5E1),
      ),
    );
  }

  void _showZoomImageDialog(String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Icon(Icons.person_rounded, size: 64, color: Color(0xFF00A859)),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}
