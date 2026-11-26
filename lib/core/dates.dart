/// Dia no formato ISO `yyyy-MM-dd` (hora local), usado como chave nas tabelas.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

const weekdayNames = <String>[
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado',
  'Domingo',
];

/// Nome do dia da semana (1 = segunda ... 7 = domingo, como em [DateTime.weekday]).
String weekdayName(int weekday) => weekdayNames[weekday - 1];

/// Formata `yyyy-MM-dd` como `dd/MM`.
String shortDate(String key) {
  final p = key.split('-');
  return '${p[2]}/${p[1]}';
}
