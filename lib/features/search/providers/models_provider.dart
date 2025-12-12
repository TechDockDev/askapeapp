import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/search_model.dart';
import '../../../core/services/models_service.dart';

/// Provider for the ModelsService singleton
final modelsServiceProvider = Provider<ModelsService>((ref) {
  return ModelsService();
});

/// Provider for fetching models from API
/// Returns AsyncValue with list of models
final modelsProvider = FutureProvider<List<SearchModel>>((ref) async {
  final modelsService = ref.read(modelsServiceProvider);
  final result = await modelsService.fetchModels();

  if (result.success) {
    return result.models;
  }

  throw Exception(result.error ?? 'Failed to load models');
});

/// Provider for available models with auto-refresh
final availableModelsProvider =
    StateNotifierProvider<
      AvailableModelsNotifier,
      AsyncValue<List<SearchModel>>
    >((ref) {
      return AvailableModelsNotifier(ref);
    });

class AvailableModelsNotifier
    extends StateNotifier<AsyncValue<List<SearchModel>>> {
  final Ref _ref;
  final ModelsService _modelsService;
  static const Duration _fetchTimeout = Duration(seconds: 15);

  AvailableModelsNotifier(this._ref)
    : _modelsService = ModelsService(),
      super(const AsyncValue.loading()) {
    _fetchModels();
  }

  Future<void> _fetchModels() async {
    state = const AsyncValue.loading();

    try {
      // Add timeout to prevent infinite loading
      final result = await _modelsService.fetchModels().timeout(
        _fetchTimeout,
        onTimeout: () {
          return ModelsResult.failure('Request timed out. Please try again.');
        },
      );

      if (result.success && result.models.isNotEmpty) {
        state = AsyncValue.data(result.models);
      } else {
        // Show error message
        state = AsyncValue.error(
          result.error ?? 'Unable to fetch models',
          StackTrace.current,
        );
      }
    } catch (e) {
      state = AsyncValue.error(
        'API Error: Unable to connect',
        StackTrace.current,
      );
    }
  }

  /// Refresh models from API
  Future<void> refresh() async {
    await _fetchModels();
  }

  /// Force refresh (bypass cache)
  Future<void> forceRefresh() async {
    state = const AsyncValue.loading();

    try {
      final result = await _modelsService
          .fetchModels(forceRefresh: true)
          .timeout(
            _fetchTimeout,
            onTimeout: () {
              return ModelsResult.failure(
                'Request timed out. Please try again.',
              );
            },
          );

      if (result.success && result.models.isNotEmpty) {
        state = AsyncValue.data(result.models);
      } else {
        state = AsyncValue.error(
          result.error ?? 'Unable to fetch models',
          StackTrace.current,
        );
      }
    } catch (e) {
      state = AsyncValue.error(
        'API Error: Unable to connect',
        StackTrace.current,
      );
    }
  }
}

/// Provider for selected models (multi-select)
/// Initialized with default models from API
final selectedModelsProvider =
    StateNotifierProvider<SelectedModelsNotifier, List<SearchModel>>((ref) {
      return SelectedModelsNotifier(ref);
    });

class SelectedModelsNotifier extends StateNotifier<List<SearchModel>> {
  final Ref _ref;

  SelectedModelsNotifier(this._ref) : super([]) {
    _initializeDefaults();
  }

  Future<void> _initializeDefaults() async {
    // Listen for available models to load
    _ref.listen(availableModelsProvider, (prev, next) {
      next.whenData((models) {
        if (state.isEmpty) {
          final defaults = models.where((m) => m.isDefault).toList();
          if (defaults.isNotEmpty) {
            state = defaults;
          } else if (models.isNotEmpty) {
            state = [models.first];
          }
        }
      });
    });

    // Check if models are already loaded
    final modelsAsync = _ref.read(availableModelsProvider);
    modelsAsync.whenData((models) {
      if (state.isEmpty) {
        final defaults = models.where((m) => m.isDefault).toList();
        if (defaults.isNotEmpty) {
          state = defaults;
        } else if (models.isNotEmpty) {
          state = [models.first];
        }
      }
    });
  }

  /// Toggle model selection
  void toggleModel(SearchModel model) {
    if (state.any((m) => m.id == model.id)) {
      // Don't allow deselecting if it's the last one
      if (state.length > 1) {
        state = state.where((m) => m.id != model.id).toList();
      }
    } else {
      state = [...state, model];
    }
  }

  /// Select a single model (replaces current selection)
  void selectModel(SearchModel model) {
    state = [model];
  }

  /// Select multiple models
  void selectModels(List<SearchModel> models) {
    if (models.isNotEmpty) {
      state = models;
    }
  }

  /// Clear all and select defaults
  void reset() {
    state = [];
    _initializeDefaults();
  }

  /// Check if a model is selected
  bool isSelected(SearchModel model) {
    return state.any((m) => m.id == model.id);
  }
}

/// Provider for model selection count
final selectedModelsCountProvider = Provider<int>((ref) {
  return ref.watch(selectedModelsProvider).length;
});

/// Provider for checking if any models are loading
final isLoadingModelsProvider = Provider<bool>((ref) {
  final modelsAsync = ref.watch(availableModelsProvider);
  return modelsAsync.isLoading;
});

/// Provider for models errors
final modelsErrorProvider = Provider<String?>((ref) {
  final modelsAsync = ref.watch(availableModelsProvider);
  return modelsAsync.error?.toString();
});
