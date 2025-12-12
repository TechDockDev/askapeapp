import 'package:uuid/uuid.dart';

class DummyData {
  // Model IDs from API documentation
  static const List<Map<String, dynamic>> searchModels = [
    {
      'id': 'deepseek-ai/DeepSeek-V3',
      'name': 'DeepSeek V3',
      'provider': 'DeepSeek',
      'description': 'Advanced reasoning model',
    },
    {
      'id': 'meta-llama/Llama-3.1-70B-Instruct',
      'name': 'Llama 3.1 70B',
      'provider': 'Meta',
      'description': 'High performance instruction-tuned model',
    },
  ];

  static const List<Map<String, dynamic>> plans = [
    {
      'id': 'free',
      'name': 'Free',
      'price': 0.0,
      'features': ['Basic Search', 'Llama 3.1 70B', 'Limited History'],
    },
    {
      'id': 'pro',
      'name': 'Pro',
      'price': 19.99,
      'features': [
        'Advanced Search',
        'All AI Models',
        'Unlimited History',
        'Priority Support',
      ],
    },
    {
      'id': 'enterprise',
      'name': 'Enterprise',
      'price': 49.99,
      'features': [
        'Everything in Pro',
        'API Access',
        'Dedicated Server',
        'Custom Models',
        '24/7 Phone Support',
      ],
    },
  ];

  static List<Map<String, dynamic>> getHistory() {
    return [
      {
        'id': const Uuid().v4(),
        'query': 'How to build a Flutter app?',
        'timestamp': DateTime.now()
            .subtract(const Duration(minutes: 5))
            .toIso8601String(),
        'model': 'Llama 3.1 70B',
      },
      {
        'id': const Uuid().v4(),
        'query': 'Explain Quantum Computing',
        'timestamp': DateTime.now()
            .subtract(const Duration(hours: 1))
            .toIso8601String(),
        'model': 'DeepSeek V3',
      },
      {
        'id': const Uuid().v4(),
        'query': 'Best pasta recipes',
        'timestamp': DateTime.now()
            .subtract(const Duration(days: 1))
            .toIso8601String(),
        'model': 'GPT-4o',
      },
    ];
  }
}
