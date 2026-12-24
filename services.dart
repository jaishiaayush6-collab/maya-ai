import 'dart:convert';
import 'package:android_intent_plus/android_intent.dart';
import 'package:http/http.dart' as http;
import 'package:torch_light/torch_light.dart';
import 'package:url_launcher/url_launcher.dart';

const modes = {
  'Smart Assistant': 'Be a concise, capable assistant.',
  'Professional': 'Be formal and precise.',
  'Friendly': 'Be warm and casual.',
  'Teacher': 'Explain step by step with examples.',
  'Funny': 'Be light and humorous.',
  'Custom': '',
};

Stream<String> askAI(String url, String token, List messages, String system) async* {
  final client = http.Client();
  try {
    final req = http.Request('POST', Uri.parse('$url/chat'))
      ..headers.addAll({'authorization': 'Bearer $token', 'content-type': 'application/json'})
      ..body = jsonEncode({'messages': messages, 'system': system});
    final res = await client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw Exception('Server error ${res.statusCode}');
    yield* res.stream.transform(utf8.decoder);
  } finally {
    client.close();
  }
}

String _ascii(String s) => s.replaceAllMapped(
    RegExp('[०-९]'), (m) => '${m[0]!.codeUnitAt(0) - 0x966}');

Future<void> _intent(String action, [Map<String, dynamic>? args]) =>
    AndroidIntent(action: action, arguments: args).launch();

/// Returns a reply if handled on the phone, or null to send to the AI.
Future<String?> phoneCommand(String input, Future<bool> Function(String) confirm) async {
  final t = _ascii(input.toLowerCase().trim());
  bool has(String p) => RegExp(p).hasMatch(t);
  final nums = RegExp(r'\d+').allMatches(t).map((m) => int.parse(m[0]!)).toList();
  if (has('torch|flashlight|टर्च')) {
    final off = has(r'\boff\b|बन्द|बंद|निभा');
    off ? await TorchLight.disableTorch() : await TorchLight.enableTorch();
    return off ? 'टर्च बन्द गरेँ।' : 'टर्च बालेँ।';
  }
  final call = RegExp(r'^(?:call|फोन|कल)\s+(\+?[\d\s-]{3,})').firstMatch(t);
  if (call != null) {
    if (!await confirm('Open dialer for ${call[1]}?')) return 'रद्द गरियो।';
    await launchUrl(Uri(scheme: 'tel', path: call[1]!.trim()));
    return 'डायलर खोलेँ।';
  }
  if (has('timer|टाइमर') && nums.isNotEmpty) {
    await _intent('android.intent.action.SET_TIMER', {'android.intent.extra.alarm.LENGTH': nums[0] * 60});
    return '${nums[0]} मिनेटको टाइमर।';
  }
  final alarm = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(t);
  if (has('alarm|अलार्म') && alarm != null) {
    await _intent('android.intent.action.SET_ALARM', {
      'android.intent.extra.alarm.HOUR': int.parse(alarm[1]!),
      'android.intent.extra.alarm.MINUTES': int.parse(alarm[2]!),
    });
    return 'अलार्म ${alarm[0]} (24-hour)।';
  }
  final open = RegExp(r'^(?:open|खोल)\s+(\S+)').firstMatch(t);
  if (open != null) {
    const apps = {'youtube': 'com.google.android.youtube', 'whatsapp': 'com.whatsapp', 'chrome': 'com.android.chrome', 'maps': 'com.google.android.apps.maps'};
    final name = open[1]!;
    if (name == 'settings') {
      await _intent('android.settings.SETTINGS');
    } else if (apps[name] != null) {
      await AndroidIntent(action: 'android.intent.action.MAIN', category: 'android.intent.category.LAUNCHER', package: apps[name]).launch();
    } else if (name.contains('.')) {
      await launchUrl(Uri.parse('https://$name'), mode: LaunchMode.externalApplication);
    } else {
      return null;
    }
    return '$name खोलेँ।';
  }
  if (has(r'what time|what.s the date|कति बज्यो|आजको मिति|समय')) {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}, ${n.hour}:${'${n.minute}'.padLeft(2, '0')}';
  }
  return null;
}
