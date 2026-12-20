---
slug: 2026-11-30-one-month-in
date: 2026-11-30
tags: project, netcode, combat, art
cover: assets/img/vista_desde_puerta_vardheim.webp
cover_alt_en: The Vado Gris seen from the gate of Vardheim
cover_alt_es: El Vado Gris visto desde la puerta de Vardheim
title_en: One month in: from an empty Godot project to a playable war zone
title_es: Un mes después: de un proyecto de Godot vacío a una zona de guerra jugable
summary_en: Eldmark started on 27 October 2026. Four weeks later it has a dedicated server with prediction and lag compensation, action combat, a capturable fort, accounts and saves in a separate Go service, and a public repository.
summary_es: Eldmark empezó el 27 de octubre de 2026. Cuatro semanas después tiene un servidor dedicado con predicción y compensación de retardo, combate de acción, un fuerte capturable, cuentas y partidas guardadas en un servicio aparte en Go, y un repositorio público.
---

::en

## Where this comes from

The first commit, on 27 October 2026, was the structure of an empty Godot project. The first week was the five phases of the vertical slice:

| Phase | What it left |
|---|---|
| 1 | Character, over-the-shoulder action camera, HUD and the first tests |
| 2 | Dedicated server per zone, 60 Hz ticks, binary protocol over ENet, client-side prediction with reconciliation, interpolation and lag compensation (hitbox rewind) |
| 3 | Sword-and-shield and bow combat: combos, charged attacks, block with a parry window, dodge, stamina and knockdown |
| 4 | Abilities, effects, weapons and projectiles as data, and the Vado Gris: a 300 × 300 m frontier with a capturable fort, its garrison, the Hollow and the Ford Captain |
| 5 | Accounts, characters, tickets and saves in a Go platform service on PostgreSQL |

The second week was the look and the voice of the game: animation, the parchment map and minimap, the HUD, hit feedback, the keep, the storm sky and the grass (quality waves 2 to 6), the localization runtime with the first English screens (L1a) and this website. The repository went public with continuous integration on every push.

![The Frost Wall of Vardheim after the quality pass](assets/img/muralla_vardheim.webp)

On 7 November the design of phases 6 to 8 was merged: level cap 60, free weapons with specializations, the weapons catalog, items and economy, NPCs and bestiary, quests, the world for the cap and the first vertical slice (CV1), a new Vardheim character playing Act I in Hondal up to level 10.

![The fort on the hill, with its keep and palisade](assets/img/fuerte_de_cerca.webp)

## What it is, and what it is not

It is a pre-alpha vertical slice: one real zone, real networking, real combat and a real platform service. It is not a finished game. The other two war-zone regions, siege weapons, the capitals, the PvE zones, Askarra's content, guilds and the final art pass are all ahead.

The point of the repository is not the game alone: it is a base another Godot project can keep. The authoritative server, the zone model, the data-driven combat, the progression and persistence layer and the Go platform are the reusable part; the content is what another game would replace. Client, server and shared code never depend on each other, and an architecture test fails the build if they do.

![Four original sword models, one per realm](assets/img/espadas.webp)

## The numbers of the month

- More than 2,800 automated tests when the first devlog video was recorded, on 4 November.
- 60 Hz simulation, 30 Hz snapshots, hitbox rewind of up to 24 ticks (400 ms).
- Five phases in `main`; phases 6 to 8 designed and in progress.

::es

## De dónde viene esto

El primer commit, el 27 de octubre de 2026, fue la estructura de un proyecto de Godot vacío. La primera semana fueron las cinco fases de la entrega vertical:

| Fase | Qué dejó |
|---|---|
| 1 | Personaje, cámara de acción por encima del hombro, HUD y las primeras pruebas |
| 2 | Servidor dedicado por zona, 60 ticks por segundo, protocolo binario sobre ENet, predicción en el cliente con reconciliación, interpolación y compensación de retardo (rebobinado de hitboxes) |
| 3 | Combate de espada y escudo y de arco: combos, ataques cargados, bloqueo con ventana de parada, esquiva, aguante y derribo |
| 4 | Habilidades, efectos, armas y proyectiles como datos, y el Vado Gris: una frontera de 300 × 300 m con un fuerte capturable, su guarnición, los Huecos y el Capitán del Vado |
| 5 | Cuentas, personajes, billetes y partidas guardadas en un servicio de plataforma en Go sobre PostgreSQL |

La segunda semana fue el aspecto y la voz del juego: animación, el mapa de pergamino y el minimapa, el HUD, la respuesta al golpe, el torreón, el cielo de tormenta y la hierba (olas de calidad 2 a 6), el motor de localización con las primeras pantallas en inglés (L1a) y esta web. El repositorio se hizo público con integración continua en cada push.

![La Muralla de Escarcha de Vardheim tras la pasada de calidad](assets/img/muralla_vardheim.webp)

El 7 de noviembre se fusionó el diseño de las fases 6 a 8: nivel máximo 60, armas libres con especializaciones, el catálogo de armas, objetos y economía, PNJ y bestiario, misiones, el mundo para el nivel máximo y la primera entrega vertical (CV1), un personaje nuevo de Vardheim que juega el Acto I en Hondal hasta el nivel 10.

![El fuerte de la colina, con su torreón y su empalizada](assets/img/fuerte_de_cerca.webp)

## Qué es, y qué no es

Es una entrega vertical en pre-alfa: una zona real, una red real, un combate real y un servicio de plataforma real. No es un juego terminado. Las otras dos regiones de la zona de guerra, las armas de asedio, las capitales, las zonas PvE, el contenido de Askarra, los clanes y la pasada de arte final están todos por delante.

El sentido del repositorio no es solo el juego: es una base que otro proyecto de Godot puede conservar. El servidor autoritativo, el modelo de zonas, el combate dirigido por datos, la capa de progresión y persistencia y la plataforma en Go son la parte reutilizable; el contenido es lo que otro juego sustituiría. Cliente, servidor y código compartido nunca dependen entre sí, y una prueba de arquitectura hace fallar la compilación si lo hacen.

![Cuatro modelos de espada propios, uno por reino](assets/img/espadas.webp)

## Los números del mes

- Más de 2800 pruebas automáticas cuando se grabó el primer vídeo del devlog, el 4 de noviembre.
- Simulación a 60 Hz, instantáneas a 30 Hz, rebobinado de hitboxes de hasta 24 ticks (400 ms).
- Cinco fases en `main`; las fases 6 a 8 diseñadas y en marcha.
