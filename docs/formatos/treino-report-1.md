# Formato `treino-report/1`

Relatório semanal gerado pelo app. Vai para o servidor (`POST /api/reports`), para a área de transferência e para o
menu de compartilhamento. **Só contém números reais do banco do app.** Campo sem dado fica `null`; nunca se estima.

```json
{
  "schema": "treino-report/1",
  "weekId": "2026-W48",
  "period": {"from": "2026-11-23", "to": "2026-11-29"},
  "program": {"name": "Hipertrofia, definição e força — 12 semanas", "week": 1, "block": 1, "isDeload": false},
  "adherence": {"plannedSessions": 4, "doneSessions": 3},
  "sessions": [
    {
      "date": "2026-11-23", "name": "Superior A",
      "exercises": [
        {
          "exercise": "Supino reto com halteres",
          "target": {"sets": 3, "reps": "8-10", "rir": "3"},
          "sets": [
            {"index": 1, "kg": 12.0, "reps": 10, "rir": 3, "side": null},
            {"index": 2, "kg": 12.0, "reps": 9, "rir": 2, "side": null}
          ]
        }
      ]
    }
  ],
  "bodyweight": {"entries": [{"date": "2026-11-23", "kg": 59.5}], "weeklyChangeKg": null},
  "measurements": [
    {"date": "2026-11-29", "site": "braco", "side": "left", "state": "contracted", "cm": null}
  ],
  "nutrition": {"avgKcal": null, "avgProteinG": null, "daysLogged": 5, "kcalGoal": 2600, "proteinGoalG": 90},
  "health": {"avgSleepHours": null, "nightsUnder5h": null, "avgSteps": null},
  "flags": ["failedRepFloorTwiceInRow:Supino reto com halteres"]
}
```

## Regras

- `weekId` no formato ISO (`AAAA-Wss`, semana começando na segunda-feira); é a chave de idempotência.
- `sets[].rir` e `sets[].side` são `null` quando não informados (séries antigas ou do relógio sem RIR).
- `site`: `braco`, `antebraco` ou `coxa`. `side`: `left` ou `right`. `state`: `relaxed` ou `contracted`.
- `flags` só traz gatilhos objetivos detectados pelo app (ex.: falhar o piso de repetições 2 vezes seguidas, sono abaixo de 5 h por 3 noites). Dor e sensações não entram aqui.
- Tamanho máximo: 256 KB.
