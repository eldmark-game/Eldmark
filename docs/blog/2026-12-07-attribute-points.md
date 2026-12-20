---
slug: 2026-12-07-attribute-points
date: 2026-12-07
tags: progression, client, platform
cover: assets/blog/2026-12-07_atributos.webp
cover_alt_en: The character window at level 25 with 48 attribute points to spend
cover_alt_es: La ventana de personaje en nivel 25 con 48 puntos de atributo para repartir
title_en: Attribute points you can finally spend
title_es: Puntos de atributo que por fin se pueden gastar
summary_en: The character window now spends and resets the attribute points through the server, with the rules that decide what each point is worth and a test that sweeps every possible split at level 60.
summary_es: La ventana de personaje ya gasta y reinicia los puntos de atributo a través del servidor, con las reglas que deciden cuánto vale cada punto y una prueba que recorre todos los repartos posibles a nivel 60.
---

::en

## What changed

A character has five attributes: Strength, Dexterity, Intelligence, Focus and Constitution. They start at 5 and every level gives two points, 118 in total at level 60. Constitution adds 3 health per point and is never the attribute of a weapon. The damage factor of a build is `(1 + 0.004·P + 0.002·S) / 1.35`, where P is the main attribute of the weapon and S the secondary one, and the thresholds at 25, 50, 75 and 100 will unlock passives.

The window (UI-74, protocol 9) sends the split in `BUILD_REQUEST` and the server answers with `BUILD_STATE`, the build as it is after the request. Spending and resetting happen out of combat and share the rate limit of the inventory. An invalid split, a request in combat, taking points back from level 20 or too many requests are refused with the reason, and the window shows that answer.

![The character window with the five attributes, the free points, the − and + buttons and the server's answer](assets/blog/2026-12-07_atributos_ventana.webp)

Reassigning is free until level 19 and costs `5·L` gold from level 20 on. The record keeps the split (`progress_format` 2, migration 0012), and the health bar follows the sheet's maximum health outside the normalized zones.

![The level 10 notice with what the level unlocks](assets/blog/2026-12-07_desbloqueo_nivel_10.webp)

## What the tests say

The reference character is today's numbers: level 60, 143 points, 1,000 health and a damage factor of 1.0. A linear factor cannot keep every complete split within 6 % of the best one, so the bound is on the product: no split's damage × health may be more than 6 % above the reference build's. `test_stat_block` sweeps every complete split at level 60, with sword and shield and with the bow.

![The bestiary gallery: the four families of the first slice with their ranks](assets/blog/2026-12-07_bestiario.webp)

## What is still missing

- The RESPEC entry that reassigns from level 20, and the localization of the window.
- Giving the threshold passives to the character from its attributes, and the combat wiring (CMB-31).
- The stat sheet with the shared formulas (PRG-01), which needs the rest of the progression block.

The design, with every decision and its reason, is in [docs/advancement.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/advancement.md).

::es

## Qué ha cambiado

Un personaje tiene cinco atributos: Fuerza, Destreza, Inteligencia, Enfoque y Constitución. Empiezan en 5 y cada nivel da dos puntos, 118 en total a nivel 60. La Constitución suma 3 de vida por punto y nunca es el atributo de un arma. El factor de daño de una build es `(1 + 0.004·P + 0.002·S) / 1.35`, donde P es el atributo principal del arma y S el secundario, y los umbrales en 25, 50, 75 y 100 desbloquearán pasivos.

La ventana (UI-74, protocolo 9) envía el reparto en `BUILD_REQUEST` y el servidor responde con `BUILD_STATE`, la build tal y como queda tras la petición. Gastar y reiniciar se hace fuera de combate y comparte el límite de peticiones del inventario. Un reparto inválido, una petición en combate, retirar puntos desde nivel 20 o demasiadas peticiones se rechazan con el motivo, y la ventana enseña esa respuesta.

![La ventana de personaje con los cinco atributos, los puntos libres, los botones − y + y la respuesta del servidor](assets/blog/2026-12-07_atributos_ventana.webp)

Reasignar es gratis hasta el nivel 19 y cuesta `5·L` de oro desde el 20. El registro guarda el reparto (`progress_format` 2, migración 0012), y la barra de vida sigue la vida máxima de la hoja fuera de las zonas normalizadas.

![El aviso de nivel 10 con lo que desbloquea el nivel](assets/blog/2026-12-07_desbloqueo_nivel_10.webp)

## Qué dicen las pruebas

El personaje de referencia son los números de hoy: nivel 60, 143 puntos, 1000 de vida y factor de daño 1.0. Un factor lineal no puede mantener cada reparto completo dentro del 6 % del mejor, así que el límite va al producto: el daño × vida de ningún reparto puede superar en más de un 6 % el de la build de referencia. `test_stat_block` recorre todos los repartos completos a nivel 60, con espada y escudo y con arco.

![La galería del bestiario: las cuatro familias de la primera entrega con sus rangos](assets/blog/2026-12-07_bestiario.webp)

## Qué falta todavía

- La entrada RESPEC que reasigna desde nivel 20, y la localización de la ventana.
- Darle al personaje los pasivos de los umbrales a partir de sus atributos, y el cableado de combate (CMB-31).
- La hoja de estadísticas con las fórmulas compartidas (PRG-01), que necesita el resto del bloque de progresión.

El diseño, con cada decisión y su motivo, está en [docs/advancement.md](https://github.com/eldmark-game/Eldmark/blob/main/docs/advancement.md).
