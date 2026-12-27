import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../data/models/address_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/api_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/business_config_provider.dart';
import '../../providers/rewards_provider.dart';
import '../../providers/service_provider.dart';
import '../profile/addresses_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../widgets/thulirva_button.dart';
import 'order_success_screen.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  // Submission Guard to completely prevent double-click / duplicate orders
  bool _isSubmitting = false;

  // Delivery Method: 'delivery' or 'pickup'
  String _deliveryMethod = 'delivery';

  // Dynamic Pickup Locations & Settings
  List<dynamic> _pickupLocations = [];
  dynamic _selectedPickupLocation;
  bool _pickupEnabled = false;
  List<dynamic> _serviceableLocations = [];
  dynamic _selectedDeliveryZone;

  // Selected Pickup Slot
  String _selectedPickupSlot = '7:00 AM - 9:00 AM';
  final List<String> _pickupSlots = [
    '7:00 AM - 9:00 AM',
    '9:00 AM - 12:00 PM',
    '12:00 PM - 3:00 PM',
    '3:00 PM - 6:00 PM',
    '6:00 PM - 8:00 PM',
  ];

  // Delivery Schedule / Slots State
  bool _deliveryTimeSelectionEnabled = true;
  String _deliveryMode = 'standard';
  String _selectedDeliverySlotId = 'morning';
  String _selectedDeliverySlotName = 'Morning Delivery';
  String _selectedDeliverySlotTime = '06:00 AM – 07:00 AM';
  String _selectedDeliverySlotDisplay = 'Morning Delivery (06:00 AM – 07:00 AM)';
  String? _selectedDeliveryDateStr;
  List<String> _availableDeliveryDates = [];
  List<Map<String, dynamic>> _availableDeliverySlots = [];

  final TextEditingController _utrController = TextEditingController();
  final TextEditingController _loyaltyPtsController = TextEditingController();
  bool _useWalletBalance = false;
  int _redeemedLoyaltyPoints = 0;
  double _loyaltyDiscountAmount = 0.0;
  File? _paymentProofFile;
  String? _paymentProofBase64;
  final ImagePicker _picker = ImagePicker();
  String _paymentMode = 'UPI';
  bool _isCustomerCodEligible = true;
  String? _customerCodRestrictionReason;

  @override
  void initState() {
    super.initState();
    _fetchDynamicStoresAndLocations();
    _checkCustomerCodEligibility();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(businessConfigProvider.notifier).fetchDeliveryConfig();
      ref.read(rewardsProvider.notifier).fetchSummary();
    });
  }

  Future<void> _checkCustomerCodEligibility() async {
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('cod-status');
      if (res.data != null && res.data['success'] == true) {
        if (mounted) {
          setState(() {
            _isCustomerCodEligible = res.data['eligible'] != false;
            _customerCodRestrictionReason = res.data['reason']?.toString();
            if (!_isCustomerCodEligible && _paymentMode == 'COD') {
              _paymentMode = 'UPI';
            }
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchDynamicStoresAndLocations() async {
    try {
      final api = ref.read(apiClientProvider);
      final locRes = await api.get(ApiEndpoints.pickupLocations);
      final setRes = await api.get('/pickup/settings');
      final delRes = await api.get(ApiEndpoints.deliveryLocations);

      if (mounted) {
        setState(() {
          if (locRes.data is Map && locRes.data['locations'] is List) {
            _pickupLocations = locRes.data['locations'] as List;
            if (_pickupLocations.isNotEmpty) {
              _selectedPickupLocation = _pickupLocations.first;
            }
          }
          if (setRes.data is Map && setRes.data['settings'] is Map) {
            _pickupEnabled = setRes.data['settings']['pickup_enabled'] == true || _pickupLocations.isNotEmpty;
          } else {
            _pickupEnabled = _pickupLocations.isNotEmpty;
          }
          if (delRes.data is Map && delRes.data['locations'] is List) {
            _serviceableLocations = delRes.data['locations'] as List;
            if (_serviceableLocations.isNotEmpty && _selectedDeliveryZone == null) {
              _selectedDeliveryZone = _serviceableLocations.first;
            }
          }
        });
      }

      try {
        final activeSvc = ref.read(activeServiceProvider);
        if (activeSvc == ThulirvaService.meatSeafood) {
          final meatRes = await api.get('/api/meat/config');
          if (mounted && meatRes.data is Map && meatRes.data['success'] == true) {
            final mData = meatRes.data as Map<String, dynamic>;
            final rawSlots = mData['slots'] as List<dynamic>? ?? [];
            final availDates = (mData['available_dates'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
            setState(() {
              _deliveryTimeSelectionEnabled = true;
              _deliveryMode = 'meat_preorder';
              _availableDeliveryDates = availDates;
              if (availDates.isNotEmpty) {
                _selectedDeliveryDateStr = mData['selected_date']?.toString() ?? availDates.first;
              }
              if (rawSlots.isNotEmpty) {
                _availableDeliverySlots = rawSlots.map((s) {
                  final map = Map<String, dynamic>.from(s as Map);
                  map['name'] = map['slot_label'] ?? 'Pre-Order Slot';
                  map['display_text'] = '${map['slot_label']} (${map['remaining_capacity'] ?? 0} left)';
                  return map;
                }).toList();
                final firstOpen = _availableDeliverySlots.firstWhere((s) => s['is_full'] != true, orElse: () => _availableDeliverySlots.first);
                _selectedDeliverySlotId = firstOpen['id']?.toString() ?? '1';
                _selectedDeliverySlotName = firstOpen['name']?.toString() ?? 'Morning Slot';
                _selectedDeliverySlotTime = '${firstOpen['start_time']} – ${firstOpen['end_time']}';
                _selectedDeliverySlotDisplay = firstOpen['display_text']?.toString() ?? _selectedDeliverySlotName;
              }
            });
          }
        } else {
          final slotRes = await api.get('/api/delivery-slots');
          if (mounted && slotRes.data is Map && slotRes.data['success'] == true) {
            final data = slotRes.data as Map<String, dynamic>;
            setState(() {
              _deliveryTimeSelectionEnabled = data['enabled'] != false;
              _deliveryMode = data['mode']?.toString() ?? 'standard';
              final rawSlots = data['slots'] as List<dynamic>? ?? [];
              if (rawSlots.isNotEmpty) {
                _availableDeliverySlots = rawSlots.map((s) => Map<String, dynamic>.from(s as Map)).toList();
                final defaultId = data['default_slot_id']?.toString() ?? _availableDeliverySlots.first['id']?.toString() ?? 'morning';
                final match = _availableDeliverySlots.firstWhere((s) => s['id']?.toString() == defaultId, orElse: () => _availableDeliverySlots.first);
                _selectedDeliverySlotId = match['id']?.toString() ?? 'morning';
                _selectedDeliverySlotName = match['name']?.toString() ?? 'Morning Delivery';
                _selectedDeliverySlotTime = '${match['start_time']} – ${match['end_time']}';
                _selectedDeliverySlotDisplay = match['display_text']?.toString() ?? '$_selectedDeliverySlotName ($_selectedDeliverySlotTime)';
              }
            });
          }
        }
      } catch (_) {}
    } catch (_) {}
  }

  @override
  void dispose() {
    _utrController.dispose();
    super.dispose();
  }

  Future<void> _pickProofImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final ext = picked.path.split('.').last.toLowerCase();
        final mimeType = ext == 'png' ? 'png' : 'jpeg';
        final base64Str = 'data:image/$mimeType;base64,${base64Encode(bytes)}';

        setState(() {
          _paymentProofFile = File(picked.path);
          _paymentProofBase64 = base64Str;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✓ Payment screenshot attached successfully!'),
              backgroundColor: AppColors.forestGreen,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick screenshot: $e'),
            backgroundColor: AppColors.cancelled,
          ),
        );
      }
    }
  }

  void _showProofPickerOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Upload Payment Screenshot',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forestGreen,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Attach the receipt or confirmation screenshot from your UPI app (GPay, PhonePe, Paytm, etc.).',
                  style: TextStyle(fontSize: 12, color: AppColors.textMid),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined, color: AppColors.forestGreen),
                  title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(context);
                    _pickProofImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined, color: AppColors.forestGreen),
                  title: const Text('Take a Photo with Camera', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(context);
                    _pickProofImage(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddressSelectionModal(List<AddressModel> addresses) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Select Delivery Address',
                          style: AppTypography.titleLarge.copyWith(fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AddressesScreen()),
                          );
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.add, size: 16, color: AppColors.forestGreen),
                        label: const Text('Add New', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestGreen)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...addresses.map((a) {
                    final isSelected = ref.watch(addressProvider).selectedAddress?.id == a.id;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.paleGreen : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? AppColors.forestGreen : AppColors.border,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: ListTile(
                        title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${a.address}, ${a.city} - ${a.pincode} • 📞 ${a.phone}'),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle, color: AppColors.forestGreen)
                            : null,
                        onTap: () {
                          ref.read(addressProvider.notifier).selectAddress(a);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handlePlaceOrder() async {
    if (_isSubmitting) return;

    final cartState = ref.read(cartProvider);
    final user = ref.read(authProvider).user;
    final addressState = ref.read(addressProvider);
    final storeSettings = ref.read(settingsProvider);
    final bizConfig = ref.read(businessConfigProvider);
    final isPickupOnlyAdmin = storeSettings.isPickupOnly;
    final isPickup = isPickupOnlyAdmin || _deliveryMethod == 'pickup';

    final hasSubscriptions = cartState.items.any((i) =>
        i.product.category.toLowerCase() == 'subscription' ||
        i.product.id.toString().startsWith('SUB_') ||
        i.product.name.toLowerCase().contains('(30 days plan)') ||
        i.product.name.toLowerCase().contains('subscription plan'));

    if ((hasSubscriptions || !bizConfig.codEnabled || !_isCustomerCodEligible) && _paymentMode == 'COD') {
      _paymentMode = 'UPI';
    }

    final selectedAddr = addressState.selectedAddress ??
        (addressState.addresses.isNotEmpty ? addressState.addresses.first : null);

    if (!isPickup && selectedAddr == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or add a delivery address for home delivery'),
          backgroundColor: AppColors.cancelled,
        ),
      );
      return;
    }

    if (!isPickup && selectedAddr != null && !selectedAddr.isServiceable) {
      // Live re-verify serviceability against central backend before blocking
      bool liveVerified = false;
      String? backendMessage;
      try {
        final api = ref.read(apiClientProvider);
        final activeSvc = ref.read(activeServiceProvider).apiValue;
        final checkRes = await api.post(
          ApiEndpoints.checkServiceability,
          data: {
            'latitude': selectedAddr.latitude,
            'longitude': selectedAddr.longitude,
            'pincode': selectedAddr.pincode,
            'area_name': selectedAddr.area,
            'address': selectedAddr.address,
            'service_type': activeSvc,
          },
        );
        if (checkRes.data != null && checkRes.data['serviceable'] == true) {
          liveVerified = true;
          ref.read(addressProvider.notifier).selectAddress(selectedAddr.copyWith(isServiceable: true));
        } else {
          backendMessage = checkRes.data?['message'];
        }
      } catch (_) {}

      if (!mounted) return;
      if (!liveVerified) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(backendMessage ?? 'Sorry! Thulirva is not available in ${selectedAddr.area.isNotEmpty ? selectedAddr.area : "your area"} yet. Please select an active delivery location or choose Store Pickup.'),
            backgroundColor: AppColors.cancelled,
            duration: const Duration(seconds: 4),
          ),
        );
        return;
      }
    }

    if (!isPickup && !bizConfig.isDeliveryAvailable && !bizConfig.canOrder) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bizConfig.availabilityMessage.isNotEmpty
                ? bizConfig.availabilityMessage
                : 'Delivery is currently unavailable. Please check our next available delivery time.',
          ),
          backgroundColor: AppColors.cancelled,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    final isCod = _paymentMode == 'COD' && !hasSubscriptions && bizConfig.codEnabled && _isCustomerCodEligible;
    final utrText = _utrController.text.trim();

    if (!isCod) {
      if (utrText.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter UPI Transaction ID / UTR Number to verify payment'),
            backgroundColor: AppColors.cancelled,
          ),
        );
        return;
      }

      if (_paymentProofBase64 == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please upload your payment screenshot proof'),
            backgroundColor: AppColors.cancelled,
          ),
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);
    try {
      final contactName = isPickup
        ? (user?.name ?? 'Valued Customer')
        : (selectedAddr?.name ?? user?.name ?? 'Valued Customer');
    final contactPhone = isPickup
        ? (user?.phone ?? storeSettings.storePhone)
        : (selectedAddr?.phone ?? user?.phone ?? storeSettings.storePhone);

    // SEPARATE SUBSCRIPTION ITEMS FROM NORMAL PRODUCT ITEMS
    final subItems = cartState.items.where((i) =>
        i.product.category.toLowerCase() == 'subscription' ||
        i.product.id.toString().startsWith('SUB_') ||
        i.product.name.toLowerCase().contains('(30 days plan)') ||
        i.product.name.toLowerCase().contains('subscription plan')).toList();

    final normalItems = cartState.items.where((i) =>
        i.product.category.toLowerCase() != 'subscription' &&
        !i.product.id.toString().startsWith('SUB_') &&
        !i.product.name.toLowerCase().contains('(30 days plan)') &&
        !i.product.name.toLowerCase().contains('subscription plan')).toList();

    bool subscriptionSuccess = false;

    // Handle Subscriptions via dedicated subscription records
    if (subItems.isNotEmpty) {
      for (final subIt in subItems) {
        final planIdStr = subIt.product.id.toString().replaceFirst('SUB_', '');
        final planId = int.tryParse(planIdStr);
        final subPayload = {
          'user_id': user?.id,
          'customer_name': contactName,
          'customer_phone': contactPhone,
          'customer_email': user?.email ?? '',
          'plan_id': planId,
          'product_id': planId,
          'product_name': subIt.product.name,
          'product_image': subIt.product.fullImageUrl.isNotEmpty ? subIt.product.fullImageUrl : subIt.product.image,
          'time_period': subIt.product.weight.isNotEmpty ? subIt.product.weight : 'Daily Morning (30 Days)',
          'frequency': 'Daily',
          'quantity': subIt.quantity,
          'delivery_slot': isPickup ? _selectedPickupSlot : _selectedDeliverySlotDisplay,
          'price_per_delivery': 44,
          'total_price': subIt.totalPrice,
          'start_date': DateTime.now().add(const Duration(days: 1)).toString().split(' ')[0],
          'address': isPickup ? (_selectedPickupLocation?['address'] ?? storeSettings.storeAddress) : selectedAddr!.address,
          'city': isPickup ? (_selectedPickupLocation?['city'] ?? 'Kanchipuram') : selectedAddr!.city,
          'pincode': isPickup ? (_selectedPickupLocation?['pincode'] ?? '631601') : selectedAddr!.pincode,
          'latitude': !isPickup ? selectedAddr?.latitude : null,
          'longitude': !isPickup ? selectedAddr?.longitude : null,
          'landmark': !isPickup ? selectedAddr?.landmark : null,
          'delivery_instructions': !isPickup ? selectedAddr?.deliveryInstructions : null,
          'payment_method': 'UPI Direct Payment (7904880944@superyes)',
          'transaction_id': utrText,
          'payment_proof': _paymentProofBase64,
          'payment_status': 'Verification Pending',
          'status': 'Pending Approval',
        };
        final ok = await ref.read(subscriptionProvider.notifier).createSubscription(subPayload);
        if (ok) subscriptionSuccess = true;
      }
      await ref.read(subscriptionProvider.notifier).fetchSubscriptions();
    }

    // If there were only subscription items in the cart:
    if (normalItems.isEmpty) {
      if (!mounted) return;
      if (subscriptionSuccess) {
        SystemSound.play(SystemSoundType.alert);
        ref.read(cartProvider.notifier).clearCart();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            backgroundColor: Colors.white,
            title: Row(
              children: const [
                Icon(Icons.check_circle, color: AppColors.forestGreen, size: 26),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Subscription Placed!',
                    style: TextStyle(color: AppColors.forestGreen, fontWeight: FontWeight.w800, fontSize: 18),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: const Text(
              'Your milk subscription purchase has been submitted successfully.\n\nOur team is verifying your payment reference. Once verified, your doorstep morning deliveries will be active!',
              style: TextStyle(fontSize: 13.5, color: Color(0xFF333333), height: 1.4),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionsScreen(initialTabIndex: 1),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.forestGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                child: const Text('View My Subscriptions', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
      } else {
        final error = ref.read(subscriptionProvider).errorMessage ?? 'Subscription purchase failed';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.cancelled),
        );
      }
      return;
    }

    // Normal product order checkout
    final normalSubtotal = normalItems.fold<double>(0.0, (sum, i) => sum + i.totalPrice);
    final isFreeDelivery = !cartState.deliveryChargesEnabled || normalSubtotal >= cartState.freeDeliveryThreshold;
    final deliveryFee = isPickup ? 0.0 : (isFreeDelivery ? 0.0 : cartState.deliveryCharge);
    final tipAmount = cartState.tipAmount;
    final rewardsState = ref.read(rewardsProvider);
    final preRewardTotal = (normalSubtotal - cartState.discountAmount + deliveryFee + tipAmount).clamp(0.0, double.infinity);
    final afterLoyalty = (preRewardTotal - _loyaltyDiscountAmount).clamp(0.0, double.infinity);
    final walletToUse = _useWalletBalance ? rewardsState.walletBalance.clamp(0.0, afterLoyalty) : 0.0;
    final calculatedGrandTotal = (afterLoyalty - walletToUse).clamp(0.0, double.infinity);

    final bizConfig = ref.read(businessConfigProvider);
    final activeUpiId = bizConfig.upiId.isNotEmpty ? bizConfig.upiId : '7904880944@superyes';

    final payload = {
      'user_id': user?.id,
      'customer_name': contactName,
      'customer_phone': contactPhone,
      'customer_email': user?.email ?? '',
      'delivery_type': isPickup ? 'pickup' : 'delivery',
      'order_type': isPickup ? 'pickup' : 'delivery',
      'is_pickup': isPickup,
      'is_prepaid_pickup': isPickup && !isCod,
      'delivery_zone': isPickup ? null : (_selectedDeliveryZone is Map ? _selectedDeliveryZone['name'] : _selectedDeliveryZone?.toString()),
      'pickup_location_id': _selectedPickupLocation?['id'] ?? 1,
      'pickup_location_name': _selectedPickupLocation?['name'] ?? storeSettings.storeName,
      'pickup_slot': isPickup ? _selectedPickupSlot : null,
      'delivery_slot': isPickup ? _selectedPickupSlot : _selectedDeliverySlotDisplay,
      'delivery_slot_id': isPickup ? 'pickup' : _selectedDeliverySlotId,
      'delivery_start_time': isPickup ? _selectedPickupSlot.split('-').first.trim() : _selectedDeliverySlotTime.split('–').first.trim(),
      'delivery_end_time': isPickup ? _selectedPickupSlot.split('-').last.trim() : _selectedDeliverySlotTime.split('–').last.trim(),
      'address': isPickup ? (_selectedPickupLocation?['address'] ?? storeSettings.storeAddress) : selectedAddr!.address,
      'city': isPickup ? (_selectedPickupLocation?['city'] ?? 'Kanchipuram') : selectedAddr!.city,
      'state': isPickup ? 'Tamil Nadu' : selectedAddr!.state,
      'pincode': isPickup ? (_selectedPickupLocation?['pincode'] ?? '631601') : selectedAddr!.pincode,
      'latitude': !isPickup ? selectedAddr?.latitude : null,
      'longitude': !isPickup ? selectedAddr?.longitude : null,
      'landmark': !isPickup ? selectedAddr?.landmark : null,
      'delivery_instructions': !isPickup ? selectedAddr?.deliveryInstructions : null,
      'items': normalItems.map((i) => {
        'id': i.product.id,
        'name': i.product.name,
        'price': i.unitPrice,
        'quantity': i.quantity,
        'weight': i.selectedVariant ?? i.product.weight,
        'total': i.totalPrice,
      }).toList(),
      'subtotal': normalSubtotal,
      'delivery_charge': deliveryFee,
      'discount_amount': cartState.discountAmount,
      'promo_code': cartState.appliedCouponCode,
      'redeem_loyalty_points': _redeemedLoyaltyPoints,
      'use_wallet_amount': walletToUse,
      'tip_amount': tipAmount,
      'tipAmount': tipAmount,
      'total': calculatedGrandTotal,
      'total_price': calculatedGrandTotal,
      'payment_method': isCod ? 'Cash on Delivery (COD)' : 'UPI QR ($activeUpiId)',
      'transaction_id': isCod ? 'COD' : utrText,
      'payment_proof': isCod ? null : _paymentProofBase64,
      'payment_status': isCod ? 'PENDING' : 'Verification Pending',
      'order_status': 'pending',
      'service_type': ref.read(activeServiceProvider).apiValue,
      if (ref.read(activeServiceProvider) == ThulirvaService.meatSeafood) ...{
        'scheduled_delivery_date': _selectedDeliveryDateStr,
        'scheduled_slot_id': int.tryParse(_selectedDeliverySlotId) ?? 1,
        'scheduled_slot_label': _selectedDeliverySlotName,
      },
    };

    final order = await ref.read(orderProvider.notifier).placeOrder(payload);

    if (!mounted) return;

    if (order != null) {
      SystemSound.play(SystemSoundType.alert);
      ref.read(cartProvider.notifier).clearCart();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OrderSuccessScreen(order: order),
        ),
      );
    } else {
      final error = ref.read(orderProvider).errorMessage ?? 'Order creation failed';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppColors.cancelled,
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() => _isSubmitting = false);
    }
  }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final addressState = ref.watch(addressProvider);
    final orderState = ref.watch(orderProvider);
    final subState = ref.watch(subscriptionProvider);
    final storeSettings = ref.watch(settingsProvider);
    final bizConfig = ref.watch(businessConfigProvider);
    final isPickupOnlyAdmin = storeSettings.isPickupOnly;
    final isPickup = isPickupOnlyAdmin || _deliveryMethod == 'pickup';

    final hasSubscriptions = cartState.items.any((i) =>
        i.product.category.toLowerCase() == 'subscription' ||
        i.product.id.toString().startsWith('SUB_') ||
        i.product.name.toLowerCase().contains('(30 days plan)') ||
        i.product.name.toLowerCase().contains('subscription plan'));

    if ((hasSubscriptions || !bizConfig.codEnabled || !_isCustomerCodEligible) && _paymentMode == 'COD') {
      _paymentMode = 'UPI';
    }

    final selectedAddr = addressState.selectedAddress ??
        (addressState.addresses.isNotEmpty ? addressState.addresses.first : null);

    final deliveryFee = isPickup ? 0.0 : cartState.deliveryCharge;
    final calculatedGrandTotal = cartState.subtotal - cartState.discountAmount + deliveryFee + cartState.tipAmount;

    final activeSvc = ref.watch(activeServiceProvider);
    final isKc = activeSvc.isKc;

    return Scaffold(
      backgroundColor: activeSvc.canvasColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: activeSvc.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isKc ? 'Kari & Catch Pre-Order' : 'Checkout',
          style: TextStyle(
            color: activeSvc.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
        backgroundColor: activeSvc.headerColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Delivery Availability / Advance Ordering Alert Banner
                  if (!isPickup && (!bizConfig.isDeliveryAvailable || bizConfig.isAdvanceOrder)) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: bizConfig.canOrder ? const Color(0xFFEFF6FF) : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: bizConfig.canOrder ? const Color(0xFFBFDBFE) : const Color(0xFFFECACA),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            bizConfig.canOrder ? Icons.schedule_rounded : Icons.info_outline_rounded,
                            color: bizConfig.canOrder ? const Color(0xFF1D4ED8) : const Color(0xFFDC2626),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              bizConfig.availabilityMessage.isNotEmpty
                                  ? bizConfig.availabilityMessage
                                  : (bizConfig.canOrder
                                      ? 'Advance orders active! Check your scheduled delivery slot.'
                                      : 'Delivery is currently unavailable. Please check our next available delivery time.'),
                              style: TextStyle(
                                color: bizConfig.canOrder ? const Color(0xFF1E40AF) : const Color(0xFFB91C1C),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 1. DELIVERY METHOD SELECTOR (Home Delivery vs Self Pickup)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5EDE2)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.local_shipping_outlined, color: AppColors.forestGreen, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Delivery Method',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.forestGreen,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        if (isPickupOnlyAdmin) ...[
                          // Store Pickup Mode Forced by Admin Notice
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF7EB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.forestGreen, width: 1.2),
                            ),
                            child: Row(
                              children: const [
                                Text('🏪', style: TextStyle(fontSize: 20)),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'STORE PICKUP ONLY: Doorstep delivery is temporarily paused. Orders are packed for Farm Store Self Pickup.',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.forestGreen),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (_pickupEnabled && _pickupLocations.isNotEmpty) ...[
                          // Selectable 2-Option Cards (Home Delivery & Self Pickup)
                          Row(
                            children: [
                              // Home Delivery Card
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _deliveryMethod = 'delivery'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _deliveryMethod == 'delivery' ? const Color(0xFFEDF7EB) : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _deliveryMethod == 'delivery' ? AppColors.forestGreen : const Color(0xFFE0E0E0),
                                        width: _deliveryMethod == 'delivery' ? 1.8 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              _deliveryMethod == 'delivery' ? Icons.radio_button_checked : Icons.radio_button_off,
                                              size: 18,
                                              color: _deliveryMethod == 'delivery' ? AppColors.forestGreen : Colors.grey,
                                            ),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'Home Delivery',
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'Delivered to saved address',
                                          style: TextStyle(fontSize: 11, color: Color(0xFF6E8072)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Self Pickup Card
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _deliveryMethod = 'pickup'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: _deliveryMethod == 'pickup' ? const Color(0xFFEDF7EB) : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _deliveryMethod == 'pickup' ? AppColors.forestGreen : const Color(0xFFE0E0E0),
                                        width: _deliveryMethod == 'pickup' ? 1.8 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              _deliveryMethod == 'pickup' ? Icons.radio_button_checked : Icons.radio_button_off,
                                              size: 18,
                                              color: _deliveryMethod == 'pickup' ? AppColors.forestGreen : Colors.grey,
                                            ),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'Self Pickup',
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'Collect at farm store (FREE)',
                                          style: TextStyle(fontSize: 11, color: Color(0xFF2E7D32), fontWeight: FontWeight.w700),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          // When Pickup is disabled by admin, only Doorstep Delivery is shown
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF7EB),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFD6E6D3)),
                            ),
                            child: Row(
                              children: const [
                                Icon(Icons.local_shipping_outlined, color: AppColors.forestGreen, size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Doorstep Delivery Available across Chennai & Kanchipuram zones.',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.forestGreen),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. LOCATION / ADDRESS SECTION
                  if (isPickup) ...[
                    // Dynamic Store Self-Pickup Information Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFD6E6D3), width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Text('🏪', style: TextStyle(fontSize: 20)),
                              SizedBox(width: 8),
                              Text(
                                'Select Pickup Store & Timings',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Dynamic Store Selector Dropdown
                          if (_pickupLocations.isNotEmpty) ...[
                            const Text(
                              'Choose Pickup Location *',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF7EE),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<dynamic>(
                                  isExpanded: true,
                                  value: _selectedPickupLocation ?? _pickupLocations.first,
                                  items: _pickupLocations.map((loc) {
                                    final name = loc['name'] ?? 'Store';
                                    final city = loc['city'] ?? '';
                                    return DropdownMenuItem<dynamic>(
                                      value: loc,
                                      child: Text(
                                        city.isNotEmpty ? '$name ($city)' : name,
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedPickupLocation = val);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Selected Store Details Card
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9FAF8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE5EDE2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedPickupLocation?['name'] ?? storeSettings.storeName,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.forestGreen),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_selectedPickupLocation?['address'] ?? storeSettings.storeAddress}, ${_selectedPickupLocation?['city'] ?? 'Kanchipuram'} - ${_selectedPickupLocation?['pincode'] ?? '631601'}',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF4A5D4E), height: 1.3),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 14, color: AppColors.forestGreen),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Hours: ${_selectedPickupLocation?['timings'] ?? storeSettings.storeTimings}',
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF4A5D4E)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.phone_outlined, size: 14, color: AppColors.forestGreen),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Contact: ${_selectedPickupLocation?['phone'] ?? storeSettings.storePhone}',
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF4A5D4E)),
                                    ),
                                  ],
                                ),
                                if ((_selectedPickupLocation?['instructions'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.info_outline, size: 14, color: Color(0xFF55705C)),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          '${_selectedPickupLocation['instructions']}',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF55705C), fontStyle: FontStyle.italic),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Select Pickup Time Slot
                          const Text(
                            'Select Pickup Time Slot *',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAF7EE),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _selectedPickupSlot,
                                items: _pickupSlots.map((slot) {
                                  return DropdownMenuItem<String>(
                                    value: slot,
                                    child: Row(
                                      children: [
                                        const Icon(Icons.schedule, size: 16, color: AppColors.forestGreen),
                                        const SizedBox(width: 8),
                                        Text(slot, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedPickupSlot = val);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F7F2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Icon(Icons.info_outline, size: 14, color: Color(0xFF55705C)),
                                SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Instructions: Show your Order reference ID or phone number at the counter when you arrive.',
                                    style: TextStyle(fontSize: 11, color: Color(0xFF55705C)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Doorstep Delivery Address Card + Serviceable Locations
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE5EDE2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: const [
                                    Icon(Icons.location_on, color: AppColors.forestGreen, size: 20),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Delivery Address',
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (addressState.addresses.isNotEmpty)
                                TextButton(
                                  onPressed: () => _showAddressSelectionModal(addressState.addresses),
                                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), visualDensity: VisualDensity.compact),
                                  child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestGreen)),
                                )
                              else
                                TextButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const AddressesScreen()),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Add Address'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (selectedAddr != null) ...[
                            Text(selectedAddr.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(
                              '${selectedAddr.address}, ${selectedAddr.city}, ${selectedAddr.state} - ${selectedAddr.pincode}',
                              style: const TextStyle(color: Color(0xFF5A6D5E), fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text('📞 ${selectedAddr.phone}', style: const TextStyle(color: Color(0xFF8A9A8C), fontSize: 11.5)),
                          ] else ...[
                            const Text(
                              'No address selected. Tap "+ Add Address" to provide doorstep delivery details.',
                              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                            ),
                          ],

                          // Serviceable Delivery Locations & Zone Selection Dropdown
                          if (_serviceableLocations.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF7EE),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE5EDE2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: const [
                                      Icon(Icons.location_city, size: 15, color: AppColors.forestGreen),
                                      SizedBox(width: 6),
                                      Text(
                                        'Select Delivery Zone *',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  DropdownButtonFormField<dynamic>(
                                    initialValue: _selectedDeliveryZone ?? _serviceableLocations.first,
                                    decoration: InputDecoration(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE5EDE2))),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE5EDE2))),
                                    ),
                                    isExpanded: true,
                                    items: _serviceableLocations.map((loc) {
                                      final name = loc is Map ? (loc['name'] ?? 'Zone') : loc.toString();
                                      final city = loc is Map ? (loc['city'] ?? '') : '';
                                      final label = city.toString().isNotEmpty ? '$name, $city' : name;
                                      return DropdownMenuItem<dynamic>(
                                        value: loc,
                                        child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.forestGreen)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) setState(() => _selectedDeliveryZone = val);
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: const [
                                      Icon(Icons.verified, size: 14, color: AppColors.forestGreen),
                                      SizedBox(width: 6),
                                      Text(
                                        'Delivering Daily Across Key Zones:',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: _serviceableLocations.take(8).map((l) {
                                      final name = l is Map ? (l['name'] ?? '') : l.toString();
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFD6E6D3)),
                                        ),
                                        child: Text(
                                          name,
                                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.forestGreen),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (!isPickup) ...[
                    const SizedBox(height: 14),
                    _buildDeliverySlotSelector(),
                  ],
                  const SizedBox(height: 14),

                  // 3. PAYMENT METHOD SECTION: ONLY MERCHANT UPI QR GATEWAY
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5EDE2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.payment_rounded, color: AppColors.forestGreen, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Payment Method',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Payment Mode Selector (UPI vs COD)
                        RadioGroup<String>(
                          groupValue: _paymentMode,
                          onChanged: (val) {
                            if (val != null) {
                              if (val == 'COD' && (hasSubscriptions || !bizConfig.codEnabled)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      hasSubscriptions
                                          ? 'Milk Subscriptions require 100% online advance payment via UPI.'
                                          : 'Cash on Delivery is temporarily disabled storewide. Please pay online via UPI.',
                                    ),
                                    backgroundColor: const Color(0xFFB45309),
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                                return;
                              }
                              setState(() => _paymentMode = val);
                            }
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Option 1: Instant Online Payment via UPI
                              InkWell(
                                onTap: () => setState(() => _paymentMode = 'UPI'),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _paymentMode == 'UPI' ? const Color(0xFFF0FDF4) : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _paymentMode == 'UPI' ? AppColors.forestGreen : const Color(0xFFE5EDE2),
                                      width: _paymentMode == 'UPI' ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Radio<String>(
                                        value: 'UPI',
                                        activeColor: AppColors.forestGreen,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: const [
                                            Text(
                                              'Instant Online Payment (UPI / QR)',
                                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.forestGreen),
                                            ),
                                            Text(
                                              'Google Pay, PhonePe, Paytm, BHIM, Cred or any UPI app',
                                              style: TextStyle(fontSize: 11, color: Color(0xFF6E8072)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 10),

                              // Option 2: Cash on Delivery (COD)
                              Builder(
                                builder: (context) {
                                  final bool isCodBlocked = hasSubscriptions || !bizConfig.codEnabled || !_isCustomerCodEligible;
                                  return InkWell(
                                    onTap: isCodBlocked
                                        ? () {
                                            String msg = 'Cash on Delivery is currently unavailable.';
                                            if (hasSubscriptions) {
                                              msg = 'Milk Subscriptions require 100% online advance payment via UPI.';
                                            } else if (!_isCustomerCodEligible) {
                                              msg = _customerCodRestrictionReason ?? 'Cash on Delivery is temporarily disabled for your account due to repeated doorstep refusals. Please pay via UPI.';
                                            } else if (!bizConfig.codEnabled) {
                                              msg = 'Cash on Delivery is temporarily disabled storewide. Please pay online via UPI.';
                                            }
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(msg),
                                                backgroundColor: const Color(0xFFB45309),
                                                duration: const Duration(seconds: 4),
                                              ),
                                            );
                                          }
                                        : () => setState(() => _paymentMode = 'COD'),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: _paymentMode == 'COD' ? const Color(0xFFFFFBEB) : Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _paymentMode == 'COD'
                                              ? const Color(0xFFD97706)
                                              : (isCodBlocked ? Colors.grey.shade200 : const Color(0xFFE5EDE2)),
                                          width: _paymentMode == 'COD' ? 1.5 : 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Radio<String>(
                                            value: 'COD',
                                            groupValue: _paymentMode,
                                            onChanged: isCodBlocked ? null : (v) => setState(() => _paymentMode = 'COD'),
                                            activeColor: const Color(0xFFD97706),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      'Cash on Delivery (COD)',
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: 13,
                                                        color: isCodBlocked
                                                            ? Colors.grey
                                                            : const Color(0xFF92400E),
                                                      ),
                                                    ),
                                                    if (isCodBlocked) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: !_isCustomerCodEligible ? const Color(0xFFFEE2E2) : Colors.grey.shade100,
                                                          borderRadius: BorderRadius.circular(4),
                                                        ),
                                                        child: Text(
                                                          !_isCustomerCodEligible ? 'Disabled' : 'Unavailable',
                                                          style: TextStyle(
                                                            fontSize: 9.5,
                                                            color: !_isCustomerCodEligible ? const Color(0xFF991B1B) : Colors.grey,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                Text(
                                                  hasSubscriptions
                                                      ? 'Milk subscriptions require online payment'
                                                      : (!_isCustomerCodEligible
                                                          ? (_customerCodRestrictionReason ?? 'Unavailable due to previous unaccepted deliveries')
                                                          : (!bizConfig.codEnabled
                                                              ? 'Disabled storewide by admin'
                                                              : 'Pay cash to delivery executive at doorstep')),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: isCodBlocked ? Colors.grey : const Color(0xFFB45309),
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
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        if (_paymentMode == 'COD') ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFEF3C7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.payments_rounded, color: Color(0xFFB45309), size: 24),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Cash on Delivery Selected',
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Please keep ₹${calculatedGrandTotal.toStringAsFixed(0)} in cash ready for handover at your doorstep upon delivery.',
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                        // Themed QR Container
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFAF7EE),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE5EDE2)),
                          ),
                          child: Column(
                            children: [
                              // Merchant badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.forestGreen,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  bizConfig.merchantName.isNotEmpty
                                      ? bizConfig.merchantName.toUpperCase()
                                      : 'THULIRVA OFFICIAL MERCHANT',
                                  style: const TextStyle(color: Color(0xFFF7D97B), fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Real Merchant QR Image (Dynamic network or fallback)
                              Container(
                                width: 180,
                                height: 180,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFE5A93C), width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: bizConfig.qrImageUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: ApiEndpoints.resolveImageUrl(bizConfig.qrImageUrl),
                                        fit: BoxFit.contain,
                                        placeholder: (_, __) => const Center(
                                          child: SizedBox(
                                            width: 32,
                                            height: 32,
                                            child: CircularProgressIndicator(color: AppColors.forestGreen, strokeWidth: 2),
                                          ),
                                        ),
                                        errorWidget: (_, __, ___) => Image.asset(
                                          'assets/images/payment_qr.jpg',
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => const Center(
                                            child: Icon(Icons.qr_code, size: 80, color: AppColors.forestGreen),
                                          ),
                                        ),
                                      )
                                    : Image.asset(
                                        'assets/images/payment_qr.jpg',
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Center(
                                          child: Icon(Icons.qr_code, size: 80, color: AppColors.forestGreen),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 12),

                              // UPI ID Box with Copy Button
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFD6E6D3)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('UPI ID: ', style: TextStyle(fontSize: 12, color: Color(0xFF555555), fontWeight: FontWeight.w600)),
                                    Text(
                                      bizConfig.upiId.isNotEmpty ? bizConfig.upiId : '7904880944@superyes',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.forestGreen),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () {
                                        final upi = bizConfig.upiId.isNotEmpty ? bizConfig.upiId : '7904880944@superyes';
                                        Clipboard.setData(ClipboardData(text: upi));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('✓ UPI ID $upi copied!'), duration: const Duration(seconds: 1)),
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.forestGreen,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text('Copy', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Amount Payable: ₹${calculatedGrandTotal.toStringAsFixed(0)}',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.forestGreen),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Required UTR Input
                        const Text(
                          'UPI Transaction ID / UTR Number *',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _utrController,
                          keyboardType: TextInputType.text,
                          decoration: InputDecoration(
                            hintText: 'e.g. 12-digit UTR from payment receipt',
                            hintStyle: const TextStyle(color: Color(0xFF9EAFA3), fontSize: 12.5),
                            filled: true,
                            fillColor: const Color(0xFFFAF7EE),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.border)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.forestGreen, width: 1.5)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Payment Screenshot Upload Section
                        const Text(
                          'Upload Payment Screenshot *',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                        ),
                        const SizedBox(height: 6),

                        if (_paymentProofFile == null) ...[
                          GestureDetector(
                            onTap: _showProofPickerOptions,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF7EE),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFC8DBBF), style: BorderStyle.solid),
                              ),
                              child: Column(
                                children: const [
                                  Icon(Icons.cloud_upload_outlined, color: AppColors.forestGreen, size: 30),
                                  SizedBox(height: 6),
                                  Text('Tap to Select Payment Screenshot', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.forestGreen)),
                                  SizedBox(height: 2),
                                  Text('JPG or PNG receipt from your UPI app', style: TextStyle(color: Color(0xFF7A8B7E), fontSize: 11)),
                                ],
                              ),
                            ),
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF7EB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.forestGreen),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.file(
                                    _paymentProofFile!,
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('✓ Screenshot Attached', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.forestGreen)),
                                      Text(
                                        _paymentProofFile!.path.split(Platform.pathSeparator).last,
                                        style: const TextStyle(fontSize: 11, color: Color(0xFF55705C)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: _showProofPickerOptions,
                                  child: const Text('Replace', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18, color: Colors.red),
                                  onPressed: () {
                                    setState(() {
                                      _paymentProofFile = null;
                                      _paymentProofBase64 = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. ORDER SUMMARY
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5EDE2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order Summary', style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Items (${cartState.totalItemCount})', style: AppTypography.bodySmall),
                            Text('₹${cartState.subtotal.toStringAsFixed(0)}', style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(isPickup ? 'Store Pickup Fee' : 'Delivery Charge', style: AppTypography.bodySmall),
                            Text(
                              deliveryFee == 0 ? 'FREE' : '₹${deliveryFee.toStringAsFixed(0)}',
                              style: TextStyle(
                                color: deliveryFee == 0 ? AppColors.naturalGreen : AppColors.textDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        if (cartState.discountAmount > 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Promo Discount (${cartState.appliedCouponCode})', style: const TextStyle(color: AppColors.naturalGreen, fontSize: 12)),
                              Text('-₹${cartState.discountAmount.toStringAsFixed(0)}', style: const TextStyle(color: AppColors.naturalGreen, fontWeight: FontWeight.w700, fontSize: 12)),
                            ],
                          ),
                        ],
                        if (ref.watch(rewardsProvider).walletBalance > 0 || ref.watch(rewardsProvider).loyaltyPoints > 0) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAF6EA),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFD8BC7A)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (ref.watch(rewardsProvider).walletBalance > 0)
                                  CheckboxListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    value: _useWalletBalance,
                                    onChanged: (v) => setState(() => _useWalletBalance = v ?? false),
                                    title: Text(
                                      'Use Wallet (Avail: ₹${ref.watch(rewardsProvider).walletBalance.toStringAsFixed(2)})',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                                    ),
                                  ),
                                if (ref.watch(rewardsProvider).loyaltyPoints > 0)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _loyaltyPtsController,
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            hintText: 'Redeem pts (Avail: ${ref.watch(rewardsProvider).loyaltyPoints})',
                                            isDense: true,
                                            border: const OutlineInputBorder(),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                                        onPressed: () async {
                                          final pts = int.tryParse(_loyaltyPtsController.text.trim()) ?? 0;
                                          if (pts <= 0) return;
                                          final prev = await ref.read(rewardsProvider.notifier).previewLoyaltyRedeem(pts);
                                          if (!mounted) return;
                                          if (prev['eligible'] == true) {
                                            setState(() {
                                              _redeemedLoyaltyPoints = (prev['points'] as num).toInt();
                                              _loyaltyDiscountAmount = ((prev['discount_amount'] ?? 0) as num).toDouble();
                                            });
                                          } else {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text((prev['reason'] ?? 'Not eligible').toString())),
                                            );
                                          }
                                        },
                                        child: const Text('Apply', style: TextStyle(fontSize: 12)),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                        if (cartState.tipAmount > 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tip for Partner 💚', style: TextStyle(color: Color(0xFF2E7D32), fontSize: 12)),
                              Text('+₹${cartState.tipAmount.toStringAsFixed(0)}', style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.w700, fontSize: 12)),
                            ],
                          ),
                        ],
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Grand Total', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700)),
                            Text('₹${calculatedGrandTotal.toStringAsFixed(0)}', style: AppTypography.price.copyWith(fontSize: 20)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // Bottom Place Order Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.forestGreen.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: ThulirvaButton(
                text: _paymentMode == 'COD'
                    ? 'Confirm COD Order • ₹${calculatedGrandTotal.toStringAsFixed(0)}'
                    : 'Verify & Place Order • ₹${calculatedGrandTotal.toStringAsFixed(0)}',
                isLoading: _isSubmitting || orderState.isPlacingOrder || subState.isSubmitting,
                onPressed: (_isSubmitting || orderState.isPlacingOrder || subState.isSubmitting)
                    ? null
                    : _handlePlaceOrder,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliverySlotSelector() {
    if (!_deliveryTimeSelectionEnabled) {
      return const SizedBox.shrink();
    }

    final isKc = ref.read(activeServiceProvider).isKc;
    final slots = _availableDeliverySlots.isNotEmpty
        ? _availableDeliverySlots
        : (isKc
            ? <Map<String, dynamic>>[]
            : [
                {
                  'id': 'morning',
                  'name': 'Morning Delivery',
                  'start_time': '06:00 AM',
                  'end_time': '07:00 AM',
                  'display_text': 'Morning Delivery (06:00 AM – 07:00 AM)',
                },
                {
                  'id': 'evening',
                  'name': 'Evening Delivery',
                  'start_time': '06:00 PM',
                  'end_time': '07:00 PM',
                  'display_text': 'Evening Delivery (06:00 PM – 07:00 PM)',
                },
              ]);

    final cardColor = isKc ? const Color(0xFF222222) : Colors.white;
    final borderColor = isKc ? const Color(0xFF65512C) : const Color(0xFFE5EDE2);
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final textPrimary = isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen;
    final textMuted = isKc ? const Color(0xFFBDB8AC) : const Color(0xFF6B7280);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, color: accent, size: 20),
              const SizedBox(width: 8),
              Text(
                isKc ? 'Select Pre-Order Date & Slot *' : 'Select Delivery Schedule *',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isKc
                ? 'Choose your preferred fresh cut delivery date and time slot:'
                : 'Choose your preferred delivery time window for this order:',
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
          if (isKc && _availableDeliveryDates.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Delivery Date',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textPrimary),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _availableDeliveryDates.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final d = _availableDeliveryDates[idx];
                  final isSel = _selectedDeliveryDateStr == d;
                  return ChoiceChip(
                    label: Text(d),
                    selected: isSel,
                    onSelected: (_) async {
                      setState(() => _selectedDeliveryDateStr = d);
                      try {
                        final api = ref.read(apiClientProvider);
                        final res = await api.get('/api/meat/config', queryParameters: {'date': d});
                        if (mounted && res.data is Map && res.data['success'] == true) {
                          final rawSlots = res.data['slots'] as List<dynamic>? ?? [];
                          setState(() {
                            _availableDeliverySlots = rawSlots.map((s) {
                              final map = Map<String, dynamic>.from(s as Map);
                              map['name'] = map['slot_label'] ?? 'Pre-Order Slot';
                              map['display_text'] = '${map['slot_label']} (${map['remaining_capacity'] ?? 0} left)';
                              return map;
                            }).toList();
                            if (_availableDeliverySlots.isNotEmpty) {
                              final open = _availableDeliverySlots.firstWhere(
                                (s) => s['is_full'] != true,
                                orElse: () => _availableDeliverySlots.first,
                              );
                              _selectedDeliverySlotId = open['id']?.toString() ?? '1';
                              _selectedDeliverySlotName = open['name']?.toString() ?? 'Slot';
                              _selectedDeliverySlotTime = '${open['start_time']} – ${open['end_time']}';
                              _selectedDeliverySlotDisplay = open['display_text']?.toString() ?? _selectedDeliverySlotName;
                            }
                          });
                        }
                      } catch (_) {}
                    },
                    selectedColor: const Color(0xFFD6A85F),
                    backgroundColor: const Color(0xFF191919),
                    labelStyle: TextStyle(
                      color: isSel ? const Color(0xFF101010) : const Color(0xFFF8F4E9),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide(color: isSel ? const Color(0xFFD6A85F) : const Color(0xFF65512C)),
                    showCheckmark: false,
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_deliveryMode == 'meat_preorder') ...[
            if (slots.isEmpty)
              Text(
                'No pre-order slots available for the selected date.',
                style: TextStyle(fontSize: 12, color: textMuted),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: slots.map((s) {
                  final id = s['id']?.toString() ?? '';
                  final isFull = s['is_full'] == true;
                  final label = s['name']?.toString() ?? s['slot_label']?.toString() ?? 'Slot';
                  final remaining = s['remaining_capacity'];
                  final isSelected = _selectedDeliverySlotId == id && !isFull;

                  return GestureDetector(
                    onTap: isFull
                        ? null
                        : () {
                            setState(() {
                              _selectedDeliverySlotId = id;
                              _selectedDeliverySlotName = label;
                              _selectedDeliverySlotTime = '${s['start_time']} – ${s['end_time']}';
                              _selectedDeliverySlotDisplay = s['display_text']?.toString() ?? label;
                            });
                          },
                    child: Container(
                      width: 152,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                      decoration: BoxDecoration(
                        color: isFull
                            ? const Color(0xFF1A1A1A)
                            : (isSelected ? const Color(0xFF2A2215) : const Color(0xFF191919)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isFull
                              ? Colors.grey.shade800
                              : (isSelected ? const Color(0xFFD6A85F) : const Color(0xFF65512C)),
                          width: isSelected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isFull ? Colors.grey : const Color(0xFFF8F4E9),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isFull
                                ? 'Slot Full'
                                : (remaining != null ? '$remaining slots left' : 'Available'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isFull ? Colors.redAccent : const Color(0xFFD6A85F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          ] else if (_deliveryMode == '24x7') ...[
            DropdownButtonFormField<String>(
              value: slots.any((s) => s['id']?.toString() == _selectedDeliverySlotId)
                  ? _selectedDeliverySlotId
                  : slots.first['id']?.toString(),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                filled: true,
                fillColor: const Color(0xFFF9FDF9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFC8E6C9)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFC8E6C9)),
                ),
              ),
              items: slots.map((s) {
                final id = s['id']?.toString() ?? '';
                final name = s['name']?.toString() ?? id;
                return DropdownMenuItem<String>(
                  value: id,
                  child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  final match = slots.firstWhere((s) => s['id']?.toString() == val, orElse: () => slots.first);
                  setState(() {
                    _selectedDeliverySlotId = val;
                    _selectedDeliverySlotName = match['name']?.toString() ?? val;
                    _selectedDeliverySlotTime = '${match['start_time']} – ${match['end_time']}';
                    _selectedDeliverySlotDisplay = match['display_text']?.toString() ?? '$_selectedDeliverySlotName ($_selectedDeliverySlotTime)';
                  });
                }
              },
            ),
          ] else ...[
            Row(
              children: slots.map((s) {
                final id = s['id']?.toString() ?? '';
                final name = s['name']?.toString() ?? (id == 'morning' ? 'Morning Delivery' : 'Evening Delivery');
                final time = '${s['start_time'] ?? (id == 'morning' ? '06:00 AM' : '06:00 PM')} – ${s['end_time'] ?? (id == 'morning' ? '07:00 AM' : '07:00 PM')}';
                final isSelected = _selectedDeliverySlotId == id;
                final isMorning = id.toLowerCase().contains('morning');

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedDeliverySlotId = id;
                        _selectedDeliverySlotName = name;
                        _selectedDeliverySlotTime = time;
                        _selectedDeliverySlotDisplay = s['display_text']?.toString() ?? '$name ($time)';
                      });
                    },
                    child: Container(
                      margin: EdgeInsets.only(left: id == slots.first['id'] ? 0 : 8),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppColors.forestGreen : const Color(0xFFD1D5DB),
                          width: isSelected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                isMorning ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                                color: isSelected
                                    ? (isMorning ? Colors.amber.shade700 : Colors.indigo.shade700)
                                    : Colors.grey.shade500,
                                size: 20,
                              ),
                              Icon(
                                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                                color: isSelected ? AppColors.forestGreen : Colors.grey.shade400,
                                size: 18,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? AppColors.forestGreen : const Color(0xFF1F2937),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            time,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? const Color(0xFF166534) : const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
