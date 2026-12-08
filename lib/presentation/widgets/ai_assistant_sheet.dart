import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/api_provider.dart';

class AiAssistantSheet extends ConsumerStatefulWidget {
  const AiAssistantSheet({super.key});

  @override
  ConsumerState<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends ConsumerState<AiAssistantSheet> {
  final _ctrl = TextEditingController();
  final List<Map<String, String>> _messages = [];
  String _lang = 'en';
  String? _sessionId;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages.add({
      'role': 'assistant',
      'text': 'Vanakkam! Ask me about THULIRVA milk/ghee prices, delivery areas, order status, wallet balance, loyalty points, or refunds.',
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _sending) return;
    setState(() {
      _messages.add({'role': 'user', 'text': clean});
      _sending = true;
    });
    _ctrl.clear();

    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post(
        ApiEndpoints.aiChat,
        data: {'message': clean, 'language': _lang, if (_sessionId != null) 'session_id': _sessionId},
      );
      final d = res.data;
      if (d is Map) {
        _sessionId = d['session_id']?.toString() ?? _sessionId;
        final rawReply = d['reply'] ?? d['message'];
        final safeReply = (rawReply != null && rawReply.toString().trim().isNotEmpty && rawReply.toString() != 'null')
            ? rawReply.toString()
            : (_lang == 'ta' ? 'மன்னிக்கவும், இப்போது பதிலளிக்க முடியவில்லை.' : 'Sorry, I could not process that request.');
        setState(() {
          _messages.add({'role': 'assistant', 'text': safeReply});
        });
      }
    } catch (_) {
      setState(() {
        _messages.add({
          'role': 'assistant',
          'text': _lang == 'ta'
              ? 'தற்போது சேவையகத்துடன் இணைக்க முடியவில்லை.'
              : 'Unable to reach THULIRVA AI support right now.',
        });
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _escalate() async {
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post(
        ApiEndpoints.aiEscalate,
        data: {'session_id': _sessionId, 'language': _lang, 'subject': 'Mobile App Support Escalation'},
      );
      final d = res.data;
      setState(() {
        _messages.add({
          'role': 'assistant',
          'text': (d['message'] ?? 'Connected to human support (+91 93606 71533).').toString(),
        });
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: EdgeInsets.only(bottom: bottom),
      decoration: const BoxDecoration(
        color: AppColors.lightCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.forestGreen,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '🌿 THULIRVA AI Support',
                    style: TextStyle(color: Color(0xFFF4DE93), fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _lang = _lang == 'en' ? 'ta' : 'en'),
                  child: Text(
                    _lang == 'en' ? 'தமிழ்' : 'EN',
                    style: const TextStyle(color: Color(0xFFF4DE93), fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                final isUser = m['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                    decoration: BoxDecoration(
                      color: isUser ? AppColors.forestGreen : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: isUser ? null : Border.all(color: const Color(0xFFDDE8D5)),
                    ),
                    child: Text(
                      m['text'] ?? '',
                      style: TextStyle(color: isUser ? Colors.white : AppColors.textDark, fontSize: 13),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: (_lang == 'ta'
                      ? ['என் ஆர்டர் நிலை & விவரம்', 'பால் விலை', 'வாலட் & புள்ளிகள்', 'சந்தா திட்டங்கள்', 'டெலிவரி பகுதிகள்']
                      : ['Order Status & Details', 'Milk & Product Prices', 'Wallet & Points', 'Subscription Plans', 'Delivery Areas'])
                  .map(
                    (chip) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(chip, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.forestGreen)),
                        backgroundColor: const Color(0xFFE8F0E2),
                        onPressed: () => _send(chip),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          TextButton.icon(
            onPressed: _escalate,
            icon: const Icon(Icons.headset_mic, size: 16, color: Color(0xFF9A7A30)),
            label: const Text('Connect to Human Support', style: TextStyle(color: Color(0xFF9A7A30), fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: _lang == 'ta' ? 'கேள்வி கேளுங்கள்...' : 'Ask about prices, orders, wallet...',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: AppColors.forestGreen),
                  onPressed: _sending ? null : () => _send(_ctrl.text),
                  icon: const Icon(Icons.send, color: Color(0xFFF4DE93)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
