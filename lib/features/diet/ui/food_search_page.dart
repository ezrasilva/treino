import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/parse.dart';
import '../../../data/db/app_database.dart';
import '../controller/diet_controller.dart';
import '../food_logic.dart';
import 'portion_dialog.dart';

/// Busca de alimentos (TACO, produtos já consultados e os do usuário).
class FoodSearchPage extends ConsumerStatefulWidget {
  const FoodSearchPage({super.key});

  @override
  ConsumerState<FoodSearchPage> createState() => _FoodSearchPageState();
}

class _FoodSearchPageState extends ConsumerState<FoodSearchPage> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick(Food food) async {
    final messenger = ScaffoldMessenger.of(context);
    final added = await addFoodAsMeal(context, ref, food);
    if (added && mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text('${food.name} adicionado hoje.')),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = ref.watch(foodsProvider).value ?? const <Food>[];
    final results = searchFoods(all, _query);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Buscar alimento (ex.: ovo cozido)',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              tooltip: 'Limpar',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _controller.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: _query.trim().isEmpty
          ? _Hint(
              text: all.isEmpty
                  ? 'Carregando a base de alimentos...'
                  : '${all.length} alimentos. Valores da TACO (NEPA/UNICAMP) '
                        'e do Open Food Facts, por 100 g.',
            )
          : results.isEmpty
          ? const _Hint(
              text:
                  'Nada encontrado. Tente outro termo, escaneie o código de '
                  'barras ou lance manualmente.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: results.length,
              itemBuilder: (context, i) {
                final f = results[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      f.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${formatNumber(f.kcal100g)} kcal · '
                      '${formatNumber(f.protein100g)} g prot / 100 ${unitOf(f)} · ${sourceLabel(f)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    onTap: () => _pick(f),
                  ),
                );
              },
            ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
