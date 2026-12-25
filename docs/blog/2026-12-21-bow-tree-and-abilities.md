---
slug: 2026-12-21-bow-tree-and-abilities
date: 2026-12-21
tags: progression, combat, client
cover: assets/blog/2026-12-21_arco_inicial_en.webp
cover_alt_en: The talent window with the bow's tree, its bar and its pool of abilities
cover_alt_es: La ventana de talentos con el árbol del arco, su barra y su reserva de habilidades
cover_hide: true
title_en: The bow's talent tree and the abilities inside the talent window
title_es: El árbol de talentos del arco y las habilidades dentro de la ventana de talentos
summary_en: The window K now shows each weapon's bar and pool of abilities under its tree, and the bow has its own tree of 30 nodes with Piercing Arrow and Poison Arrow. With two trees, the window has a tab per weapon.
summary_es: La ventana K enseña ahora la barra y la reserva de habilidades de cada arma bajo su árbol, y el arco tiene el suyo, de 30 nodos, con Flecha perforante y Flecha envenenada. Con dos árboles, la ventana tiene una pestaña por arma.
---

::en

## What changed

**The bar and the pool of abilities (UI-30, CMB-45).** Under the header of each tree, the window K now shows the weapon's bar (the three abilities it carries, from the picks of the server's `BUILD_STATE`, or the weapon's default bar until they arrive) and its pool (the seven abilities of the sword and shield). The pool shows what the talents do with each ability as the server applies it: the one a node opens is open, a node's variant takes the place of its base, and the rest stay locked with the talent that opens them in the tooltip. A click on an open ability puts it in the selected slot with `SET_ABILITIES` (if it was in another slot, the two swap); in combat or in the middle of an action nothing is enabled. Each tooltip says the description, the cooldown and why an ability is not available.

![The sword and shield's bar with Challenge, opened by its talent, in the third slot](assets/blog/2026-12-21_habilidades_en.webp){wide}

**The bow's tree (PRG-19, CMB-52).** The bow now has its own tree, 30 nodes in two branches, Marksman (precision and distance) and Tracker (mobility and poison), and its two branch abilities: Piercing Arrow (16 s, 70 m/s, 140 piercing damage) and Poison Arrow (16 s, 55 m/s, 50 piercing damage and `poisoned`, 20 per second for 5 s, up to 2 stacks), in a pool of five. The bow has no catalog variants: its upgrades are server-side nodes, and one of them makes the poison of Poison Arrow deal 25 % more per pulse. The closed set of passives grows with five (Flanking, Tainted Tip, Venom Rush, Harrying and Plague). With two trees the window shows one at a time, with a tab per weapon, and opens on the weapon in hand.

![The bow's tree with its points, its bar, its pool of five and a tab per weapon](assets/blog/2026-12-21_arco_inicial_en.webp){wide}

![Six nodes spent and Piercing Arrow, opened by its talent, in the third slot of the bar](assets/blog/2026-12-21_arco_habilidades_en.webp){wide}

**Three nodes differ from the design**, because the closed set cannot express them: Flanking is +12 % from behind, Tainted Tip poisons once per target every 6 s and Harrying counts the stacks of `poisoned`. Piercing Arrow does not pass through enemies yet (CMB-50), and Poison Arrow has a 16 s cooldown (with 14 s the bow's strongest triple was over the 25 % of the weapon validator).

**`mastery_set` (PRG-18).** The console command `mastery_set <player> <weapon> <level> <reason…>` sets the mastery level of a weapon family in a GM operation. The owner gets its `MASTERY_UPDATE` at once and, when the level goes down, the talents it no longer allows are dropped from the record, so that the platform does not refuse the save. The capture bench uses it to show the window with points to spend.

## What the tests say

- `test_talent_window`: the default bar, the open and locked abilities of the pool, the swap of two slots with `SET_ABILITIES`, the variant in place of its base, nothing in combat or without a sender, the second weapon slot, the tooltips in English and Spanish, and the two trees with their tabs.
- `test_talent_rules`, `test_ability_variants`, `test_modifier_system`, `test_status_effects`, `test_talent_server`, `test_weapon_lint`, `test_combat_balance` and `test_passive_system` (47 passives); in Go, the rules of the pool and of the trees.
- `test_gm_progress` for `mastery_set`: the console with its trail, the same level refused, the talents dropped when the mastery goes down.
- The suite was at 3,603 tests in 268 files that day.

## What is still missing

- The ultimate (F) is a line of text until the specialization exists, and there is no drag to the action bar.
- Piercing Arrow does not pass through enemies yet (CMB-50).
- The figures of these two trees were over their 8 % budget; the measure and the rebalance came two days later.

::es

## Qué ha cambiado

**La barra y la reserva de habilidades (UI-30, CMB-45).** Bajo la cabecera de cada árbol, la ventana K enseña ahora la barra del arma (las tres habilidades que lleva, según las elegidas del `BUILD_STATE` del servidor, o la barra por defecto del arma hasta que llegan) y su reserva (las siete habilidades de espada y escudo). La reserva enseña lo que los talentos hacen con cada habilidad tal como lo aplica el servidor: la que abre un nodo está abierta, la variante de un nodo ocupa el lugar de su base, y el resto sigue cerrada con el talento que la abre en el tooltip. Un clic en una habilidad abierta la pone en la ranura seleccionada con `SET_ABILITIES` (si estaba en otra, las dos se intercambian); en combate o en plena acción no hay nada habilitado. Cada tooltip dice la descripción, el enfriamiento y por qué una habilidad no está disponible.

![La barra de espada y escudo con Challenge, abierta por su talento, en la tercera ranura](assets/blog/2026-12-21_habilidades_es.webp){wide}

**El árbol del arco (PRG-19, CMB-52).** El arco ya tiene su árbol, de 30 nodos en dos ramas, Tirador (precisión y distancia) y Rastreador (movilidad y veneno), y sus dos habilidades de rama: Flecha perforante (16 s, 70 m/s, 140 de daño perforante) y Flecha envenenada (16 s, 55 m/s, 50 de daño perforante y «envenenado», 20 por segundo durante 5 s, hasta 2 acumulaciones), en una reserva de cinco. El arco no tiene variantes de catálogo: sus mejoras son nodos de servidor, y uno de ellos hace que el veneno de la Flecha envenenada haga un 25 % más por pulso. El conjunto cerrado de pasivas crece con cinco (Flanqueo, Punta contaminada, Furia del veneno, Persecución y Peste). Con dos árboles, la ventana enseña uno a la vez, con una pestaña por arma, y abre en el arma que llevas en mano.

![El árbol del arco con sus puntos, su barra, su reserva de cinco y una pestaña por arma](assets/blog/2026-12-21_arco_inicial_es.webp){wide}

![Seis nodos gastados y Flecha perforante, abierta por su talento, en la tercera ranura de la barra](assets/blog/2026-12-21_arco_habilidades_es.webp){wide}

**Tres nodos difieren del diseño**, porque el conjunto cerrado no puede expresarlos: Flanqueo es +12 % por la espalda, Punta contaminada envenena una vez por objetivo cada 6 s y Persecución cuenta las acumulaciones de «envenenado». La Flecha perforante todavía no atraviesa enemigos (CMB-50), y la Flecha envenenada tiene 16 s de enfriamiento (con 14 s la terna más fuerte del arco se pasaba del 25 % del validador de armas).

**`mastery_set` (PRG-18).** La orden de consola `mastery_set <jugador> <arma> <nivel> <motivo…>` fija el nivel de maestría de una familia de armas en una operación de GM. El dueño recibe su `MASTERY_UPDATE` al instante y, cuando el nivel baja, los talentos que ya no permite se descartan del registro, para que la plataforma no rechace el guardado. El banco de capturas lo usa para enseñar la ventana con puntos que gastar.

## Qué dicen las pruebas

- `test_talent_window`: la barra por defecto, las habilidades abiertas y cerradas de la reserva, el intercambio de dos ranuras con `SET_ABILITIES`, la variante en lugar de su base, nada en combate o sin emisor, la segunda ranura de arma, los tooltips en inglés y español, y los dos árboles con sus pestañas.
- `test_talent_rules`, `test_ability_variants`, `test_modifier_system`, `test_status_effects`, `test_talent_server`, `test_weapon_lint`, `test_combat_balance` y `test_passive_system` (47 pasivas); en Go, las reglas de la reserva y de los árboles.
- `test_gm_progress` para `mastery_set`: la consola con su rastro, el mismo nivel rechazado, los talentos descartados cuando baja la maestría.
- La suite estaba ese día en 3603 pruebas en 268 ficheros.

## Qué falta todavía

- La definitiva (F) es una línea de texto hasta que exista la especialización, y no hay arrastre a la barra de acción.
- La Flecha perforante todavía no atraviesa enemigos (CMB-50).
- Las cifras de estos dos árboles se pasaban de su presupuesto del 8 %; la medida y el rebalanceo llegaron dos días después.
