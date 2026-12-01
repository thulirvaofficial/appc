import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/loyalty_provider.dart';

class LoyaltyRewardsScreen extends ConsumerStatefulWidget {
  const LoyaltyRewardsScreen({super.key});

  @override
  ConsumerState<LoyaltyRewardsScreen> createState() => _LoyaltyRewardsScreenState();
}

class _LoyaltyRewardsScreenState extends ConsumerState<LoyaltyRewardsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(loyaltyProvider.notifier).loadAll());
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(loyaltyProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF6EE),
        appBar: AppBar(
          backgroundColor: AppColors.forestGreen,
          foregroundColor: Colors.white,
          title: const Text('Loyalty, Rewards & Pots', style: TextStyle(fontWeight: FontWeight.bold)),
          bottom: const TabBar(
            indicatorColor: Colors.amberAccent,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Points'),
              Tab(text: 'Rewards'),
              Tab(text: 'Curd Pots'),
            ],
          ),
        ),
        body: st.isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildPointsTab(st),
                  _buildRewardsTab(st),
                  _buildPotsTab(st),
                ],
              ),
      ),
    );
  }

  Widget _buildPointsTab(LoyaltyState st) {
    return RefreshIndicator(
      onRefresh: () => ref.read(loyaltyProvider.notifier).loadAll(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1B4332), Color(0xFF2D6A4F)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AVAILABLE LOYALTY BALANCE', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('${st.availablePoints} pts', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Reward / Store Credit: ₹${st.storeCreditBalance.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFFFFE082), fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Lifetime Earned: ${st.lifetimeEarned}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(width: 16),
                    Text('Redeemed: ${st.lifetimeRedeemed}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('Recent Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1B4332))),
          const SizedBox(height: 8),
          if (st.transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No loyalty transactions yet.')),
            )
          else
            ...st.transactions.map((t) {
              final pts = int.tryParse((t['points'] ?? 0).toString()) ?? 0;
              final credit = double.tryParse((t['credit_amount'] ?? 0).toString()) ?? 0;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(t['description']?.toString() ?? t['type']?.toString() ?? 'Transaction', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  subtitle: Text(t['created_at']?.toString().substring(0, 10) ?? ''),
                  trailing: Text(
                    '${pts != 0 ? "${pts > 0 ? '+' : ''}$pts pts " : ""}${credit > 0 ? "+₹${credit.toStringAsFixed(0)}" : ""}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: (pts >= 0 && credit >= 0) ? Colors.green.shade800 : Colors.red),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRewardsTab(LoyaltyState st) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (st.rewards.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No rewards available right now.')),
          )
        else
          ...st.rewards.map((r) {
            final reqPts = int.tryParse((r['points_required'] ?? 0).toString()) ?? 0;
            final canRedeem = st.availablePoints >= reqPts;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(r['name']?.toString() ?? 'Reward', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                        Chip(label: Text('$reqPts pts', style: const TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    if ((r['description'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(r['description'].toString(), style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.forestGreen, foregroundColor: Colors.white),
                        onPressed: canRedeem
                            ? () async {
                                final err = await ref.read(loyaltyProvider.notifier).redeemReward(r['id'].toString());
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(err ?? 'Reward redeemed! Check your unlocked codes.')),
                                );
                              }
                            : null,
                        child: Text(canRedeem ? 'Redeem Reward' : 'Need ${reqPts - st.availablePoints} more pts'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        if (st.redemptions.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text('My Redeemed Codes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1B4332))),
          const SizedBox(height: 8),
          ...st.redemptions.map((red) => Card(
                child: ListTile(
                  title: Text(red['reward_name']?.toString() ?? ''),
                  subtitle: Text('Code: ${red['coupon_code']} • Status: ${red['status']}'),
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildPotsTab(LoyaltyState st) {
    if (st.potDeposits.isEmpty) {
      return const Center(child: Text('No curd pot deposits found yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: st.potDeposits.length,
      itemBuilder: (_, i) {
        final p = st.potDeposits[i];
        final status = (p['status'] ?? 'issued').toString();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['pot_reference']} • ${p['product_name']} (x${p['quantity']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Deposit: ₹${p['total_deposit']} • Status: ${status.toUpperCase()}'),
                if (status == 'returned')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Curd Pot Return – ₹${p['total_deposit']} credited.',
                      style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold),
                    ),
                  ),
                if (status == 'issued') ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () async {
                      final err = await ref.read(loyaltyProvider.notifier).requestPotReturn(p['id'].toString());
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err ?? 'Pot return requested!')),
                      );
                    },
                    child: const Text('Request Pot Return'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

