import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/api_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';

class CreateTicketScreen extends ConsumerStatefulWidget {
  final String? prefillOrderId;
  final String? prefillCategory;
  final String? serviceTypeOverride;

  const CreateTicketScreen({
    super.key,
    this.prefillOrderId,
    this.prefillCategory,
    this.serviceTypeOverride,
  });

  @override
  ConsumerState<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends ConsumerState<CreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _orderIdController = TextEditingController();

  late String _selectedCategory;
  String _selectedPriority = 'NORMAL';
  File? _attachment;
  bool _isSubmitting = false;

  bool get _isKcEffective {
    if (widget.serviceTypeOverride != null && widget.serviceTypeOverride!.isNotEmpty) {
      final s = widget.serviceTypeOverride!.toLowerCase();
      return s == 'meat_seafood' || s == 'kc';
    }
    return ref.read(activeServiceProvider).isKc;
  }

  List<String> _categoriesFor(bool isKc) => isKc
      ? const [
          'Missing Items',
          'Incorrect Items',
          'Quality Issue',
          'Delivery Problem',
          'Payment Problem',
          'Refund Assistance',
          'Other Query',
        ]
      : const [
          'Missing Items',
          'Incorrect Items',
          'Quality Issue',
          'Delivery Problem',
          'Payment Problem',
          'Refund Assistance',
          'Subscription Query',
          'Other Query',
        ];

  @override
  void initState() {
    super.initState();
    final isKc = _isKcEffective;
    final cats = _categoriesFor(isKc);
    _selectedCategory = (widget.prefillCategory != null && cats.contains(widget.prefillCategory))
        ? widget.prefillCategory!
        : cats.first;
    if (widget.prefillOrderId != null && widget.prefillOrderId!.isNotEmpty) {
      _orderIdController.text = widget.prefillOrderId!;
    }
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _descController.dispose();
    _orderIdController.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null && mounted) {
      setState(() => _attachment = File(picked.path));
    }
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      final api = ref.read(apiClientProvider);
      final user = ref.read(authProvider).user;
      final svcType = widget.serviceTypeOverride?.isNotEmpty == true
          ? widget.serviceTypeOverride!
          : ref.read(activeServiceProvider).apiValue;

      final mapData = <String, dynamic>{
        'category': _selectedCategory,
        'issue_category': _selectedCategory,
        'subject': _subjectController.text.trim(),
        'description': _descController.text.trim(),
        'priority': _selectedPriority,
        'service_type': svcType,
        if (user?.id != null) 'customer_id': user!.id.toString(),
      };

      if (_orderIdController.text.trim().isNotEmpty) {
        mapData['order_id'] = _orderIdController.text.trim();
      }

      if (_attachment != null) {
        mapData['attachment'] = await MultipartFile.fromFile(
          _attachment!.path,
          filename: _attachment!.path.split(Platform.pathSeparator).last,
        );
      }

      final formData = FormData.fromMap(mapData);
      final res = await api.dio.post('support/tickets', data: formData);

      if (res.data != null && res.data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: _isKcEffective ? const Color(0xFF222222) : AppColors.forestGreen,
              content: const Text('Support ticket submitted successfully! Our team will respond shortly.'),
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        throw Exception(res.data?['message'] ?? 'Failed to submit ticket');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text('Error submitting ticket: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKc = _isKcEffective;
    final bgColor = isKc ? const Color(0xFF101010) : const Color(0xFFF9FAF8);
    final headerColor = isKc ? const Color(0xFF191919) : AppColors.forestGreen;
    final cardColor = isKc ? const Color(0xFF222222) : Colors.white;
    final borderColor = isKc ? const Color(0xFF65512C) : Colors.grey.shade300;
    final textPrimary = isKc ? const Color(0xFFF8F4E9) : AppColors.textDark;
    final textMuted = isKc ? const Color(0xFFBDB8AC) : Colors.grey.shade600;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final cats = _categoriesFor(isKc);
    if (!cats.contains(_selectedCategory)) _selectedCategory = cats.first;

    InputDecoration fieldDec(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: textMuted, fontSize: 13),
          filled: true,
          fillColor: cardColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: accent, width: 1.5)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        );

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        foregroundColor: isKc ? const Color(0xFFF8F4E9) : Colors.white,
        elevation: 0,
        title: Text(
          isKc ? 'Kari & Catch Support Ticket' : 'Raise Support Ticket',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isKc ? const Color(0xFF191919) : AppColors.forestGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isKc ? const Color(0xFF65512C) : AppColors.forestGreen.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, color: accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isKc
                            ? 'Kari & Catch care team handles cut, quality, delivery & refund issues promptly.'
                            : 'Our customer care team typically resolves delivery and product issues within 2 to 4 hours.',
                        style: TextStyle(fontSize: 12, color: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text('Issue Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategory,
                    isExpanded: true,
                    dropdownColor: cardColor,
                    style: TextStyle(fontSize: 14, color: textPrimary),
                    items: cats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCategory = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('Subject', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _subjectController,
                style: TextStyle(color: textPrimary),
                decoration: fieldDec(
                  isKc ? 'e.g. Missing item in Kari & Catch pre-order' : 'e.g. Delivery delayed for morning slot',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Subject is required';
                  if (val.trim().length < 5) return 'Subject should be at least 5 characters';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              Text('Related Order ID (Optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _orderIdController,
                style: TextStyle(color: textPrimary),
                decoration: fieldDec(isKc ? 'e.g. KC-20261227-0042' : 'e.g. THU-20261227-0042'),
              ),
              const SizedBox(height: 16),

              Text('Priority Level', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              Row(
                children: [
                  _priorityChip('NORMAL', 'Normal', accent, cardColor, borderColor, textPrimary, isKc),
                  const SizedBox(width: 8),
                  _priorityChip('HIGH', 'High', accent, cardColor, borderColor, textPrimary, isKc),
                  const SizedBox(width: 8),
                  _priorityChip('URGENT', 'Urgent', accent, cardColor, borderColor, textPrimary, isKc),
                ],
              ),
              const SizedBox(height: 16),

              Text('Describe Your Issue', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descController,
                maxLines: 4,
                style: TextStyle(color: textPrimary),
                decoration: fieldDec('Provide complete details to help us resolve quickly...'),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Description is required';
                  if (val.trim().length < 10) return 'Please describe in at least 10 characters';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              Text('Attach Photo or Proof (Optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: textPrimary)),
              const SizedBox(height: 6),
              if (_attachment == null)
                InkWell(
                  onTap: _pickAttachment,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.camera_alt_outlined, color: accent, size: 28),
                        const SizedBox(height: 6),
                        Text('Tap to select photo from gallery', style: TextStyle(fontSize: 12, color: textMuted)),
                      ],
                    ),
                  ),
                )
              else
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(_attachment!, height: 120, width: double.infinity, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close, size: 16, color: Colors.white),
                          onPressed: () => setState(() => _attachment = null),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: isKc ? const Color(0xFF101010) : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _isSubmitting ? null : _submitTicket,
                  child: _isSubmitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isKc ? const Color(0xFF101010) : Colors.white,
                          ),
                        )
                      : const Text('Submit Support Ticket', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priorityChip(
    String value,
    String label,
    Color accent,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    bool isKc,
  ) {
    final selected = _selectedPriority == value;
    return Expanded(
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _selectedPriority = value),
        selectedColor: accent,
        backgroundColor: cardColor,
        labelStyle: TextStyle(
          color: selected ? (isKc ? const Color(0xFF101010) : Colors.white) : textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        side: BorderSide(color: selected ? accent : borderColor),
        showCheckmark: false,
      ),
    );
  }
}
