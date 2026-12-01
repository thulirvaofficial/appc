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
  final TextEditingController _ctrl = TextEditingController();
  final List<Map<String, String>> _messages = [];
  List<String> _suggestions = const [
    "What are today's milk volumes & prices?",
    "What vegetable weights do you offer?",
    "Check my order status",
    "How do curd pot deposits work?",
    "Check my loyalty points & rewards",
  ];
  String _sessionId = 'app_${DateTime.now().millisecondsSinceEpoch}';
  bool _sending = false;
  bool _showEscalate = false;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final res = await ref.read(apiClientProvider).dio.get(ApiEndpoints.aiConfig);
      final cfg = res.data?['config'] as Map<String, dynamic>?;
      if (cfg != null && mounted) {
        setState(() {
          _messages.add({'role': 'bot', 'text': cfg['welcome_message']?.toString() ?? 'Vanakkam! How can I help you today?'});
          if (cfg['suggested_questions'] is List) {
            _suggestions = List<String>.from((cfg['suggested_questions'] as List).map((e) => e.toString()));
          }
        });
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _messages.add({'role': 'bot', 'text': 'Vanakkam! Ask me about fresh milk volumes, vegetable weights, orders, loyalty points, or curd pot deposits.'});
      });
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _ctrl.text).trim();
    if (text.isEmpty || _sending) return;
    _ctrl.clear();
    setState(() {
      _messages.add({'role': 'user', 'text': text});
      _sending = true;
    });
    try {
      final res = await ref.read(apiClientProvider).dio.post(
        ApiEndpoints.aiChat,
        data: {'session_id': _sessionId, 'message': text},
      );
      final data = res.data as Map<String, dynamic>? ?? {};
      if (data['sessionId'] != null) _sessionId = data['sessionId'].toString();
      if (mounted) {
        setState(() {
          _messages.add({'role': 'bot', 'text': data['reply']?.toString() ?? 'No response available.'});
          _showEscalate = data['offerEscalation'] == true;
          _sending = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _messages.add({'role': 'bot', 'text': 'Unable to reach assistant right now. You can create a support ticket below.'});
          _showEscalate = true;
          _sending = false;
        });
      }
    }
  }

  Future<void> _escalate() async {
    try {
      final res = await ref.read(apiClientProvider).dio.post(
        ApiEndpoints.aiEscalate,
        data: {'session_id': _sessionId, 'subject': 'App Support Request', 'description': 'Escalated from Thulirva AI Chat'},
      );
      if (mounted) {
        final ticketNo = res.data?['ticket']?['ticket_number']?.toString() ?? '';
        setState(() {
          _messages.add({'role': 'bot', 'text': 'Support Ticket $ticketNo created! Our team will respond shortly.'});
          _showEscalate = false;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please log in to create a support ticket.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFAF6EE),
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.forestGreen,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Row(
                children: [
                  const Text('🌿 Thulirva Care AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(14),
                itemCount: _messages.length + (_sending ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i >= _messages.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('Checking live THULIRVA records...', style: TextStyle(fontStyle: FontStyle.italic, color: Colors.black54)),
                    );
                  }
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
                      ),
                      child: Text(m['text'] ?? '', style: TextStyle(color: isUser ? Colors.white : Colors.black87, fontSize: 13.5)),
                    ),
                  );
                },
              ),
            ),
            if (_showEscalate)
              Container(
                color: const Color(0xFFFFF8E6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    const Expanded(child: Text('Need a human agent?', style: TextStyle(fontWeight: FontWeight.w600))),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                      onPressed: _escalate,
                      child: const Text('Create Ticket'),
                    ),
                  ],
                ),
              ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemBuilder: (_, i) => ActionChip(
                  label: Text(_suggestions[i], style: const TextStyle(fontSize: 11.5)),
                  onPressed: () => _send(_suggestions[i]),
                ),
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemCount: _suggestions.length,
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Ask about prices, orders, rewards...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.forestGreen,
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 18),
                      onPressed: () => _send(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

