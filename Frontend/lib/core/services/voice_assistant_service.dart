import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'ai_assistant_service.dart';

/// Service responsible for Voice Input (STT), Voice Output (TTS),
/// and processing user commands with conversational skincare AI.
class VoiceAssistantService {
  static final VoiceAssistantService _instance =
      VoiceAssistantService._internal();
  factory VoiceAssistantService() => _instance;
  VoiceAssistantService._internal();

  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final AIAssistantService _aiService = AIAssistantService();

  bool _isListening = false;
  bool _isSpeaking = false;
  bool _isInitialized = false;
  bool _hasMicPermission = false;
  Completer<String?>? _listenCompleter;
  Timer? _listenSafetyTimer;
  Timer? _statusFinishTimer;
  String _recognizedWords = '';

  /// Whether speech-to-text is currently actively listening.
  bool get isListening => _isListening;

  /// Whether text-to-speech is currently speaking.
  bool get isSpeaking => _isSpeaking;

  /// Whether speech recognition is available on this device.
  bool get isSpeechAvailable => _speech.isAvailable;

  /// Whether runtime microphone permission has been granted.
  bool get hasMicPermission => _hasMicPermission;

  /// Notifier emitting TTS speaking state changes for UI synchronization.
  ValueNotifier<bool> isSpeakingNotifier = ValueNotifier<bool>(false);

  /// Notifier emitting STT listening state changes for UI synchronization.
  ValueNotifier<bool> isListeningNotifier = ValueNotifier<bool>(false);

  /// Configures TTS voice settings, requests mic permission, and initializes STT.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Text-to-Speech (TTS) with cute mascot voice
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.52); // Cheerful cadence
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.48); // Cute anime/mascot high-pitch

      _tts.setStartHandler(() {
        _isSpeaking = true;
        isSpeakingNotifier.value = true;
      });

      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        isSpeakingNotifier.value = false;
      });

      _tts.setErrorHandler((msg) {
        _isSpeaking = false;
        isSpeakingNotifier.value = false;
      });

      // 2. Request runtime microphone permission
      final status = await Permission.microphone.request();
      _hasMicPermission = status.isGranted;

      // 3. Initialize Speech-to-Text
      if (_hasMicPermission) {
        _isInitialized = await _initializeSpeechRecognition();
      } else {
        _isInitialized = true;
      }
    } catch (e) {
      debugPrint('Voice assistant initialization warning: $e');
      _isInitialized = true;
    }
  }

  /// Speak text aloud in Dermi's cute voice
  Future<void> speak(String text) async {
    try {
      await initialize();
      // Clean emojis from spoken text for natural, smooth TTS pronunciation
      final cleanText = text
          .replaceAll(RegExp(r'[\u{1F600}-\u{1F64F}]', unicode: true), '')
          .replaceAll(RegExp(r'[\u{1F300}-\u{1F5FF}]', unicode: true), '')
          .replaceAll(RegExp(r'[\u{1F680}-\u{1F6FF}]', unicode: true), '')
          .replaceAll(RegExp(r'[\u{2600}-\u{26FF}]', unicode: true), '')
          .replaceAll(RegExp(r'[\u{2700}-\u{27BF}]', unicode: true), '')
          .replaceAll('✨', '')
          .replaceAll('💧', '')
          .replaceAll('🌸', '')
          .replaceAll('💖', '')
          .trim();

      if (cleanText.isNotEmpty) {
        await _tts.speak(cleanText);
      }
    } catch (e) {
      debugPrint('TTS Error: $e');
    }
  }

  /// Stop speaking immediately
  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
      isSpeakingNotifier.value = false;
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
  }

  /// Listen for user voice and return recognized text cleanly
  Future<String?> listen({
    Duration timeout = const Duration(minutes: 1),
    Duration pauseFor = const Duration(milliseconds: 2500),
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_listenCompleter != null && !_listenCompleter!.isCompleted) {
      return _listenCompleter!.future;
    }

    // Check permission again if not granted initially
    if (!_hasMicPermission) {
      final status = await Permission.microphone.request();
      _hasMicPermission = status.isGranted;
      if (!_hasMicPermission) return null;
      _isInitialized = await _initializeSpeechRecognition();
    }

    if (!_isInitialized || !_speech.isAvailable) {
      return null;
    }

    final completer = Completer<String?>();
    _listenCompleter = completer;
    _recognizedWords = '';

    _isListening = true;
    isListeningNotifier.value = true;

    _listenSafetyTimer?.cancel();
    _listenSafetyTimer = Timer(timeout + const Duration(seconds: 2), () {
      unawaited(_stopSpeechRecognition());
      _finishListening();
    });

    try {
      await _speech.listen(
        onResult: (result) {
          _recognizedWords = result.recognizedWords;
          if (result.finalResult) {
            _finishListening();
          }
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: timeout,
          pauseFor: pauseFor,
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (error) {
      debugPrint('Unable to start speech recognition: $error');
      _finishListening();
    }

    return completer.future;
  }

  /// Stop listening immediately
  void stopListening() {
    if (_listenCompleter == null || _listenCompleter!.isCompleted) return;
    unawaited(_stopSpeechRecognition());
    _finishListening();
  }

  void _finishListening() {
    final completer = _listenCompleter;
    if (completer == null || completer.isCompleted) return;

    _listenSafetyTimer?.cancel();
    _statusFinishTimer?.cancel();
    _listenCompleter = null;
    _isListening = false;
    isListeningNotifier.value = false;

    final words = _recognizedWords.trim();
    completer.complete(words.isEmpty ? null : words);
  }

  Future<void> _stopSpeechRecognition() async {
    try {
      await _speech.stop();
    } catch (error) {
      debugPrint('Speech recognition stop error: $error');
    }
  }

  Future<bool> _initializeSpeechRecognition() {
    return _speech.initialize(
      onError: (error) {
        debugPrint('Speech recognition error: ${error.errorMsg}');
        _finishListening();
      },
      onStatus: (status) {
        debugPrint('Speech status: $status');
        if (status == 'done' || status == 'notListening') {
          _isListening = false;
          isListeningNotifier.value = false;
          if (_listenCompleter != null && !_listenCompleter!.isCompleted) {
            // Delay completion briefly because some platforms emit `done` just before the final result.
            _statusFinishTimer?.cancel();
            _statusFinishTimer = Timer(
              const Duration(milliseconds: 250),
              _finishListening,
            );
          }
        }
      },
    );
  }

  /// Process command through the conversational Skincare AI Engine
  Future<String> processCommand(String command, {String currentRoute = ''}) async {
    return _aiService.getResponse(command, currentRoute: currentRoute);
  }

  /// Clear AI conversation history
  void clearHistory() {
    _aiService.clearHistory();
  }
}
