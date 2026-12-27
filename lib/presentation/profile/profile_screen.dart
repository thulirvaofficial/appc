import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/id_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../auth/login_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/my_orders_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../widgets/thulirva_app_bar.dart';
import '../widgets/app_settings_dialog.dart';
import 'about_screen.dart';
import 'addresses_screen.dart';
import 'my_profile_screen.dart';
import '../loyalty/rewards_wallet_screen.dart';
import '../widgets/ai_assistant_sheet.dart';
import 'offers_screen.dart';
import '../support/support_tickets_screen.dart';

class ProfileScreen extends ConsumerWidget {
  final void Function(int tabIndex)? onSelectTab;

  const ProfileScreen({super.key, this.onSelectTab});

  void _showSettingsDialog(BuildContext context) {
    AppSettingsDialog.show(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final user = authState.user;
    final initial = (user?.name.isNotEmpty == true) ? user!.name[0].toUpperCase() : (isKc ? 'K' : 'T');

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: ThulirvaAppBar(
        showBack: false,
        showNotifications: true,
        showSettings: true,
        onSettingsTap: () => _showSettingsDialog(context),
        showCart: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
          child: Column(
            children: [
              // 1. Pastoral Farm Header Card (Clickable -> Opens My Profile Screen)
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyProfileScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  width: double.infinity,
                  height: 130,
                  decoration: BoxDecoration(
                    color: svc.primaryColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isKc ? const Color(0xFF65512C) : Colors.transparent,
                      width: isKc ? 1.4 : 0,
                    ),
                    gradient: isKc
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF222222), Color(0xFF101010)],
                          )
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: isKc ? Colors.black.withValues(alpha: 0.45) : AppColors.forestGreen.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (!isKc)
                        Positioned.fill(
                          child: Image.asset(
                            'assets/images/profile_clean_bg.png',
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(color: AppColors.forestGreen),
                          ),
                        )
                      else
                        Positioned(
                          right: -14,
                          top: -10,
                          bottom: -10,
                          child: Opacity(
                            opacity: 0.22,
                            child: Image.asset(
                              'assets/images/kari_and_catch_logo.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),

                      // User Info Row (Rendered EXACTLY ONCE via Flutter Widgets)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            // User Avatar Circle
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: (user?.profilePhoto != null && user!.profilePhoto!.trim().isNotEmpty)
                                    ? CachedNetworkImage(
                                        imageUrl: ApiEndpoints.resolveImageUrl(user.profilePhoto!),
                                        fit: BoxFit.cover,
                                        width: 58,
                                        height: 58,
                                        placeholder: (_, __) => const Center(
                                          child: SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.forestGreen,
                                            ),
                                          ),
                                        ),
                                        errorWidget: (_, __, ___) => Center(
                                          child: Text(
                                            initial,
                                            style: TextStyle(
                                              color: isKc ? const Color(0xFF101010) : AppColors.forestGreen,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          initial,
                                          style: TextStyle(
                                            color: isKc ? const Color(0xFF101010) : AppColors.forestGreen,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Name, Email, and Customer Badge
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    user?.name ?? 'Valued Customer',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user?.email ?? (isKc ? 'customer@kariandcatch.com' : 'customer@thulirva.com'),
                                    style: TextStyle(
                                      color: isKc ? const Color(0xFFBDB8AC) : Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () => IdFormatter.copyToClipboard(context, IdFormatter.formatCustomerId(user?.id), label: 'Customer ID'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: isKc ? const Color(0xFF2A2215) : const Color(0xFFDCEFD7),
                                        borderRadius: BorderRadius.circular(12),
                                        border: isKc ? Border.all(color: const Color(0xFF65512C)) : null,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              IdFormatter.formatCustomerId(user?.id),
                                              style: TextStyle(
                                                color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                fontFamily: 'monospace',
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(Icons.copy, size: 10, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Edit Profile Pencil Icon
                            IconButton(
                              icon: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.25),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.edit, color: Colors.white, size: 16),
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const MyProfileScreen()),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Profile Menu Options (Strictly isolated per service)
              if (isKc) ...[
                _buildMenuItem(
                  icon: Icons.person_outline,
                  title: 'My Profile',
                  subtitle: 'Personal details, phone & photo',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyProfileScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: 'My Orders',
                  subtitle: 'Track meat & seafood pre-orders',
                  isKc: true,
                  onTap: () {
                    if (onSelectTab != null) {
                      onSelectTab!(3);
                    } else {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const MyOrdersScreen()));
                    }
                  },
                ),
                _buildMenuItem(
                  icon: Icons.location_on_outlined,
                  title: 'My Addresses',
                  subtitle: 'Manage KC delivery locations',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddressesScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'My Wallet & Offers',
                  subtitle: 'Wallet balance, coupons & KC deals',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OffersScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.payments_outlined,
                  title: 'My Payments',
                  subtitle: 'UPI references, wallet & order receipts',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsWalletScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.support_agent_outlined,
                  title: 'Customer Support',
                  subtitle: 'Kari & Catch order & prep assistance',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportTicketsScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.info_outline,
                  title: 'About Kari & Catch',
                  subtitle: 'Fresh cuts, hygiene & coastal sourcing',
                  isKc: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen())),
                ),
                _buildMenuItem(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy Policy',
                  subtitle: 'How Kari & Catch protects your data',
                  isKc: true,
                  onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF222222),
                      title: const Text('Privacy Policy — Kari & Catch', style: TextStyle(color: Color(0xFFF8F4E9))),
                      content: const Text(
                        'Kari & Catch collects your name, phone number, email, and delivery location solely to prepare fresh meat & seafood pre-orders, check delivery coverage, and send order status updates. We never sell customer data.',
                        style: TextStyle(color: Color(0xFFBDB8AC)),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close', style: TextStyle(color: Color(0xFFD6A85F))),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildMenuItem(
                  icon: Icons.description_outlined,
                  title: 'Terms & Conditions',
                  subtitle: 'Pre-order slots, custom cuts & refunds',
                  isKc: true,
                  onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF222222),
                      title: const Text('Terms & Conditions — Kari & Catch', style: TextStyle(color: Color(0xFFF8F4E9))),
                      content: const Text(
                        'All Kari & Catch orders are freshly cut and cleaned to order for your selected delivery slot. Cancellations are allowed before preparation begins. Delivery zones, charges, and slot availability are validated server-side.',
                        style: TextStyle(color: Color(0xFFBDB8AC)),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close', style: TextStyle(color: Color(0xFFD6A85F))),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                _buildMenuItem(
                  icon: Icons.person_outline,
                  title: 'My Profile',
                  subtitle: 'Personal details, address & photo',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MyProfileScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: 'My Orders',
                  subtitle: 'Track and manage orders',
                  onTap: () {
                    if (onSelectTab != null) {
                      onSelectTab!(3);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MyOrdersScreen()),
                      );
                    }
                  },
                ),
                _buildMenuItem(
                  icon: Icons.calendar_month_outlined,
                  title: 'My Subscriptions',
                  subtitle: 'Active daily milk & dairy plans',
                  onTap: () {
                    if (onSelectTab != null) {
                      onSelectTab!(2);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SubscriptionsScreen(initialTabIndex: 1)),
                      );
                    }
                  },
                ),
                _buildMenuItem(
                  icon: Icons.location_on_outlined,
                  title: 'My Addresses',
                  subtitle: 'Manage delivery addresses',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AddressesScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Wallet, Loyalty & Deposits',
                  subtitle: 'Balance, points, cashback & bottle rewards',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RewardsWalletScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.wallet_outlined,
                  title: 'My Wallet & Offers',
                  subtitle: 'Wallet, rewards and offers',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const OffersScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.auto_awesome,
                  title: 'AI Support Assistant',
                  subtitle: 'Chat in English or தமிழ் (Orders, Wallet, Prices)',
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const AiAssistantSheet(),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.notifications_none_outlined,
                  title: 'Notifications',
                  subtitle: 'Order updates and offers',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.help_outline,
                  title: 'Help & Support',
                  subtitle: 'Customer care & support tickets',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SupportTicketsScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.info_outline,
                  title: 'About Thulirva',
                  subtitle: 'About the company',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AboutScreen()),
                    );
                  },
                ),
                _buildMenuItem(
                  icon: Icons.settings_outlined,
                  title: 'Settings',
                  subtitle: 'App/account settings',
                  onTap: () => _showSettingsDialog(context),
                ),
              ],
              const SizedBox(height: 10),

              // 3. Red Logout Card
              GestureDetector(
                onTap: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: isKc ? const Color(0xFF222222) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isKc ? const Color(0xFF7F1D1D) : const Color(0xFFFFCDD2),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withValues(alpha: isKc ? 0.12 : 0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isKc ? const Color(0xFF3A1A1A) : const Color(0xFFFFEBEE),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.power_settings_new,
                          color: isKc ? const Color(0xFFFCA5A5) : const Color(0xFFD32F2F),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        'Logout',
                        style: TextStyle(
                          color: isKc ? const Color(0xFFFCA5A5) : const Color(0xFFD32F2F),
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.chevron_right,
                        color: isKc ? const Color(0xFFFCA5A5) : const Color(0xFFD32F2F),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isKc = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isKc ? const Color(0xFF222222) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isKc ? const Color(0xFF65512C) : const Color(0xFFE5EDE2), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isKc ? 0.3 : 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isKc ? const Color(0xFF191919) : const Color(0xFFF2F7F0),
                    shape: BoxShape.circle,
                    border: isKc ? Border.all(color: const Color(0xFF65512C)) : null,
                  ),
                  child: Icon(icon, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: isKc ? const Color(0xFFBDB8AC) : const Color(0xFF6E8072),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: isKc ? const Color(0xFFB89146) : const Color(0xFFA5B8AA), size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
