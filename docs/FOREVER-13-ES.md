# Prueba de Offhand Beta 51 (forever-13 a forever-18)

Queremos saber si el aviso de tiempo de ejecución depende de cómo se abren
las bolsas de Blizzard. Usa la misma versión, la misma acción y la misma
página de la barra en ambas pruebas. Si usas otro addon de bolsas, dinos
cuál y si también ocurre con las de Blizzard. No hace falta cambiar de perfil.

Cierra el mapa y la ventana del personaje. Si sueles abrir Opciones o el
menú del juego antes del aviso, repite esos pasos en las dos pruebas y
cuéntanos si las bolsas se cerraron o volvieron a abrirse.

Inicia cada captura fuera de combate justo antes de repetir el problema.
Termina a los dos minutos o al registrar 24 líneas.
Guarda el resultado antes de usar `/reload`.

## 1. Apertura automática

1. Deja abiertas las bolsas de Blizzard en la pantalla secundaria y escribe
   `/reload`. Espera a que Offhand las abra. Si no se abren solas, indícalo
   y pasa a la segunda prueba.
2. Escribe `/offhand diag dungeon restored` y repite la acción habitual.
3. Fuera de combate, escribe `/offhand diag dungeon` y guarda el resultado.

## 2. Apertura manual

1. Cierra todas las bolsas, escribe `/reload` y comprueba que siguen
   cerradas. Abre las mismas bolsas con tu tecla habitual.
2. Escribe `/offhand diag dungeon manual` y repite la misma acción.
3. Fuera de combate, escribe `/offhand diag dungeon` y guarda el resultado.
   Indica si aparece `Manual trial includes` o si `req` es mayor que cero.

## Qué necesitamos

Indica la versión exacta de Offhand y la compilación de WoW.
Envíanos los dos resultados completos, aunque no haya avisos. Si los hay,
incluye el primer aviso con la pila de llamadas de cada prueba y las líneas
`Warnings by timestamp` y `First warning` si aparecen. Indica si estabas
en combate y qué había en el botón 12 de la barra activa (habilidad,
objeto o macro). Oculta los datos personales del chat. Deja desactivado
`taintLog`.
