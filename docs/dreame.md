# Robot aspirador Dreame

Dock enseña el mapa de tu casa y cómo está tu robot aspirador, y lo manda a limpiar todo o solo unas habitaciones, desde casa o con datos móviles. Usa la misma cuenta que la app **Dreamehome** y no hace falta tener nada encendido en casa.

| Casa | Robot | Ajustes |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/home-dark.webp"><img src="capturas/home-light.webp" width="230" alt="Los aparatos de casa, con el robot aspirador"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.vacuum-dark.webp"><img src="capturas/detail.vacuum-light.webp" width="230" alt="Ficha del robot con su batería, el área limpiada y los controles"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/settings-dark.webp"><img src="capturas/settings-light.webp" width="230" alt="Smart Life y Dreamehome conectadas en Ajustes"></picture> |

- [Antes de empezar](#antes-de-empezar)
- [Conectar](#conectar)
- [Limpiar con el mapa](#limpiar-con-el-mapa)
- [Los demás botones](#los-demás-botones)
- [Qué dice la tarjeta](#qué-dice-la-tarjeta)
- [Si no puedes entrar](#si-no-puedes-entrar)
- [Si algo no cuadra](#si-algo-no-cuadra)
- [Límites](#límites)

## Antes de empezar

**No es un acceso oficial.** Dreame no ofrece ninguno para otras apps. Dock habla con la misma nube que Dreamehome gracias a lo que han averiguado proyectos abiertos como [dreame-vacuum](https://github.com/Tasshack/dreame-vacuum). Eso quiere decir dos cosas:

- Si Dreame cambia su nube, el robot puede dejar de funcionar en Dock hasta que salga una versión nueva. Lo demás seguirá igual.
- Dreame podría no estar de acuerdo con que otra app use tu cuenta. Conectarla es decisión tuya.

**Tu contraseña no se guarda.** Se usa una vez, para entrar. Dreame devuelve una sesión y eso es lo que queda en el llavero del iPhone, así que no hay que volver a entrar cada vez ni al [actualizar Dock](instalacion.md#actualizar).

Vale para los robots que tengas en la app **Dreamehome**. Los Dreame antiguos que van con la app Mi Home de Xiaomi usan otra nube y no funcionan.

## Conectar

| Antes |
| :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/first-run-settings-dark.webp"><img src="capturas/first-run-settings-light.webp" width="230" alt="Formulario para entrar en Dreamehome, debajo del de Smart Life"></picture> |

1. En Dock, abre **Ajustes → Dreamehome**.
2. Escribe el email y la contraseña de tu cuenta de Dreamehome.
3. Deja la región en **Europa**, salvo que crearas la cuenta en otra parte del mundo.
4. Pulsa **Iniciar sesión**. Tus robots aparecen en **Library → Casa** con el nombre que tienen en Dreamehome.

| Botón | Para qué |
| --- | --- |
| Probar conexión | Comprueba que la sesión sigue funcionando |
| Sincronizar robots | Trae los que hayas añadido a tu cuenta, o los que hayas eliminado de Dock |
| Copiar diagnóstico | Copia el modelo del robot y lo que dice de sí mismo, sin tu cuenta ni sus identificadores. Sirve para revisar uno que no salga bien |
| Cerrar sesión | Borra de Dock la sesión y los robots. En Dreamehome no cambia nada |

El nombre se puede cambiar en **Editar**; solo cambia en Dock.

## Limpiar con el mapa

| Elegir | Limpiando |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.vacuum-rooms-dark.webp"><img src="capturas/detail.vacuum-rooms-light.webp" width="230" alt="Mapa de una casa inventada con el baño elegido y el botón para limpiarlo"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.vacuum-dark.webp"><img src="capturas/detail.vacuum-light.webp" width="230" alt="La cocina resaltada en el mapa, con el recorrido del robot"></picture> |

Al abrir la ficha, Dock le pide el mapa al robot. Es el mismo que ves en Dreamehome, girado igual y con tus habitaciones y sus nombres.

- **Habitación:** toca una o varias en el mapa y pulsa **Limpiar**. Cada una se limpia con la potencia, el agua y las pasadas que tenga en Dreamehome. Al terminar, el robot vuelve a la base.
- **Todo:** limpia la casa entera.

Mientras limpia, la habitación que toca resalta sobre las demás y se ve por dónde va, pintado en blanco. Se pone al día cada pocos segundos.

El mapa tiene que estar hecho y dividido en habitaciones en Dreamehome, y allí se cambia. **El plano de tu casa no se guarda** en Dock: se pide cada vez que abres la ficha.

## Los demás botones

| Botón | Qué hace |
| --- | --- |
| Limpiar | Empieza una limpieza completa. En la ficha solo sale si no hay mapa, porque el mapa ya tiene su botón |
| Reanudar | Si está en pausa, sigue por donde iba |
| Pausar | Lo deja quieto donde esté |
| Volver a la base | Deja de limpiar y se va a cargar |
| Localizar | El robot suena, para encontrarlo |

Solo se pueden pulsar los que tienen sentido en cada momento. Limpiar, pausar y volver a la base están también en los tres puntos de la tarjeta.

La ficha enseña la batería, si está cargando, y los metros y el tiempo de la limpieza en marcha o de la última. Mientras la tengas abierta, se actualiza cada 20 segundos.

Para cambiar el mapa, los ajustes de cada habitación o los horarios, pulsa **Abrir Dreamehome**.

## Qué dice la tarjeta

| Estado | Qué está haciendo | Punto |
| --- | --- | :---: |
| `En base` | Cargado, o lavando y secando la mopa | Verde |
| `Cargando` | En la base, cargando | Verde |
| `Limpiando` | Aspirando o fregando | Verde |
| `Volviendo` | De camino a la base | Verde |
| `Pausado` | A media limpieza | Verde |
| `En espera` | Parado fuera de la base | Verde |
| `Error` | No puede seguir: está atascado, con un cepillo enredado… | Rojo |
| `Offline` | Apagado o sin wifi | Rojo |

El dibujo es el de un D9 Max Gen 2 negro, sea cual sea tu modelo. Los botones se iluminan si está conectado.

La ficha explica qué le pasa y qué hacer. Los avisos que no lo paran, como que quede poca agua o que la bolsa esté llena, salen en naranja y no cambian el punto.

## Si no puedes entrar

| Qué pasa | Qué hacer |
| --- | --- |
| «Dreamehome no acepta esos datos» | Comprueba que entras con ellos en la app de Dreamehome. Si te equivocas de región también sale esto, porque cada cuenta existe solo en una |
| Entras en Dreamehome con Apple, Google u otra cuenta | Con esa forma de entrar, la cuenta no tiene contraseña. Prueba a ponerle una con la opción de contraseña olvidada de Dreamehome, usando el mismo email |
| «Dreamehome pide esperar un poco» | Dreame limita los intentos seguidos. Espera unos minutos |
| «La cuenta no tiene ningún robot aspirador» | Has entrado, pero el robot está en otra cuenta o en otra región. Si es de otra persona, pídele que lo comparta contigo desde Dreamehome |
| «La sesión ha caducado» | Vuelve a escribir la contraseña en **Ajustes → Dreamehome**. Los robots se quedan como estaban |

## Si algo no cuadra

- **El robot no hace caso.** A veces Dreame acepta la orden, pero el robot no confirma que le ha llegado. Dock mira si ha cambiado de estado y, si no, te avisa para que lo intentes otra vez.
- **Sale `Offline`, pero está en su base.** Comprueba el wifi y que en Dreamehome también salga conectado.
- **El mapa no sale.** La ficha dice por qué. Si el robot está dormido o sin wifi, Dock enseña el último que dejó en la nube.
- **Solo deja limpiar todo.** El mapa no está dividido en habitaciones. Hazlo en Dreamehome.
- **El estado no es el que toca.** Pulsa **Copiar diagnóstico** en Ajustes: ahí están los números que manda tu modelo.

## Límites

- El mapa no se puede cambiar desde Dock, ni elegir una zona con un recuadro. Para eso está Dreamehome.
- Lo que hagas desde Dreamehome o con los botones del robot se ve al abrir Dock, al abrir la ficha o al deslizar hacia abajo.
- No llega ninguna notificación cuando termina o se atasca. Puedes activarlas en Dreamehome.
- No están las cuentas de China, que piden más datos para entrar, ni otras marcas del grupo, como MOVA o Trouver.
