import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_typography.dart';
import '../../data/models/address_model.dart';
import '../../providers/address_provider.dart';
import '../../providers/service_provider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/thulirva_button.dart';
import '../widgets/thulirva_text_field.dart';

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  static final RegExp _indianPhoneRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _pinRegex = RegExp(r'^\d{6}$');

  Future<void> _showAddEditAddressDialog(
    BuildContext context,
    WidgetRef ref, [
    AddressModel? existing,
  ]) async {
    final svc = ref.read(activeServiceProvider);
    final isKc = svc.isKc;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: svc.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _AddressFormSheet(
        existing: existing,
        service: svc,
        isKc: isKc,
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, AddressModel addr) async {
    final svc = ref.read(activeServiceProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: svc.cardColor,
        title: Text('Delete Address?', style: TextStyle(color: svc.textPrimary, fontWeight: FontWeight.w800)),
        content: Text(
          'Remove "${addr.name}" (${addr.pincode}) from your saved addresses?',
          style: TextStyle(color: svc.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: svc.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.cancelled, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await ref.read(addressProvider.notifier).deleteAddress(addr.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Address removed.' : 'Failed to delete address. Please try again.'),
          backgroundColor: ok ? (svc.isKc ? const Color(0xFF222222) : AppColors.forestGreen) : AppColors.cancelled,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final addrState = ref.watch(addressProvider);
    final addresses = addrState.addresses;
    final selectedId = addrState.selectedAddress?.id;

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        iconTheme: IconThemeData(color: svc.textPrimary),
        title: Text(
          'My Addresses',
          style: AppTypography.displaySmall.copyWith(fontSize: 18, color: svc.textPrimary),
        ),
        backgroundColor: svc.headerColor,
        elevation: 0,
      ),
      body: SafeArea(
        child: addrState.isLoading && addresses.isEmpty
            ? const LoadingIndicator(message: 'Loading saved addresses...')
            : addresses.isEmpty
                ? EmptyStateView(
                    title: 'No Addresses Saved',
                    message: isKc
                        ? 'Add your doorstep delivery address for fresh meat & seafood deliveries.'
                        : 'Add your doorstep delivery address for fresh dairy, produce & grocery deliveries.',
                    emoji: isKc ? '📍' : '🏡',
                    buttonText: '+ Add New Address',
                    onButtonPressed: () => _showAddEditAddressDialog(context, ref),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: addresses.length,
                    itemBuilder: (context, index) {
                      final addr = addresses[index];
                      final isSelected = selectedId != null && selectedId.toString() == addr.id.toString();
                      return InkWell(
                        onTap: () {
                          ref.read(addressProvider.notifier).selectAddress(addr);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Selected "${addr.name}" for delivery.'),
                              duration: const Duration(seconds: 1),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: svc.cardColor,
                            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                            border: Border.all(
                              color: (addr.isDefault || isSelected) ? accent : svc.borderColor,
                              width: (addr.isDefault || isSelected) ? 1.6 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    addr.addressType == 'Work'
                                        ? Icons.work_outline
                                        : (addr.addressType == 'Other' ? Icons.location_on_outlined : Icons.home_outlined),
                                    size: 17,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      addr.name,
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: svc.textPrimary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (addr.addressType.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: svc.borderColor),
                                      ),
                                      child: Text(
                                        addr.addressType.toUpperCase(),
                                        style: TextStyle(color: svc.textSecondary, fontSize: 9.5, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                  if (addr.isDefault) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isKc ? const Color(0xFF2A2215) : AppColors.lightGreenBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'DEFAULT',
                                        style: TextStyle(color: accent, fontSize: 9.5, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                addr.fullAddressString,
                                style: AppTypography.bodySmall.copyWith(color: svc.textSecondary, height: 1.35),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Phone: ${addr.phone}',
                                style: AppTypography.bodySmall.copyWith(color: svc.textSecondary, fontWeight: FontWeight.w600),
                              ),
                              if (addr.deliveryInstructions.trim().isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Note: ${addr.deliveryInstructions}',
                                  style: TextStyle(color: accent, fontSize: 11.5, fontStyle: FontStyle.italic),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 4,
                                children: [
                                  if (!addr.isDefault)
                                    TextButton(
                                      onPressed: () async {
                                        final ok = await ref
                                            .read(addressProvider.notifier)
                                            .updateAddress(addr.copyWith(isDefault: true));
                                        if (context.mounted && !ok) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Could not update default address.'),
                                              backgroundColor: AppColors.cancelled,
                                            ),
                                          );
                                        }
                                      },
                                      child: Text('Set Default', style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
                                    ),
                                  TextButton(
                                    onPressed: () => _showAddEditAddressDialog(context, ref, addr),
                                    child: Text('Edit', style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                                  TextButton(
                                    onPressed: () => _confirmDelete(context, ref, addr),
                                    child: const Text('Delete', style: TextStyle(color: AppColors.cancelled, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
      bottomNavigationBar: addresses.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: svc.headerColor,
                border: Border(top: BorderSide(color: svc.borderColor)),
              ),
              child: SafeArea(
                child: ThulirvaButton(
                  text: '+ Add New Delivery Address',
                  backgroundColor: svc.buttonBg,
                  textColor: svc.buttonFg,
                  onPressed: () => _showAddEditAddressDialog(context, ref),
                ),
              ),
            ),
    );
  }
}

class _AddressFormSheet extends ConsumerStatefulWidget {
  final AddressModel? existing;
  final ThulirvaService service;
  final bool isKc;

  const _AddressFormSheet({
    required this.existing,
    required this.service,
    required this.isKc,
  });

  @override
  ConsumerState<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends ConsumerState<_AddressFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _doorCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _landmarkCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _pinCtrl;
  late final TextEditingController _instructionsCtrl;
  late String _addressType;
  late bool _isDefault;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _doorCtrl = TextEditingController(text: e?.address ?? '');
    _streetCtrl = TextEditingController(text: e?.street ?? '');
    _areaCtrl = TextEditingController(text: e?.area ?? '');
    _landmarkCtrl = TextEditingController(text: e?.landmark ?? '');
    _cityCtrl = TextEditingController(text: e?.city ?? 'Chennai');
    _stateCtrl = TextEditingController(text: e?.state ?? 'Tamil Nadu');
    _pinCtrl = TextEditingController(text: e?.pincode ?? '');
    _instructionsCtrl = TextEditingController(text: e?.deliveryInstructions ?? '');
    _addressType = e?.addressType.isNotEmpty == true ? e!.addressType : 'Home';
    _isDefault = e?.isDefault ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _doorCtrl.dispose();
    _streetCtrl.dispose();
    _areaCtrl.dispose();
    _landmarkCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pinCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    final e = widget.existing;
    final cleanPhone = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    final phone10 = cleanPhone.length > 10 ? cleanPhone.substring(cleanPhone.length - 10) : cleanPhone;

    final updated = (e != null)
        ? e.copyWith(
            name: _nameCtrl.text.trim(),
            phone: phone10,
            address: _doorCtrl.text.trim(),
            street: _streetCtrl.text.trim(),
            area: _areaCtrl.text.trim(),
            landmark: _landmarkCtrl.text.trim(),
            city: _cityCtrl.text.trim(),
            state: _stateCtrl.text.trim(),
            pincode: _pinCtrl.text.trim(),
            deliveryInstructions: _instructionsCtrl.text.trim(),
            addressType: _addressType,
            isDefault: _isDefault,
          )
        : AddressModel(
            id: 0,
            name: _nameCtrl.text.trim(),
            phone: phone10,
            address: _doorCtrl.text.trim(),
            street: _streetCtrl.text.trim(),
            area: _areaCtrl.text.trim(),
            landmark: _landmarkCtrl.text.trim(),
            city: _cityCtrl.text.trim(),
            state: _stateCtrl.text.trim(),
            pincode: _pinCtrl.text.trim(),
            deliveryInstructions: _instructionsCtrl.text.trim(),
            addressType: _addressType,
            isDefault: _isDefault,
          );

    bool ok = false;
    if (e == null) {
      ok = await ref.read(addressProvider.notifier).addAddress(updated);
    } else {
      ok = await ref.read(addressProvider.notifier).updateAddress(updated);
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e == null ? 'Address saved.' : 'Address updated.'),
          backgroundColor: widget.isKc ? const Color(0xFF222222) : AppColors.forestGreen,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save address. Please check details and try again.'),
          backgroundColor: AppColors.cancelled,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = widget.service;
    final isKc = widget.isKc;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null ? 'Add Delivery Address' : 'Edit Address',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: svc.textPrimary),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: svc.textSecondary),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['Home', 'Work', 'Other'].map((type) {
                    final sel = _addressType == type;
                    return ChoiceChip(
                      label: Text(type),
                      selected: sel,
                      onSelected: (_) => setState(() => _addressType = type),
                      selectedColor: accent,
                      backgroundColor: isKc ? const Color(0xFF191919) : Colors.white,
                      labelStyle: TextStyle(
                        color: sel ? (isKc ? const Color(0xFF101010) : Colors.white) : svc.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      side: BorderSide(color: sel ? accent : svc.borderColor),
                      showCheckmark: false,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                ThulirvaTextField(
                  controller: _nameCtrl,
                  label: 'Full Name *',
                  hint: 'Recipient full name',
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a valid full name' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  style: TextStyle(color: svc.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Indian Phone Number *',
                    hintText: '10-digit mobile number',
                    prefixText: '+91 ',
                    filled: true,
                    fillColor: isKc ? const Color(0xFF191919) : Colors.white,
                  ),
                  validator: (v) {
                    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    if (!AddressesScreen._indianPhoneRegex.hasMatch(d)) {
                      return 'Enter a valid 10-digit Indian mobile number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                ThulirvaTextField(
                  controller: _doorCtrl,
                  label: 'House / Flat / Door No. *',
                  hint: 'e.g. Flat 4B, No. 12',
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'House / Flat / Door number is required' : null,
                ),
                const SizedBox(height: 10),
                ThulirvaTextField(
                  controller: _streetCtrl,
                  label: 'Street *',
                  hint: 'Street or road name',
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Street is required' : null,
                ),
                const SizedBox(height: 10),
                ThulirvaTextField(
                  controller: _areaCtrl,
                  label: 'Area / Locality *',
                  hint: 'e.g. Valasaravakkam, Anna Nagar',
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Area / Locality is required' : null,
                ),
                const SizedBox(height: 10),
                ThulirvaTextField(
                  controller: _landmarkCtrl,
                  label: 'Landmark (Optional)',
                  hint: 'Nearby temple, school or shop',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ThulirvaTextField(
                        controller: _cityCtrl,
                        label: 'City *',
                        hint: 'Chennai',
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'City required' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ThulirvaTextField(
                        controller: _stateCtrl,
                        label: 'State *',
                        hint: 'Tamil Nadu',
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'State required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  style: TextStyle(color: svc.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'PIN Code *',
                    hintText: '6-digit PIN code',
                    filled: true,
                    fillColor: isKc ? const Color(0xFF191919) : Colors.white,
                  ),
                  validator: (v) {
                    if (!AddressesScreen._pinRegex.hasMatch((v ?? '').trim())) {
                      return 'Enter a valid 6-digit PIN code';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                ThulirvaTextField(
                  controller: _instructionsCtrl,
                  label: 'Delivery Instructions (Optional)',
                  hint: isKc ? 'e.g. Ring bell, chilled delivery drop' : 'e.g. Leave near gate, call on arrival',
                  maxLines: 2,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _isDefault,
                  activeTrackColor: accent,
                  onChanged: (v) => setState(() => _isDefault = v),
                  title: Text('Set as default address', style: TextStyle(color: svc.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSaving ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: svc.borderColor),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: Text('Cancel', style: TextStyle(color: svc.textSecondary, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ThulirvaButton(
                        text: 'Save Address',
                        isLoading: _isSaving,
                        backgroundColor: svc.buttonBg,
                        textColor: svc.buttonFg,
                        onPressed: _isSaving ? null : _save,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
