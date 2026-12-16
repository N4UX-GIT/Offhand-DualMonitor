# Prueba de Offhand Beta 51 (forever-11 y forever-12)

Usa la misma versión para las dos pruebas. En forever-12, si entras en
combate antes de que se abran las bolsas, Offhand puede aplazar la apertura.
Indícanos si el aviso aparece al entrar en combate, durante el combate o al salir.

Queremos comparar dos formas de abrir las bolsas de Blizzard. Si usas otro
addon de bolsas, indícanos cuál y si también puedes reproducir el aviso
con las bolsas de Blizzard. No hace falta cambiar tu perfil.

Mantén cerrados el mapa y la ventana del personaje. Usa la misma acción en
la misma página de la barra en ambas pruebas. Empieza cada captura fuera
de combate, justo antes de repetir el problema. Dura hasta dos minutos.
Guarda una captura del resultado antes de volver a cargar la interfaz.

## 1. Bolsas restauradas por Offhand

1. Deja abiertas las bolsas de Blizzard en la pantalla secundaria y escribe
   `/reload`. Espera a que Offhand vuelva a abrirlas. Si no se abren solas,
   cuéntanoslo y pasa a la segunda prueba.
2. Escribe `/offhand diag dungeon restored` y repite la acción habitual.
3. Fuera de combate, escribe `/offhand diag dungeon` y guarda el resultado.

## 2. Bolsas abiertas a mano

1. Cierra todas las bolsas y escribe `/reload`. Comprueba que siguen
   cerradas. Abre las mismas bolsas con tu tecla habitual.
2. Escribe `/offhand diag dungeon manual` y repite la misma acción.
3. Fuera de combate, escribe `/offhand diag dungeon` y guarda el resultado.
   Si aparece `Manual trial includes` o `req` es mayor que cero, indícalo.
   Offhand ya había intentado abrir las bolsas en esa sesión.

## Qué necesitamos

Envíanos las dos capturas y el primer aviso completo de cada prueba en la
que haya aparecido. Indica qué había en el botón 12 de la página activa
y si era una habilidad, un objeto o una macro. Oculta cualquier dato
personal del chat. Deja desactivado `taintLog`.
