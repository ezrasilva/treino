import 'dart:convert';

/// Série registrada no relógio. É o contrato de sincronização (SPEC, seção 6): o mesmo
/// [uuid] nunca pode virar duas séries, então reenviar é seguro. O Kotlin do relógio
/// (`SetLogged`) e este modelo têm exatamente os mesmos campos.
class WatchSetLogged {
  const WatchSetLogged({
    required this.uuid,
    required this.date,
    required this.exerciseId,
    required this.setIndex,
    required this.reps,
    required this.weightKg,
    required this.loggedAt,
  });

  static const type = 'SetLogged';

  final String uuid;

  /// Dia local, `yyyy-MM-dd`.
  final String date;
  final int exerciseId;
  final int setIndex;
  final int reps;
  final double weightKg;

  /// Instante em epoch millis (UTC).
  final int loggedAt;

  /// Lê e VALIDA um evento. Lança [FormatException] se estiver malformado ou com valores
  /// absurdos (para não gravar lixo vindo da rede).
  factory WatchSetLogged.fromJson(String text) {
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('evento do relógio não é JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('evento do relógio não é um objeto');
    }
    final Map<String, dynamic> raw = decoded;
    if (raw['type'] != type) {
      throw FormatException('tipo de evento desconhecido: ${raw['type']}');
    }

    T need<T>(String key) {
      final v = raw[key];
      if (v is! T) {
        throw FormatException('campo "$key" ausente ou inválido');
      }
      return v;
    }

    final uuid = need<String>('uuid');
    final date = need<String>('date');
    if (uuid.isEmpty || uuid.length > 64) {
      throw const FormatException('uuid inválido');
    }
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      throw const FormatException('data inválida');
    }
    final reps = need<int>('reps');
    final weight = need<num>('weightKg').toDouble();
    final setIndex = need<int>('setIndex');
    if (reps < 1 || reps > 1000) {
      throw const FormatException('repetições fora do limite');
    }
    if (weight < 0 || weight > 1000) {
      throw const FormatException('carga fora do limite');
    }
    if (setIndex < 1 || setIndex > 1000) {
      throw const FormatException('série fora do limite');
    }

    return WatchSetLogged(
      uuid: uuid,
      date: date,
      exerciseId: need<int>('exerciseId'),
      setIndex: setIndex,
      reps: reps,
      weightKg: weight,
      loggedAt: need<int>('loggedAt'),
    );
  }

  String toJson() => jsonEncode({
    'type': type,
    'uuid': uuid,
    'date': date,
    'exerciseId': exerciseId,
    'setIndex': setIndex,
    'reps': reps,
    'weightKg': weightKg,
    'loggedAt': loggedAt,
  });
}
