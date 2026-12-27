import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/category_model.dart';
import '../../providers/category_provider.dart';
import '../../providers/service_provider.dart';
import '../products/products_list_screen.dart';
import '../widgets/category_card.dart';
import '../widgets/thulirva_app_bar.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  final void Function(int tabIndex)? onNavigateToTab;

  const CategoriesScreen({super.key, this.onNavigateToTab});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(categoryProvider.notifier).fetchCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final categoryState = ref.watch(categoryProvider);
    final svc = ref.watch(activeServiceProvider);
    final categories = categoryState.categories;

    return Scaffold(
      backgroundColor: svc.canvasColor,
      appBar: ThulirvaAppBar(
        showBack: Navigator.canPop(context),
        showSearch: true,
        onSearchTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ProductsListScreen(initialSearchQuery: ''),
            ),
          );
        },
        showCart: true,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: svc.isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
          onRefresh: () => ref.read(categoryProvider.notifier).fetchCategories(),
          child: _buildBody(categoryState, categories, svc),
        ),
      ),
    );
  }

  Widget _buildBody(CategoryState state, List<CategoryModel> categories, ThulirvaService svc) {
    final isKc = svc.isKc;
    // 1. Loading state with no cached categories
    if (state.isLoading && categories.isEmpty) {
      return Center(
        child: CircularProgressIndicator(
          color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
          strokeWidth: 2.5,
        ),
      );
    }

    // 2. Error state with no cached categories
    if (state.errorMessage != null && categories.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 60),
          Icon(Icons.cloud_off_rounded, size: 56, color: svc.textSecondary),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Unable to load categories',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: svc.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              state.errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: svc.textSecondary),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: ElevatedButton.icon(
              onPressed: () => ref.read(categoryProvider.notifier).fetchCategories(),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: svc.buttonBg,
                foregroundColor: svc.buttonFg,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ),
        ],
      );
    }

    // 3. Empty state
    if (categories.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          Center(
            child: isKc
                ? Image.asset(
                    'assets/images/kari_and_catch_logo.png',
                    width: 64,
                    height: 64,
                    fit: BoxFit.contain,
                  )
                : const Text('🌾', style: TextStyle(fontSize: 48)),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              isKc ? 'No Kari & Catch categories found' : 'No categories found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: svc.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Please check back later or pull down to refresh.',
              style: TextStyle(fontSize: 13, color: svc.textSecondary),
            ),
          ),
        ],
      );
    }

    // 4. Dynamic Categories List
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      children: [
        Center(
          child: Text(
            isKc ? 'Meat & Seafood Categories' : 'Categories',
            style: TextStyle(
              color: svc.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            isKc
                ? 'Fresh chicken, mutton, fish, prawns & ready-to-cook'
                : 'Explore our fresh & natural product ranges',
            style: TextStyle(
              color: svc.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Dynamic category cards loaded directly from centralized backend
        ...categories.map((cat) => CategoryCard(category: cat)),
        const SizedBox(height: 16),
      ],
    );
  }
}
