import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Fontes, licenças e avisos dos dados usados pelo app.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget section(String title, List<Widget> children) => Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );

    Widget p(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SelectableText(text, style: theme.textTheme.bodyMedium),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Sobre e fontes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          section('Valores nutricionais', [
            p(
              'Os valores de calorias e proteína são de referência. Alimentos '
              'preparados variam muito; o app registra e soma números, e não '
              'substitui orientação de nutricionista ou médico.',
            ),
          ]),
          section('TACO (alimentos caseiros)', [
            p(
              'NEPA – Núcleo de Estudos e Pesquisas em Alimentação, UNICAMP. '
              'Tabela Brasileira de Composição de Alimentos – TACO, 4ª edição '
              'revisada e ampliada. Campinas, 2011. Disponível em: '
              'http://www.unicamp.br/nepa',
            ),
            p(
              'Uso conforme a própria publicação: "É permitida a reprodução total '
              'ou parcial do material, desde que seja citada a fonte." Alimentos '
              'sem valor publicado (por exemplo leite integral, em reavaliação '
              'na TACO) não estão na base: lance manualmente.',
            ),
          ]),
          section('Open Food Facts (produtos embalados)', [
            p(
              'Dados de produtos do Open Food Facts (https://openfoodfacts.org), '
              'disponíveis sob a Open Database License (ODbL 1.0). Os conteúdos '
              'individuais estão sob a Database Contents License 1.0. O app só '
              'lê o produto pelo código de barras e guarda no aparelho o que já '
              'foi consultado. Os dados são fornecidos como estão e não devem ser '
              'usados para fins médicos.',
            ),
          ]),
          section('Leitura de código de barras', [
            p(
              'A leitura usa a biblioteca mobile_scanner, que no Android usa o '
              'Google ML Kit. A imagem da câmera é processada no aparelho; o ML '
              'Kit pode enviar ao Google métricas de desempenho e de uso da '
              'biblioteca (termos: https://developers.google.com/ml-kit/terms).',
            ),
          ]),
          section('Exercícios', [
            p(
              'Dados e imagens do projeto wger (CC-BY-SA), com créditos por exercício.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: () => context.push('/creditos'),
                child: const Text('Ver créditos dos exercícios'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
