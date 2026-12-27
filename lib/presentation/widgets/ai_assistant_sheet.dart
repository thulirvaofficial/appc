import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/api_provider.dart';
import '../../providers/service_provider.dart';
import '../auth/login_screen.dart';
import '../loyalty/rewards_wallet_screen.dart';
import '../orders/my_orders_screen.dart';
import '../products/products_list_screen.dart';
import '../profile/offers_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../support/support_tickets_screen.dart';

class _ChatMessage {
  final String role; // 'user' | 'assistant'
  final String text;
  final DateTime timestamp;
  final bool isError;
  final String? retryPrompt;
  final List<Map<String, String>> actions;

  _ChatMessage({
    required this.role,
    required this.text,
    DateTime? timestamp,
    this.isError = false,
    this.retryPrompt,
    this.actions = const [],
  }) : timestamp = timestamp ?? DateTime.now();
}

class AiAssistantSheet extends ConsumerStatefulWidget {
  const AiAssistantSheet({super.key});

  @override
  ConsumerState<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends ConsumerState<AiAssistantSheet> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  String _lang = 'en';
  String? _sessionId;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final isKc = ref.read(activeServiceProvider).isKc;
    _messages.add(
      _ChatMessage(
        role: 'assistant',
        text: isKc
            ? 'Vanakkam! Ask me about Kari & Catch chicken, mutton, fish & prawn prices, cut preferences, pre-order slots, order status, wallet balance, or delivery PIN codes.'
            : 'Vanakkam! Ask me about THULIRVA milk & product prices, order status, subscriptions, wallet balance, delivery PIN codes, or available offers.',
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ampm';
  }

  Future<void> _send(String text, {bool appendUserBubble = true}) async {
    final clean = text.trim();
    if (clean.isEmpty || _sending) return;
    setState(() {
      if (appendUserBubble) {
        _messages.add(_ChatMessage(role: 'user', text: clean));
      }
      _sending = true;
    });
    _ctrl.clear();
    _scrollToBottom();

    try {
      final api = ref.read(apiClientProvider);
      final svc = ref.read(activeServiceProvider);
      final res = await api.post(
        ApiEndpoints.aiChat,
        data: {
          'message': clean,
          'language': _lang,
          'service_type': svc.apiValue,
          if (_sessionId != null) 'session_id': _sessionId,
        },
      );
      final d = res.data;
      if (d is Map) {
        _sessionId = d['session_id']?.toString() ?? _sessionId;
        final rawReply = d['reply'] ?? d['message'];
        final safeReply = (rawReply != null && rawReply.toString().trim().isNotEmpty && rawReply.toString() != 'null')
            ? rawReply.toString()
            : (_lang == 'ta' ? 'மன்னிக்கவும், இப்போது பதிலளிக்க முடியவில்லை.' : 'Sorry, I could not process that request.');

        final rawActions = d['quick_actions'];
        final parsedActions = <Map<String, String>>[];
        if (rawActions is List) {
          for (final item in rawActions) {
            if (item is Map && item['label'] != null && item['action'] != null) {
              parsedActions.add({
                'label': item['label'].toString(),
                'action': item['action'].toString(),
              });
            }
          }
        }

        if (mounted) {
          setState(() {
            _messages.add(_ChatMessage(role: 'assistant', text: safeReply, actions: parsedActions));
          });
          _scrollToBottom();
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _messages.add(
            _ChatMessage(
              role: 'assistant',
              text: _lang == 'ta'
                  ? 'தற்போது AI சேவையகத்துடன் இணைக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
                  : 'Unable to reach ${ref.read(activeServiceProvider).brandWordmark} AI support right now. Please tap Retry.',
              isError: true,
              retryPrompt: clean,
            ),
          );
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _handleQuickAction(String action) {
    Navigator.pop(context);
    Widget? dest;
    switch (action) {
      case 'orders':
        dest = const MyOrdersScreen();
        break;
      case 'subscriptions':
        dest = const SubscriptionsScreen();
        break;
      case 'rewards':
        dest = const RewardsWalletScreen();
        break;
      case 'offers':
        dest = const OffersScreen();
        break;
      case 'shop':
        dest = const ProductsListScreen();
        break;
      case 'support':
        dest = const SupportTicketsScreen();
        break;
      case 'login':
        dest = const LoginScreen();
        break;
    }
    if (dest != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => dest!));
    }
  }

  void _openHumanSupport() {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SupportTicketsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.gold;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.85;

    final suggestions = _lang == 'ta'
        ? (isKc
            ? ['இறைச்சி விலைகள்', 'என் ஆர்டர் நிலை', 'வாலட் இருப்பு', 'டெலிவரி பகுதிகள்', 'சலுகைகள்']
            : ['பொருள் விலைகள்', 'என் ஆர்டர் நிலை', 'என் சந்தா', 'வாலட் இருப்பு', 'டெலிவரி பகுதிகள்', 'சலுகைகள்'])
        : (isKc
            ? ['Meat & Fish Prices', 'Track My Order', 'Pre-Order Slots', 'Wallet Balance', 'Delivery Areas', 'Available Offers']
            : ['Product Prices', 'Track My Order', 'My Subscription', 'Wallet Balance', 'Delivery Areas', 'Available Offers']);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH, minHeight: 360),
        child: Container(
          decoration: BoxDecoration(
            color: svc.canvasColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Compact Branded Header
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: isKc ? const Color(0xFF191919) : AppColors.forestGreen,
                    border: isKc ? const Border(bottom: BorderSide(color: Color(0xFF65512C))) : null,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: accent, width: 1.2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            svc.logoAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Icon(
                              isKc ? Icons.set_meal_outlined : Icons.eco_outlined,
                              color: isKc ? const Color(0xFF101010) : AppColors.forestGreen,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isKc ? 'Kari & Catch AI Support' : 'THULIRVA AI Support',
                              style: TextStyle(color: isKc ? const Color(0xFFD6A85F) : const Color(0xFFF4DE93), fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                            Text(
                              _lang == 'ta' ? 'நேரடி உதவியாளர் • தமிழ்' : 'Live Assistant • English & தமிழ்',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _lang = _lang == 'en' ? 'ta' : 'en'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(25),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFF4DE93).withAlpha(140)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.translate_rounded, size: 13, color: Color(0xFFF4DE93)),
                              const SizedBox(width: 4),
                              Text(
                                _lang == 'en' ? 'தமிழ்' : 'EN',
                                style: const TextStyle(color: Color(0xFFF4DE93), fontWeight: FontWeight.w700, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close AI Assistant',
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),

                // Scrollable Conversation Area
                Flexible(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (_sending && i == _messages.length) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFDDE8D5)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.forestGreen),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _lang == 'ta' ? 'பதில் தயாராகிறது...' : 'THULIRVA AI is thinking...',
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final m = _messages[i];
                      final isUser = m.role == 'user';
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.80),
                          decoration: BoxDecoration(
                            color: isUser ? AppColors.forestGreen : Colors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(14),
                              topRight: const Radius.circular(14),
                              bottomLeft: Radius.circular(isUser ? 14 : 4),
                              bottomRight: Radius.circular(isUser ? 4 : 14),
                            ),
                            border: isUser ? null : Border.all(color: m.isError ? AppColors.cancelled.withValues(alpha: 0.45) : const Color(0xFFDDE8D5)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.text,
                                style: TextStyle(
                                  color: isUser ? Colors.white : AppColors.textDark,
                                  fontSize: 13.5,
                                  height: 1.38,
                                ),
                              ),
                              if (m.actions.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: m.actions
                                      .map(
                                        (act) => ActionChip(
                                          visualDensity: VisualDensity.compact,
                                          backgroundColor: const Color(0xFFE8F0E2),
                                          label: Text(
                                            act['label'] ?? '',
                                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.forestGreen),
                                          ),
                                          onPressed: () => _handleQuickAction(act['action'] ?? ''),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                              if (m.isError && m.retryPrompt != null) ...[
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => _send(m.retryPrompt!, appendUserBubble: false),
                                  icon: const Icon(Icons.refresh_rounded, size: 15, color: AppColors.forestGreen),
                                  label: Text(
                                    _lang == 'ta' ? 'மீண்டும் முயற்சி' : 'Retry',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.forestGreen),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(
                                  _formatTime(m.timestamp),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: isUser ? Colors.white60 : AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Quick Suggestions
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: suggestions
                        .map(
                          (chip) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                chip,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.forestGreen),
                              ),
                              backgroundColor: const Color(0xFFE8F0E2),
                              onPressed: _sending ? null : () => _send(chip),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),

                // Human Support Link (Opens real Support Tickets & Create Ticket screen)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _openHumanSupport,
                        icon: const Icon(Icons.support_agent_rounded, size: 16, color: Color(0xFF9A7A30)),
                        label: Text(
                          _lang == 'ta' ? 'மனித உதவி / டிக்கெட் உருவாக்கு' : 'Connect to Human Support (Tickets)',
                          style: const TextStyle(color: Color(0xFF9A7A30), fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),

                // Input Field
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          decoration: InputDecoration(
                            hintText: _lang == 'ta' ? 'கேள்வி கேளுங்கள்...' : 'Ask about prices, orders, wallet...',
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(color: Color(0xFFDDE8D5)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(color: Color(0xFFDDE8D5)),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send message',
                        style: IconButton.styleFrom(backgroundColor: AppColors.forestGreen),
                        onPressed: _sending ? null : () => _send(_ctrl.text),
                        icon: const Icon(Icons.send_rounded, color: Color(0xFFF4DE93), size: 20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
