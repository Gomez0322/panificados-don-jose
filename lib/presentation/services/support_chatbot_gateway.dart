import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

class SupportChatbotHistoryEntry {
  const SupportChatbotHistoryEntry({required this.role, required this.text});

  final String role;
  final String text;

  Map<String, String> toMap() => {'role': role, 'text': text};
}

abstract interface class SupportChatbotGateway {
  Future<String> responder({
    required String message,
    required List<SupportChatbotHistoryEntry> history,
    required String fallbackResponse,
  });
}

class SupportChatbotException implements Exception {
  const SupportChatbotException(this.code);

  final String code;
}

class FirebaseSupportChatbotGateway implements SupportChatbotGateway {
  const FirebaseSupportChatbotGateway(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<String> responder({
    required String message,
    required List<SupportChatbotHistoryEntry> history,
    required String fallbackResponse,
  }) async {
    try {
      final result = await _functions.httpsCallable('askChatbot').call({
        'message': message,
        'history': history.map((entry) => entry.toMap()).toList(),
        'fallbackResponse': fallbackResponse,
      });
      final data = result.data;
      if (data is Map && data['response'] is String) {
        if (kDebugMode) {
          debugPrint(
            'FirebaseSupportChatbotGateway.askChatbot '
            'source=${data['source']}',
          );
        }
        final response = (data['response'] as String).trim();
        if (response.isNotEmpty) return response;
      }
      throw const SupportChatbotException('invalid-response');
    } on FirebaseFunctionsException catch (error) {
      if (kDebugMode) {
        debugPrint(
          'FirebaseSupportChatbotGateway.askChatbot failed: '
          'code=${error.code}, message=${error.message}, '
          'details=${error.details}',
        );
      }
      throw SupportChatbotException(error.code);
    }
  }
}
