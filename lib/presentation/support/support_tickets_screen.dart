import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/support_ticket_model.dart';
import '../../providers/api_provider.dart';
import '../../providers/service_provider.dart';
import 'create_ticket_screen.dart';
import 'ticket_chat_screen.dart';

class SupportTicketsScreen extends ConsumerStatefulWidget {
  const SupportTicketsScreen({super.key});

  @override
  ConsumerState<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends ConsumerState<SupportTicketsScreen> {
  List<SupportTicketModel> _tickets = [];
  bool _isLoading = true;
  String? _errorMsg;
  ThulirvaService? _lastSvc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchTickets());
  }

  Future<void> _fetchTickets() async {
    final activeSvc = ref.read(activeServiceProvider);
    _lastSvc = activeSvc;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });
    }
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.dio.get(
        'support/tickets',
        queryParameters: {'service_type': activeSvc.apiValue},
      );
      if (res.data != null && res.data['success'] == true) {
        final list = res.data['tickets'] as List?;
        if (list != null && mounted && ref.read(activeServiceProvider) == activeSvc) {
          setState(() {
            _tickets = list
                .map((j) => SupportTicketModel.fromJson(Map<String, dynamic>.from(j as Map)))
                .where((t) {
                  final ts = t.serviceType.toLowerCase();
                  if (activeSvc.isKc) return ts == 'meat_seafood' || ts == 'kc';
                  return ts != 'meat_seafood' && ts != 'kc';
                })
                .toList();
            _isLoading = false;
          });
          return;
        }
      }
      if (mounted) {
        setState(() {
          _errorMsg = 'Could not load support tickets right now.';
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Unable to connect to support server. Pull to retry.';
          _isLoading = false;
        });
      }
    }
  }

  Color _getStatusColor(String status, bool isKc) {
    switch (status.toUpperCase()) {
      case 'NEW':
      case 'OPEN':
        return Colors.blueAccent;
      case 'IN_PROGRESS':
        return Colors.purpleAccent;
      case 'WAITING_FOR_CUSTOMER':
      case 'WAITING_FOR_PARTNER':
        return Colors.orangeAccent;
      case 'RESOLVED':
        return isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
      case 'CLOSED':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _getCategoryIcon(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('delay') || cat.contains('delivery')) return Icons.local_shipping_outlined;
    if (cat.contains('quality')) return Icons.verified_outlined;
    if (cat.contains('pay') || cat.contains('refund')) return Icons.payment;
    if (cat.contains('missing') || cat.contains('incorrect') || cat.contains('damage')) return Icons.inventory_2_outlined;
    if (cat.contains('subscript')) return Icons.calendar_today;
    return Icons.help_outline;
  }

  Future<void> _launchUri(String uriStr) async {
    final uri = Uri.parse(uriStr);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open $uriStr')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.watch(activeServiceProvider);
    if (_lastSvc != null && _lastSvc != svc) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchTickets());
    }
    final isKc = svc.isKc;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final supportPhone = isKc ? '+919360671533' : '+917904880944';
    final supportPhoneDisplay = isKc ? '+91 93606 71533' : '+91 79048 80944';
    final supportEmail = isKc ? 'support@kariandcatch.com' : 'support@thulirva.com';
    final waText = Uri.encodeComponent(
      isKc ? 'Hi Kari & Catch Support, I need assistance.' : 'Hi Thulirva Support, I need assistance.',
    );

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        backgroundColor: svc.headerColor,
        foregroundColor: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
        elevation: 0,
        title: Text(
          isKc ? 'Kari & Catch Support' : 'Customer Care & Support',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: svc.buttonBg,
        foregroundColor: svc.buttonFg,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Raise Ticket', style: TextStyle(fontWeight: FontWeight.bold)),
        onPressed: () async {
          final created = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreateTicketScreen()),
          );
          if (created == true) _fetchTickets();
        },
      ),
      body: RefreshIndicator(
        color: accent,
        onRefresh: _fetchTickets,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Contact Channels Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isKc
                        ? const [Color(0xFF222222), Color(0xFF101010)]
                        : const [Color(0xFF1B4332), Color(0xFF2D6B45)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: isKc ? Border.all(color: const Color(0xFF65512C), width: 1.2) : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.headset_mic_outlined, color: accent, size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            svc.supportHeading,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isKc
                          ? 'Kari & Catch support handles fresh cut preferences, pre-order slots, quality & refunds.'
                          : 'Dedicated farm operations support team is available every morning to assist you.',
                      style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.3),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildContactChip(
                          Icons.phone,
                          supportPhoneDisplay,
                          accent,
                          () => _launchUri('tel:$supportPhone'),
                        ),
                        _buildContactChip(
                          Icons.chat_outlined,
                          'WhatsApp',
                          accent,
                          () => _launchUri('https://wa.me/${supportPhone.replaceAll('+', '')}?text=$waText'),
                        ),
                        _buildContactChip(
                          Icons.email_outlined,
                          supportEmail,
                          accent,
                          () => _launchUri('mailto:$supportEmail'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Service-specific FAQs
              Text(
                'Frequently Asked Questions',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: svc.textPrimary),
              ),
              const SizedBox(height: 8),
              if (isKc) ...[
                _buildFaqTile(
                  'How do Kari & Catch pre-order slots work?',
                  'Every cut is freshly butchered and hygienically cleaned for your chosen delivery date and time slot.',
                  svc,
                ),
                _buildFaqTile(
                  'Can I choose custom cuts and cleaning?',
                  'Yes. Select your preferred cut and cleaning options right on each product page before adding to cart.',
                  svc,
                ),
                _buildFaqTile(
                  'How do refunds & replacements work?',
                  'Report missing, incorrect, or quality issues from Order Details with a photo for priority resolution or refund within 24–48 hours.',
                  svc,
                ),
              ] else ...[
                _buildFaqTile(
                  'When does morning delivery arrive?',
                  'Daily morning farm dispatches arrive between 6:00 AM and 8:00 AM at your doorstep.',
                  svc,
                ),
                _buildFaqTile(
                  'How do refunds work?',
                  'Refunds for missed deliveries or cancelled items are credited back to your original payment method or wallet within 24-48 hours.',
                  svc,
                ),
                _buildFaqTile(
                  'How to pause my milk subscription?',
                  'You can pause your subscription anytime before 7:00 PM for the next morning from the Subscriptions tab.',
                  svc,
                ),
              ],
              const SizedBox(height: 22),

              // Tickets Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isKc ? 'My Kari & Catch Tickets' : 'My Support Tickets',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: svc.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    icon: Icon(Icons.add, size: 16, color: accent),
                    label: Text('New Ticket', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: () async {
                      final created = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CreateTicketScreen()),
                      );
                      if (created == true) _fetchTickets();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),

              if (_isLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator(color: accent)),
                )
              else if (_errorMsg != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: svc.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: svc.borderColor),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.cancelled),
                      const SizedBox(height: 8),
                      Text(_errorMsg!, textAlign: TextAlign.center, style: TextStyle(color: svc.textSecondary, fontSize: 13)),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: svc.buttonBg, foregroundColor: svc.buttonFg),
                        onPressed: _fetchTickets,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_tickets.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                  decoration: BoxDecoration(
                    color: svc.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: svc.borderColor),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 48, color: svc.textSecondary),
                      const SizedBox(height: 10),
                      Text(
                        'No support tickets raised yet',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: svc.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isKc
                            ? 'Need help with a Kari & Catch pre-order or cut? Tap Raise Ticket below.'
                            : 'Need assistance with an order or subscription? Tap Raise Ticket below.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: svc.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _tickets.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _buildTicketCard(_tickets[index], svc, isKc),
                ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactChip(IconData icon, String label, Color accent, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: accent),
            const SizedBox(width: 5),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqTile(String q, String a, ThulirvaService svc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: svc.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: svc.borderColor),
      ),
      child: ExpansionTile(
        iconColor: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
        collapsedIconColor: svc.textSecondary,
        title: Text(q, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: svc.textPrimary)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(a, style: TextStyle(fontSize: 12.5, color: svc.textSecondary, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(SupportTicketModel t, ThulirvaService svc, bool isKc) {
    final statusCol = _getStatusColor(t.status, isKc);
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TicketChatScreen(
              ticketId: t.ticketId,
              subject: t.subject,
              initialStatus: t.status,
            ),
          ),
        );
        _fetchTickets();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: svc.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: svc.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_getCategoryIcon(t.category), size: 16, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t.ticketId,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: svc.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusCol.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    t.status.replaceAll('_', ' '),
                    style: TextStyle(color: statusCol, fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(t.subject, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: svc.textPrimary)),
            const SizedBox(height: 4),
            Text(
              t.category,
              style: TextStyle(fontSize: 11.5, color: svc.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.orderId != null && t.orderId!.isNotEmpty ? 'Order: ${t.orderId}' : 'General Support',
                    style: TextStyle(fontSize: 11, color: svc.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  DateFormat('dd MMM, hh:mm a').format(t.createdAt),
                  style: TextStyle(fontSize: 11, color: svc.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
