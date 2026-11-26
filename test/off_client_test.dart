import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:treino/data/db/app_database.dart';
import 'package:treino/data/remote/off_client.dart';
import 'package:treino/data/repo/barcode_lookup.dart';
import 'package:treino/data/repo/food_repo.dart';

http.Response _json(Object body, [int code = 200]) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _product({
  String name = 'Leite Condensado Integral moça',
  String brands = 'Nestlé, Moça',
  Map<String, Object?>? nutriments,
}) => {
  'status': 1,
  'product': {
    'product_name': name,
    'brands': brands,
    'nutriments': nutriments ?? {'energy-kcal_100g': 325, 'proteins_100g': 7},
  },
};

void main() {
  group('OffClient', () {
    test('produto encontrado: kcal e proteína por 100 g', () async {
      final c = OffClient(client: MockClient((_) async => _json(_product())));
      final r = await c.fetch('7891000100103');
      expect(r, isA<OffFound>());
      final p = (r as OffFound).product;
      expect(
        (p.name, p.brand, p.kcal100g, p.protein100g),
        ('Leite Condensado Integral moça', 'Nestlé', 325.0, 7.0),
      );
    });

    test(
      'envia User-Agent do app, sem e-mail, só leitura e só os campos úteis',
      () async {
        late http.Request seen;
        final c = OffClient(
          client: MockClient((req) async {
            seen = req;
            return _json(_product());
          }),
        );
        await c.fetch('7891000100103');
        expect(seen.method, 'GET');
        expect(seen.headers['User-Agent'], 'Treino/0.3');
        expect(seen.headers['User-Agent'], isNot(contains('@')));
        expect(seen.url.host, 'world.openfoodfacts.org');
        expect(seen.url.path, '/api/v2/product/7891000100103.json');
        expect(
          seen.url.queryParameters['fields'],
          'product_name,brands,nutriments',
        );
      },
    );

    test('status 0 (código desconhecido) vira não encontrado', () async {
      final c = OffClient(
        client: MockClient(
          (_) async =>
              _json({'status': 0, 'status_verbose': 'product not found'}),
        ),
      );
      expect(await c.fetch('7890000000000'), isA<OffNotFound>());
    });

    test('produto sem kcal ou proteína: sem dados, sugere o nome', () async {
      final c = OffClient(
        client: MockClient(
          (_) async => _json(_product(nutriments: {'energy-kcal_100g': 300})),
        ),
      );
      final r = await c.fetch('7891000100103');
      expect(r, isA<OffNoNutrition>());
      expect((r as OffNoNutrition).name, 'Leite Condensado Integral moça');
    });

    test(
      'rede fora, tempo esgotado, 5xx e JSON inválido não lançam exceção',
      () async {
        Future<OffResult> with_(
          Future<http.Response> Function(http.Request) h,
        ) => OffClient(
          client: MockClient(h),
          timeout: const Duration(milliseconds: 50),
        ).fetch('7891000100103');

        expect(
          await with_((_) async => throw http.ClientException('sem rede')),
          isA<OffUnavailable>(),
        );
        expect(
          await with_((_) => Completer<http.Response>().future),
          isA<OffUnavailable>(),
        );
        expect(
          await with_((_) async => http.Response('erro', 503)),
          isA<OffUnavailable>(),
        );
        expect(
          await with_((_) async => http.Response('não é json', 200)),
          isA<OffUnavailable>(),
        );
      },
    );

    test('código inválido nem chega à rede', () async {
      var calls = 0;
      final c = OffClient(
        client: MockClient((_) async {
          calls++;
          return _json(_product());
        }),
      );
      for (final bad in [
        '',
        'abc',
        '123',
        '../../etc/passwd',
        '78910001001030000000',
      ]) {
        expect(await c.fetch(bad), isA<OffNotFound>());
      }
      expect(calls, 0);
    });
  });

  group('BarcodeLookup', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    BarcodeLookup lookupWith(http.Client client) => BarcodeLookup(
      FoodRepo(db),
      OffClient(client: client, timeout: const Duration(milliseconds: 50)),
    );

    test(
      'achou na rede: guarda em cache e a 2ª consulta funciona SEM internet',
      () async {
        final online = lookupWith(MockClient((_) async => _json(_product())));
        final first = await online.lookup('7891000100103');
        expect(first, isA<LookupFound>());
        expect((first as LookupFound).fromCache, isFalse);
        expect(first.food.source, 'off');
        expect(first.food.barcode, '7891000100103');

        final offline = lookupWith(
          MockClient((_) async => throw http.ClientException('sem rede')),
        );
        final second = await offline.lookup('7891000100103');
        expect(second, isA<LookupFound>());
        expect((second as LookupFound).fromCache, isTrue);
        expect((second.food.kcal100g, second.food.protein100g), (325.0, 7.0));
        expect((await db.select(db.foods).get()).length, 1);
      },
    );

    test('sem internet e fora do cache: cai no manual, sem erro', () async {
      final offline = lookupWith(
        MockClient((_) async => throw http.ClientException('sem rede')),
      );
      final r = await offline.lookup('7891000100103');
      expect(r, isA<LookupManual>());
      expect((r as LookupManual).reason, contains('Sem internet'));
    });

    test('produto desconhecido: manual', () async {
      final c = lookupWith(MockClient((_) async => _json({'status': 0})));
      expect(await c.lookup('7890000000000'), isA<LookupManual>());
    });

    test('produto sem nutrientes: manual com o nome sugerido', () async {
      final c = lookupWith(
        MockClient((_) async => _json(_product(nutriments: {}))),
      );
      final r = await c.lookup('7891000100103') as LookupManual;
      expect(r.suggestedName, 'Leite Condensado Integral moça - Nestlé');
    });

    test('reconsultar atualiza o cache em vez de duplicar', () async {
      final repo = FoodRepo(db);
      await repo.cacheOffProduct(
        const OffProduct(
          barcode: '7891000100103',
          name: 'A',
          kcal100g: 100,
          protein100g: 1,
        ),
      );
      await repo.cacheOffProduct(
        const OffProduct(
          barcode: '7891000100103',
          name: 'B',
          kcal100g: 200,
          protein100g: 2,
        ),
      );
      final all = await db.select(db.foods).get();
      expect(all.length, 1);
      expect((all.single.name, all.single.kcal100g), ('B', 200.0));
    });
  });
}
