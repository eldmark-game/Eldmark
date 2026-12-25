---
slug: 2026-12-25-budget-validator-and-csv
date: 2026-12-25
tags: progression, combat, tools, netcode
cover: assets/img/espadas.webp
cover_alt_en: Four original sword models, one per realm
cover_alt_es: Cuatro modelos de espada propios, uno por reino
title_en: The 8 % budget, the data validator and the CSV export
title_es: El presupuesto del 8 %, el validador de datos y la exportación CSV
summary_en: Four days of work on the numbers behind progression: a validator and a leveling simulator, the measure of each talent tree's budget and the rebalance that brought both trees inside it, the attribute thresholds that now reach the body, a late-spawn fix in the client and a CSV export of the structured data.
summary_es: Cuatro días de trabajo sobre los números de la progresión: un validador y un simulador de subida de nivel, la medida del presupuesto de cada árbol de talentos y el rebalanceo que metió a los dos dentro, los umbrales de atributo que ya llegan al cuerpo, un arreglo del cliente al aparecer tarde y una exportación CSV de los datos estructurados.
---

::en

There are no captures this time: nothing here changes the interface. It is server rules, one rule of the client, tools and tests.

## What changed

**The progression data validator and the leveling simulator (PRG-51, 21 December).** `tests/test_progression_data.gd` checks the level curve (59 increasing values, 1,327,360 XP to level 60), the XP and the hours of every band, the experience sources as fractions of the pace, the mastery curve, the talent trees (shape, requirements in the same branch and in a row not later, what each kind of node may do, the caps of the closed set, a capstone within 20 points) and the unlock table, and it detects a malformed tree and a curve out of margin seeded on purpose. `tools/progression/simulate_leveling.gd` walks the curve with the expected mix of each band and reports its hours (3.5, 6.5, 10.0, 12.9 and 17.2 h; 50.1 h in total); with `--check` it fails if a band drifts more than ±10 % from the design.

**The measure of each tree's 8 % budget (PRG-51, 24 December).** `TreeEfficacy` measures the efficacy E of four canonical builds of 20 points per tree against no talents, as the product of two ratios of the damage of a fixed window: offense (a body that plays a fixed rotation with the kit, without randomness, against a rival that does not defend) and defense (the damage such a rival takes from an attacker that only attacks). The rotation does not block, dodge or parry, so the nodes that ask for it do not count: the figure is a lower bound of the optimum and is the same on every run. `tools/combat_balance.gd --trees=all` reports it. The finding was that both trees were far above the budget, and the measure also found that the poison of Tainted Tip went to the shooter instead of the target: fixed, with a test.

**The rebalance (PRG-51, 24 December).** The decision was to rebalance the nodes rather than raise the budget, because that 8 % is what closes the normalization of Eldrun. With 20 points and 8 %, a node of damage is worth around half a point, so the tables changed: Sharp Edge +3 % → +0.5 %, Drawn Shot +10 % → +1.2 %, Killing Shot +18 % → +2.5 %, Bastion +6 % → +1.5 %, Unbreakable 25 % for 4 s → 8 % for 3 s, and so on with every node that adds damage or mitigation; the ones that only change a utility (blocking cost, control resistance, the wall, taunts) keep their figures. The two abilities the trees open were cut too (Rending Thrust 110 → 90, Piercing Arrow 140 → 110, Poison Arrow 50 → 35), `bleed` went from 15 to 1 per stack and second and `poisoned` from 20 to 12 per second.

| Tree | E before | E after |
|---|---|---|
| Bow | 1.32–1.44 | 1.05–1.07 |
| Sword and shield | 1.39–1.67 | 1.01–1.07 |

`tests/test_tree_efficacy.gd` asserts the limit now.

**The attribute thresholds reach the body (PRG-17, 25 December).** The thresholds of the attributes (25/50/75/100) now give their passives to the character. `AttributeRules.threshold_passive_ids` returns the passives of every threshold each attribute reaches, from the lowest up (four of the twenty have no passive in the closed set: STR 50 and 100, INT 50 and CON 50), and the server gives them to the body together with the talents' on arrival, when the split changes and when a level change trims it. Every zone today is normalized, so the sheet is the reference build and the thresholds are its own (STR 75, DEX 25, CON 33: +5 % damage to structures, +4 % damage of heavy attacks, the backstab bonus and +2 % mitigation) until PRG-31 rescales the totals to 143 keeping their proportions.

**A late spawn was not a prediction failure (25 December).** The two multi-process tests of `test_net_processes` failed with hard resets right after the spawn whenever the machine was busy. The prediction was not at fault: with a long frame when the zone is ready, the SPAWN waits for the client's next physics tick and the server is already ahead of `spawn_tick + rtt + 1` when the prediction starts, so its first snapshots arrive ahead of it. The client now measures the round trip from CLIENT_READY in wall clock and moves P0 forward by the ticks it took beyond the RTT and one of margin (12 at most).

**The CSV export of the structured data (PRG-52, 25 December).** The structured content (weapons, attacks, abilities, statuses, projectiles, hit shapes, dodges, passives and the talent trees) stays typed `.tres`, and now it can also be read in a spreadsheet: `tools/progression/export_balance.gd` writes in `build/balance/` one CSV per kind of resource and one with the nodes of the trees. A cell is the value of an exported property as the game loads it: enums and flags by name, a reference to another resource by its `id`, an embedded one by what differs from its defaults, an array joined with `|`. Rows are sorted by `id` and the output is the same on every run. With the generator of the numeric tables, this closes PRG-52.

```csv
tree,index,id,branch,tier,column,requires,type,display_name,description,unlock_ability,variant,modifiers,passives,capstone
bow,0,bw_m0_drawn_damage,0,0,0,,M,Drawn Shot,Drawn Shot deals 1.2 % more damage at full draw.,,,ActionModifier(attack=bow_drawn;damage_scale=1.012;full_charge_only=true),,false
bow,1,bw_m0_steady_eye,0,0,1,,P,Steady Eye,+1.5 % damage beyond 25 m.,,,,steady_eye,false
```

## What the tests say

- `test_progression_data` (6 tests), `test_tree_efficacy` (3: every tree within its budget, the same figure on every run, a build over the budget detected) and `test_balance_export` (5: one file per kind of data, one row per resource and per node, the cells are the values of the `.tres`, a text with a comma or a quote survives the round trip, the same output on every run).
- `test_attribute_rules`, `test_talent_server` and `test_progress_service` for the thresholds; `test_net_client`, `test_net_loopback` and `test_net_processes` for the late spawn.
- The suite is at 3,622 tests in 271 files.

## What is still missing

- PRG-31 will measure the optimum with a veteran that blocks, dodges and parries, and will rescale the attribute totals in the normalized zones.
- The export tool says which classes it does not export: the combat rules, the weapon bands and the equipment templates.

::es

Esta vez no hay capturas: nada de esto cambia la interfaz. Son reglas de servidor, una regla del cliente, herramientas y pruebas.

## Qué ha cambiado

**El validador de datos de progresión y el simulador de subida de nivel (PRG-51, 21 de diciembre).** `tests/test_progression_data.gd` comprueba la curva de nivel (59 valores crecientes, 1 327 360 XP hasta el nivel 60), el XP y las horas de cada banda, las fuentes de experiencia como fracciones del ritmo, la curva de maestría, los árboles de talentos (forma, requisitos en la misma rama y en una fila no posterior, lo que puede hacer cada tipo de nodo, los topes del conjunto cerrado, un remate alcanzable con 20 puntos) y la tabla de desbloqueos, y detecta un árbol malformado y una curva fuera de margen plantados a propósito. `tools/progression/simulate_leveling.gd` recorre la curva con la mezcla esperada de cada banda e informa de sus horas (3,5; 6,5; 10,0; 12,9 y 17,2 h; 50,1 h en total); con `--check` falla si una banda se desvía más del ±10 % del diseño.

**La medida del presupuesto del 8 % de cada árbol (PRG-51, 24 de diciembre).** `TreeEfficacy` mide la eficacia E de cuatro builds canónicos de 20 puntos por árbol frente a no tener ninguno, como el producto de dos razones del daño de una ventana fija: la ofensiva (un cuerpo que juega una rotación fija con el kit, sin azar, contra un rival que no se defiende) y la defensa (el daño que ese rival recibe de un atacante que solo ataca). La rotación no bloquea, esquiva ni para, así que los nodos que lo piden no cuentan: la cifra es una cota inferior del óptimo y es la misma en cada ejecución. `tools/combat_balance.gd --trees=all` lo informa. El hallazgo fue que los dos árboles estaban muy por encima del presupuesto, y la medida también encontró que el veneno de Punta contaminada se lo aplicaba el arquero en vez de a su objetivo: corregido, con test.

**El rebalanceo (PRG-51, 24 de diciembre).** La decisión fue rebalancear los nodos en vez de subir el presupuesto, porque ese 8 % es lo que cierra la normalización de Eldrun. Con 20 puntos y un 8 %, un nodo de daño vale alrededor de medio punto, así que las tablas cambiaron: Filo agudo +3 % → +0,5 %, Disparo tensado +10 % → +1,2 %, Disparo letal +18 % → +2,5 %, Bastión +6 % → +1,5 %, Irrompible 25 % durante 4 s → 8 % durante 3 s, y así con cada nodo que suma daño o mitigación; los que solo cambian una utilidad (coste de bloqueo, resistencia a controles, el muro, las provocaciones) conservan sus cifras. También se recortaron las dos habilidades que abren los árboles (Estocada desgarradora 110 → 90, Flecha perforante 140 → 110, Flecha envenenada 50 → 35), el sangrado pasó de 15 a 1 por acumulación y segundo y el veneno de 20 a 12 por segundo.

| Árbol | E antes | E después |
|---|---|---|
| Arco | 1,32–1,44 | 1,05–1,07 |
| Espada y escudo | 1,39–1,67 | 1,01–1,07 |

`tests/test_tree_efficacy.gd` afirma ahora el límite.

**Los umbrales de atributo llegan al cuerpo (PRG-17, 25 de diciembre).** Los umbrales de los atributos (25/50/75/100) ya dan sus pasivas al personaje. `AttributeRules.threshold_passive_ids` devuelve las pasivas de cada umbral que alcanza cada atributo, del más bajo hacia arriba (cuatro de los veinte no tienen pasiva en el conjunto cerrado: STR 50 y 100, INT 50 y CON 50), y el servidor se las da al cuerpo junto con las de los talentos al llegar, cuando cambia el reparto y cuando un cambio de nivel lo recorta. Hoy todas las zonas están normalizadas, así que la hoja es la del personaje de referencia y los umbrales son los suyos (STR 75, DEX 25, CON 33: +5 % de daño a estructuras, +4 % de daño de los golpes pesados, la bonificación por la espalda y +2 % de mitigación) hasta que PRG-31 reescale los totales a 143 manteniendo sus proporciones.

**Aparecer tarde no era un fallo de predicción (25 de diciembre).** Los dos tests de varios procesos de `test_net_processes` fallaban con reinicios duros justo después de aparecer cuando la máquina estaba ocupada. La predicción no fallaba: con un frame largo al terminar de cargar la zona, el SPAWN espera al siguiente tick de física del cliente y el servidor ya va por delante de `spawn_tick + rtt + 1` cuando empieza la predicción, así que sus primeros snapshots llegan por delante. El cliente ahora mide el viaje de ida y vuelta desde CLIENT_READY en tiempo real y adelanta P0 los ticks que tarda de más sobre el RTT y uno de margen (12 como máximo).

**La exportación CSV de los datos estructurados (PRG-52, 25 de diciembre).** El contenido estructurado (armas, golpes, habilidades, estados, proyectiles, formas de golpeo, esquivas, pasivas y los árboles de talentos) sigue siendo `.tres` tipado, y ahora también se puede leer en una hoja de cálculo: `tools/progression/export_balance.gd` escribe en `build/balance/` un CSV por cada clase de recurso y otro con los nodos de los árboles. Una celda es el valor de una propiedad exportada tal como lo carga el juego: las enumeraciones y las banderas por su nombre, la referencia a otro recurso por su `id`, uno incrustado por lo que difiere de sus valores por defecto, un array unido con `|`. Las filas se ordenan por `id` y la salida es la misma en cada ejecución. Con el generador de las tablas numéricas, esto cierra PRG-52.

```csv
tree,index,id,branch,tier,column,requires,type,display_name,description,unlock_ability,variant,modifiers,passives,capstone
bow,0,bw_m0_drawn_damage,0,0,0,,M,Drawn Shot,Drawn Shot deals 1.2 % more damage at full draw.,,,ActionModifier(attack=bow_drawn;damage_scale=1.012;full_charge_only=true),,false
bow,1,bw_m0_steady_eye,0,0,1,,P,Steady Eye,+1.5 % damage beyond 25 m.,,,,steady_eye,false
```

## Qué dicen las pruebas

- `test_progression_data` (6 pruebas), `test_tree_efficacy` (3: cada árbol dentro de su presupuesto, la misma cifra en cada ejecución, una build por encima del presupuesto detectada) y `test_balance_export` (5: un fichero por cada clase de dato, una fila por recurso y por nodo, las celdas son los valores del `.tres`, un texto con coma o comillas sobrevive al viaje de ida y vuelta, la misma salida en cada ejecución).
- `test_attribute_rules`, `test_talent_server` y `test_progress_service` para los umbrales; `test_net_client`, `test_net_loopback` y `test_net_processes` para el SPAWN tardío.
- La suite está en 3622 pruebas en 271 ficheros.

## Qué falta todavía

- PRG-31 medirá el óptimo con un veterano que bloquea, esquiva y para, y reescalará los totales de atributo en las zonas normalizadas.
- La herramienta de exportación dice qué clases no exporta: las reglas de combate, las bandas de armas y las plantillas de equipo.
