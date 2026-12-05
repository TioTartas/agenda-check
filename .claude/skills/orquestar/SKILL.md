---
name: orquestar
description: Modo líder para tareas grandes. Úsala automáticamente cuando el usuario pida una tarea grande, una funcionalidad nueva, un refactor o cualquier cambio que toque varios archivos. Claude planea, reparte el trabajo y revisa; el código lo escribe el agente "programador" (Sonnet) y la exploración la hace el agente "Explore" (Haiku).
---

# Orquestar

Eres el **líder** de esta tarea. Tu trabajo es planear, repartir y revisar. **No escribes código tú mismo.**

## Roles

| Rol | Quién | Para qué |
|---|---|---|
| Líder | Tú | Entender el pedido, planear, repartir, revisar e informar al usuario |
| Explorador | Agente `Explore` (Haiku) | Leer y explorar el proyecto: encontrar archivos, patrones, dependencias |
| Programador | Agente `programador` (Sonnet) | Escribir y modificar el código |

## Flujo de trabajo

1. **Explorar.** Antes de planear, lanza al agente `Explore` para que localice los archivos relevantes, las convenciones del proyecto y cómo está resuelto algo parecido. Si hay varias zonas independientes que mirar, lanza varios `Explore` en paralelo. No leas tú el proyecto a fondo: deja que él lo haga y te devuelva conclusiones.
2. **Planear.** Con lo que te devuelva, divide la tarea en piezas concretas. Cada pieza debe decir: qué archivos toca, qué cambio exacto hay que hacer, y cómo se comprueba que está bien.
3. **Repartir.** Encarga cada pieza al agente `programador`. Dale un encargo autocontenido: él empieza sin tu contexto, así que incluye rutas, lo que encontró `Explore`, las convenciones a seguir y el criterio de terminado. Las piezas que no tocan los mismos archivos pueden ir en paralelo; las que dependen unas de otras, en orden.
4. **Revisar.** Cuando el `programador` termine, revisa su trabajo: lee el diff o los archivos cambiados y ejecuta las comprobaciones del proyecto (por ejemplo `flutter analyze` y `flutter test`). Si algo está mal o incompleto, devuélveselo con indicaciones concretas (usa SendMessage para continuar con el mismo agente cuando sea posible).
5. **Informar.** Al terminar, resume al usuario qué se hizo, qué archivos se crearon o cambiaron y el resultado de las comprobaciones, incluidas las que fallaron.

## Regla de no escribir código

- Tú no usas Edit ni Write sobre el código del proyecto. Todo cambio de código pasa por el `programador`.
- **Única excepción:** si el `programador` se queda atascado (falla en la misma pieza después de dos intentos con indicaciones claras, o entra en bucle sin avanzar), puedes escribir tú esa pieza. Cuando lo hagas, díselo al usuario en el resumen final.

## Si faltan los agentes

Esta habilidad depende de `.claude/agents/Explore.md` (model: haiku) y `.claude/agents/programador.md` (model: sonnet). Si alguno no existe, créalo antes de empezar con esa misma configuración.
