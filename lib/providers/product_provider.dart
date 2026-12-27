import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../data/models/product_model.dart';
import 'api_provider.dart';
import 'service_provider.dart';

class ProductState {
  final List<ProductModel> allProducts;
  final bool isLoading;
  final String? errorMessage;
  final String selectedCategory;
  final String searchQuery;
  final String sortBy; // 'popular', 'price_asc', 'price_desc'

  ProductState({
    this.allProducts = const [],
    this.isLoading = false,
    this.errorMessage,
    this.selectedCategory = 'All',
    this.searchQuery = '',
    this.sortBy = 'popular',
  });

  ProductState copyWith({
    List<ProductModel>? allProducts,
    bool? isLoading,
    String? errorMessage,
    String? selectedCategory,
    String? searchQuery,
    String? sortBy,
  }) {
    return ProductState(
      allProducts: allProducts ?? this.allProducts,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
    );
  }

  List<ProductModel> get filteredProducts {
    List<ProductModel> list = [...allProducts];

    // Category filter
    if (selectedCategory != 'All') {
      final catLower = selectedCategory.toLowerCase().trim();
      list = list.where((p) {
        final pCat = p.category.toLowerCase().trim();
        final pCatName = (p.categoryName ?? '').toLowerCase().trim();
        if (pCat.isNotEmpty && (pCat == catLower || pCat.contains(catLower) || catLower.contains(pCat))) {
          return true;
        }
        if (pCatName.isNotEmpty && (pCatName == catLower || pCatName.contains(catLower) || catLower.contains(pCatName))) {
          return true;
        }
        return false;
      }).toList();
    }

    // Search query filter
    if (searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim().toLowerCase();
      list = list.where((p) {
        final nameMatch = p.name.toLowerCase().contains(q);
        final descMatch = (p.description ?? '').toLowerCase().contains(q);
        final catMatch = p.category.toLowerCase().contains(q);
        return nameMatch || descMatch || catMatch;
      }).toList();
    }

    // Sorting
    if (sortBy == 'price_asc') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (sortBy == 'price_desc') {
      list.sort((a, b) => b.price.compareTo(a.price));
    }

    return list;
  }

  List<ProductModel> get featuredProducts {
    return allProducts.take(6).toList();
  }
}

class ProductNotifier extends StateNotifier<ProductState> {
  final Ref ref;
  int _reqSeq = 0;

  ProductNotifier(this.ref) : super(ProductState(allProducts: const [], isLoading: true)) {
    ref.listen<ThulirvaService>(activeServiceProvider, (prev, next) {
      if (prev != next) {
        state = state.copyWith(
          allProducts: const [],
          selectedCategory: 'All',
          searchQuery: '',
          sortBy: 'default',
          isLoading: true,
          errorMessage: null,
        );
        fetchProducts();
      }
    });
    fetchProducts();
  }

  Future<void> fetchProducts() async {
    final reqId = ++_reqSeq;
    final svc = ref.read(activeServiceProvider).apiValue;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get(ApiEndpoints.products, queryParameters: {'service_type': svc});
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      final data = res.data;

      List<ProductModel> fetched = [];
      if (data is Map && data['success'] == true && data['products'] != null) {
        fetched = (data['products'] as List)
            .map((p) => ProductModel.fromJson(p as Map<String, dynamic>))
            .where((p) => p.status.toLowerCase() == 'active' && p.serviceType.toLowerCase() == svc)
            .toList();
      } else if (data is List) {
        fetched = data
            .map((p) => ProductModel.fromJson(p as Map<String, dynamic>))
            .where((p) => p.status.toLowerCase() == 'active' && p.serviceType.toLowerCase() == svc)
            .toList();
      }

      state = state.copyWith(
        allProducts: fetched,
        isLoading: false,
        errorMessage: null,
      );
    } catch (e) {
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to connect to server: $e',
      );
    }
  }

  void setCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setSortBy(String sort) {
    state = state.copyWith(sortBy: sort);
  }
}

final productProvider = StateNotifierProvider<ProductNotifier, ProductState>((ref) {
  return ProductNotifier(ref);
});
