---
slug: 2026-12-20-mastery-loadout-passives
date: 2026-12-20
tags: progression, combat, client, platform
cover: assets/blog/2026-12-20_maestria.webp
cover_alt_en: The character window open in the Vado Gris, with a mastery bar under each weapon
cover_alt_es: La ventana de personaje abierta en el Vado Gris, con una barra de maestría bajo cada arma
title_en: Weapon mastery, picked abilities, passives and the first talent tree
title_es: Maestría de armas, habilidades elegidas, pasivos y el primer árbol de talentos
summary_en: The progression block of the first vertical slice arrives in four pieces: mastery per weapon family, three picked abilities per weapon, a closed set of 42 passives on the server and the sword-and-shield talent tree as data.
summary_es: El bloque de progresión de la primera entrega vertical llega en cuatro piezas: maestría por familia de armas, tres habilidades elegidas por arma, un conjunto cerrado de 42 pasivos en el servidor y el árbol de talentos de espada y escudo como datos.
---

::en

## What changed

**Weapon mastery (PRG-18, protocol 10).** Every weapon family has its own mastery, from level 0 to 20 (21,110 XP in total). It only grows from credit events, kills and war merits, never from hitting, and the XP is split by contribution between the two weapons you carry. Each mastery level is worth one talent point, so a weapon has 20 points to spend. The curve and the XP sources come from CSV tables, the record keeps `masteries` (`character_masteries`, migration 0013) and the character window shows one bar per equipped weapon.

![The character window with the mastery of the sword and shield at 40 of the 250 XP of its first level, after two Hollows](assets/blog/2026-12-20_maestria_ventana.webp)

**Picked abilities (CMB-45, protocol 11).** A weapon will have five active abilities and you carry three, chosen out of combat. The framework is in: `CombatState` v6 and LOADOUT v2, `SET_ABILITIES`, the `loadouts` of the record (`character_loadouts`, migration 0014) and a row per weapon in the character window. The fourth and fifth abilities and their variants come with the talent trees.

![The character window with the three abilities of each weapon's bar and the buttons that rotate it](assets/blog/2026-12-20_habilidades_ventana.webp)

![The action bar with the abilities in the order that was picked](assets/blog/2026-12-20_barra.webp)

**Passives (CMB-55).** A closed set of 42 passives lives in `data/progression/passives`, with their caps validated, and `PassiveSystem` applies them on the server: every condition, every event, each one with its internal cooldown, hooked into the combat director, the statuses and the downed system. The thresholds of the attributes and the nodes of the trees are written on top of it.

**Talent tree of the sword and shield (PRG-19, data).** 30 nodes, the gates of the rows, one capstone reachable with 20 points, two branch abilities (Challenge and Rending Thrust) and two catalog variants. Each tree is limited to 8 % of efficacy, so that the power normalization of the war zones still closes. The server messages, the platform tables and the window itself come next, then the bow's tree.

## What the tests say

- The network test of the loadout finishes with 0 unexplained corrections; the server refuses a request in the middle of an action.
- A gray enemy gives no mastery; healing counts; the 70/30 split between the two weapons and the mastery coming back after reconnecting are covered.
- The passives are checked in real hits, statistic by statistic, and every condition and event has its own test.
- The tree's rules (rows, gates, capstone, what each set of nodes gives) are in `test_talent_rules`.
- The Godot suite has more than 3,500 test methods, and the platform about 300 Go tests.

## What is still missing

- The passives have no capture: they are server-side and nothing gives them to a character yet. They will be seen with the trees and the abilities window (UI-30).
- The talent window (key K), `SET_TALENTS` and `RESET_TALENTS` on the server and the platform tables of the trees.
- The bow's tree and the rest of the weapons.

The same day the repository moved to the [eldmark-game](https://github.com/eldmark-game) organization. The order of the work and the state of every item are in [docs/roadmap.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/roadmap.md).

::es

## Qué ha cambiado

**Maestría de armas (PRG-18, protocolo 10).** Cada familia de armas tiene su propia maestría, del nivel 0 al 20 (21 110 XP en total). Solo crece con eventos de crédito, bajas y méritos de guerra, nunca por golpear, y la XP se reparte por contribución entre las dos armas que llevas. Cada nivel de maestría da un punto de talento, así que un arma tiene 20 puntos que gastar. La curva y las fuentes de XP salen de tablas CSV, el registro guarda `masteries` (`character_masteries`, migración 0013) y la ventana de personaje enseña una barra por arma equipada.

![La ventana de personaje con la maestría de espada y escudo en 40 de los 250 XP de su primer nivel, después de dos Huecos](assets/blog/2026-12-20_maestria_ventana.webp)

**Habilidades elegidas (CMB-45, protocolo 11).** Un arma tendrá cinco habilidades activas y llevas tres, elegidas fuera de combate. El marco ya está: `CombatState` v6 y LOADOUT v2, `SET_ABILITIES`, los `loadouts` del registro (`character_loadouts`, migración 0014) y una fila por arma en la ventana de personaje. La cuarta y la quinta habilidad y sus variantes llegan con los árboles de talentos.

![La ventana de personaje con las tres habilidades de la barra de cada arma y los botones que la rotan](assets/blog/2026-12-20_habilidades_ventana.webp)

![La barra de habilidades con las habilidades en el orden elegido](assets/blog/2026-12-20_barra.webp)

**Pasivos (CMB-55).** Un conjunto cerrado de 42 pasivos vive en `data/progression/passives`, con sus topes validados, y `PassiveSystem` los aplica en el servidor: cada condición, cada evento, cada uno con su enfriamiento interno, enganchado al director de combate, a los estados y al sistema de derribado. Los umbrales de los atributos y los nodos de los árboles se escriben encima.

**Árbol de talentos de espada y escudo (PRG-19, datos).** 30 nodos, las puertas de las filas, un remate alcanzable con 20 puntos, dos habilidades de rama (Challenge y Rending Thrust) y dos variantes de catálogo. Cada árbol está limitado al 8 % de eficacia, para que la normalización de poder de las zonas de guerra siga cerrando. Los mensajes del servidor, las tablas de la plataforma y la ventana vienen después, y luego el árbol del arco.

## Qué dicen las pruebas

- La prueba de red del loadout termina con 0 correcciones sin explicar; el servidor rechaza una petición en mitad de una acción.
- Un enemigo gris no da maestría; la curación cuenta; el reparto 70/30 entre las dos armas y la maestría que vuelve tras reconectar están cubiertos.
- Los pasivos se comprueban en golpes reales, estadística por estadística, y cada condición y evento tiene su prueba.
- Las reglas del árbol (filas, puertas, remate, qué da cada conjunto de nodos) están en `test_talent_rules`.
- La suite de Godot tiene más de 3500 métodos de prueba, y la plataforma unos 300 tests de Go.

## Qué falta todavía

- Los pasivos no tienen captura: están en el servidor y todavía nada se los da a un personaje. Se verán con los árboles y la ventana de habilidades (UI-30).
- La ventana de talentos (tecla K), `SET_TALENTS` y `RESET_TALENTS` en el servidor y las tablas de los árboles en la plataforma.
- El árbol del arco y el resto de armas.

El mismo día el repositorio se mudó a la organización [eldmark-game](https://github.com/eldmark-game). El orden del trabajo y el estado de cada punto están en [docs/roadmap.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/roadmap.md).
