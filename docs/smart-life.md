# Smart Life

Dock controla las luces, los aires, el timbre y demás aparatos que tengas en la app **Smart Life**, desde casa o con datos móviles. No hace falta tener nada encendido en casa: Dock habla con la nube de Tuya, la empresa que hay detrás de Smart Life.

| Casa | Luz | Aire |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/home-dark.webp"><img src="capturas/home-light.webp" width="230" alt="Aparatos de Smart Life en Dock"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.light-dark.webp"><img src="capturas/detail.light-light.webp" width="230" alt="Ficha de una luz con brillo y color"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.airConditioner-dark.webp"><img src="capturas/detail.airConditioner-light.webp" width="230" alt="Ficha de un aire con temperatura y modo"></picture> |

## Conseguir la clave

Dock entra en tu cuenta con una **clave personal de Tuya**. Es gratuita y basta con una.

1. En el ordenador, abre [tuya.ai/developer](https://tuya.ai/developer) y pulsa **Get API Key**.
2. Inicia sesión escaneando el código QR con la app de Smart Life. El escáner está en el **+** de su pantalla principal o arriba a la derecha en **Yo**.
3. Copia la clave, que empieza por `sk-`, y pásala al iPhone.

Trátala como una contraseña: con ella se pueden manejar tus aparatos. No la publiques ni la mandes a nadie.

## Conectar

| Antes | Después |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/first-run-settings-dark.webp"><img src="capturas/first-run-settings-light.webp" width="230" alt="Campo para pegar la clave"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/settings-dark.webp"><img src="capturas/settings-light.webp" width="230" alt="Smart Life conectada, con sus opciones"></picture> |

En Dock, abre **Ajustes → Smart Life**, pega la clave y pulsa **Conectar**. Tus aparatos aparecen en **Library → Casa**.

| Botón | Para qué |
| --- | --- |
| Probar conexión | Comprueba que la clave sigue funcionando |
| Sincronizar dispositivos | Trae los aparatos que hayas añadido en Smart Life, o los que hayas eliminado de Dock |
| Copiar diagnóstico | Copia qué aparatos hay, qué admiten y cómo están, sin tu clave ni los identificadores de tu cuenta. Sirve para revisar uno que no salga bien |
| Desconectar | Borra de Dock la clave y los aparatos. En Smart Life no cambia nada |

La clave se guarda en el llavero del iPhone y [se conserva al actualizar](instalacion.md#actualizar). Si Tuya deja de aceptarla, Dock avisa en **Casa**. Entra en **Ajustes → Smart Life**, pulsa **Probar conexión** y saldrá el campo para pegar otra. Los aparatos se quedan como estaban.

## Qué puedes hacer

| Aparato | En la tarjeta | En la ficha |
| --- | --- | --- |
| Luces | `Encendida` o `Apagada` | Interruptor, brillo y ocho colores |
| Aires | `22 °C · Frío` o `Apagado` | Interruptor, temperatura y modo |
| Timbre | `Online` u `Offline` | Estado y última vez que se vio conectado |
| Otros | `Encendido`, `Apagado`, `Online` u `Offline` | Estado y, si lo tiene, su interruptor |

Los controles dependen de lo que admita cada aparato: una luz blanca no enseña colores, y un aire solo ofrece sus modos.

Dock decide qué es cada uno por la categoría que le da Tuya. Si se equivoca, cámbialo en **Editar → Qué es**. Ahí también puedes ponerle otro nombre, que solo cambia en Dock.

## Si un aparato pierde la conexión

| En la biblioteca | En su ficha |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/home-dark.webp"><img src="capturas/home-light.webp" width="230" alt="El timbre sale con el punto en rojo"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.doorbell-dark.webp"><img src="capturas/detail.doorbell-light.webp" width="230" alt="La ficha dice cuándo se vio conectado por última vez"></picture> |

Su punto se pone **rojo** y la tarjeta dice `Offline`. Comprueba que tiene corriente y que le llega el wifi. Una bombilla también sale así si la apagas con el interruptor de la pared.

Si el punto está rojo pero la tarjeta no dice `Offline`, puede ser que el iPhone no tenga internet o que el aparato avise de una avería. La ficha dice cuál de las dos cosas es.

Dock no manda una notificación, porque con la app cerrada podría tardar horas. Para eso, activa en la app de Smart Life la opción de avisar sin conexión (*Offline Notification*), en los ajustes de cada aparato que la tenga.

## Límites

- Lo que haces con el mando o desde otra app no se ve al instante. Dock lo lee al abrirse, al abrir la ficha, al deslizar hacia abajo y unos segundos después de cada orden.
- Tuya no dice cuándo ha sonado el timbre ni su última actividad.
- La API de Tuya para usuarios está en fase de prueba y limita cuántas consultas se pueden hacer. Si te pasas, Dock te pide esperar un poco.
- El firmware nuevo de un aparato se instala desde Smart Life. Dock solo dice que lo hay.
