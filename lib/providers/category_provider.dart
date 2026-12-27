import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../data/models/category_model.dart';
import 'api_provider.dart';
import 'service_provider.dart';

class CategoryState {
  final List<CategoryModel> categories;
  final bool isLoading;
  final String? errorMessage;
  final CategoryModel? selectedCategory;

  CategoryState({
    this.categories = const [],
    this.isLoading = false,
    this.errorMessage,
    this.selectedCategory,
  });

  CategoryState copyWith({
    List<CategoryModel>? categories,
    bool? isLoading,
    String? errorMessage,
    CategoryModel? selectedCategory,
  }) {
    return CategoryState(
      categories: categories ?? this.categories,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      selectedCategory: selectedCategory ?? this.selectedCategory,
    );
  }
}

class CategoryNotifier extends StateNotifier<CategoryState> {
  final Ref ref;
  int _reqSeq = 0;

  CategoryNotifier(this.ref) : super(CategoryState(isLoading: true)) {
    ref.listen<ThulirvaService>(activeServiceProvider, (prev, next) {
      if (prev != next) {
        state = CategoryState(categories: const [], selectedCategory: null, isLoading: true);
        fetchCategories();
      }
    });
    fetchCategories();
  }

  Future<void> fetchCategories() async {
    final reqId = ++_reqSeq;
    final svc = ref.read(activeServiceProvider).apiValue;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get(ApiEndpoints.categories, queryParameters: {'service_type': svc});
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      final data = res.data;

      if (data is Map && data['success'] == true && data['categories'] != null) {
        final list = (data['categories'] as List)
            .map((c) => CategoryModel.fromJson(c as Map<String, dynamic>))
            .where((c) => c.isActive && c.serviceType.toLowerCase() == svc)
            .toList();
        list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

        for (final oldCat in state.categories) {
          final newMatch = list.where((c) => c.id == oldCat.id).firstOrNull;
          if (newMatch != null && newMatch.mobileImageUrl != oldCat.mobileImageUrl && oldCat.mobileImageUrl.isNotEmpty) {
            CachedNetworkImage.evictFromCache(oldCat.mobileImageUrl);
          }
        }
        state = state.copyWith(categories: list, isLoading: false);
      } else if (data is List) {
        final list = data
            .map((c) => CategoryModel.fromJson(c as Map<String, dynamic>))
            .where((c) => c.isActive && c.serviceType.toLowerCase() == svc)
            .toList();
        list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

        for (final oldCat in state.categories) {
          final newMatch = list.where((c) => c.id == oldCat.id).firstOrNull;
          if (newMatch != null && newMatch.mobileImageUrl != oldCat.mobileImageUrl && oldCat.mobileImageUrl.isNotEmpty) {
            CachedNetworkImage.evictFromCache(oldCat.mobileImageUrl);
          }
        }
        state = state.copyWith(categories: list, isLoading: false);
      } else {
        state = state.copyWith(
          categories: const [],
          isLoading: false,
          errorMessage: 'No categories received from server',
        );
      }
    } catch (e) {
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to connect to server: $e',
      );
    }
  }

  void selectCategory(CategoryModel category) {
    state = state.copyWith(selectedCategory: category);
  }
}

final categoryProvider = StateNotifierProvider<CategoryNotifier, CategoryState>((ref) {
  return CategoryNotifier(ref);
});
