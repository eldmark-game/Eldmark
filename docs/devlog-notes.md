# Devlog notes

Running log of what lands in `main`, one entry per increment, kept so that a devlog post
(`docs/blog/<slug>.md`, built by `tools/web/build_blog.py`; see [web/README.md](../web/README.md)) can be
written from it without re-reading the diffs. The posts are the other lane's: this file only keeps the raw
material, newest entry last.

An entry holds what a post needs:

- the date, the item ids and the commits;
- what changed, in one paragraph in English and one in Spanish (the two sections of a post);
- what the tests say, with the figures;
- the captures: the folder in `Eldmark-capturas/` and what each image shows.

When a post is published from an entry, the entry gets its slug in its heading.

## 2026-12-20 · PRG-18 · `mastery_set`: the command that sets the mastery of a weapon — post `2026-12-21-bow-tree-and-abilities`

Commit `a7a76649` (the post of 20 December covers the talent tree, not this).

- **EN.** `mastery_set <player> <weapon> <level> <reason…>` from the console and `DEBUG_COMMAND` 45
  (`u16` family, `u8` level) set the mastery level of a weapon family in a GM operation; it was reserved as
  "not available until phase 6". The owner gets its `MASTERY_UPDATE` at once and, when the level goes down,
  the talents it no longer allows are dropped from the record, so that the platform does not refuse the save.
  The capture bench uses it to show the talent window with points to spend.
- **ES.** `mastery_set <jugador> <arma> <nivel> <motivo…>` por consola y `DEBUG_COMMAND` 45 (`u16` familia,
  `u8` nivel) fijan el nivel de maestría de una familia de armas en una operación de GM; estaba reservado
  como «no disponible hasta la fase 6». El dueño recibe su `MASTERY_UPDATE` al instante y, cuando el nivel
  baja, los talentos que ya no permite se descartan del registro, para que la plataforma no rechace el
  guardado. El banco de capturas lo usa para enseñar la ventana de talentos con puntos que gastar.
- **Tests.** `test_gm_progress` (console with its trail, the same level refused, the talents dropped when the
  mastery goes down, the debug command without a platform), `test_net_messages` and `test_command_registry`
  (the id 45 is fixed).
- **Captures.** None of its own (a server command).

## 2026-12-21 · UI-30, CMB-45 · the bar and the pool of abilities in the talent window — post `2026-12-21-bow-tree-and-abilities`

Commits `eb1aca81`, `14b7c7f8` (golden) and `68e29069` (capture).

- **EN.** Under the header of each tree, the window K now shows the weapon's bar (the three abilities it carries,
  from the picks of the server's BUILD_STATE, or the weapon's default bar until they arrive) and its pool (the seven
  abilities of the sword and shield). The pool shows what the talents do with each ability as the server applies it:
  the one an A node opens is open, a V node's variant takes the place of its base, and the rest stay locked with the
  talent that opens them in the tooltip. A click on an open ability puts it in the selected slot with SET_ABILITIES
  (if it was in another slot, the two swap); in combat or in the middle of an action nothing is enabled. Each
  tooltip says the description, the cooldown and why an ability is not available. The ultimate (F) is a line of text
  until the specialization exists, and dragging to the action bar is not there.
- **ES.** Bajo la cabecera de cada árbol, la ventana K enseña ahora la barra del arma (las tres habilidades que
  lleva, según las elegidas —picks— del BUILD_STATE del servidor, o la barra por defecto del arma hasta que llegan)
  y su reserva (las siete habilidades de espada y escudo). La reserva enseña lo que los talentos hacen con cada
  habilidad tal como lo aplica el servidor: la que abre un nodo A está abierta, la variante de un nodo V ocupa el
  lugar de su base, y el resto sigue cerrada con el talento que la abre en el tooltip. Un clic en una habilidad
  abierta la pone en la ranura seleccionada con SET_ABILITIES (si estaba en otra, las dos se intercambian); en
  combate o en plena acción no hay nada habilitado. Cada tooltip dice la descripción, el enfriamiento y por qué
  una habilidad no está disponible. La definitiva (F) es una línea de texto hasta que exista la especialización, y
  no hay arrastre a la barra de acción.
- **Tests.** `test_talent_window` (6 tests: the default bar, the open and locked abilities of the pool, the swap of
  two slots with SET_ABILITIES, the variant in place of its base, nothing in combat or without a sender, the second
  weapon slot, and the tooltips in English and Spanish). Full suite: 3,599 tests in 268 files, green (1,030 + 929 +
  891 + 749).
- **Captures.** `Eldmark-capturas/2026-12-21_talentos_habilidades/{en,es}/progreso/`:
  `ventana_talentos_inicial.png` (the tree with its points and the abilities block),
  `ventana_talentos_puntos_gastados.png` (six nodes spent), `ventana_talentos_habilidades.png` (Challenge, opened by
  its talent, in the third slot of the bar) and `ventana_talentos_reinicio_bloqueado.png` (the reset refused away
  from the Master of the Orders).

## 2026-12-21 · PRG-19 N7, CMB-52 · the bow's tree with Piercing Arrow and Poison Arrow — post `2026-12-21-bow-tree-and-abilities`

Commits `25127d57` (data, texts, window and rules), `5ed40c11` (the poison's pulses) and `15884b0b` (capture).

- **EN.** The bow now has its own tree, 30 nodes in two branches, Marksman (precision and distance) and Tracker
  (mobility and poison), and its two branch abilities: Piercing Arrow (16 s, 70 m/s, 140 piercing damage) and Poison
  Arrow (16 s, 55 m/s, 50 piercing damage and `poisoned`, 20 per second for 5 s, up to 2 stacks), in a pool of five.
  The bow has no catalog variants: its upgrades are server-side nodes, and one of them makes the poison of Poison
  Arrow deal 25 % more per pulse. The closed set of passives grows with five (Flanking, Tainted Tip, Venom Rush,
  Harrying and Plague). Three nodes differ from the design because the closed set cannot express them (Flanking is
  +12 % from behind, Tainted Tip poisons once per target every 6 s, Harrying counts the stacks of `poisoned`),
  Piercing Arrow does not pass through enemies yet (CMB-50) and Poison Arrow has a 16 s cooldown (with 14 s the
  bow's strongest triple was over the 25 % of the weapon validator). With two trees the window K shows one at a time,
  with a tab per weapon, and opens on the weapon in hand. The exported rules for the platform carry the bow's pool
  and its tree.
- **ES.** El arco ya tiene su árbol, de 30 nodos en dos ramas, Tirador (precisión y distancia) y Rastreador
  (movilidad y veneno), y sus dos habilidades de rama: Flecha perforante (16 s, 70 m/s, 140 de daño perforante) y
  Flecha envenenada (16 s, 55 m/s, 50 de daño perforante y «envenenado», 20 por segundo durante 5 s, hasta 2
  acumulaciones), en una reserva de cinco. El arco no tiene variantes de catálogo: sus mejoras son nodos de servidor,
  y uno de ellos hace que el veneno de la Flecha envenenada haga un 25 % más por pulso. El conjunto cerrado de pasivas
  crece con cinco (Flanqueo, Punta contaminada, Furia del veneno, Persecución y Peste). Tres nodos difieren del diseño
  porque el conjunto cerrado no puede expresarlos (Flanqueo es +12 % por la espalda, Punta contaminada envenena una vez
  por objetivo cada 6 s, Persecución cuenta las acumulaciones de «envenenado»), la Flecha perforante todavía no
  atraviesa enemigos (CMB-50) y la Flecha envenenada tiene 16 s de enfriamiento (con 14 s la terna más fuerte del arco
  se pasaba del 25 % del validador de armas). Con dos árboles, la ventana K enseña uno a la vez, con una pestaña por
  arma, y abre en el arma que llevas en mano. Las reglas exportadas para la plataforma llevan la reserva y el árbol
  del arco.
- **Tests.** `test_talent_rules` (the bow's tree as data and what a branch gives), `test_ability_variants` (the two
  abilities and the `poisoned` status as the design says), `test_modifier_system` (the poison of Poison Arrow lasts 2 s
  longer and deals 25 % more per pulse; the arrows of Volley poison for 2 s), `test_status_effects` (the poison's
  pulses with the fraction an application adds), `test_talent_window` (the two trees, the tabs, the bow's pool),
  `test_talent_server` (the bow with its own tree), `test_weapon_lint` and `test_combat_balance` (the bow passes the
  validator) and `test_passive_system` (47 passives); in Go, the rules of the pool and of the trees. Full suite:
  3,603 tests in 268 files, green (1,032 + 930 + 892 + 749).
- **Captures.** `Eldmark-capturas/2026-12-21_talentos_arco/{en,es}/progreso/`:
  `ventana_talentos_arco_inicial.png` (the bow's tree with its points, its pool of five and the tabs),
  `ventana_talentos_arco_habilidades.png` (six nodes spent and Piercing Arrow, opened by its talent, in the third
  slot of the bar), and the four of the sword and shield as before (`ventana_talentos_inicial.png`,
  `ventana_talentos_puntos_gastados.png`, `ventana_talentos_habilidades.png`,
  `ventana_talentos_reinicio_bloqueado.png`).

## 2026-12-21 · PRG-51 · the progression data validator and the leveling simulator — post `2026-12-25-budget-validator-and-csv`

Commit `2c497b66`.

- **EN.** The progression data now has a validator and a simulator. `tests/test_progression_data.gd` checks the level
  curve (59 increasing values, the 60 rows of its table, 1,327,360 XP to level 60), the XP and the hours of every
  band, the experience sources as fractions of the pace, the mastery curve, the talent trees (shape, requirements in
  the same branch and in a row not later, what each kind of node may do, the caps of the closed set, a capstone within
  20 points) and the unlock table, and it detects a malformed tree and a curve out of margin seeded on purpose.
  `tools/progression/simulate_leveling.gd` walks the curve with the expected mix of each band and reports its hours
  (3.5, 6.5, 10.0, 12.9 and 17.2 h; 50.1 h in total) and what the mix asks for (40 normal NPCs per hour in the first
  band, for instance); with `--check` it fails if a band drifts more than ±10 % from the design.
- **ES.** Los datos de progresión ya tienen validador y simulador. `tests/test_progression_data.gd` comprueba la
  curva de nivel (59 valores crecientes, las 60 filas de su tabla, 1 327 360 XP hasta el nivel 60), el XP y las
  horas de cada banda, las fuentes de experiencia como fracciones del ritmo, la curva de maestría, los árboles de
  talentos (forma, requisitos en la misma rama y en una fila no posterior, lo que puede hacer cada tipo de nodo, los
  topes del conjunto cerrado, un remate alcanzable con 20 puntos) y la tabla de desbloqueos, y detecta un árbol
  malformado y una curva fuera de margen plantados a propósito. `tools/progression/simulate_leveling.gd` recorre la
  curva con la mezcla esperada de cada banda e informa de sus horas (3,5; 6,5; 10,0; 12,9 y 17,2 h; 50,1 h en
  total) y de lo que pide la mezcla (40 PNJ normales por hora en la primera banda, por ejemplo); con `--check` falla
  si una banda se desvía más del ±10 % del diseño.
- **Tests.** `test_progression_data` (6 tests). Full suite: 3,609 tests in 269 files, green (1,029 + 951 + 874 + 755).
- **Captures.** None (a tool and a test).

## 2026-12-24 · PRG-51 · the measure of each tree's 8 % budget with the server — post `2026-12-25-budget-validator-and-csv`

Commit `3010a359`.

- **EN.** The talent trees now have their 8 % budget measured with the server. `TreeEfficacy` measures the efficacy E
  of four canonical builds of 20 points per tree against no talents, as the product of two ratios of the damage of a
  fixed window: offense (a body that plays a fixed rotation with the kit, without randomness, against a rival that
  does not defend and looks at it, with the rival's health held at 100 % and then at 25 %) and defense (the damage
  such a rival takes from an attacker that only attacks). The rotation does not block, dodge or parry, so the nodes
  that ask for it do not count: the figure is a lower bound of the optimum that PRG-31's veteran will measure, and it
  is the same on every run. `tools/combat_balance.gd --trees=all` reports it and `tests/test_tree_efficacy.gd`
  checks the measurement. The finding is that both trees are far above the budget: the bow gives E = 1.32–1.44 and
  the sword and shield E = 1.39–1.67 (the bleed that Final Slash applies alone is +22 % of offense), so that increment's
  test did not assert the limit (the rebalance came right after, in the next entry). The measure also found that the
  poison of Tainted Tip went to the shooter instead of the target: fixed, with a test.
- **ES.** Los árboles de talentos ya tienen medido con el servidor su presupuesto del 8 %. `TreeEfficacy` mide la
  eficacia E de cuatro builds canónicos de 20 puntos por árbol frente a no tener ninguno, como el producto de dos
  razones del daño de una ventana fija: la ofensiva (un cuerpo que juega una rotación fija con el kit, sin azar,
  contra un rival que no se defiende y lo mira, con la vida del rival mantenida al 100 % y luego al 25 %) y la
  defensa (el daño que ese rival recibe de un atacante que solo ataca). La rotación no bloquea, esquiva ni para, así
  que los nodos que lo piden no cuentan: la cifra es una cota inferior del óptimo que medirá el veterano de PRG-31, y
  es la misma en cada ejecución. `tools/combat_balance.gd --trees=all` lo informa y `tests/test_tree_efficacy.gd`
  comprueba la medida. El hallazgo es que los dos árboles están muy por encima del presupuesto: el arco da E = 1,32–1,44
  y el escudo E = 1,39–1,67 (el sangrado que aplica el nodo `ss_s0_final_slash` aporta él solo +22 % de ofensiva), así
  que el test de aquel incremento no afirmó el límite (el rebalanceo llegó justo después, en la entrada siguiente). La
  medida también encontró que el veneno del nodo `bw_t1_tainted_tip` se lo aplicaba el arquero en vez de a su objetivo:
  corregido, con test.
- **Tests.** `test_tree_efficacy` (3 tests: every tree measured with valid builds, the same figure on every run, a
  build over the budget detected) and `test_passive_system` (Tainted Tip poisons the target of a quick shot). Full
  suite: 3,613 tests in 270 files, green (1,034 + 971 + 884 + 724).
- **Captures.** None (a tool, a test and a datum).

## 2026-12-24 · PRG-51 · the rebalance of the two trees to the 8 % budget — post `2026-12-25-budget-validator-and-csv`

Commit `6831b93e`.

- **EN.** The two talent trees are now within their 8 % budget. The measure of the morning found them far above it (the bow
  E = 1.32–1.44, the sword and shield E = 1.39–1.67), and the decision was to rebalance the nodes rather than raise the budget,
  because that 8 % is what closes the normalization of Eldrun (§10.2). With 20 points and 8 %, a node of damage is worth around
  half a point, so the tables of §7.2 changed: Sharp Edge +3 % → +0.5 %, Drawn Shot +10 % → +1.2 %, Killing Shot +18 % → +2.5 %,
  Bastion +6 % → +1.5 %, Unbreakable 25 % for 4 s → 8 % for 3 s, and so on with every node that adds damage or mitigation; the
  ones that only change a utility (blocking cost, control resistance, the wall, taunts) keep their figures. The two abilities the
  trees open were cut too (Rending Thrust 110 → 90 and its `vulnerable` +10 % → +3 %, Piercing Arrow 140 → 110, Poison Arrow
  50 → 35), `bleed` went from 15 to 1 per stack and second (up to 2 stacks) and `poisoned` from 20 to 12 per second. The measure
  itself was sharpened on the way: the rival now always looks at its attacker (so that a blow from behind is not a matter of where
  the two happen to stand), the offense is the time to deal 6,000 damage (a fight of about 45 s, interpolated between two blows,
  instead of a 20 s window whose edge changed the count of shots), and the figure of the bow is its best rotation with the tree
  against its best without it. The result: the bow gives E = 1.05–1.07 and the sword and shield E = 1.01–1.07, and
  `tests/test_tree_efficacy.gd` asserts the limit.
- **ES.** Los dos árboles de talentos ya están dentro de su presupuesto del 8 %. La medida de la mañana los encontró muy por encima
  (el arco E = 1,32–1,44, el escudo E = 1,39–1,67), y la decisión fue rebalancear los nodos en vez de subir el presupuesto, porque
  ese 8 % es lo que cierra la normalización de Eldrun (§10.2). Con 20 puntos y un 8 %, un nodo de daño vale alrededor de medio punto,
  así que las tablas de §7.2 cambiaron: Filo agudo +3 % → +0,5 %, Disparo tensado +10 % → +1,2 %, Disparo letal +18 % → +2,5 %,
  Bastión +6 % → +1,5 %, Irrompible 25 % durante 4 s → 8 % durante 3 s, y así con cada nodo que suma daño o mitigación; los que
  solo cambian una utilidad (coste de bloqueo, resistencia a controles, el muro, las provocaciones) conservan sus cifras. También se
  recortaron las dos habilidades que abren los árboles (Estocada desgarradora 110 → 90 y su «vulnerable» +10 % → +3 %, Flecha
  perforante 140 → 110, Flecha envenenada 50 → 35), el sangrado pasó de 15 a 1 por acumulación y segundo (hasta 2 acumulaciones) y
  el veneno de 20 a 12 por segundo. La medida se afinó por el camino: el rival mira siempre a quien le ataca (para que un golpe por
  la espalda no dependa de dónde están los dos), la ofensiva es el tiempo en infligir 6.000 de daño (una pelea de unos 45 s,
  interpolada entre dos golpes, en vez de una ventana de 20 s cuyo borde cambiaba el número de disparos), y la cifra del arco es su
  mejor rotación con el árbol contra su mejor rotación sin él. El resultado: el arco da E = 1,05–1,07 y el escudo E = 1,01–1,07, y
  `tests/test_tree_efficacy.gd` afirma el límite.
- **Tests.** `test_tree_efficacy` (3 tests: every tree within its budget, the same figure on every run, a build over the budget
  detected) and the figures of the statuses, abilities and modifiers in `test_status_effects`, `test_combat_catalog`,
  `test_ability_variants` and `test_modifier_system`. Full suite: 3,613 tests in 270 files, green
  (1,034 + 971 + 884 + 724).
- **Captures.** None (data, a tool and tests).

## 2026-12-25 · PRG-17 · the passives of the attribute thresholds — post `2026-12-25-budget-validator-and-csv`

Commit `4d0db0b6`.

- **EN.** The thresholds of the attributes (25/50/75/100) now give their passives to the character.
  `AttributeRules.threshold_passive_ids` returns the passives of every threshold each attribute reaches, from the lowest
  up (four of the twenty have no passive in the closed set: STR 50 and 100, INT 50 and CON 50), and the server gives
  them to the body together with the talents' on arrival, when the split changes and when a level change trims it. Every
  zone today is normalized, so the sheet is the reference build and the thresholds are its own (STR 75, DEX 25, CON 33:
  +5 % damage to structures, +4 % damage of heavy attacks, the backstab bonus and +2 % mitigation) until PRG-31 rescales
  the totals to 143 keeping their proportions. The passives are server-side: nothing on the client changes.
- **ES.** Los umbrales de los atributos (25/50/75/100) ya dan sus pasivas al personaje.
  `AttributeRules.threshold_passive_ids` devuelve las pasivas de cada umbral que alcanza cada atributo, del más bajo hacia
  arriba (cuatro de los veinte no tienen pasiva en el conjunto cerrado: STR 50 y 100, INT 50 y CON 50), y el servidor se
  las da al cuerpo junto con las de los talentos al llegar, cuando cambia el reparto y cuando un cambio de nivel lo
  recorta. Hoy todas las zonas están normalizadas, así que la hoja es la del personaje de referencia y los umbrales son
  los suyos (STR 75, DEX 25, CON 33: +5 % de daño a estructuras, +4 % de daño de los golpes pesados, la bonificación por
  la espalda y +2 % de mitigación) hasta que PRG-31 reescale los totales a 143 manteniendo sus proporciones. Las pasivas
  son de servidor: en el cliente no cambia nada.
- **Tests.** `test_attribute_rules` (the thresholds reached, from the lowest up, and the ones without a passive),
  `test_talent_server` (the body carries them with and without talents, and they stay after a reset) and
  `test_progress_service`. Full suite: 3,622 tests in 271 files, green (717 + 1,108 + 870 + 927).
- **Captures.** None (a server-side rule and its tests).

## 2026-12-25 · Net · P0 when the own SPAWN is processed late — post `2026-12-25-budget-validator-and-csv`

Commit `b9f45dec`.

- **EN.** The two multi-process tests of `test_net_processes` (two real bots against a headless server in
  Vado Gris) failed with hard resets right after the spawn whenever the machine was busy with other work.
  The prediction was not at fault: with a long frame when the zone is ready, the SPAWN waits for the
  client's next physics tick and the server is already ahead of `spawn_tick + rtt + 1` when the prediction
  starts, so its first snapshots arrive ahead of it. The client now measures the round trip from
  CLIENT_READY in wall clock and moves P0 forward by the ticks it took beyond the RTT and one of margin
  (12 at most). It also remembers the local ticks that came after a frame of 30 ms or more
  (`long_frame_ticks`, `max_tick_gap_ms`) and those of its corrections (`correction_ticks`): the tests only
  tolerate a hard reset, a resync or a correction that follows one of those stalls (or a SPAWN that took
  longer than the cap), and never one of a client that was ticking on time.
- **ES.** Los dos tests de varios procesos de `test_net_processes` (dos bots reales contra un servidor sin
  ventana en Vado Gris) fallaban con reinicios duros justo después de aparecer cuando la máquina estaba
  ocupada con otro trabajo. La predicción no fallaba: con un frame largo al terminar de cargar la zona, el
  SPAWN espera al siguiente tick de física del cliente y el servidor ya va por delante de
  `spawn_tick + rtt + 1` cuando empieza la predicción, así que sus primeros snapshots llegan por delante.
  El cliente ahora mide el viaje de ida y vuelta desde CLIENT_READY en tiempo real y adelanta P0 los ticks
  que tarda de más sobre el RTT y uno de margen (12 como máximo). Además recuerda los ticks locales que
  vienen después de un frame de 30 ms o más (`long_frame_ticks`, `max_tick_gap_ms`) y los de sus
  correcciones (`correction_ticks`): los tests solo toleran un reinicio duro, una resincronización o una
  corrección que venga después de uno de esos parones (o de un SPAWN que tardó más que el tope), y nunca
  uno de un cliente que iba al día.
- **Tests.** `test_net_client` (two new ones: a SPAWN that takes 8 ticks moves P0 forward, one that takes
  40 stops at the cap), `test_net_loopback` (P0 with the lateness) and `test_net_processes` (the two
  scenarios in Vado Gris, with and without the network simulator). Full suite: 3,622 tests
  in 271 files, green (717 + 1,108 + 870 + 927).
- **Captures.** None (a rule of the client and its tests).

## 2026-12-25 · PRG-52 · the CSV export of the structured data for balancing — post `2026-12-25-budget-validator-and-csv`

Commit `2957873e`.

- **EN.** The structured content (weapons, attacks, abilities, statuses, projectiles, hit shapes, dodges, passives
  and the talent trees) stays typed `.tres`, and now it can also be read in a spreadsheet:
  `tools/progression/export_balance.gd` writes in `build/balance/` one CSV per kind of resource and one with the
  nodes of the trees. A cell is the value of an exported property as the game loads it: enums and flags by name, a
  reference to another resource by its `id`, an embedded one (a status application, a modifier of a node) by what
  differs from its defaults, an array joined with `|`, and a text with commas or quotes quoted. Rows are sorted by
  `id` and the output is the same on every run. The tool also says which classes it does not export (the combat
  rules, the weapon bands, the equipment templates). With the generator of the numeric tables, this closes PRG-52.
- **ES.** El contenido estructurado (armas, golpes, habilidades, estados, proyectiles, formas de golpeo, esquivas,
  pasivas y los árboles de talentos) sigue siendo `.tres` tipado, y ahora también se puede leer en una hoja de
  cálculo: `tools/progression/export_balance.gd` escribe en `build/balance/` un CSV por cada clase de recurso y
  otro con los nodos de los árboles. Una celda es el valor de una propiedad exportada tal como lo carga el juego:
  las enumeraciones y las banderas por su nombre, la referencia a otro recurso por su `id`, uno incrustado (una
  aplicación de estado, un modificador de un nodo) por lo que difiere de sus valores por defecto, un array unido
  con `|` y un texto con comas o comillas entrecomillado. Las filas se ordenan por `id` y la salida es la misma en
  cada ejecución. La herramienta también dice qué clases no exporta (las reglas de combate, las bandas de armas,
  las plantillas de equipo). Con el generador de las tablas numéricas, esto cierra PRG-52.
- **Tests.** `test_balance_export` (5): one file per kind of data, one row per resource and per node, the cells
  are the values of the `.tres`, a text with a comma or a quote survives the round trip, and the same output on
  every run. Full suite: 3,622 tests in 271 files, green (717 + 1,108 + 870 + 927).
- **Captures.** None (a tool and its test).

## 2026-12-27 · TEC-66 · the first Dependabot pull requests and Go 1.26.12 — post `2026-12-27-dependabot-and-go-1-26-12`

Commits `731e0fe2`, `0b112c91`, `c9753780`, `353e9d1f`.

- **EN.** Dependabot opened its first three pull requests (the builder image of the platform, the Go modules of `platform/` and the group of actions) and the three were red on `govulncheck`, not because of them: Go 1.26.11 had been published with three advisories of the standard library that the code reaches from `internal/accounts/pages.go` (GO-2026-7052 and GO-2026-7037 in `net/http`, GO-2026-7039 in `mime/multipart`), fixed in 1.26.12. `platform/go.mod` declares `go 1.26.12` now, the job is green again on `main` and on every pull request, and the three pull requests were merged. The group of actions brought two major versions (`configure-pages` v6, `upload-pages-artifact` v5, which stops uploading dotfiles: `web/` only has `.gdignore` and `.nojekyll`, and a deployment from Actions needs neither), and the deployment of the site from `main` went through. Go 1.27 was tried again with the pinned govulncheck v1.10.0: it does not panic any more, but it cannot load the packages (`generic method requires go1.27 or later`), so the hold stays.
- **ES.** Dependabot abrió sus tres primeros pull requests (la imagen de compilación de la plataforma, los módulos Go de `platform/` y el grupo de acciones) y los tres salían rojos en `govulncheck`, no por ellos: Go 1.26.11 se había publicado con tres avisos de la biblioteca estándar que el código alcanza desde `internal/accounts/pages.go` (GO-2026-7052 y GO-2026-7037 en `net/http`, GO-2026-7039 en `mime/multipart`), corregidos en 1.26.12. `platform/go.mod` declara ahora `go 1.26.12`, el job vuelve a estar verde en `main` y en cada pull request, y los tres pull requests se mergearon. El grupo de acciones trajo dos versiones mayores (`configure-pages` v6, `upload-pages-artifact` v5, que deja de subir ficheros ocultos: en `web/` solo hay `.gdignore` y `.nojekyll`, y un despliegue desde Actions no necesita ninguno), y el despliegue de la web desde `main` salió bien. Go 1.27 se volvió a probar con el govulncheck fijado v1.10.0: ya no entra en pánico, pero no puede cargar los paquetes (`generic method requires go1.27 or later`), así que la retención sigue.
- **Tests.** None (CI and dependencies). The four shards of the suite, the platform jobs, CodeQL and govulncheck were green on the four pull requests.
- **Captures.** None (CI and dependencies).
