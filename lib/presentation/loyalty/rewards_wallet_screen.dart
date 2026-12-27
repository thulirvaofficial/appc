import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/rewards_provider.dart';
import '../../providers/service_provider.dart';

String _safeRewardsError(String raw) {
  if (raw.isEmpty ||
      RegExp(r'relation\s+"|column\s+"|syntax error|constraint|pg_|does not exist|duplicate key|500|exception', caseSensitive: false)
          .hasMatch(raw)) {
    return 'Wallet & Rewards is temporarily unavailable. Please try again shortly.';
  }
  return raw.replaceFirst(RegExp(r'^Exception:\s*'), '');
}

class RewardsWalletScreen extends ConsumerStatefulWidget {
  const RewardsWalletScreen({super.key});

  @override
  ConsumerState<RewardsWalletScreen> createState() => _RewardsWalletScreenState();
}

class _RewardsWalletScreenState extends ConsumerState<RewardsWalletScreen> {
  final _pointsCtrl = TextEditingController();
  String _ledgerTab = 'wallet';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(rewardsProvider.notifier).fetchSummary());
  }

  @override
  void dispose() {
    _pointsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(rewardsProvider);
    final depositRecords = List<Map<String, dynamic>>.from(st.deposits['records'] ?? []);
    final eligibleDeposits = depositRecords.where((d) => d['status'] == 'eligible').toList();
    final loyaltyCfg = Map<String, dynamic>.from(st.configs['loyalty'] ?? {});

    final svc = ref.watch(activeServiceProvider);

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        backgroundColor: svc.primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Wallet, Loyalty & Rewards'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(rewardsProvider.notifier).fetchSummary(),
          ),
        ],
      ),
      body: st.isLoading && st.wallet.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : (st.error != null && st.error!.isNotEmpty && st.wallet.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined, size: 48, color: Color(0xFFD6B45C)),
                        const SizedBox(height: 12),
                        const Text(
                          'Wallet & Rewards Unavailable',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _safeRewardsError(st.error!),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                          onPressed: () => ref.read(rewardsProvider.notifier).fetchSummary(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Try Again'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
              onRefresh: () => ref.read(rewardsProvider.notifier).fetchSummary(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // 1 & 2. My Wallet & Available Balance
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [svc.primaryColor, svc.darkColor],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: svc.accentColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MY THULIRVA WALLET • AVAILABLE BALANCE',
                          style: TextStyle(color: Color(0xFFE6C15A), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '₹${st.walletBalance.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Credits: ₹${((st.wallet['total_credits'] ?? 0) as num).toStringAsFixed(2)}  •  Debits: ₹${((st.wallet['total_debits'] ?? 0) as num).toStringAsFixed(2)}',
                          style: const TextStyle(color: Color(0xFFC8DBBF), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3, 4, 5. Loyalty Points, Cashback, Bottle Deposits
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          'Loyalty Points',
                          '${st.loyaltyPoints} pts',
                          'Worth ₹${st.loyaltyValueInr.toStringAsFixed(2)}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _metricCard(
                          'Cashback',
                          '₹${st.availableCashback.toStringAsFixed(2)}',
                          'Earned: ₹${((st.cashback['earned_total'] ?? 0) as num).toStringAsFixed(0)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _metricCard(
                    'Bottle Deposit Rewards',
                    '₹${st.eligibleDepositRewards.toStringAsFixed(2)} eligible',
                    'Deposits Paid: ₹${((st.deposits['total_deposits_paid'] ?? 0) as num).toStringAsFixed(2)}  •  Claimed: ₹${((st.deposits['claimed_rewards'] ?? 0) as num).toStringAsFixed(2)}',
                  ),

                  if (st.availableCashback > 0) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                      onPressed: () async {
                        final ok = await ref.read(rewardsProvider.notifier).claimCashback();
                        if (mounted && ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Cashback credited to your wallet!')),
                          );
                        }
                      },
                      icon: const Icon(Icons.account_balance_wallet_outlined),
                      label: Text('Claim ₹${st.availableCashback.toStringAsFixed(2)} Cashback to Wallet'),
                    ),
                  ],

                  // 6. Claim Deposit Rewards
                  const SizedBox(height: 16),
                  const Text('Claim Bottle Deposit Rewards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.forestGreen)),
                  const SizedBox(height: 8),
                  if (eligibleDeposits.isEmpty)
                    const Text('No unclaimed bottle/container deposit rewards.', style: TextStyle(fontSize: 13, color: Colors.black54))
                  else
                    ...eligibleDeposits.map((d) => Card(
                          color: Colors.white,
                          child: ListTile(
                            title: Text('${d['container_type']} (${d['reference_code']})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text('Paid: ₹${d['deposit_amount_paid']} → Reward: ₹${d['eligible_reward_amount']}'),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE6B943), foregroundColor: AppColors.forestGreen),
                              onPressed: () async {
                                try {
                                  final ok = await ref.read(rewardsProvider.notifier).claimDepositReward(d['id']);
                                  if (mounted && ok) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Deposit reward added to wallet!')),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(_safeRewardsError(e.toString()))),
                                    );
                                  }
                                }
                              },
                              child: const Text('Claim'),
                            ),
                          ),
                        )),

                  // 7. Redeem Points
                  const SizedBox(height: 16),
                  const Text('Redeem Loyalty Points', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.forestGreen)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pointsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Points to redeem to wallet',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                        onPressed: () async {
                          final pts = int.tryParse(_pointsCtrl.text.trim()) ?? 0;
                          if (pts <= 0) return;
                          try {
                            final ok = await ref.read(rewardsProvider.notifier).redeemPointsToWallet(pts);
                            if (mounted && ok) {
                              _pointsCtrl.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Redeemed $pts points to wallet!')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(_safeRewardsError(e.toString()))),
                              );
                            }
                          }
                        },
                        child: const Text('Redeem'),
                      ),
                    ],
                  ),

                  // 8. Transaction History
                  const SizedBox(height: 18),
                  const Text('Transaction History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.forestGreen)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['wallet', 'loyalty', 'cashback', 'deposits'].map((tab) {
                      final active = _ledgerTab == tab;
                      return ChoiceChip(
                        label: Text(tab.toUpperCase()),
                        selected: active,
                        onSelected: (_) => setState(() => _ledgerTab = tab),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  ..._buildLedgerList(st),

                  // 9. Rewards Information
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF5E6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD8BC7A)),
                    ),
                    child: Text(
                      loyaltyCfg['is_enabled'] == true && ((loyaltyCfg['earn_rate_points'] ?? 0) as num) > 0
                          ? 'Loyalty Program: Earn ${loyaltyCfg['earn_rate_points']} pts per ₹${loyaltyCfg['earn_per_amount']} spent (1 pt = ₹${loyaltyCfg['redemption_value_per_point']}).'
                          : 'Loyalty point earning is currently inactive (0 pts) until configured by admin.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.forestGreen),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _metricCard(String title, String value, String sub) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDE8D5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF627054))),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.forestGreen)),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
    );
  }

  List<Widget> _buildLedgerList(RewardsState st) {
    List<Map<String, dynamic>> rows = [];
    if (_ledgerTab == 'wallet') rows = List<Map<String, dynamic>>.from(st.wallet['transactions'] ?? []);
    if (_ledgerTab == 'loyalty') rows = List<Map<String, dynamic>>.from(st.loyalty['transactions'] ?? []);
    if (_ledgerTab == 'cashback') rows = List<Map<String, dynamic>>.from(st.cashback['transactions'] ?? []);
    if (_ledgerTab == 'deposits') rows = List<Map<String, dynamic>>.from(st.deposits['records'] ?? []);

    if (rows.isEmpty) {
      return [const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No transactions yet.', style: TextStyle(color: Colors.black54)))];
    }

    return rows.take(20).map((r) {
      final title = (r['description'] ?? r['container_type'] ?? r['type'] ?? 'Transaction').toString();
      final trailing = _ledgerTab == 'loyalty'
          ? '${r['points']} pts'
          : _ledgerTab == 'deposits'
              ? '₹${r['eligible_reward_amount']} (${r['status']})'
              : '${r['type'] == 'debit' ? '-' : '+'}₹${r['amount']}';
      return Card(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 6),
        child: ListTile(
          dense: true,
          title: Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          subtitle: Text((r['txn_ref'] ?? r['reference_code'] ?? r['created_at'] ?? '').toString(), style: const TextStyle(fontSize: 11)),
          trailing: Text(trailing, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.forestGreen)),
        ),
      );
    }).toList();
  }
}
