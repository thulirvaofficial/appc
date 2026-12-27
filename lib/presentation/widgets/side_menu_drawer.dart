import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/auth_provider.dart';
import '../../providers/service_provider.dart';
import '../auth/login_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/my_orders_screen.dart';
import '../profile/about_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../profile/addresses_screen.dart';
import '../profile/offers_screen.dart';
import '../../core/services/app_update_service.dart';
import 'app_settings_dialog.dart';
import 'app_update_dialog.dart';

class SideMenuDrawer extends ConsumerWidget {
  final void Function(int tabIndex)? onSelectTab;

  const SideMenuDrawer({super.key, this.onSelectTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final user = authState.user;

    final initial = (user?.name.isNotEmpty == true)
        ? user!.name[0].toUpperCase()
        : (isKc ? 'K' : 'T');

    return Drawer(
      backgroundColor: isKc ? const Color(0xFF191919) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // User Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              decoration: BoxDecoration(
                color: isKc ? const Color(0xFF101010) : Colors.white,
                border: Border(bottom: BorderSide(color: svc.borderColor)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isKc ? Colors.white : AppColors.forestGreen,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                        width: 1.5,
                      ),
                    ),
                    child: isKc
                        ? ClipOval(
                            child: Image.asset('assets/images/kari_and_catch_logo.png', fit: BoxFit.contain),
                          )
                        : Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Guest Customer',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: svc.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? (isKc ? 'Sign in for fresh pre-orders' : 'Sign in for farm deliveries'),
                          style: AppTypography.bodySmall.copyWith(
                            color: svc.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Navigation Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _buildMenuItem(
                    icon: Icons.home_outlined,
                    title: 'Home',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      onSelectTab?.call(0);
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.grid_view_outlined,
                    title: isKc ? 'Meat & Seafood Categories' : 'Shop by Category',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      onSelectTab?.call(1);
                    },
                  ),
                  if (isKc)
                    _buildMenuItem(
                      icon: Icons.search_rounded,
                      title: 'Search Cuts & Seafood',
                      svc: svc,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab?.call(2);
                      },
                    )
                  else ...[
                    _buildMenuItem(
                      icon: Icons.calendar_month_outlined,
                      title: 'Milk Subscription',
                      svc: svc,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab?.call(2);
                      },
                    ),
                    _buildMenuItem(
                      icon: Icons.event_repeat_outlined,
                      title: 'My Subscriptions',
                      svc: svc,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SubscriptionsScreen(initialTabIndex: 1)),
                        );
                      },
                    ),
                  ],
                  _buildMenuItem(
                    icon: Icons.receipt_long_outlined,
                    title: 'My Orders',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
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
                    icon: Icons.location_on_outlined,
                    title: 'My Addresses',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AddressesScreen()),
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.confirmation_number_outlined,
                    title: 'My Wallet & Offers',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OffersScreen()),
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.notifications_none_outlined,
                    title: 'Notifications',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.help_outline,
                    title: isKc ? 'Customer Support' : 'Help & Support',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      _showHelpDialog(context, svc);
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.info_outline,
                    title: svc.aboutTitle,
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AboutScreen()),
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    svc: svc,
                    onTap: () {
                      Navigator.pop(context);
                      AppSettingsDialog.show(context);
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.system_update_outlined,
                    title: 'Check for Updates',
                    svc: svc,
                    onTap: () async {
                      Navigator.pop(context);
                      final scaffoldMessenger = ScaffoldMessenger.of(context);
                      scaffoldMessenger.showSnackBar(
                        SnackBar(
                          content: Text('Checking for ${svc.brandWordmark} updates...'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                      final info = await ref.read(appUpdateProvider.notifier).checkForUpdate(manualCheck: true);
                      if (info != null && info.updateAvailable && context.mounted) {
                        AppUpdateDialog.show(context, info);
                      } else if (context.mounted) {
                        scaffoldMessenger.showSnackBar(
                          SnackBar(
                            content: Text('App is up to date (v${info?.currentVersion ?? "latest"}).'),
                            backgroundColor: isKc ? const Color(0xFF222222) : AppColors.forestGreen,
                          ),
                        );
                      }
                    },
                  ),
                  Divider(height: 16, color: svc.borderColor),
                  if (authState.isAuthenticated)
                    _buildMenuItem(
                      icon: Icons.logout,
                      title: 'Logout',
                      svc: svc,
                      textColor: isKc ? const Color(0xFFFCA5A5) : AppColors.cancelled,
                      iconColor: isKc ? const Color(0xFFFCA5A5) : AppColors.cancelled,
                      onTap: () async {
                        Navigator.pop(context);
                        await ref.read(authProvider.notifier).logout();
                        if (context.mounted) {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (route) => false,
                          );
                        }
                      },
                    )
                  else
                    _buildMenuItem(
                      icon: Icons.login,
                      title: 'Login / Register',
                      svc: svc,
                      textColor: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      iconColor: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                        );
                      },
                    ),
                ],
              ),
            ),

            // Footer branding
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                isKc
                    ? 'KARI & CATCH • Fresh Cuts & Coastal Catch'
                    : 'THULIRVA v1.0.0 • Rooted in Nature',
                style: AppTypography.bodySmall.copyWith(
                  color: svc.textSecondary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required ThulirvaService svc,
    required VoidCallback onTap,
    Color? textColor,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: iconColor ?? (svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
        size: 22,
      ),
      title: Text(
        title,
        style: AppTypography.bodyLarge.copyWith(
          color: textColor ?? svc.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
        ),
      ),
      onTap: onTap,
      dense: true,
      horizontalTitleGap: 12,
    );
  }

  void _showHelpDialog(BuildContext context, ThulirvaService svc) {
    final isKc = svc.isKc;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: svc.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.headset_mic, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                svc.supportHeading,
                style: TextStyle(color: svc.textPrimary, fontSize: 18),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Phone / WhatsApp:\n+91 93606 71533', style: TextStyle(fontWeight: FontWeight.w600, color: svc.textPrimary)),
              const SizedBox(height: 12),
              Text('Email:\nsupport@thulirva.com', style: TextStyle(fontWeight: FontWeight.w600, color: svc.textPrimary)),
              const SizedBox(height: 12),
              Text(
                isKc ? 'Pre-Order Support Hours:\n7:00 AM – 9:00 PM (All 7 Days)' : 'Morning Support Hours:\n5:30 AM – 8:00 PM (All 7 Days)',
                style: TextStyle(color: svc.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: TextStyle(color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)),
          ),
        ],
      ),
    );
  }
}

