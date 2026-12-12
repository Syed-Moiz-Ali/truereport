# J12 Finding Note Contract Cases

Source of truth: [`docs/contracts/finding-note-cases.json`](../../../../contracts/finding-note-cases.json).

| # | Case | Lang | Result | Expected Output |
|---|------|------|--------|-----------------|
| 1 | `en_worn_replace` | `en` | `DEFECT_FOUND` | `Front Left — Brake Pad — Worn. Action: Replace. Urgency: Within 7 days.` |
| 2 | `en_multi_point` | `en` | `DEFECT_FOUND` | `Front Left, Front Right — Brake Pad — Worn. Action: Replace.` |
| 3 | `en_obd_with_dtc` | `en` | `DEFECT_FOUND` | `Cabin — Active DTC. Action: Calibrate. DTC count: 2. DTC code: P0300.` |
| 4 | `en_text_custom_field` | `en` | `ATTENTION_RECOMMENDED` | `Engine Bay — Leaking. Urgency: Monitor. Fluid color: Dark brown.` |
| 5 | `ar_worn` | `ar` | `DEFECT_FOUND` | `أمامي يسار — تيل الفرامل — متآكل. الإجراء: استبدال. الأولوية: خلال 7 أيام.` |
| 6 | `es_worn` | `es` | `DEFECT_FOUND` | `Delantero izquierdo — Pastilla de freno — Desgastado. Acción: Reemplazar. Urgencia: En 7 días.` |
| 7 | `fr_worn` | `fr` | `DEFECT_FOUND` | `Avant gauche — Plaquette de frein — Usé. Action: Remplacer. Urgence: Sous 7 jours.` |
| 8 | `no_issue_empty` | `en` | `NO_ISSUE_OBSERVED` | `""` (empty) |
| 9 | `could_not_verify_empty` | `en` | `COULD_NOT_VERIFY` | `""` (empty) |
| 10 | `attention_only_issue_type` | `en` | `ATTENTION_RECOMMENDED` | `Worn.` |
