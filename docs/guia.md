# Guía de uso

Todo lo que se ve en Dock, pantalla por pantalla. Las capturas usan los datos de ejemplo del [modo demo](#modo-demo) y siguen el tema claro u oscuro que tengas en GitHub.

- [La biblioteca](#la-biblioteca)
- [Las fichas](#las-fichas): [iPhone](#iphone), [iPad](#ipad), [reloj COROS](#reloj-coros), [ordenadores](#ordenadores), [luces](#luces), [aires](#aires-acondicionados), [timbre y otros](#timbre-y-otros-aparatos), [robot aspirador](#robot-aspirador), [Starlink](#starlink)
- [Nearby](#nearby)
- [Updates y avisos](#updates)
- [Buscar](#buscar)
- [Añadir, editar y eliminar](#añadir-editar-y-eliminar)
- [Ajustes](#ajustes)
- [Cuándo se actualiza cada cosa](#cuándo-se-actualiza-cada-cosa)
- [Letra grande y VoiceOver](#letra-grande-y-voiceover)
- [Lo que Dock no puede hacer](#lo-que-dock-no-puede-hacer)

## La biblioteca

| Todos | Casa | En lista |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/library-dark.webp"><img src="capturas/library-light.webp" width="230" alt="Biblioteca con el iPhone, el iPad, el reloj y un ordenador"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/home-dark.webp"><img src="capturas/home-light.webp" width="230" alt="Aparatos de casa: una luz, un aire, un timbre desconectado y el robot aspirador"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/list-dark.webp"><img src="capturas/list-light.webp" width="230" alt="La biblioteca en forma de lista"></picture> |

**Library** reúne todos tus dispositivos. Con la cápsula de arriba eliges si ver **Todos**, solo los **Personales** (iPhone, iPad, reloj y ordenadores) o los de **Casa** (Smart Life, el robot aspirador y Starlink).

Los botones de la cabecera, de izquierda a derecha: ajustes, comprobar todo, cambiar entre cuadrícula y lista, y añadir un dispositivo. Para comprobar todo también puedes deslizar hacia abajo.

**Para cambiarlos de sitio**, mantén pulsada una tarjeta hasta que se levante y llévala donde la quieras, como los iconos del iPhone. Las demás se van apartando y, si te acercas a un borde, la página corre sola. Vale en cuadrícula, en lista y con cualquier filtro, y el orden se guarda.

### Qué dice cada tarjeta

- **El punto** indica si el dispositivo está conectado. Verde es que sí y rojo, que ha perdido la conexión o que tiene un problema:

  | Dispositivo | Verde | Rojo |
  | --- | --- | --- |
  | iPhone | Siempre: es este | — |
  | Reloj | Conectado por Bluetooth | Fuera de alcance, o con el Bluetooth del iPhone apagado |
  | Ordenador | Responde | No responde |
  | Aparatos de casa | Comunica con el wifi | Sin conexión, o avisa de una avería |
  | Robot aspirador | Comunica con el wifi | Sin conexión, o se ha parado por un error |
  | Starlink | Da internet | No da internet, o Dock no puede preguntarle desde donde estás |

  Sin internet, los aparatos de casa y el robot salen en rojo, porque Dock no puede llegar a ellos. En **gris** está mientras el reloj o un ordenador se conectan por primera vez, unos segundos. No tienen punto el iPad, porque Dock no puede saber si está conectado, ni un reloj sin vincular.

- **La batería**, en el iPhone y en el reloj. Si la lectura tiene más de una hora, al lado pone de cuándo es. Un «≈» quiere decir que iOS solo ha dado la redondeada. La del robot va en la línea de estado.
- **La línea de estado** resume lo importante: «Al día · 27.3.1», «Actualización disponible», «Encendida», «22 °C · Frío», «Limpiando · 84 %», «Conectada · 28 ms», «Online · 14 ms» u «Offline».
- **Los tres puntos** abren las acciones rápidas, sin entrar en la ficha: encender o apagar, las órdenes del robot, **Ya tengo la…**, comprobar ahora, editar, cómo se conecta con Starlink y, en los ordenadores con dos direcciones, cuál se prueba primero.

## Las fichas

Toca una tarjeta para abrir su ficha. El lápiz de arriba a la derecha sirve para editarla o eliminarla.

| iPhone | iPad | Reloj COROS |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.iPhone-dark.webp"><img src="capturas/detail.iPhone-light.webp" width="230" alt="Ficha del iPhone con su batería y su versión de iOS"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.iPad-dark.webp"><img src="capturas/detail.iPad-light.webp" width="230" alt="Ficha del iPad con una actualización disponible"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.corosWatch-dark.webp"><img src="capturas/detail.corosWatch-light.webp" width="230" alt="Ficha de un reloj COROS con su batería y su firmware"></picture> |

### iPhone

Sale solo y no hay que configurar nada: Dock lee el modelo, la batería y la versión de iOS del propio teléfono. Compara esa versión con la última que Apple firma para tu modelo y te enseña su fecha y las notas de cambio.

### iPad

Un iPad no comparte su versión ni su batería con el iPhone, así que la versión se apunta a mano una vez:

1. En la ficha, pulsa **Configurar** y elige tu modelo. La imagen cambia si es un iPad mini.
2. Escribe la versión que tiene. Está en el iPad, en **Ajustes → General → Información**.

Cuando salga una versión nueva y la instales, pulsa **Ya tengo la…**, justo debajo de los números. No tienes que escribir nada.

### Reloj COROS

1. En [**Nearby**](#nearby), pulsa **Buscar relojes** y después **Vincular**.
2. Si Dock no reconoce el modelo, elígelo en la ficha.

La batería llega por Bluetooth y se actualiza en directo mientras el reloj está cerca. Si te alejas, se queda la última lectura con su hora.

El **firmware** se compara con las notas de versión oficiales de COROS. La versión instalada puede llegar de dos maneras:

- Si el reloj la publica por Bluetooth, Dock la lee cada vez que se conecta y se pone al día sola. En la ficha pone «La versión instalada la dice el propio reloj».
- Si no, escríbela una vez en la ficha (en la app de COROS está en Perfil → tu reloj) y, cuando lo actualices, pulsa **Ya tengo la…**.

Dock conoce los PACE 4 Pro, PACE 4, PACE Pro, PACE 3, PACE 2, APEX 4, APEX 2 Pro, APEX 2, VERTIX 4, VERTIX 2S, VERTIX 2 y NOMAD. El VERTIX 4 necesita que pegues la dirección de su artículo de COROS; el formulario enlaza la página donde buscarla.

| Ordenador | Luz | Aire |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.computer-dark.webp"><img src="capturas/detail.computer-light.webp" width="230" alt="Ficha de un ordenador con sus rutas y accesos rápidos"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.light-dark.webp"><img src="capturas/detail.light-light.webp" width="230" alt="Ficha de una luz con brillo y color"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.airConditioner-dark.webp"><img src="capturas/detail.airConditioner-light.webp" width="230" alt="Ficha de un aire con temperatura y modo"></picture> |

### Ordenadores

Un Mac, un PC con Windows o Linux, o una Raspberry Pi. Puede tener dos direcciones, la de **Tailscale** y la **local**, y tú eliges cuál se prueba primero; la otra queda de respaldo.

- Dock dice si responde, por qué ruta y en cuántos milisegundos.
- Cada servicio activado (**SSH**, **VNC**, **RDP** o **web**) tiene un botón que lo abre en su app y dice si su puerto está disponible. Si no tienes ninguna que sirva, Dock te ofrece una gratuita.
- Los servicios y sus puertos se eligen al añadir el ordenador o al editarlo.

| Servicio | Para qué | App | Qué activar en el ordenador |
| --- | --- | --- | --- |
| SSH | Terminal | [Termius](https://apps.apple.com/app/id549039908) u otra | En un Mac, **Sesión remota**. En Ubuntu, `sudo apt install openssh-server` |
| VNC | Ver y manejar un Mac | [RealVNC Viewer](https://apps.apple.com/app/id352019548) u otra | **Compartir pantalla** |
| RDP | Ver y manejar Windows o Ubuntu | [Windows App](https://apps.apple.com/app/id714464092) | **Escritorio remoto**, en los ajustes de sistema. En Windows, solo en las ediciones Pro |
| Web | El panel de un router, un NAS… | Safari | — |

Con **Tailscale** llegas al ordenador también desde fuera de casa. Tiene que estar conectado en los dos sitios, en el ordenador y en el iPhone; si no contesta, la ficha te lo recuerda. Y el ordenador tiene que estar despierto: en suspensión no responde.

### Luces

Interruptor, brillo y ocho colores rápidos, si la luz los admite. Al mover el brillo o elegir un color con la luz apagada, se enciende. La bombilla del dibujo brilla con el color que da la de verdad.

### Aires acondicionados

Interruptor, temperatura y los modos que admita el aparato: **Frío**, **Calor**, **Auto**, **Ventilador** y **Seco**. Si subes varios grados seguidos, Dock espera un instante y los manda en una sola orden. Apagado, no hace caso ni a la temperatura ni al modo, igual que con el mando.

### Timbre y otros aparatos

| Timbre desconectado | Robot aspirador |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.doorbell-dark.webp"><img src="capturas/detail.doorbell-light.webp" width="230" alt="Ficha de un timbre que ha perdido la conexión"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.vacuum-dark.webp"><img src="capturas/detail.vacuum-light.webp" width="230" alt="Ficha del robot aspirador con su batería y sus controles"></picture> |

Si está conectado y cuándo se comprobó o, si ha perdido la conexión, la última vez que Dock lo vio en línea. Si el aparato tiene interruptor, como un enchufe, también sale aquí.

En las fichas de estos aparatos hay un botón para **Abrir Smart Life**, donde están los horarios, las escenas y lo demás. Para conectar tu cuenta, sigue la [guía de Smart Life](smart-life.md).

### Robot aspirador

El mapa de tu casa, con sus habitaciones. Toca las que quieras y pulsa **Limpiar**, o elige **Todo** para la casa entera. Mientras limpia se ve por dónde va.

Con los demás botones puedes **pausarlo**, mandarlo **a la base** o **localizarlo**, que lo hace sonar. Debajo están la batería y los metros y el tiempo de la limpieza en marcha o de la última. Si se atasca o le falta algo, la ficha explica qué le pasa.

Para conectar tu cuenta y saber más del mapa, sigue la [guía del robot](dreame.md).

### Starlink

| Conexión | Cielo y wifi | Antena y plan |
| :---: | :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink-dark.webp"><img src="capturas/detail.starlink-light.webp" width="230" alt="Ficha de la antena con la velocidad, la latencia y una gráfica"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink.42-dark.webp"><img src="capturas/detail.starlink.42-light.webp" width="230" alt="Mapa del cielo, redes, routers y aparatos conectados al wifi"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/detail.starlink.99-dark.webp"><img src="capturas/detail.starlink.99-light.webp" width="230" alt="Cortes, datos de la antena y plan"></picture> |

La velocidad y la latencia de ahora mismo, una gráfica de los últimos 15 minutos, un mapa de lo que le tapa el cielo, qué hay conectado a tu wifi y los cortes que ha habido. Arriba eliges cómo conecta Dock: en **Automático** pregunta primero en casa y, si la antena no contesta, desde fuera con tu cuenta.

En la [guía de Starlink](starlink.md) está cómo añadirla y qué significa cada cosa.

## Nearby

| Nearby |
| :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/nearby-dark.webp"><img src="capturas/nearby-light.webp" width="230" alt="Relojes por Bluetooth y equipos de la red local"></picture> |

Sirve para añadir cosas sin escribir direcciones:

- **Bluetooth:** relojes COROS y otros aparatos que dan su batería, como una banda de pulso. Con **Mostrar todos los dispositivos** salen también los que no la anuncian. Si vinculas algo que no la da, como unos auriculares, Dock te lo dice y no lo guarda.
- **Red local:** ordenadores que anuncian acceso remoto o carpetas compartidas. **Añadir** abre el formulario con su nombre y su dirección ya puestos.

iOS pide permiso para usar el Bluetooth y la red local la primera vez que buscas, nunca al abrir la app.

## Updates

| Updates | Buscar |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/updates-dark.webp"><img src="capturas/updates-light.webp" width="230" alt="Actualizaciones pendientes y dispositivos al día"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/search-dark.webp"><img src="capturas/search-light.webp" width="230" alt="Resultados de la búsqueda"></picture> |

Junta lo que tienes pendiente de actualizar y lo que ya está al día. El número de la barra inferior dice cuántas hay.

### Avisos

Pulsa **Activar avisos** en **Updates** o en **Ajustes** y llegará una notificación cuando salga una versión nueva de iOS, de iPadOS o del firmware del reloj, aunque Dock esté cerrada.

- iOS despierta la app unas pocas veces al día para que lo mire, y decide él cuándo. Un aviso puede tardar unas horas.
- Si cierras Dock deslizándola hacia arriba, deja de comprobarlo hasta que vuelvas a abrirla.
- Para enterarte cuanto antes, crea en **Atajos → Automatización** una de **Hora del día** a las 19:05, con **Ejecutar inmediatamente** y la acción **Comprobar actualizaciones** de Dock. Apple suele publicar a las 19:00, hora peninsular española.

Los aparatos de casa que pierden la conexión no mandan notificación desde Dock. [Actívala en Smart Life](smart-life.md#si-un-aparato-pierde-la-conexión). Las del robot están en Dreamehome.

## Buscar

La lupa de la barra inferior busca por nombre, modelo o tipo, sin distinguir tildes ni mayúsculas.

## Añadir, editar y eliminar

| Añadir | Casa, sin conectar |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/add-dark.webp"><img src="capturas/add-light.webp" width="230" alt="Formulario para añadir un ordenador"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/first-run-home-dark.webp"><img src="capturas/first-run-home-light.webp" width="230" alt="Invitación a conectar las cuentas de casa"></picture> |

- **Añadir:** el **+** de la biblioteca, para un iPad, un reloj o un ordenador. Los aparatos de casa los trae [Smart Life](smart-life.md); el robot, [Dreamehome](dreame.md), y la antena de [Starlink](starlink.md) se busca en Ajustes.
- **Editar:** el lápiz de la ficha o los tres puntos de la tarjeta. Nada cambia hasta que pulsas **Guardar**.
- **Eliminar:** al final del formulario de edición. Si eliminas un aparato de casa o el robot, vuelve al pulsar **Sincronizar** en Ajustes; la antena, al buscarla otra vez.

## Ajustes

| Ajustes | Sin conectar la casa |
| :---: | :---: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/settings-dark.webp"><img src="capturas/settings-light.webp" width="230" alt="Ajustes con Smart Life y Dreamehome conectados"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="capturas/first-run-settings-dark.webp"><img src="capturas/first-run-settings-light.webp" width="230" alt="Campo para pegar la clave de Tuya y formulario para entrar en Dreamehome"></picture> |

| Sección | Qué hay |
| --- | --- |
| Apariencia | Tema del sistema, claro u oscuro |
| Smart Life | La clave de Tuya y, una vez conectada, probar la conexión, sincronizar, copiar el diagnóstico y desconectar |
| Dreamehome | El acceso a la cuenta del robot y, una vez dentro, probar la conexión, sincronizar, copiar el diagnóstico y cerrar sesión |
| Starlink | Buscar la antena, entrar en tu cuenta para verla desde fuera, probar las dos vías y copiar el diagnóstico |
| Avisos | Si están activados, con un botón para activarlos |
| Modo demo | Dispositivos ficticios, sin tocar los tuyos |
| Acerca de | Versión, novedades y esta guía |

### Modo demo

Enseña dispositivos inventados para recorrer toda la app sin red ni Bluetooth. Tu biblioteca se queda como estaba y vuelve al desactivarlo.

## Cuándo se actualiza cada cosa

| Dato | Cuándo |
| --- | --- |
| Batería del iPhone | Al momento |
| Batería del reloj | Al abrir Dock y en directo mientras está conectado |
| Ordenadores y casa | Cada vez que abres Dock y al deslizar hacia abajo |
| Un aparato de casa o el robot | Además, al abrir su ficha y unos segundos después de cada orden |
| El robot, con su ficha abierta | Cada 20 segundos. El mapa, al abrirla y cada 8 mientras limpia |
| Starlink | Al abrir Dock y cuando el iPhone cambia de red. Con su ficha abierta, cada 2 segundos en casa y cada 15 desde fuera |
| Versiones nuevas | Al abrir Dock, si han pasado 15 minutos, y unas pocas veces al día con la app cerrada |

Sin internet se enseña lo último que se sabía, con un aviso arriba.

## Letra grande y VoiceOver

| Biblioteca | Casa | Ficha de una luz |
| :---: | :---: | :---: |
| <img src="capturas/library-large-text.webp" width="230" alt="La biblioteca con letra grande, en una sola columna"> | <img src="capturas/home-large-text.webp" width="230" alt="Los aparatos de casa con letra grande"> | <img src="capturas/detail.light-large-text.webp" width="230" alt="La ficha de una luz con letra grande"> |

Dock respeta el tamaño de letra de iOS: con los más grandes, las tarjetas pasan a una columna y las filas se reordenan. Con VoiceOver, cada tarjeta se lee empezando por su nombre, y el punto y la batería tienen descripción. Para cambiarla de sitio están las acciones **Mover antes** y **Mover después**.

## Lo que Dock no puede hacer

- **Leer la batería del iPad.** Apple no deja que una app del iPhone la vea.
- **Leer la batería de unos auriculares** que no la publican por el servicio estándar de Bluetooth. iOS la enseña en su widget, pero no se la da a las apps.
- **Saber cuándo ha sonado el timbre.** Tuya no lo dice.
- **Enterarse al instante de lo que haces con el mando** de un aire o desde otra app. Lo ve la próxima vez que lo consulta.
- **Cambiar el mapa del robot.** Se hace en Dreamehome.
- **Cambiar los ajustes de Starlink o medir su velocidad máxima.** Está en su app.
