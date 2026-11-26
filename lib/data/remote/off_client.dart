import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Produto do Open Food Facts com valores por 100 g (já validados).
class OffProduct {
  const OffProduct({
    required this.barcode,
    required this.name,
    required this.kcal100g,
    required this.protein100g,
    this.brand,
    this.unit = 'g',
  });

  final String barcode;
  final String name;
  final String? brand;
  final double kcal100g;
  final double protein100g;

  /// 'ml' para líquidos, 'g' nos demais (os valores por 100 vêm nessa unidade).
  final String unit;
}

/// Resultado de uma consulta por código de barras.
sealed class OffResult {
  const OffResult();
}

/// Produto encontrado, com kcal e proteína por 100 g.
class OffFound extends OffResult {
  const OffFound(this.product);
  final OffProduct product;
}

/// A base não conhece o código.
class OffNotFound extends OffResult {
  const OffNotFound();
}

/// A base conhece o produto, mas sem kcal ou proteína por 100 g: lançar manualmente.
class OffNoNutrition extends OffResult {
  const OffNoNutrition({this.name, this.brand});
  final String? name;
  final String? brand;
}

/// Sem rede, tempo esgotado, limite de uso ou resposta inválida.
class OffUnavailable extends OffResult {
  const OffUnavailable(this.reason);
  final String reason;
}

/// Cliente de leitura do Open Food Facts (ODbL; atribuição em Ajustes > Sobre).
///
/// Só consulta produto por código de barras (somente leitura, sem login). O
/// User-Agent identifica o app, sem dados pessoais (decisão do autor, 26/11/2026).
class OffClient {
  OffClient({http.Client? client, this.timeout = const Duration(seconds: 10)})
    : _client = client ?? http.Client();

  static const userAgent = 'Treino/0.3';
  static const host = 'world.openfoodfacts.org';

  final http.Client _client;
  final Duration timeout;

  /// Códigos de barras de produto têm 8 a 14 dígitos (EAN-8, UPC-A, EAN-13, GTIN-14).
  static bool isValidBarcode(String code) =>
      RegExp(r'^\d{8,14}$').hasMatch(code);

  Future<OffResult> fetch(String barcode) async {
    if (!isValidBarcode(barcode)) return const OffNotFound();

    final uri = Uri.https(host, '/api/v2/product/$barcode.json', {
      'fields': 'product_name,brands,nutriments,quantity,product_quantity_unit',
    });

    final http.Response res;
    try {
      res = await _client
          .get(
            uri,
            headers: {'User-Agent': userAgent, 'Accept': 'application/json'},
          )
          .timeout(timeout);
    } on TimeoutException {
      return const OffUnavailable('tempo esgotado');
    } catch (e) {
      return OffUnavailable('sem conexão ($e)');
    }

    if (res.statusCode == 404) return const OffNotFound();
    if (res.statusCode != 200) {
      return OffUnavailable('resposta ${res.statusCode}');
    }

    try {
      final json =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (json['status'] != 1) return const OffNotFound();
      final product = json['product'] as Map<String, dynamic>? ?? const {};
      final name = (product['product_name'] as String?)?.trim();
      final brandRaw = (product['brands'] as String?)?.trim();
      final brand = (brandRaw == null || brandRaw.isEmpty)
          ? null
          : brandRaw.split(',').first.trim();
      final nutriments =
          product['nutriments'] as Map<String, dynamic>? ?? const {};
      final kcal = _asDouble(nutriments['energy-kcal_100g']);
      final protein = _asDouble(nutriments['proteins_100g']);

      if (kcal == null || protein == null || name == null || name.isEmpty) {
        return OffNoNutrition(
          name: (name == null || name.isEmpty) ? null : name,
          brand: brand,
        );
      }
      return OffFound(
        OffProduct(
          barcode: barcode,
          name: name,
          brand: brand,
          kcal100g: kcal,
          protein100g: protein,
          unit: unitOf(product),
        ),
      );
    } catch (_) {
      return const OffUnavailable('resposta inválida');
    }
  }

  /// Líquido (ml) ou sólido (g). Usa o campo explícito `product_quantity_unit`;
  /// sem ele, olha a quantidade impressa ("250 ml", "1,5 l", "33 cl").
  /// Não usa a categoria "bebidas": produtos como refrigerante nem sempre a têm.
  static String unitOf(Map<String, dynamic> product) {
    final explicit = (product['product_quantity_unit'] as String?)
        ?.trim()
        .toLowerCase();
    if (explicit == 'ml') return 'ml';
    if (explicit == 'g') return 'g';
    final quantity = (product['quantity'] as String?)?.toLowerCase() ?? '';
    final isLiquid = RegExp(r'\d\s*(ml|cl|dl|l|litros?)\b').hasMatch(quantity);
    return isLiquid ? 'ml' : 'g';
  }

  void close() => _client.close();
}

double? _asDouble(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.'));
  return null;
}
