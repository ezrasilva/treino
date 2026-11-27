import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// PROTÓTIPO da etapa 0 da fase 5: valida em Flutter (1) tela redonda, (2) coroa,
/// (3) vibração com a tela apagada e (4) fila local persistente.
void main() => runApp(const WearProto());

const _exercises = [
  'Supino inclinado',
  'Puxada frontal',
  'Elevação lateral',
  'Rosca direta',
  'Tríceps corda',
];

class WearProto extends StatelessWidget {
  const WearProto({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.black,
    ),
    home: const Home(),
  );
}

/// Fila local de eventos "série registrada" (persiste ao fechar o app).
class EventQueue {
  static const _key = 'queue';

  static Future<List<Map<String, dynamic>>> load() async {
    final p = await SharedPreferences.getInstance();
    return [
      for (final s in p.getStringList(_key) ?? const <String>[])
        jsonDecode(s) as Map<String, dynamic>,
    ];
  }

  static Future<int> add(Map<String, dynamic> e) async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList(_key) ?? <String>[];
    l.add(jsonEncode(e));
    await p.setStringList(_key, l);
    return l.length;
  }
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _queued = 0;

  @override
  void initState() {
    super.initState();
    EventQueue.load().then((q) => setState(() => _queued = q.length));
  }

  @override
  Widget build(BuildContext context) {
    // Tela redonda: sobra espaço nas pontas; margem maior em cima e embaixo.
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(28, 48, 28, 56),
        children: [
          const Text(
            'Superior B',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text(
            'Fila: $_queued',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
          const SizedBox(height: 8),
          for (final e in _exercises)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: FilledButton.tonal(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Logger(exercise: e),
                    ),
                  );
                  final q = await EventQueue.load();
                  if (mounted) setState(() => _queued = q.length);
                },
                child: Text(e, overflow: TextOverflow.ellipsis),
              ),
            ),
        ],
      ),
    );
  }
}

class Logger extends StatefulWidget {
  const Logger({super.key, required this.exercise});

  final String exercise;

  @override
  State<Logger> createState() => _LoggerState();
}

class _LoggerState extends State<Logger> {
  static const _rotary = EventChannel('treino/rotary');
  static const _timer = MethodChannel('treino/timer');

  double _kg = 60;
  int _reps = 10;
  bool _editKg = true;
  int _sets = 0;
  int _queued = 0;
  int? _rest;
  int _rotaryEvents = 0;

  @override
  void initState() {
    super.initState();
    _rotary.receiveBroadcastStream().listen((d) {
      final delta = (d as num).toDouble();
      setState(() {
        _rotaryEvents++;
        if (_editKg) {
          _kg = (_kg + delta.sign * 2.5).clamp(0, 400).toDouble();
        } else {
          _reps = (_reps + delta.sign.toInt()).clamp(1, 100);
        }
      });
    });
    EventQueue.load().then((q) => setState(() => _queued = q.length));
  }

  Future<void> _log() async {
    final n = await EventQueue.add({
      'uuid': const Uuid().v4(),
      'exercise': widget.exercise,
      'setIndex': ++_sets,
      'reps': _reps,
      'weightKg': _kg,
      'loggedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
    });
    setState(() {
      _queued = n;
      _rest = 15; // curto, só para o teste
    });
    final exact = await _timer.invokeMethod<bool>('schedule', {'seconds': 15});
    debugPrint('TREINO_WEAR alarme exato permitido: $exact');
    _tick();
  }

  Future<void> _tick() async {
    while (mounted && (_rest ?? 0) > 0) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (mounted) setState(() => _rest = (_rest ?? 1) - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Largura FIXA: antes a caixa crescia/encolhia conforme o texto (ex.: "34.5" vs "60").
    Widget value(
      String label,
      String v,
      bool selected,
      VoidCallback onTap, {
      required double width,
    }) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Colors.orangeAccent : Colors.white24,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
            // scaleDown: se o número for largo demais, encolhe o texto, não a caixa.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                v,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  // Algarismos de largura constante: "1" e "8" ocupam o mesmo espaço.
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.exercise,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    value(
                      'Carga',
                      '${_kg.toStringAsFixed(1)} kg',
                      _editKg,
                      () => setState(() => _editKg = true),
                      width: 116,
                    ),
                    const SizedBox(width: 8),
                    value(
                      'Reps',
                      '$_reps',
                      !_editKg,
                      () => setState(() => _editKg = false),
                      width: 72,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  onPressed: _log,
                  child: Text(
                    _rest != null && _rest! > 0
                        ? 'Descanso ${_rest}s'
                        : 'Registrar série',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'S$_sets · fila $_queued · coroa $_rotaryEvents',
                  style: const TextStyle(fontSize: 10, color: Colors.white60),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
