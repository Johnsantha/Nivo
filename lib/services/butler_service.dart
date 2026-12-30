import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'ai_service.dart';
import 'conversational_memory_service.dart';
import 'task_executor.dart';
import 'voice_service.dart';

/// Memory commands, and "handle ..." for vague requests (asks before acting).
class ButlerService {
  ButlerService._();
  static final ButlerService instance = ButlerService._();

  final _memory = ConversationalMemoryService.instance;
  String? _plan;
  DateTime _plannedAt = DateTime.now();

  /// Returns true if the command was handled here.
  bool handleCommand(String input) {
    final text = input.trim();
    final lower = text.toLowerCase().replaceAll(RegExp(r'[.?!]+$'), '');

    if (_plan != null && DateTime.now().difference(_plannedAt).inMinutes < 2) {
      if (lower == 'yes') {
        final goal = _plan!;
        _plan = null;
        if (TaskExecutor.instance.isBusy) {
          _tell('I am still on another task. Ask me again after it.');
        } else {
          _tell('On it.');
          TaskExecutor.instance.executeTask(goal);
        }
        return true;
      }
      if (lower == 'no') {
        _plan = null;
        _tell('Dropped. My finest work: doing nothing.');
        return true;
      }
    }

    if (lower == 'tamil mode' || lower == 'tamil pesu' || lower == 'தமிழ்ல பேசு') {
      _setLanguage('ta', 'சரி, இனிமே தமிழ்ல பேசலாம்.');
      return true;
    }
    if (lower == 'english mode' || lower == 'இங்கிலீஷ் மோட்') {
      _setLanguage('auto', 'Okay, back to English.');
      return true;
    }

    final remember = RegExp(r'^remember (?!to )(?:that )?(.+)$', caseSensitive: false)
        .firstMatch(text);
    if (remember != null) {
      _memory.addFact(remember.group(1)!).then((_) => _tell('Noted. I will remember that.'));
      return true;
    }
    if (lower == 'what do you remember') {
      _memory.init().then((_) {
        final context = _memory.buildMemoryContext();
        _tell(context.isEmpty ? 'Nothing yet. A clean slate.' : context);
      });
      return true;
    }
    final forget = RegExp(r'^forget (?:about |that )?(.+)$', caseSensitive: false)
        .firstMatch(text);
    if (forget != null) {
      _forget(forget.group(1)!.toLowerCase());
      return true;
    }
    final handle = RegExp(r'^(?:handle|take care of) (.+)$', caseSensitive: false)
        .firstMatch(text);
    if (handle != null) {
      _makePlan(handle.group(1)!);
      return true;
    }
    return false;
  }

  Future<void> _setLanguage(String lang, String reply) async {
    await const MethodChannel('com.privateagent/autochat')
        .invokeMethod('setLang', {'lang': lang});
    await _tell(reply);
  }

  Future<void> _forget(String words) async {
    await _memory.init();
    // facts is copied because deleting changes the list.
    final hits = _memory.facts.where((f) => f.fact.toLowerCase().contains(words)).toList();
    for (final f in hits) {
      await _memory.deleteFact(f.id);
    }
    await _tell(hits.isEmpty ? 'I had nothing about that.' : 'Forgotten: ${hits.length}.');
  }

  Future<void> _makePlan(String request) async {
    try {
      await _memory.init();
      final out = await AiService.instance.completeRaw('''
Turn a vague request into one clear Android phone task.
Return only JSON: {"ready":true,"text":"the task"} or {"ready":false,"text":"one short question"}.
Use ready:false if a person, app, time or message is unclear. Never guess them.
Never plan payments, deleting data, or anything with passwords or OTPs; return ready:false and say why.
${_memory.buildMemoryContext()}''', request);
      final json = AiService.instance.parseLenientJson(out);
      final text = (json['text'] ?? '').toString();
      if (json['ready'] == true && text.isNotEmpty) {
        _plan = text;
        _plannedAt = DateTime.now();
        await _tell('My plan: $text. Say yes or no.');
      } else {
        await _tell(text.isEmpty
            ? 'I did not follow that. Try again with more detail.'
            : '$text Say handle, followed by the full request.');
      }
    } catch (e) {
      await _tell('I could not plan that: $e');
    }
  }

  Future<void> _tell(String message) async {
    try {
      await FlutterLocalNotificationsPlugin().show(
        id: 7002,
        title: 'JARVIS',
        body: message,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('butler', 'JARVIS replies',
              importance: Importance.high,
              priority: Priority.high,
              styleInformation: BigTextStyleInformation('')),
        ),
      );
      await VoiceService.instance.speak(message);
    } catch (_) {}
  }
}
