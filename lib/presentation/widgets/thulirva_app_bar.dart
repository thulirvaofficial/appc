import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/cart_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/service_provider.dart';
import '../cart/cart_screen.dart';
import '../notifications/notifications_screen.dart';

class ThulirvaAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final Widget? leading;
  final bool showBack;
  final VoidCallback? onBack;
  final VoidCallback? onOpenDrawer;
  final bool showSearch;
  final VoidCallback? onSearchTap;
  final bool showCart;
  final bool showNotifications;
  final bool showSettings;
  final VoidCallback? onSettingsTap;
  final List<Widget>? customActions;
  final Color backgroundColor;
  final bool roundedBottom;

  const ThulirvaAppBar({
    super.key,
    this.leading,
    this.showBack = false,
    this.onBack,
    this.onOpenDrawer,
    this.showSearch = false,
    this.onSearchTap,
    this.showCart = true,
    this.showNotifications = false,
    this.showSettings = false,
    this.onSettingsTap,
    this.customActions,
    this.backgroundColor = Colors.transparent,
    this.roundedBottom = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeService = ref.watch(activeServiceProvider);
    final isKc = activeService.isKc;
    final cartState = ref.watch(cartProvider);
    final cartCount = cartState.totalItemCount;
    final notifState = ref.watch(notificationProvider);
    final unreadNotifs = notifState.unreadCount;

    final effectiveBg = isKc
        ? (backgroundColor == Colors.transparent ? activeService.headerColor : activeService.headerColor)
        : backgroundColor;
    final isDarkHeader = isKc ||
        effectiveBg == AppColors.forestGreen ||
        effectiveBg == AppColors.darkGreen ||
        effectiveBg == AppColors.deepGreen;

    final iconColor = isKc ? activeService.accentColor : (isDarkHeader ? Colors.white : AppColors.forestGreen);
    final textColor = isKc ? activeService.textPrimary : (isDarkHeader ? Colors.white : AppColors.forestGreen);
    final subColor = isKc ? activeService.accentColor : (isDarkHeader ? const Color(0xFFC8DBBF) : AppColors.naturalGreen);

    Widget? leadingWidget = leading;
    if (leadingWidget == null) {
      if (showBack || Navigator.canPop(context)) {
        leadingWidget = IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back_rounded, color: iconColor, size: 24),
          onPressed: onBack ?? () => Navigator.pop(context),
        );
      } else if (onOpenDrawer != null) {
        leadingWidget = IconButton(
          tooltip: 'Open Menu',
          icon: Icon(Icons.menu_rounded, color: iconColor, size: 24),
          onPressed: onOpenDrawer,
        );
      }
    }

    final actions = <Widget>[];

    if (customActions != null) {
      actions.addAll(customActions!);
    } else {
      if (showSearch) {
        actions.add(
          IconButton(
            tooltip: 'Search Products',
            icon: Icon(Icons.search_rounded, color: iconColor, size: 22),
            onPressed: onSearchTap,
          ),
        );
      }

      if (showNotifications) {
        actions.add(
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadNotifs > 0,
              backgroundColor: AppColors.cancelled,
              label: Text(
                '$unreadNotifs',
                style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
              ),
              child: Icon(Icons.notifications_outlined, color: iconColor, size: 22),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
          ),
        );
      }

      if (showCart) {
        actions.add(
          IconButton(
            tooltip: 'Shopping Cart',
            icon: Badge(
              isLabelVisible: cartCount > 0,
              backgroundColor: AppColors.cancelled,
              label: Text(
                '$cartCount',
                style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
              ),
              child: Icon(Icons.shopping_cart_outlined, color: iconColor, size: 22),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CartScreen()),
              );
            },
          ),
        );
      }

      if (showSettings) {
        actions.add(
          IconButton(
            icon: Icon(Icons.settings_outlined, color: iconColor, size: 22),
            onPressed: onSettingsTap,
          ),
        );
      }
    }

    return AppBar(
      backgroundColor: effectiveBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: isDarkHeader
          ? const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            )
          : const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
            ),
      shape: roundedBottom
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(26),
                bottomRight: Radius.circular(26),
              ),
            )
          : null,
      leading: leadingWidget,
      centerTitle: true,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
          Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: activeService.accentColor, width: 1.2),
            ),
            child: ClipOval(
              child: Image.asset(
                activeService.logoAsset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                activeService.brandWordmark,
                style: TextStyle(
                  color: textColor,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  height: 1.1,
                ),
              ),
              Text(
                activeService.brandTagline,
                style: TextStyle(
                  color: subColor,
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ],
        ),
      ),
      actions: actions,
    );
  }
}
