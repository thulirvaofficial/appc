import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/cart_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/service_provider.dart';
import '../cart/cart_screen.dart';
import '../widgets/customer_search_bar.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/product_card.dart';

class ProductsListScreen extends ConsumerStatefulWidget {
  final String? categoryName;
  final String? initialSearchQuery;
  final String? titleOverride;

  const ProductsListScreen({
    super.key,
    this.categoryName,
    this.initialSearchQuery,
    this.titleOverride,
  });

  @override
  ConsumerState<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends ConsumerState<ProductsListScreen> {
  final TextEditingController _searchController = TextEditingController();

  final List<String> _categoryTabs = [
    'All',
    'Milk',
    'Curd',
    'Paneer',
    'Ghee',
    'Oils',
    'Masalas',
    'Vegan',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.categoryName != null) {
        ref.read(productProvider.notifier).setCategory(widget.categoryName!);
      }
      if (widget.initialSearchQuery != null && widget.initialSearchQuery!.isNotEmpty) {
        _searchController.text = widget.initialSearchQuery!;
        ref.read(productProvider.notifier).setSearchQuery(widget.initialSearchQuery!);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSortDialog() {
    final svc = ref.read(activeServiceProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: svc.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final currentSort = ref.watch(productProvider).sortBy;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sort Products By', style: AppTypography.titleLarge.copyWith(color: svc.textPrimary)),
              const SizedBox(height: 14),
              RadioGroup<String>(
                groupValue: currentSort,
                onChanged: (val) {
                  if (val != null) {
                    ref.read(productProvider.notifier).setSortBy(val);
                    Navigator.pop(context);
                  }
                },
                child: Column(
                  children: [
                    RadioListTile<String>(
                      activeColor: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      title: Text('Popular / Featured', style: TextStyle(color: svc.textPrimary)),
                      value: 'popular',
                    ),
                    RadioListTile<String>(
                      activeColor: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      title: Text('Price: Low to High', style: TextStyle(color: svc.textPrimary)),
                      value: 'price_asc',
                    ),
                    RadioListTile<String>(
                      activeColor: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      title: Text('Price: High to Low', style: TextStyle(color: svc.textPrimary)),
                      value: 'price_desc',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final productState = ref.watch(productProvider);
    final categoryState = ref.watch(categoryProvider);
    final products = productState.filteredProducts;
    final tabs = categoryState.categories.isNotEmpty
        ? ['All', ...categoryState.categories.map((c) => c.name)]
        : (isKc ? const ['All'] : _categoryTabs);

    final title = widget.titleOverride ??
        (widget.categoryName != null
            ? widget.categoryName!
            : (productState.selectedCategory != 'All'
                ? productState.selectedCategory
                : (isKc ? 'Kari & Catch Cuts' : 'Dairy Products')));

    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: canPop
            ? IconButton(
                icon: Icon(Icons.arrow_back, color: svc.textPrimary),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          title,
          style: TextStyle(
            color: svc.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: svc.headerColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.tune, color: isKc ? const Color(0xFFD6A85F) : AppColors.textDark),
            onPressed: _showSortDialog,
          ),
          Consumer(
            builder: (context, ref, _) {
              final cartCount = ref.watch(cartProvider).totalItemCount;
              return IconButton(
                icon: Badge(
                  isLabelVisible: cartCount > 0,
                  backgroundColor: AppColors.cancelled,
                  label: Text(
                    '$cartCount',
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  child: Icon(
                    Icons.shopping_cart_outlined,
                    color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                  ),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CartScreen()),
                  );
                },
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Dedicated Pill Search Bar
          Container(
            color: svc.headerColor,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: CustomerSearchBar(
              controller: _searchController,
              hintText: svc.searchHint,
              onChanged: (val) {
                ref.read(productProvider.notifier).setSearchQuery(val.trim());
              },
              onClear: () {
                ref.read(productProvider.notifier).setSearchQuery('');
              },
              onSubmitted: (val) {
                ref.read(productProvider.notifier).setSearchQuery(val.trim());
              },
            ),
          ),

          // Filter Chips Row
          Container(
            color: svc.headerColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final tab = tabs[index];
                  final isSelected = productState.selectedCategory.toLowerCase() == tab.toLowerCase();

                  return ChoiceChip(
                    label: Text(tab),
                    selected: isSelected,
                    onSelected: (_) {
                      ref.read(productProvider.notifier).setCategory(tab);
                    },
                    selectedColor: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                    backgroundColor: isKc ? const Color(0xFF222222) : Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? (isKc ? const Color(0xFF101010) : Colors.white)
                          : svc.textPrimary,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: isSelected
                          ? (isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)
                          : svc.borderColor,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  );
                },
              ),
            ),
          ),

          // Products Grid
          Expanded(
            child: productState.isLoading && products.isEmpty
                ? LoadingIndicator(message: isKc ? 'Loading fresh cuts...' : 'Loading products...')
                : products.isEmpty
                    ? EmptyStateView(
                        title: isKc ? 'No Cuts Found' : 'No Products Found',
                        message: 'Try adjusting your search query or category filter.',
                        emoji: isKc ? '🥩' : '🔍',
                        buttonText: 'Reset Filters',
                        onButtonPressed: () {
                          _searchController.clear();
                          ref.read(productProvider.notifier).setCategory('All');
                          ref.read(productProvider.notifier).setSearchQuery('');
                        },
                      )
                    : RefreshIndicator(
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                        onRefresh: () => ref.read(productProvider.notifier).fetchProducts(),
                        child: GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            return ProductCard(product: products[index]);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
