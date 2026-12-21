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

## 2026-12-20 · PRG-18 · `mastery_set`: the command that sets the mastery of a weapon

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

## 2026-12-21 · UI-30, CMB-45 · the bar and the pool of abilities in the talent window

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

## 2026-12-21 · PRG-19 N7, CMB-52 · the bow's tree with Piercing Arrow and Poison Arrow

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
