# Fonte — tabela de composição de alimentos (TACO)

Os valores de energia (kcal) e proteína (g) por 100 g de parte comestível desta pasta foram copiados da **Tabela 1** da TACO.

**Como citar:** NEPA – Núcleo de Estudos e Pesquisas em Alimentação, UNICAMP. Tabela Brasileira de Composição de Alimentos – TACO, 4ª edição revisada e ampliada. Campinas, 2011. Disponível em: http://www.unicamp.br/nepa

**Condição de uso** (pág. ii do PDF oficial): "Tabela Brasileira de Composição de Alimentos – TACO é uma publicação do NEPA. É permitida a reprodução total ou parcial do material, desde que seja citada a fonte."

## Regras da extração

- Nada é calculado nem estimado: só se copia o que está impresso.
- Proteína `Tr` (traço) foi gravada como 0, pela legenda da TACO (traço = valor arredondado entre 0 e 0,05 g).
- Alimentos sem valor numérico de kcal ou proteína ficam fora da carga:

- 259. Azeite, de dendê: não aplicável ('NA')
- 260. Azeite, de oliva, extra virgem: não aplicável ('NA')
- 267. Óleo, de babaçu: não aplicável ('NA')
- 268. Óleo, de canola: não aplicável ('NA')
- 269. Óleo, de girassol: não aplicável ('NA')
- 270. Óleo, de milho: não aplicável ('NA')
- 271. Óleo, de pequi: não aplicável ('NA')
- 272. Óleo, de soja: não aplicável ('NA')
- 450. Iogurte, sabor abacaxi: análises em reavaliação na própria TACO ('*')
- 457. Leite, de vaca, desnatado, UHT: análises em reavaliação na própria TACO ('*')
- 458. Leite, de vaca, integral: análises em reavaliação na própria TACO ('*')
- 472. Cana, aguardente: não aplicável ('NA')
- 516. Sal, dietético: não aplicável ('NA')
- 517. Sal, grosso: não aplicável ('NA')
- 591. Coco, verde, cru: análises em reavaliação na própria TACO ('*')

Valores de alimentos preparados e in natura variam; são referência.
Conferido contra uma segunda transcrição independente (IgorFZ/taco-br): kcal e proteína idênticos nos alimentos da carga.

Gerado por `python3 tool/extract_taco.py <taco4.pdf>`.
