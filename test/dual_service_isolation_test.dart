import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thulirva_app/core/theme/app_theme.dart';
import 'package:thulirva_app/data/models/category_model.dart';
import 'package:thulirva_app/presentation/cart/cart_screen.dart';
import 'package:thulirva_app/presentation/home/widgets/service_switcher_bar.dart';
import 'package:thulirva_app/presentation/orders/my_orders_screen.dart';
import 'package:thulirva_app/presentation/profile/about_screen.dart';
import 'package:thulirva_app/presentation/profile/profile_screen.dart';
import 'package:thulirva_app/presentation/subscriptions/subscriptions_screen.dart';
import 'package:thulirva_app/presentation/widgets/category_card.dart';
import 'package:thulirva_app/presentation/widgets/side_menu_drawer.dart';
import 'package:thulirva_app/providers/cart_provider.dart';
import 'package:thulirva_app/providers/category_provider.dart';
import 'package:thulirva_app/providers/order_provider.dart';
import 'package:thulirva_app/providers/service_provider.dart';
import 'package:thulirva_app/providers/subscription_provider.dart';

class _FixedServiceNotifier extends ActiveServiceNotifier {
  _FixedServiceNotifier(ThulirvaService initial) : super() {
    state = initial;
  }
}

class _FakeOrderNotifier extends StateNotifier<OrderState> implements OrderNotifier {
  _FakeOrderNotifier() : super(OrderState(isLoading: false));

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #fetchOrders) return Future<void>.value();
    return null;
  }
}

class _FakeSubNotifier extends StateNotifier<SubscriptionState> implements SubscriptionNotifier {
  _FakeSubNotifier() : super(SubscriptionState(isLoading: false));

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #fetchPlans || invocation.memberName == #fetchSubscriptions) {
      return Future<void>.value();
    }
    return null;
  }
}

class _FakeCartNotifier extends StateNotifier<CartState> implements CartNotifier {
  _FakeCartNotifier() : super(CartState(items: []));

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #getCartCountForService) return 0;
    if (invocation.memberName == #loadCart) return Future<void>.value();
    return null;
  }
}

class _FakeCategoryNotifier extends StateNotifier<CategoryState> implements CategoryNotifier {
  _FakeCategoryNotifier(List<CategoryModel> cats) : super(CategoryState(categories: cats, isLoading: false));

  @override
  Future<void> fetchCategories() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _wrapKc(Widget child) {
  return ProviderScope(
    overrides: [
      activeServiceProvider.overrideWith((_) => _FixedServiceNotifier(ThulirvaService.meatSeafood)),
      orderProvider.overrideWith((_) => _FakeOrderNotifier()),
      subscriptionProvider.overrideWith((_) => _FakeSubNotifier()),
      cartProvider.overrideWith((_) => _FakeCartNotifier()),
      categoryProvider.overrideWith((_) => _FakeCategoryNotifier([
            CategoryModel(id: 18, name: 'Fresh Chicken', displayName: 'Fresh Chicken', serviceType: 'meat_seafood'),
          ])),
    ],
    child: MaterialApp(
      theme: AppTheme.kcDarkTheme,
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'thulirva_active_service': 'meat_seafood'});
  });

  test('Kari & Catch service uses exact requested luxury dark palette & asset', () {
    const kc = ThulirvaService.meatSeafood;
    expect(kc.isKc, isTrue);
    expect(kc.canvasColor, const Color(0xFF101010));
    expect(kc.headerColor, const Color(0xFF191919));
    expect(kc.cardColor, const Color(0xFF222222));
    expect(kc.accentColor, const Color(0xFFD6A85F));
    expect(kc.textPrimary, const Color(0xFFF8F4E9));
    expect(kc.textSecondary, const Color(0xFFBDB8AC));
    expect(kc.borderColor, const Color(0xFF65512C));
    expect(kc.logoAsset, 'assets/images/kari_and_catch_logo.png');
    expect(kc.brandWordmark, 'KARI & CATCH');
    expect(kc.subscriptionsEnabled, isFalse);
  });

  testWidgets('KC ProfileScreen shows exact 10 items and ZERO dairy/subscription leaks', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapKc(const ProfileScreen()));
    await tester.pumpAndSettle();

    final expectedItems = [
      'My Profile',
      'My Orders',
      'My Addresses',
      'My Wallet & Offers',
      'My Payments',
      'Customer Support',
      'About Kari & Catch',
      'Privacy Policy',
      'Terms & Conditions',
      'Logout',
    ];
    for (final label in expectedItems) {
      expect(find.text(label), findsOneWidget, reason: 'Missing KC profile item: $label');
    }

    expect(find.text('My Subscriptions'), findsNothing);
    expect(find.textContaining('Daily milk', findRichText: true), findsNothing);
    expect(find.textContaining('bottle', findRichText: true), findsNothing);
    expect(find.textContaining('Dairy', findRichText: true), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KC SubscriptionsScreen blocks dairy plans and renders Pre-Order Only Service', (tester) async {
    await tester.pumpWidget(_wrapKc(const SubscriptionsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Pre-Order Only Service'), findsOneWidget);
    expect(find.text('Browse Fresh Cuts'), findsOneWidget);
    expect(find.textContaining('Milk Plan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KC CartScreen, MyOrdersScreen, AboutScreen & SideMenuDrawer isolate branding', (tester) async {
    await tester.pumpWidget(_wrapKc(const CartScreen()));
    await tester.pumpAndSettle();
    expect(find.text('No Fresh Cuts in Cart'), findsOneWidget);
    expect(find.textContaining('cow milk', findRichText: true), findsNothing);
    expect(find.text('THULIRVA'), findsNothing);

    await tester.pumpWidget(_wrapKc(const MyOrdersScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Kari & Catch Orders'), findsOneWidget);
    expect(find.text('Subscriptions'), findsNothing);
    expect(find.text('No Kari & Catch Pre-Orders Yet'), findsOneWidget);

    await tester.pumpWidget(_wrapKc(const AboutScreen()));
    await tester.pumpAndSettle();
    expect(find.text('About Kari & Catch'), findsOneWidget);
    expect(find.text('KARI & CATCH'), findsOneWidget);
    expect(find.textContaining('grazing cows', findRichText: true), findsNothing);

    await tester.pumpWidget(_wrapKc(const Scaffold(body: SideMenuDrawer())));
    await tester.pumpAndSettle();
    expect(find.text('Search Cuts & Seafood'), findsOneWidget);
    expect(find.text('Milk Subscription'), findsNothing);
    expect(find.text('My Subscriptions'), findsNothing);
    expect(find.text('About Kari & Catch'), findsOneWidget);
  });

  testWidgets('ServiceSwitcherBar and CategoryCard have zero overflow at 320px width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapKc(Scaffold(
      body: Column(
        children: [
          const ServiceSwitcherBar(dailyCartCount: 2, meatCartCount: 1),
          CategoryCard(
            category: CategoryModel(
              id: 18,
              name: 'Fresh Chicken',
              displayName: 'Fresh Chicken',
              description: 'Antibiotic-free cuts.',
              serviceType: 'meat_seafood',
            ),
          ),
        ],
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

