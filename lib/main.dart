import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const KeyGenApp());

const _bg = Color(0xFF070B14);
const _panel = Color(0xFF0F1626);
const _cyan = Color(0xFF22D3EE);
const _mint = Color(0xFF34D399);

class KeyGenApp extends StatelessWidget {
  const KeyGenApp({super.key, this.skipSplash = false});
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KeyGen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
            seedColor: _cyan, brightness: Brightness.dark, surface: _bg),
        scaffoldBackgroundColor: _bg,
        fontFamily: 'monospace',
      ),
      home: skipSplash ? const GeneratorScreen() : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _glyphs = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789#\$%&*@!?';
  final _rnd = Random();
  late Timer _scramble;
  String _text = 'KEYGEN';
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _scramble = Timer.periodic(const Duration(milliseconds: 60), (_) {
      _tick++;
      const target = 'KEYGEN';
      final locked = (_tick / 3).floor();
      setState(() {
        _text = List.generate(
          target.length,
          (i) => i < locked ? target[i] : _glyphs[_rnd.nextInt(_glyphs.length)],
        ).join();
      });
      if (locked > target.length + 4) _scramble.cancel();
    });
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const GeneratorScreen()),
      ));
    });
  }

  @override
  void dispose() {
    _scramble.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _cyan, width: 2),
              boxShadow: [
                BoxShadow(color: _cyan.withValues(alpha: 0.4), blurRadius: 40)
              ],
            ),
            child: const Icon(Icons.key_rounded, color: _cyan, size: 48),
          ),
          const SizedBox(height: 28),
          Text(_text,
              style: const TextStyle(
                  fontSize: 34,
                  letterSpacing: 8,
                  fontWeight: FontWeight.w700,
                  color: _cyan)),
          const SizedBox(height: 8),
          const Text('strong passwords · zero guesswork',
              style: TextStyle(color: Colors.white38, fontSize: 12)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Generator logic

class GenOptions {
  GenOptions({
    this.length = 16,
    this.upper = true,
    this.lower = true,
    this.digits = true,
    this.symbols = true,
    this.avoidAmbiguous = false,
  });
  int length;
  bool upper, lower, digits, symbols, avoidAmbiguous;

  static const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const _digits = '0123456789';
  static const _symbols = '!@#\$%^&*()-_=+[]{};:,.<>/?~';
  static const _ambiguous = 'Il1O0o|`\'"';

  List<String> get sets {
    String clean(String s) => avoidAmbiguous
        ? s.split('').where((c) => !_ambiguous.contains(c)).join()
        : s;
    return [
      if (upper) clean(_upper),
      if (lower) clean(_lower),
      if (digits) clean(_digits),
      if (symbols) clean(_symbols),
    ];
  }

  int get poolSize => sets.fold(0, (a, s) => a + s.length);
  bool get valid => sets.isNotEmpty;

  double get entropyBits =>
      poolSize == 0 ? 0 : length * (log(poolSize) / ln2);
}

/// Generates a password using a cryptographically secure RNG.
/// Guarantees at least one character from every enabled set.
String generatePassword(GenOptions o, [Random? random]) {
  final rnd = random ?? Random.secure();
  final sets = o.sets;
  if (sets.isEmpty) return '';
  final all = sets.join();
  final chars = <String>[
    for (final s in sets.take(o.length)) s[rnd.nextInt(s.length)],
  ];
  while (chars.length < o.length) {
    chars.add(all[rnd.nextInt(all.length)]);
  }
  // Fisher–Yates shuffle so guaranteed chars aren't always at the front.
  for (var i = chars.length - 1; i > 0; i--) {
    final j = rnd.nextInt(i + 1);
    final t = chars[i];
    chars[i] = chars[j];
    chars[j] = t;
  }
  return chars.join();
}

(String, Color, double) strengthOf(double bits) {
  if (bits < 40) return ('Weak', const Color(0xFFF87171), 0.2);
  if (bits < 60) return ('Fair', const Color(0xFFFBBF24), 0.45);
  if (bits < 80) return ('Strong', const Color(0xFF4ADE80), 0.7);
  if (bits < 110) return ('Very strong', _mint, 0.88);
  return ('Uncrackable', _cyan, 1.0);
}

class Prefs {
  static Future<GenOptions> load() async {
    final p = await SharedPreferences.getInstance();
    return GenOptions(
      length: p.getInt('keygen.length') ?? 16,
      upper: p.getBool('keygen.upper') ?? true,
      lower: p.getBool('keygen.lower') ?? true,
      digits: p.getBool('keygen.digits') ?? true,
      symbols: p.getBool('keygen.symbols') ?? true,
      avoidAmbiguous: p.getBool('keygen.ambiguous') ?? false,
    );
  }

  /// Only generation settings are stored — never the passwords themselves.
  static Future<void> save(GenOptions o) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('keygen.length', o.length);
    await p.setBool('keygen.upper', o.upper);
    await p.setBool('keygen.lower', o.lower);
    await p.setBool('keygen.digits', o.digits);
    await p.setBool('keygen.symbols', o.symbols);
    await p.setBool('keygen.ambiguous', o.avoidAmbiguous);
  }
}

// ---------------------------------------------------------------- UI

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key});
  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  GenOptions _o = GenOptions();
  String _password = '';
  bool _hidden = false;
  final List<String> _recent = []; // in-memory only, cleared when app closes
  Timer? _clipboardTimer;

  @override
  void initState() {
    super.initState();
    Prefs.load().then((o) {
      if (!mounted) return;
      setState(() => _o = o);
      _generate();
    });
  }

  @override
  void dispose() {
    _clipboardTimer?.cancel();
    super.dispose();
  }

  void _generate() {
    if (!_o.valid) {
      setState(() => _password = '');
      return;
    }
    final p = generatePassword(_o);
    setState(() {
      _password = p;
      _recent.insert(0, p);
      if (_recent.length > 8) _recent.removeLast();
    });
  }

  void _changed(VoidCallback f) {
    setState(f);
    Prefs.save(_o);
    _generate();
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.mediumImpact();
    _clipboardTimer?.cancel();
    // Clear the clipboard after 60s if it still holds this password.
    _clipboardTimer = Timer(const Duration(seconds: 60), () async {
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Copied! Clipboard clears in 60 seconds.'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final (label, color, frac) = strengthOf(_o.entropyBits);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Row(children: [
              Icon(Icons.key_rounded, color: _cyan),
              SizedBox(width: 8),
              Text('KeyGen',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4)),
            ]),
            const SizedBox(height: 20),
            // Password display
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: color.withValues(alpha: 0.5)),
                boxShadow: [
                  BoxShadow(
                      color: color.withValues(alpha: 0.15), blurRadius: 30)
                ],
              ),
              child: Column(children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _password.isEmpty
                      ? const Text('Select at least one character type',
                          key: ValueKey('none'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white38))
                      : SelectableText(
                          _hidden ? '•' * _password.length : _password,
                          key: ValueKey(_password + _hidden.toString()),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 22,
                              height: 1.4,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w600),
                        ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _password.isEmpty ? 0 : frac),
                    duration: const Duration(milliseconds: 400),
                    builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        color: color,
                        backgroundColor: Colors.white10),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Text(label,
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('${_o.entropyBits.round()} bits of entropy',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12)),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(_hidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _o.valid ? _generate : null,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('New'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: _cyan, foregroundColor: _bg),
                    onPressed:
                        _password.isEmpty ? null : () => _copy(_password),
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copy'),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 22),
            _Panel(children: [
              Row(children: [
                const Text('Length',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                      color: _cyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('${_o.length}',
                      style: const TextStyle(
                          color: _cyan, fontWeight: FontWeight.w800)),
                ),
              ]),
              Slider(
                value: _o.length.toDouble(),
                min: 4,
                max: 64,
                divisions: 60,
                activeColor: _cyan,
                label: '${_o.length}',
                onChanged: (v) => _changed(() => _o.length = v.round()),
              ),
              Wrap(
                spacing: 8,
                children: [8, 12, 16, 24, 32]
                    .map((n) => ChoiceChip(
                          label: Text('$n'),
                          selected: _o.length == n,
                          onSelected: (_) => _changed(() => _o.length = n),
                        ))
                    .toList(),
              ),
            ]),
            const SizedBox(height: 14),
            _Panel(children: [
              _toggle('Uppercase', 'A–Z', _o.upper,
                  (v) => _changed(() => _o.upper = v)),
              _toggle('Lowercase', 'a–z', _o.lower,
                  (v) => _changed(() => _o.lower = v)),
              _toggle('Numbers', '0–9', _o.digits,
                  (v) => _changed(() => _o.digits = v)),
              _toggle('Symbols', '!@#\$%', _o.symbols,
                  (v) => _changed(() => _o.symbols = v)),
              const Divider(color: Colors.white10),
              _toggle('Avoid look-alikes', 'Skips l, 1, I, O, 0', _o.avoidAmbiguous,
                  (v) => _changed(() => _o.avoidAmbiguous = v)),
            ]),
            const SizedBox(height: 22),
            Row(children: [
              const Text('This session',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const Spacer(),
              if (_recent.isNotEmpty)
                TextButton(
                    onPressed: () => setState(_recent.clear),
                    child: const Text('Clear')),
            ]),
            const Text(
                'Recent passwords stay in memory only and are never saved to disk.',
                style: TextStyle(color: Colors.white38, fontSize: 12)),
            const SizedBox(height: 8),
            if (_recent.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('Nothing generated yet',
                      style: TextStyle(color: Colors.white38)),
                ),
              )
            else
              ..._recent.map((p) => Card(
                    color: _panel,
                    elevation: 0,
                    child: ListTile(
                      dense: true,
                      title: Text(_hidden ? '•' * p.length : p,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'Copy',
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        onPressed: () => _copy(p),
                      ),
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _toggle(
      String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(sub, style: const TextStyle(color: Colors.white38)),
      value: value,
      activeThumbColor: _cyan,
      onChanged: onChanged,
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    // Material (not a coloured Container) so switch ripples stay visible.
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }
}
