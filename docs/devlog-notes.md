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
