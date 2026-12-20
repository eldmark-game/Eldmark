---
slug: 2026-12-06-seven-lanes
date: 2026-12-06
tags: npcs, interaction, client, art, release
cover: assets/blog/2026-12-06_dialogo.webp
cover_alt_en: A dialogue with a camp quartermaster in the Vado Gris, with nameplates over the NPCs
cover_alt_es: Un diálogo con un Intendente de campamento en el Vado Gris, con placas de nombre sobre los PNJ
title_en: Seven lanes, one merge
title_es: Siete carriles, una fusión
summary_en: The seven parallel lanes of the first vertical slice (combat, interaction, wolf v2, maintenance, NPCs, progression and zones) are merged: 93 commits and 652 files, with nameplates, dialogue, a level-up notice and wolves that are no longer a box.
summary_es: Los siete carriles en paralelo de la primera entrega vertical (combate, interacción, lobo v2, mantenimiento, PNJ, progresión y zonas) están fusionados: 93 commits y 652 ficheros, con placas de nombre, diálogo, aviso de subida de nivel y lobos que ya no son una caja.
---

::en

## What changed

Seven lanes of work ran in parallel on 6 and 7 November and were merged into `main` on 7 December, with the fixes of their review: 93 commits and 652 files. This is what can be shown of them.

**NPCs.** Nameplates carry the level and the rank of the enemy, and the bestiary gallery has one sheet per family. The wolves are drawn by their model, with nine clips and three furs, instead of the provisional box marker; the gait follows the speed of the body and the death clip plays. The boar and the deer keep the marker until they have a model.

![Nameplates with level and rank over the NPCs of the Solmarch camp](assets/blog/2026-12-06_placas.webp)

![The wolf before and after: the box marker and the model, with its clips](assets/blog/2026-12-06_lobo.webp)

**Interaction.** Prompts on NPCs, chests and notice boards, and a dialogue with choices and its consequences. The server messages got their wire format (L4a, protocol 8); translating them comes with L4b to L4d.

![A first encounter: the dialogue box with its choices](assets/blog/2026-12-06_dialogo.webp)

**Progression.** The level-up notice says what the new level unlocks. **Maintenance.** The settings window with its tabs, in both languages.

![The graphics tab of the settings window](assets/blog/2026-12-06_ajustes.webp)

Around the lanes, the same days brought the progress HUD (XP bar, reward feed, battle report, party markers), the capture presentation (gate damage states, capture ring, banners and sound), the split of the zone server into nine subsystems and the release pipeline (export workflows, zone container, deploy with rollback and a soak scenario).

## What the tests say

The capture bench runs a real client against a real dedicated server and writes the indices and the logs of each run next to the images.

## What is still missing

- At the merge, the CV1 slice was at 21 of its 116 items; the open ones by area were world 26, progression 22, art 14, interface 13, combat 12, engine 7 and social 1.
- The wolves do not drive their attack clips yet.
- The title and character creation screens of the bench are captured with fake data, not against the platform.

The full list of batches and what each one shows is in [docs/roadmap.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/roadmap.md).

::es

## Qué ha cambiado

Siete carriles de trabajo corrieron en paralelo el 6 y el 7 de noviembre y se fusionaron en `main` el 7 de diciembre, con los arreglos de su revisión: 93 commits y 652 ficheros. Esto es lo que se puede enseñar de ellos.

**PNJ.** Las placas de nombre llevan el nivel y el rango del enemigo, y la galería del bestiario tiene una hoja por familia. Los lobos se dibujan con su modelo, con nueve clips y tres pelajes, en lugar del marcador provisional en forma de caja; el paso sigue la velocidad del cuerpo y se reproduce el clip de muerte. El jabalí y el ciervo siguen con el marcador hasta que tengan modelo.

![Placas de nombre con nivel y rango sobre los PNJ del campamento de Solmarch](assets/blog/2026-12-06_placas.webp)

![El lobo antes y después: el marcador en caja y el modelo, con sus clips](assets/blog/2026-12-06_lobo.webp)

**Interacción.** Avisos sobre PNJ, cofres y tablones, y un diálogo con opciones y sus consecuencias. Los mensajes del servidor recibieron su formato de cable (L4a, protocolo 8); su traducción llega con L4b a L4d.

![Un primer encuentro: el cuadro de diálogo con sus opciones](assets/blog/2026-12-06_dialogo.webp)

**Progresión.** El aviso de subida de nivel dice qué desbloquea el nivel nuevo. **Mantenimiento.** La ventana de ajustes con sus pestañas, en los dos idiomas.

![La pestaña de gráficos de la ventana de ajustes](assets/blog/2026-12-06_ajustes.webp)

Alrededor de los carriles, los mismos días llegaron el HUD de progreso (barra de XP, cola de recompensas, parte de batalla, marcadores de grupo), la presentación de la captura (estados de daño de la puerta, anillo de captura, estandartes y sonido), la división del servidor de zona en nueve subsistemas y la cadena de publicación (flujos de exportación, contenedor de zona, despliegue con rollback y escenario de soak).

## Qué dicen las pruebas

El banco de capturas maneja un cliente de verdad contra un servidor dedicado de verdad y escribe los índices y los registros de cada ejecución junto a las imágenes.

## Qué falta todavía

- En la fusión, la entrega CV1 estaba en 21 de sus 116 puntos; los abiertos por área eran mundo 26, progresión 22, arte 14, interfaz 13, combate 12, motor 7 y social 1.
- Los lobos todavía no conducen sus clips de ataque.
- Las pantallas de título y creación de personaje del banco se capturan con datos de mentira, no contra la plataforma.

La lista completa de lotes y qué enseña cada uno está en [docs/roadmap.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/roadmap.md).
