import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/foundation.dart';

class AIService {
  // IMPORTANT: Replace with your actual Gemini API Key
  static const String _apiKey = 'REPLACE_WITH_YOUR_GEMINI_API_KEY';
  late final GenerativeModel _model;

  AIService() {
    _model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
    );
  }

  Future<String> processSearch(String query) async {
    if (_apiKey == 'REPLACE_WITH_YOUR_GEMINI_API_KEY') {
      return 'AI Integration: Please provide a Gemini API Key in lib/services/ai_service.dart to enable intelligent search features.';
    }

    try {
      final prompt = '''
      The user said: "$query" for a search in an electronics/gadget store.
      
      Tasks:
      1. Correct any speech-to-text misinterpretations.
      2. Identify the core product or category being searched.
      3. If it's a specific product, provide a refined search term.
      4. If it's a general question about gadgets, provide a one-sentence summary.
      
      Constraint: Keep the response under 20 words.
      ''';

      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      
      return response.text?.trim() ?? "Sorry, I couldn't process that.";
    } catch (e) {
      debugPrint('AI Error: $e');
      return 'AI Error: $e';
    }
  }
}
