import '../db/app_database.dart';
import '../remote/off_client.dart';
import 'food_repo.dart';

/// Resultado da busca de um código de barras, pronto para a interface.
sealed class LookupResult {
  const LookupResult();
}

/// Achou (no cache local ou na rede): [food] tem kcal e proteína por 100 g.
class LookupFound extends LookupResult {
  const LookupFound(this.food, {required this.fromCache});
  final Food food;
  final bool fromCache;
}

/// Não achou ou sem dados utilizáveis: a interface cai no lançamento manual.
class LookupManual extends LookupResult {
  const LookupManual(this.reason, {this.suggestedName});

  /// Mensagem curta para o usuário.
  final String reason;
  final String? suggestedName;
}

/// Procura o código primeiro no cache local (funciona offline) e só então no
/// Open Food Facts. Produtos achados na rede ficam guardados para a próxima vez.
class BarcodeLookup {
  BarcodeLookup(this._foods, this._off);

  final FoodRepo _foods;
  final OffClient _off;

  Future<LookupResult> lookup(String barcode) async {
    final cached = await _foods.byBarcode(barcode);
    if (cached != null && cached.unit != null) {
      return LookupFound(cached, fromCache: true);
    }
    if (cached != null) {
      // Guardado antes de existir a unidade (g/ml): tenta atualizar; sem rede, segue
      // com o que tem (em g) em vez de falhar.
      final refreshed = await _off.fetch(barcode);
      if (refreshed is OffFound) {
        return LookupFound(
          await _foods.cacheOffProduct(refreshed.product),
          fromCache: false,
        );
      }
      return LookupFound(cached, fromCache: true);
    }

    final result = await _off.fetch(barcode);
    return switch (result) {
      OffFound(:final product) => LookupFound(
        await _foods.cacheOffProduct(product),
        fromCache: false,
      ),
      OffNotFound() => const LookupManual('Produto não encontrado na base.'),
      OffNoNutrition(:final name, :final brand) => LookupManual(
        'O produto não tem calorias e proteína cadastradas.',
        suggestedName: [name, brand].whereType<String>().join(' - '),
      ),
      OffUnavailable() => const LookupManual(
        'Sem internet e fora do cache: lance manualmente.',
      ),
    };
  }
}
