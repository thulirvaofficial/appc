import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;
import '../core/constants/api_endpoints.dart';
import '../core/constants/app_colors.dart';
import '../core/services/app_update_service.dart';
import '../providers/cart_provider.dart';
import '../providers/category_provider.dart';
import '../providers/current_tab_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../providers/service_provider.dart';
import 'cart/cart_screen.dart';
import 'categories/categories_screen.dart';
import 'home/home_screen.dart';
import 'orders/my_orders_screen.dart';
import 'products/products_list_screen.dart';
import 'profile/profile_screen.dart';
import 'subscriptions/subscriptions_screen.dart';
import 'widgets/app_update_dialog.dart';
import 'widgets/side_menu_drawer.dart';

class MainWrapper extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainWrapper({super.key, this.initialIndex = 0});

  @override
  ConsumerState<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends ConsumerState<MainWrapper> {
  late int _currentIndex;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<int> _tabHistory = [];
  socket_io.Socket? _syncSocket;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _tabHistory.add(_currentIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(currentTabProvider.notifier).state = _currentIndex;
        _checkAppUpdate();
        _connectRealtimeSync();
      }
    });
  }

  void _connectRealtimeSync() {
    try {
      final serverRoot = ApiEndpoints.baseUrl.replaceAll('/api', '');
      _syncSocket = socket_io.io(
        serverRoot,
        socket_io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .enableReconnection()
            .build(),
      );
      _syncSocket?.on('product:updated', (_) {
        if (mounted) ref.read(productProvider.notifier).fetchProducts();
      });
      _syncSocket?.on('category:updated', (_) {
        if (mounted) {
          ref.read(categoryProvider.notifier).fetchCategories();
          ref.read(productProvider.notifier).fetchProducts();
        }
      });
      _syncSocket?.on('order:updated', (_) {
        if (mounted) ref.read(orderProvider.notifier).fetchOrders();
      });
      _syncSocket?.on('order:created', (_) {
        if (mounted) ref.read(orderProvider.notifier).fetchOrders();
      });
      _syncSocket?.on('notification:new', (_) {
        if (mounted) ref.read(notificationProvider.notifier).fetchNotifications();
      });
    } catch (e) {
      debugPrint('⚠️ [REALTIME SYNC] Socket init error: $e');
    }
  }

  @override
  void dispose() {
    _syncSocket?.dispose();
    super.dispose();
  }

  Future<void> _checkAppUpdate() async {
    try {
      final info = await ref.read(appUpdateProvider.notifier).checkForUpdate();
      if (info != null && info.updateAvailable && mounted) {
        AppUpdateDialog.show(context, info);
      }
    } catch (e) {
      debugPrint('⚠️ [APP UPDATE] Startup check error: $e');
    }
  }

  void _onTabTapped(int index) {
    if (index == 3) {
      ref.read(orderProvider.notifier).fetchOrders();
    }
    if (_currentIndex != index) {
      _tabHistory.add(index);
    }
    ref.read(currentTabProvider.notifier).state = index;
    setState(() => _currentIndex = index);
  }

  void openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final syncedTab = ref.watch(currentTabProvider);
    final activeService = ref.watch(activeServiceProvider);
    final isKc = activeService.isKc;
    final cartCount = ref.watch(cartProvider).totalItemCount;
    if (syncedTab != _currentIndex) {
      _currentIndex = syncedTab;
    }

    ref.listen<ThulirvaService>(activeServiceProvider, (prev, next) {
      if (prev != null && prev != next && _currentIndex == 2) {
        ref.read(currentTabProvider.notifier).state = 0;
        if (mounted) setState(() => _currentIndex = 0);
      }
    });

    final screens = [
      HomeScreen(onOpenDrawer: openDrawer, onNavigateToTab: _onTabTapped),
      CategoriesScreen(onNavigateToTab: _onTabTapped),
      if (isKc)
        const ProductsListScreen(titleOverride: 'Search Cuts & Seafood')
      else
        SubscriptionsScreen(onNavigateToTab: _onTabTapped),
      MyOrdersScreen(onShopNow: () => _onTabTapped(0)),
      ProfileScreen(onSelectTab: _onTabTapped),
    ];

    return PopScope(
      canPop: _tabHistory.length <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabHistory.length > 1) {
          _tabHistory.removeLast();
          final prevTab = _tabHistory.last;
          ref.read(currentTabProvider.notifier).state = prevTab;
          setState(() {
            _currentIndex = prevTab;
          });
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: activeService.canvasColor,
        drawer: SideMenuDrawer(onSelectTab: _onTabTapped),
        body: IndexedStack(
          index: _currentIndex,
          children: screens,
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'thulirva_cart_fab',
          tooltip: isKc ? 'Open Kari & Catch Cart' : 'Open Shopping Cart',
          backgroundColor: isKc ? const Color(0xFFD6A85F) : const Color(0xFF164C38),
          foregroundColor: isKc ? const Color(0xFF101010) : const Color(0xFFF4DE93),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: isKc ? const Color(0xFF65512C) : AppColors.gold, width: 1.2),
          ),
          extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
          icon: Badge(
            isLabelVisible: cartCount > 0,
            backgroundColor: AppColors.cancelled,
            label: Text(
              '$cartCount',
              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w800),
            ),
            child: const Icon(Icons.shopping_cart_rounded, size: 20),
          ),
          label: const Text('Cart', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CartScreen()),
            );
          },
        ),
        bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isKc ? const Color(0xFF191919) : Colors.white,
          border: Border(top: BorderSide(color: isKc ? const Color(0xFF65512C) : const Color(0xFFE5EDE2), width: 1)),
          boxShadow: [
            BoxShadow(
              color: isKc ? Colors.black.withValues(alpha: 0.45) : AppColors.forestGreen.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  index: 0,
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  service: activeService,
                ),
                _buildNavItem(
                  index: 1,
                  label: 'Categories',
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  service: activeService,
                ),
                isKc
                    ? _buildNavItem(
                        index: 2,
                        label: 'Search',
                        icon: Icons.search_outlined,
                        activeIcon: Icons.search_rounded,
                        service: activeService,
                      )
                    : _buildNavItem(
                        index: 2,
                        label: 'Subscriptions',
                        icon: Icons.calendar_month_outlined,
                        activeIcon: Icons.calendar_month_rounded,
                        service: activeService,
                      ),
                _buildNavItem(
                  index: 3,
                  label: 'Orders',
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  service: activeService,
                ),
                _buildNavItem(
                  index: 4,
                  label: 'Profile',
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  service: activeService,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

  Widget _buildNavItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required ThulirvaService service,
    int badgeCount = 0,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: Semantics(
        label: label,
        selected: isSelected,
        button: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            onTap: () => _onTabTapped(index),
            borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? service.navSelectedBg : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: badgeCount > 0,
                backgroundColor: AppColors.cancelled,
                label: Text(
                  '$badgeCount',
                  style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
                ),
                child: Icon(
                  isSelected ? activeIcon : icon,
                  color: isSelected ? service.navActiveColor : service.navInactiveColor,
                  size: 20,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                  color: isSelected ? service.navActiveColor : service.navInactiveColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }
}
