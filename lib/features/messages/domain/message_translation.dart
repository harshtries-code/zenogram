import 'package:flutter/foundation.dart';
import 'package:zenogram/features/messages/domain/chat_message.dart';

/// A language messages can be translated into.
@immutable
class TranslationLanguage {
  const TranslationLanguage({required this.code, required this.label});

  final String code;
  final String label;
}

/// Curated subset of the language codes TDLib's `translateMessageText`
/// accepts, with English labels.
const List<TranslationLanguage> translationLanguages = [
  TranslationLanguage(code: 'en', label: 'English'),
  TranslationLanguage(code: 'ar', label: 'Arabic'),
  TranslationLanguage(code: 'bn', label: 'Bengali'),
  TranslationLanguage(code: 'zh-CN', label: 'Chinese (Simplified)'),
  TranslationLanguage(code: 'zh-TW', label: 'Chinese (Traditional)'),
  TranslationLanguage(code: 'nl', label: 'Dutch'),
  TranslationLanguage(code: 'fr', label: 'French'),
  TranslationLanguage(code: 'de', label: 'German'),
  TranslationLanguage(code: 'gu', label: 'Gujarati'),
  TranslationLanguage(code: 'he', label: 'Hebrew'),
  TranslationLanguage(code: 'hi', label: 'Hindi'),
  TranslationLanguage(code: 'id', label: 'Indonesian'),
  TranslationLanguage(code: 'it', label: 'Italian'),
  TranslationLanguage(code: 'ja', label: 'Japanese'),
  TranslationLanguage(code: 'kn', label: 'Kannada'),
  TranslationLanguage(code: 'ko', label: 'Korean'),
  TranslationLanguage(code: 'ms', label: 'Malay'),
  TranslationLanguage(code: 'ml', label: 'Malayalam'),
  TranslationLanguage(code: 'mr', label: 'Marathi'),
  TranslationLanguage(code: 'fa', label: 'Persian'),
  TranslationLanguage(code: 'pl', label: 'Polish'),
  TranslationLanguage(code: 'pt', label: 'Portuguese'),
  TranslationLanguage(code: 'pa', label: 'Punjabi'),
  TranslationLanguage(code: 'ru', label: 'Russian'),
  TranslationLanguage(code: 'es', label: 'Spanish'),
  TranslationLanguage(code: 'ta', label: 'Tamil'),
  TranslationLanguage(code: 'te', label: 'Telugu'),
  TranslationLanguage(code: 'th', label: 'Thai'),
  TranslationLanguage(code: 'tr', label: 'Turkish'),
  TranslationLanguage(code: 'uk', label: 'Ukrainian'),
  TranslationLanguage(code: 'ur', label: 'Urdu'),
  TranslationLanguage(code: 'vi', label: 'Vietnamese'),
];

/// Default translation target.
const String defaultTranslationLanguageCode = 'en';

/// Returns [code] when it names a supported language, else the default.
String normalizeTranslationLanguageCode(String? code) {
  if (code == null) {
    return defaultTranslationLanguageCode;
  }
  for (final language in translationLanguages) {
    if (language.code == code) {
      return code;
    }
  }
  return defaultTranslationLanguageCode;
}

/// English label for a language code, or the code itself when unknown.
String translationLanguageLabel(String code) {
  for (final language in translationLanguages) {
    if (language.code == code) {
      return language.label;
    }
  }
  return code;
}

/// Whether a message carries translatable text.
///
/// Media captions fold into [ChatMessage.text], so this gate covers them;
/// service and call rows have no translatable content.
bool canTranslateMessage(ChatMessage message) {
  if (message.isService || message.isCall) {
    return false;
  }
  return message.text.trim().isNotEmpty;
}

/// Extracts translated text from a `formattedText` response.
String parseTranslatedText(Map<String, dynamic>? response) {
  return response?['text'] as String? ?? '';
}
