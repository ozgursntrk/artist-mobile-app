// The single screen of the app (layout of the Mini Project 4 sketch):
//
//   Art Studio  : image output box, prompt input box + paint button, colorize button
//   Chat Studio : chat output box, voice input button, chat input box, send button

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'api.dart';
import 'settings.dart';

const _artistName = 'Digi Vincent';
const _accent = Color(0xFFE08A2E);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  ServerSettings? _servers;

  // Art Studio
  final _prompt = TextEditingController();
  Uint8List? _painting; // from Backend 1
  Uint8List? _gray; // from Backend 2
  bool _showGray = false;
  String? _resolution;
  bool _paintBusy = false;
  bool _colorizeBusy = false;

  // Chat Studio
  final _message = TextEditingController();
  final _history = <ChatMessage>[];
  final _chatScroll = ScrollController();
  bool _chatBusy = false;

  // Speech-to-text on the phone
  final _speech = SpeechToText();
  bool _speechReady = false;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    ServerSettings.load().then((s) => setState(() => _servers = s));
  }

  @override
  void dispose() {
    _prompt.dispose();
    _message.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------------- voice input ----------------
  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _listening = false);
          }
        },
        onError: (error) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!_speechReady) {
        _toast('Speech recognition is not available (microphone permission?)');
        return;
      }
    }
    setState(() => _listening = true);
    await _speech.listen(onResult: _onSpeech, localeId: 'en_US');
  }

  void _onSpeech(SpeechRecognitionResult result) {
    setState(() {
      _message.text = result.recognizedWords;
      _message.selection = TextSelection.collapsed(offset: _message.text.length);
    });
  }

  // ---------------- chat (Backend 1) ----------------
  Future<void> _send() async {
    final text = _message.text.trim();
    final servers = _servers;
    if (text.isEmpty || servers == null || _chatBusy) return;
    if (_listening) await _toggleListening();
    setState(() {
      _history.add(ChatMessage('user', text));
      _message.clear();
      _chatBusy = true;
    });
    _scrollChat();
    try {
      final reply = await LocalBackend(servers.local).chat(_history);
      setState(() => _history.add(ChatMessage('assistant', reply)));
    } catch (e) {
      _toast('Backend 1: $e');
    } finally {
      if (mounted) setState(() => _chatBusy = false);
      _scrollChat();
    }
  }

  void _scrollChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(_chatScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  /// "Use as prompt": copies the text between double quotes of a reply (or all of it).
  void _useAsPrompt(String reply) {
    final match = RegExp(r'"([^"]{8,})"').firstMatch(reply);
    setState(() => _prompt.text = match?.group(1) ?? reply);
  }

  // ---------------- paint (Backend 1) ----------------
  Future<void> _paint() async {
    final prompt = _prompt.text.trim();
    final servers = _servers;
    if (prompt.isEmpty) {
      _toast('Write a prompt first');
      return;
    }
    if (servers == null || _paintBusy) return;
    FocusScope.of(context).unfocus();
    setState(() => _paintBusy = true);
    try {
      final image = await LocalBackend(servers.local).paint(prompt);
      setState(() {
        _painting = image;
        _gray = null;
        _showGray = false;
        _resolution = null;
      });
    } catch (e) {
      _toast('Backend 1: $e');
    } finally {
      if (mounted) setState(() => _paintBusy = false);
    }
  }

  // ---------------- colorize (Backend 2, cloud) ----------------
  Future<void> _colorize() async {
    final image = _painting;
    final servers = _servers;
    if (image == null) {
      _toast('Paint an image first');
      return;
    }
    if (servers == null || _colorizeBusy) return;
    setState(() => _colorizeBusy = true);
    final cloud = CloudBackend(servers.cloud);
    try {
      final resolution = await cloud.resolution(image);
      setState(() => _resolution = resolution.toString());
      final gray = await cloud.grayscale(image);
      setState(() {
        _gray = gray;
        _showGray = true;
      });
    } catch (e) {
      _toast('Backend 2: $e');
    } finally {
      if (mounted) setState(() => _colorizeBusy = false);
    }
  }

  Future<void> _openSettings() async {
    final servers = _servers;
    if (servers == null) return;
    final saved = await editServers(context, servers);
    if (saved) _toast('Saved');
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF14101F), Color(0xFF3A2238), Color(0xFFB8642A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    _sectionTitle('Art Studio'),
                    _imageBox(),
                    const SizedBox(height: 10),
                    _promptRow(),
                    const SizedBox(height: 8),
                    _colorizeButton(),
                    const SizedBox(height: 18),
                    _sectionTitle('Chat Studio'),
                    _chatBox(),
                  ],
                ),
              ),
              _chatInputRow(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                _artistName,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
              ),
            ),
            IconButton(
              tooltip: 'Server addresses',
              icon: const Icon(Icons.settings),
              onPressed: _openSettings,
            ),
          ],
        ),
      );

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Text(text, style: const TextStyle(fontSize: 18, letterSpacing: 1.2, color: Colors.white70)),
        ),
      );

  Widget _imageBox() {
    final shown = _showGray && _gray != null ? _gray : _painting;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white24),
            ),
            clipBehavior: Clip.antiAlias,
            child: _paintBusy
                ? const Center(child: CircularProgressIndicator())
                : shown == null
                    ? const Center(
                        child: Text('Your painting will appear here',
                            style: TextStyle(color: Colors.white54)),
                      )
                    : Image.memory(shown, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
        if (_gray != null || _resolution != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                if (_resolution != null)
                  Expanded(
                    child: Text('Resolution (cloud): $_resolution',
                        style: const TextStyle(color: Colors.white70)),
                  ),
                if (_gray != null)
                  TextButton(
                    onPressed: () => setState(() => _showGray = !_showGray),
                    child: Text(_showGray ? 'Show original' : 'Show grayscale'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _promptRow() => Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF3B2418),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('prompt'),
                controller: _prompt,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Type your prompt here.',
                  border: InputBorder.none,
                ),
              ),
            ),
            IconButton(
              key: const Key('paint'),
              tooltip: 'Paint',
              icon: const Icon(Icons.brush, color: _accent),
              onPressed: _paintBusy ? null : _paint,
            ),
          ],
        ),
      );

  Widget _colorizeButton() => SizedBox(
        height: 40,
        child: FilledButton.tonalIcon(
          key: const Key('colorize'),
          onPressed: _colorizeBusy ? null : _colorize,
          icon: _colorizeBusy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.filter_b_and_w),
          label: const Text('colorize'),
        ),
      );

  Widget _chatBox() => Container(
        height: 280,
        decoration: BoxDecoration(
          color: const Color(0xFF3B2418).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
        ),
        child: _history.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Say hello to Vincent! Press the microphone, speak, then send.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60),
                  ),
                ),
              )
            : ListView.builder(
                controller: _chatScroll,
                padding: const EdgeInsets.all(12),
                itemCount: _history.length + (_chatBusy ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _history.length) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Vincent is thinking…', style: TextStyle(color: Colors.white54)),
                    );
                  }
                  return _bubble(_history[i]);
                },
              ),
      );

  Widget _bubble(ChatMessage m) {
    final mine = m.role == 'user';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF6B3E26) : const Color(0xFF241A2E),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mine ? 'You' : 'Vincent',
                style: const TextStyle(fontWeight: FontWeight.w700, color: _accent)),
            const SizedBox(height: 2),
            Text(m.content),
            if (!mine)
              GestureDetector(
                onTap: () => _useAsPrompt(m.content),
                child: const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Use as prompt',
                      style: TextStyle(color: Colors.white60, decoration: TextDecoration.underline)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chatInputRow() => Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
        color: Colors.black26,
        child: Row(
          children: [
            IconButton.filled(
              key: const Key('mic'),
              tooltip: 'Voice input',
              style: IconButton.styleFrom(backgroundColor: _listening ? Colors.redAccent : _accent),
              icon: Icon(_listening ? Icons.stop : Icons.mic),
              onPressed: _toggleListening,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('message'),
                controller: _message,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: _listening ? 'Listening…' : 'Type your message here.',
                  filled: true,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('send'),
              tooltip: 'Send message',
              icon: _chatBusy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              onPressed: _chatBusy ? null : _send,
            ),
          ],
        ),
      );
}
