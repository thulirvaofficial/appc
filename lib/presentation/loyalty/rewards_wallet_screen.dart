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
    final isKc = svc.isKc;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        backgroundColor: svc.headerColor,
        foregroundColor: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
        elevation: 0,
        title: Text(isKc ? 'Wallet & Rewards' : 'Wallet, Loyalty & Rewards'),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: accent),
            onPressed: () => ref.read(rewardsProvider.notifier).fetchSummary(),
          ),
        ],
      ),
      body: st.isLoading && st.wallet.isEmpty
          ? Center(child: CircularProgressIndicator(color: accent))
          : (st.error != null && st.error!.isNotEmpty && st.wallet.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.account_balance_wallet_outlined, size: 48, color: accent),
                        const SizedBox(height: 12),
                        Text(
                          'Wallet & Rewards Unavailable',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svc.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _safeRewardsError(st.error!),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: svc.textSecondary, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: svc.buttonBg, foregroundColor: svc.buttonFg),
                          onPressed: () => ref.read(rewardsProvider.notifier).fetchSummary(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Try Again'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
              color: accent,
              onRefresh: () => ref.read(rewardsProvider.notifier).fetchSummary(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // 1 & 2. My Wallet & Available Balance
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isKc
                            ? const [Color(0xFF222222), Color(0xFF101010)]
                            : [svc.primaryColor, svc.darkColor],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: accent),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isKc
                              ? 'MY KARI & CATCH WALLET • AVAILABLE BALANCE'
                              : 'MY THULIRVA WALLET • AVAILABLE BALANCE',
                          style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '₹${st.walletBalance.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Credits: ₹${((st.wallet['total_credits'] ?? 0) as num).toStringAsFixed(2)}  •  Debits: ₹${((st.wallet['total_debits'] ?? 0) as num).toStringAsFixed(2)}',
                          style: TextStyle(color: isKc ? const Color(0xFFBDB8AC) : const Color(0xFFC8DBBF), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3, 4. Loyalty Points & Cashback (Hide Bottle Deposits on KC!)
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          'Loyalty Points',
                          '${st.loyaltyPoints} pts',
                          'Worth ₹${st.loyaltyValueInr.toStringAsFixed(2)}',
                          svc,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _metricCard(
                          'Cashback',
                          '₹${st.availableCashback.toStringAsFixed(2)}',
                          'Earned: ₹${((st.cashback['earned_total'] ?? 0) as num).toStringAsFixed(0)}',
                          svc,
                        ),
                      ),
                    ],
                  ),
                  if (!isKc) ...[
                    const SizedBox(height: 10),
                    _metricCard(
                      'Bottle Deposit Rewards',
                      '₹${st.eligibleDepositRewards.toStringAsFixed(2)} eligible',
                      'Deposits Paid: ₹${((st.deposits['total_deposits_paid'] ?? 0) as num).toStringAsFixed(2)}  •  Claimed: ₹${((st.deposits['claimed_rewards'] ?? 0) as num).toStringAsFixed(2)}',
                      svc,
                    ),
                  ],

                  if (st.availableCashback > 0) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: svc.buttonBg, foregroundColor: svc.buttonFg),
                      onPressed: () async {
                        try {
                          final ok = await ref.read(rewardsProvider.notifier).claimCashback();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(ok ? 'Cashback credited to your wallet!' : 'Could not claim cashback right now.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(_safeRewardsError(e.toString()))),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.account_balance_wallet_outlined),
                      label: Text('Claim ₹${st.availableCashback.toStringAsFixed(2)} Cashback to Wallet'),
                    ),
                  ],

                  // 6. Claim Deposit Rewards (Thulirva dairy glass bottles ONLY)
                  if (!isKc) ...[
                    const SizedBox(height: 16),
                    Text('Claim Bottle Deposit Rewards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svc.textPrimary)),
                    const SizedBox(height: 8),
                    if (eligibleDeposits.isEmpty)
                      Text('No unclaimed bottle/container deposit rewards.', style: TextStyle(fontSize: 13, color: svc.textSecondary))
                    else
                      ...eligibleDeposits.map((d) => Card(
                            color: svc.cardColor,
                            child: ListTile(
                              title: Text('${d['container_type']} (${d['reference_code']})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: svc.textPrimary)),
                              subtitle: Text('Paid: ₹${d['deposit_amount_paid']} → Reward: ₹${d['eligible_reward_amount']}', style: TextStyle(color: svc.textSecondary)),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE6B943), foregroundColor: AppColors.forestGreen),
                                onPressed: () async {
                                  try {
                                    final ok = await ref.read(rewardsProvider.notifier).claimDepositReward(d['id']);
                                    if (context.mounted && ok) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Deposit reward added to wallet!')),
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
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
                  ],

                  // 7. Redeem Points
                  const SizedBox(height: 16),
                  Text('Redeem Loyalty Points', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svc.textPrimary)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pointsCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(color: svc.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Points to redeem to wallet',
                            hintStyle: TextStyle(color: svc.textSecondary),
                            filled: true,
                            fillColor: svc.cardColor,
                            border: OutlineInputBorder(borderSide: BorderSide(color: svc.borderColor)),
                            enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: svc.borderColor)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: svc.buttonBg, foregroundColor: svc.buttonFg),
                        onPressed: () async {
                          final pts = int.tryParse(_pointsCtrl.text.trim()) ?? 0;
                          if (pts <= 0 || pts > st.loyaltyPoints) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(pts <= 0 ? 'Enter a valid number of points.' : 'You only have ${st.loyaltyPoints} points available.')),
                            );
                            return;
                          }
                          try {
                            final ok = await ref.read(rewardsProvider.notifier).redeemPointsToWallet(pts);
                            if (context.mounted && ok) {
                              _pointsCtrl.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Redeemed $pts points to wallet!')),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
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
                  Text('Transaction History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: svc.textPrimary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: (isKc ? ['wallet', 'loyalty', 'cashback'] : ['wallet', 'loyalty', 'cashback', 'deposits']).map((tab) {
                      final active = _ledgerTab == tab;
                      return ChoiceChip(
                        label: Text(tab.toUpperCase()),
                        selected: active,
                        selectedColor: accent,
                        backgroundColor: svc.cardColor,
                        labelStyle: TextStyle(
                          color: active ? (isKc ? const Color(0xFF101010) : Colors.white) : svc.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                        side: BorderSide(color: active ? accent : svc.borderColor),
                        showCheckmark: false,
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
                      color: isKc ? const Color(0xFF191919) : const Color(0xFFFAF5E6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: svc.borderColor),
                    ),
                    child: Text(
                      loyaltyCfg['is_enabled'] == true && ((loyaltyCfg['earn_rate_points'] ?? 0) as num) > 0
                          ? 'Loyalty Program: Earn ${loyaltyCfg['earn_rate_points']} pts per ₹${loyaltyCfg['earn_per_amount']} spent (1 pt = ₹${loyaltyCfg['redemption_value_per_point']}).'
                          : 'Loyalty point earning is currently inactive (0 pts) until configured by admin.',
                      style: TextStyle(fontSize: 12.5, color: isKc ? const Color(0xFFBDB8AC) : AppColors.forestGreen),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _metricCard(String title, String value, String sub, ThulirvaService svc) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: svc.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: svc.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: svc.textSecondary)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 11, color: svc.textSecondary)),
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
