import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'services.dart';

void main() => runApp(const Maya());

ThemeData theme(Brightness b) => ThemeData(brightness: b, colorSchemeSeed: const Color(0xff6c4dff));

class Maya extends StatelessWidget {
  const Maya({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
      title: 'MAYA AI', theme: theme(Brightness.light), darkTheme: theme(Brightness.dark), home: const Home());
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  late final orb = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  final speech = SpeechToText(), tts = FlutterTts(), secure = const FlutterSecureStorage();
  final input = TextEditingController(), url = TextEditingController(), token = TextEditingController(), custom = TextEditingController();
  List chats = [[]];
  int tab = 0, current = 0;
  String lang = 'ne-NP', mode = 'Smart Assistant', status = '';
  bool busy = false, listening = false, continuous = false, memory = true;
  SharedPreferences? prefs;
  List get chat => chats[current];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    chats = jsonDecode(prefs!.getString('chats') ?? '[[]]');
    memory = prefs!.getBool('memory') ?? true;
    url.text = await secure.read(key: 'url') ?? '';
    token.text = await secure.read(key: 'token') ?? '';
    await tts.awaitSpeakCompletion(true);
    if (mounted) setState(() {});
  }

  void save() => prefs?.setString('chats', jsonEncode(chats));

  Future<bool> confirm(String q) async =>
      await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(content: Text(q), actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
              ])) ??
      false;

  Future<void> send(String text, {bool voice = false}) async {
    if (text.trim().isEmpty || busy) return;
    input.clear();
    final target = chat;
    final reply = {'role': 'assistant', 'content': ''};
    setState(() {
      busy = true;
      target.add({'role': 'user', 'content': text});
    });
    try {
      final local = await phoneCommand(text, confirm);
      final history = memory ? target.skip(target.length > 20 ? target.length - 20 : 0).toList() : [target.last];
      setState(() => target.add(reply));
      if (local != null) {
        reply['content'] = local;
      } else {
        final system = 'You are MAYA AI, made by Aayush Jaishi. Reply in the user\'s language (default Nepali). '
            '${mode == 'Custom' ? custom.text : modes[mode]}';
        await for (final part in askAI(url.text, token.text, history, system)) {
          setState(() => reply['content'] = reply['content']! + part);
        }
      }
      if (voice) {
        await tts.setLanguage(lang);
        await tts.speak(reply['content']!);
      }
    } catch (e) {
      continuous = false;
      setState(() => reply['content'] = '⚠️ $e');
      if (!target.contains(reply)) target.add(reply);
    }
    save();
    if (mounted) setState(() => busy = false);
    if (voice && continuous) listen();
  }

  Future<void> listen() async {
    await tts.stop();
    final ok = await speech.initialize(
        onStatus: (s) => setState(() => listening = s == 'listening'),
        onError: (e) => setState(() {
              status = e.errorMsg;
              listening = false;
            }));
    if (!ok) return setState(() => status = 'Microphone or speech service unavailable');
    setState(() => status = '');
    await speech.listen(
        localeId: lang.replaceAll('-', '_'),
        onResult: (r) {
          setState(() => input.text = r.recognizedWords);
          if (r.finalResult) send(r.recognizedWords, voice: true);
        });
  }

  Widget messages() => ListView(reverse: true, padding: const EdgeInsets.all(12), children: [
        for (final m in chat.reversed)
          Align(
              alignment: m['role'] == 'user' ? Alignment.centerRight : Alignment.centerLeft,
              child: Card(child: Padding(padding: const EdgeInsets.all(12), child: SelectableText(m['content']))))
      ]);

  Widget voicePage() => Column(children: [
        const SizedBox(height: 24),
        Semantics(
            button: true,
            label: 'Microphone',
            child: GestureDetector(
                onTap: () => listening ? speech.stop() : listen(),
                child: ScaleTransition(
                    scale: Tween(begin: .92, end: 1.06).animate(orb),
                    child: Container(
                        width: 160,
                        height: 160,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [Color(0xff38bdf8), Color(0xff6d28d9)]),
                            boxShadow: [BoxShadow(color: Color(0xaa7c3aed), blurRadius: 40, spreadRadius: 8)]),
                        child: Icon(listening ? Icons.graphic_eq : Icons.mic, size: 56, color: Colors.white))))),
        const SizedBox(height: 24),
        Text(status.isNotEmpty ? status : listening ? 'सुन्दै छु…' : busy ? 'सोच्दै छु…' : 'नमस्ते! बोल्न थिच्नुहोस्'),
        SwitchListTile(title: const Text('Continuous conversation'), value: continuous, onChanged: (v) => setState(() => continuous = v)),
        Expanded(child: messages()),
      ]);

  Widget chatPage() => Column(children: [
        Expanded(child: messages()),
        if (busy) const LinearProgressIndicator(),
        Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
                controller: input,
                onSubmitted: send,
                decoration: InputDecoration(
                    hintText: 'Message MAYA', suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: () => send(input.text))))),
      ]);

  Widget historyPage() => ListView(children: [
        ListTile(
            leading: const Icon(Icons.add),
            title: const Text('New chat'),
            onTap: busy ? null : () => setState(() { chats.add([]); current = chats.length - 1; tab = 1; })),
        for (var i = 0; i < chats.length; i++)
          ListTile(
              title: Text(chats[i].isEmpty ? 'Empty chat' : chats[i][0]['content'], maxLines: 1),
              onTap: () => setState(() { current = i; tab = 1; }),
              trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: busy ? null : () async {
                    if (!await confirm('Delete this chat?')) return;
                    setState(() {
                      chats.removeAt(i);
                      if (chats.isEmpty) chats.add([]);
                      current = 0;
                    });
                    save();
                  })),
      ]);

  Widget settingsPage() => ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: url, decoration: const InputDecoration(labelText: 'Backend URL (https://…)')),
        TextField(controller: token, obscureText: true, decoration: const InputDecoration(labelText: 'App token')),
        Wrap(spacing: 8, children: [
          FilledButton(
              onPressed: () async {
                try {
                  if (!url.text.startsWith('https://')) throw Exception('Use https');
                  final r = await http.get(Uri.parse('${url.text}/health'), headers: {'authorization': 'Bearer ${token.text}'})
                      .timeout(const Duration(seconds: 10));
                  if (r.statusCode != 200) throw Exception('${r.statusCode}');
                  await secure.write(key: 'url', value: url.text);
                  await secure.write(key: 'token', value: token.text);
                  setState(() => status = 'Connected ✓');
                } catch (e) {
                  setState(() => status = 'Failed: $e');
                }
              },
              child: const Text('Test & connect')),
          TextButton(
              onPressed: () async {
                await secure.deleteAll();
                setState(() { url.clear(); token.clear(); status = 'Disconnected'; });
              },
              child: const Text('Disconnect')),
        ]),
        Text(status),
        DropdownButton<String>(
            isExpanded: true,
            value: lang,
            items: const [
              DropdownMenuItem(value: 'ne-NP', child: Text('नेपाली')),
              DropdownMenuItem(value: 'hi-IN', child: Text('हिन्दी')),
              DropdownMenuItem(value: 'en-US', child: Text('English')),
            ],
            onChanged: (v) => setState(() => lang = v!)),
        DropdownButton<String>(
            isExpanded: true,
            value: mode,
            items: [for (final m in modes.keys) DropdownMenuItem(value: m, child: Text('$m Mode'))],
            onChanged: (v) => setState(() => mode = v!)),
        if (mode == 'Custom') TextField(controller: custom, decoration: const InputDecoration(labelText: 'Personality')),
        SwitchListTile(
            title: const Text('Conversation memory'),
            value: memory,
            onChanged: (v) { setState(() => memory = v); prefs?.setBool('memory', v); }),
        const ListTile(title: Text('MAYA AI 1.0'), subtitle: Text('Developer: Aayush Jaishi')),
      ]);

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('MAYA AI'), centerTitle: true),
        body: SafeArea(child: [voicePage, chatPage, historyPage, settingsPage][tab]()),
        bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.mic), label: 'Voice'),
              NavigationDestination(icon: Icon(Icons.chat), label: 'Chat'),
              NavigationDestination(icon: Icon(Icons.history), label: 'History'),
              NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
            ]),
      );
}
