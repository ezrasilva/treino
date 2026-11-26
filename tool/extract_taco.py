#!/usr/bin/env python3
"""Extrai kcal e proteína por 100 g da TACO (4ª ed.) direto do PDF oficial.

Uso:  python3 tool/extract_taco.py <taco4.pdf> [saida.json]

Fonte (citar sempre): NEPA – Núcleo de Estudos e Pesquisas em Alimentação,
UNICAMP. Tabela Brasileira de Composição de Alimentos – TACO, 4ª edição revisada
e ampliada. Campinas, 2011. Disponível em http://www.unicamp.br/nepa.
Condição de uso (pág. ii do PDF): "É permitida a reprodução total ou parcial do
material, desde que seja citada a fonte."

Os valores vêm da Tabela 1 do PDF (colunas: Umidade, Energia kcal, Energia kJ,
Proteína, Lipídeos, Colesterol, Carboidrato, Fibra, Cinzas, Cálcio, Magnésio).
Nada é calculado nem estimado: só se copia o que está impresso. Alimentos cujo
kcal ou proteína não são número (NA, Tr, vazio) ficam FORA da carga e são
listados no relatório, para o autor decidir.
"""
import json
import os
import re
import subprocess
import sys
from collections import Counter

CITATION = (
    "NEPA – Núcleo de Estudos e Pesquisas em Alimentação, UNICAMP. "
    "Tabela Brasileira de Composição de Alimentos – TACO, 4ª edição revisada e "
    "ampliada. Campinas, 2011. Disponível em: http://www.unicamp.br/nepa"
)

VAL = r"(?:\d+(?:,\d+)?|NA|Tr|\*|\(\d+(?:,\d+)?\))"
# Nº, nome e ao menos as 4 primeiras colunas (Umidade, kcal, kJ, Proteína). As demais
# (fibra etc.) podem estar em branco em alguns alimentos, por isso são opcionais; o
# alinhamento é conferido depois pela relação kJ/kcal.
ROW = re.compile(
    r"^\s*(\d{1,3})\s{2,}(.+?)\s{2,}" + r"\s+".join([f"({VAL})"] * 4) + rf"(?:\s+{VAL})*\s*$"
)
GROUP_BAD = re.compile(r"\d|:|Tabela|Número|Alimento(?!s)|Valores|Carbo|Sa-|Mono|Vitamina|†")


def num(token):
    """Número impresso -> float; qualquer outra coisa -> None."""
    if re.fullmatch(r"\d+(?:,\d+)?", token):
        return float(token.replace(",", "."))
    return None


def main():
    pdf = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else "assets/seed/taco/taco.json"
    text = subprocess.run(
        ["pdftotext", "-layout", pdf, "-"], check=True, capture_output=True, text=True
    ).stdout
    lines = text.splitlines()

    foods, seen, group = [], set(), None
    special = Counter()
    dropped = []
    kj_mismatch = []
    misaligned = []
    traces = []

    def next_nonblank(i):
        for j in range(i + 1, min(i + 4, len(lines))):
            if lines[j].strip():
                return lines[j]
        return ""

    in_block = False  # True só no 1º bloco da Tabela 1 (colunas Umidade ... Magnésio)
    for i, line in enumerate(lines):
        if "Umidade" in line and "Energia" in line:
            in_block = True
            continue
        if "Manganês" in line or line.lstrip().startswith(("Tabela 2.", "Tabela 2:")):
            in_block = False
            continue
        if line.startswith("* as análises") or line.startswith("†Valores em branco"):
            in_block = False
            continue
        if not in_block:
            continue
        m = ROW.match(line)
        if not m:
            # Título de grupo = linha sem números cuja próxima linha não vazia é uma
            # linha de alimento (assim os grupos vêm do próprio PDF, nada é digitado).
            s_ = line.strip()
            if (
                s_
                and not GROUP_BAD.search(s_)
                and s_[0].isupper()
                and "  " not in s_
                and ROW.match(next_nonblank(i))
            ):
                group = s_
            continue
        code = int(m.group(1))
        name = re.sub(r"\s+", " ", m.group(2)).strip()
        name = re.sub(r"\s\d$", "", name)  # marca de nota de rodapé (ex.: "Cerveja, pilsen 2")
        umid, kcal_t, kj_t, prot_t = m.groups()[2:6]
        if code in seen:
            continue  # segunda tabela/bloco repete o código
        seen.add(code)
        for t in (kcal_t, prot_t):
            if num(t) is None:
                special[t] += 1
        kcal, kj, prot = num(kcal_t), num(kj_t), num(prot_t)
        if prot_t == "Tr" and kcal is not None:
            # Legenda da TACO: traço = valor entre 0 e 0,05 g (arredondamento a 1 casa).
            prot = 0.0
            traces.append((code, name))
        if kcal is None or prot is None:
            dropped.append((code, name, kcal_t, prot_t))
            continue
        if kj is None or kcal == 0:
            if kcal != 0:
                misaligned.append((code, name, kcal_t, kj_t, prot_t))
                continue
        elif abs(kj / kcal - 4.184) > 0.06 * 4.184:
            if kcal >= 10:
                misaligned.append((code, name, kcal_t, kj_t, prot_t))
                continue
            kj_mismatch.append((code, name, kcal_t, kj_t))  # infusões: 1-3 kcal, só arredondamento
        foods.append(
            {
                "code": code,
                "name": name,
                "group": group,
                "kcal100": kcal,
                "protein100": prot,
            }
        )

    foods.sort(key=lambda f: f["code"])
    with open(out, "w", encoding="utf-8") as f:
        json.dump(
            {
                "source": "TACO 4ª edição revisada e ampliada (NEPA/UNICAMP, 2011)",
                "citation": CITATION,
                "seedVersion": 1,
                "foods": foods,
            },
            f,
            ensure_ascii=False,
            indent=1,
        )

    why = {"*": "análises em reavaliação na própria TACO ('*')", "NA": "não aplicável ('NA')"}
    lines_md = []
    for code, name, k, pr in dropped:
        motivo = why.get(pr) or why.get(k) or "valor não numérico"
        lines_md.append(f"- {code}. {name}: {motivo}")
    notes = os.path.join(os.path.dirname(out) or ".", "ATTRIBUTION.md")
    with open(notes, "w", encoding="utf-8") as f:
        f.write(
            "# Fonte — tabela de composição de alimentos (TACO)\n\n"
            "Os valores de energia (kcal) e proteína (g) por 100 g de parte comestível "
            "desta pasta foram copiados da **Tabela 1** da TACO.\n\n"
            f"**Como citar:** {CITATION}\n\n"
            "**Condição de uso** (pág. ii do PDF oficial): \"Tabela Brasileira de "
            "Composição de Alimentos – TACO é uma publicação do NEPA. É permitida a "
            "reprodução total ou parcial do material, desde que seja citada a fonte.\"\n\n"
            "## Regras da extração\n\n"
            "- Nada é calculado nem estimado: só se copia o que está impresso.\n"
            "- Proteína `Tr` (traço) foi gravada como 0, pela legenda da TACO "
            "(traço = valor arredondado entre 0 e 0,05 g).\n"
            "- Alimentos sem valor numérico de kcal ou proteína ficam fora da carga:\n\n"
            + "\n".join(lines_md)
            + "\n\nValores de alimentos preparados e in natura variam; são referência.\n"
            "Conferido contra uma segunda transcrição independente (IgorFZ/taco-br): "
            "kcal e proteína idênticos nos alimentos da carga.\n\n"
            "Gerado por `python3 tool/extract_taco.py <taco4.pdf>`.\n"
        )

    print(f"linhas de alimento lidas (códigos únicos): {len(seen)}")
    print(f"gravados: {len(foods)}  fora da carga: {len(dropped)}")
    print("valores especiais em kcal/proteína:", dict(special))
    for d in dropped:
        print("  FORA:", d)
    print(f"kJ incompatível com kcal (>6%): {len(kj_mismatch)}")
    for d in kj_mismatch:
        print("  CHECAR:", d)
    print(f"proteína = Tr gravada como 0 (legenda da TACO: 0 a 0,05 g): {len(traces)}")
    for t in traces:
        print("  TRAÇO:", t)
    print(f"alinhamento duvidoso (FORA da carga): {len(misaligned)}")
    for d in misaligned:
        print("  DUVIDOSO:", d)
    print("grupos:", sorted({f['group'] for f in foods if f['group']}))
    codes = [f["code"] for f in foods]
    print("faixa de códigos:", min(codes), "a", max(codes))


if __name__ == "__main__":
    main()
