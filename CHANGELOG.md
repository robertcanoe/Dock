# Historial de versiones

Cada versión lleva tres números, como **1.5.0**:

- El primero cambia si Dock se rehace o deja de ser compatible con lo que tenías guardado.
- El segundo, cuando trae algo nuevo.
- El tercero, cuando solo mejora o arregla lo que ya había.

En Dock la ves en **Ajustes → Acerca de**, con el número de compilación entre paréntesis. Las anteriores a la 1.4.0 se publicaron con el número 1.0 y se distinguen por la compilación: aquí tienen ya el que les corresponde.

## 1.8.0 · 2 de enero de 2027

Nuevo:

- **El mapa de tu casa en la ficha del robot.** Toca una habitación y limpia solo esa, o varias, o elige **Todo**. Ves la base, el robot y por dónde va pasando. Cada habitación se limpia con la potencia, el agua y las pasadas que le tengas puestas en Dreamehome. En la [guía del robot](https://github.com/robertcanoe/Dock/blob/main/docs/dreame.md#limpiar-con-el-mapa) está todo.
- **Ordena tus dispositivos a tu gusto.** Mantén pulsada una tarjeta y llévala donde la quieras, como los iconos del iPhone. Vale en cuadrícula, en lista y con cualquier filtro, y el orden se guarda.
- **RDP en los ordenadores**, además de SSH, VNC y web. El botón abre el escritorio en Windows App, la app gratuita de Microsoft, y vale para Windows y para Ubuntu. Se activa al editar el ordenador. En la [guía](https://github.com/robertcanoe/Dock/blob/main/docs/guia.md#ordenadores) está qué hay que activar en cada sistema.

Mejoras:

- Los tres puntos con las acciones de cada dispositivo están también en la vista de lista. Ya no salen al mantener pulsada la tarjeta, que ahora la cambia de sitio.
- Si no tienes ninguna app para SSH, VNC o RDP, Dock te ofrece una en la App Store.
- Si Tailscale no contesta, la ficha del ordenador lo dice y te recuerda que mires si está conectado en el iPhone.

## 1.6.2 · 29 de diciembre de 2026

Arreglos:

- **Iniciar sesión en Starlink** desde Ajustes: la ventana salía en blanco y se cerraba al instante. Ahora se queda abierta hasta que entras, enseña que está cargando y no se cierra al deslizar el dedo.

## 1.6.1 · 29 de diciembre de 2026

Mejoras:

- **Entrar en Starlink ya no se queda a medias.** La sesión se completa en varios pasos y a veces la primera no vale todavía: ahora Dock insiste hasta que funciona y, si no puede, te dice por qué en vez de dejarte delante de una página en la que ya has entrado.
- **Buscar la antena en casa** espera a que contestes si Dock puede usar la red local, en lugar de decir que no la encuentra.

## 1.6.0 · 29 de diciembre de 2026

Nuevo:

- **Starlink:** tu antena en **Casa**, con el punto en verde si da internet y en rojo si no. La ficha enseña en vivo la velocidad, la latencia y la actividad, una gráfica de los últimos 15 minutos, un mapa de lo que le tapa el cielo, los cortes con su motivo, el consumo y el estado de su software.
- **Tu wifi por dentro:** cada red con su banda, los routers, también los mesh, y los aparatos conectados, con lo que está gastando cada uno.
- **Automático, local o externo:** en automático, Dock pregunta primero a la antena y, si no contesta porque no estás en casa, a través de tu cuenta de Starlink. Se entera solo de que has cambiado de red.
- Se añade en **Ajustes → Starlink**. En casa no hace falta cuenta; para verla desde fuera, se entra en la web de Starlink y Dock no ve la contraseña. En la [guía de Starlink](https://github.com/robertcanoe/Dock/blob/main/docs/starlink.md) está todo, también por qué no es un acceso oficial.

## 1.5.1 · 28 de diciembre de 2026

Mejoras:

- El robot sale dibujado como un Dreame D9 Max Gen 2 negro, con su tapa partida, los dos botones y el cepillo lateral.
- Su nombre empieza por mayúscula, aunque en Dreamehome esté en minúsculas.

## 1.5.0 · 28 de diciembre de 2026

Nuevo:

- **Robot aspirador Dreame:** su batería, qué está haciendo y los metros y el tiempo de limpieza, con botones para limpiar, pausar, volver a la base y localizarlo. Se conecta en **Ajustes → Dreamehome** con tu cuenta, desde casa o con datos móviles. Dock no guarda la contraseña. En la [guía del robot](https://github.com/robertcanoe/Dock/blob/main/docs/dreame.md) está todo, también por qué no es un acceso oficial.

Mejoras:

- **El punto de estado ya no desaparece.** Se pone en rojo siempre que algo pierde la conexión: el reloj lejos o con el Bluetooth apagado, un ordenador que no responde, un aparato de casa sin wifi o cuando no hay internet. También si un aparato o el robot avisan de una avería.
- El punto brilla más y se distingue mejor, en claro y en oscuro.
- Dock tarda la mitad en darse cuenta de que el reloj no está cerca.
- La ficha del reloj y las de casa dicen también si están conectados.

## 1.4.0 · 28 de diciembre de 2026

Nuevo:

- Documentación completa y con capturas: [guía de uso](https://github.com/robertcanoe/Dock/blob/main/docs/guia.md), [instalación](https://github.com/robertcanoe/Dock/blob/main/docs/instalacion.md), [Smart Life](https://github.com/robertcanoe/Dock/blob/main/docs/smart-life.md), [privacidad](https://github.com/robertcanoe/Dock/blob/main/docs/privacidad.md) y las páginas técnicas.
- Versiones numeradas, con este historial.
- En **Ajustes → Acerca de** hay enlaces a las novedades y a la guía.

## 1.3.1 · 28 de diciembre de 2026

Publicada como [v1.0-54](https://github.com/robertcanoe/Dock/releases/tag/v1.0-54).

Mejoras:

- El punto de estado sale en rojo cuando algo pierde la conexión, igual que el piloto del dibujo del timbre.
- La batería tiene su propia línea en las tarjetas y ya no toca la imagen.

Arreglos:

- Al deslizar, el contenido se difumina bajo la hora en vez de montarse con ella.
- El punto del reloj ya no indica que está desconectado mientras se está conectando.

## 1.3.0 · 27 de diciembre de 2026

Publicada como [v1.0-46](https://github.com/robertcanoe/Dock/releases/tag/v1.0-46).

Nuevo:

- **Smart Life:** luces, aires acondicionados, timbre y demás aparatos de la cuenta, desde casa o con datos móviles. Se conecta con una sola clave de Tuya, que se guarda en el llavero.
- La biblioteca se filtra por **Todos**, **Personal** y **Casa**.
- Cada tarjeta lleva un punto que dice si el dispositivo está conectado.
- El reloj se pone al día solo si publica su firmware por Bluetooth. Si no, basta con pulsar **Ya tengo la…**, que ahora está junto a las versiones y en los tres puntos de la tarjeta.

Arreglos:

- **Nearby** ya no guarda como reloj algo que no da su batería, como unos auriculares o un iPad.
- Un aparato que emite dos señales de Bluetooth sale una sola vez.

## 1.2.0 · 27 de diciembre de 2026

Publicada como [v1.0-39](https://github.com/robertcanoe/Dock/releases/tag/v1.0-39).

Nuevo:

- Avisos cuando sale una versión de iOS, de iPadOS o del firmware del reloj, aunque Dock esté cerrada.
- Acción **Comprobar actualizaciones** para la app Atajos.

Mejoras:

- La batería del iPhone es la exacta. Si iOS solo da la redondeada, sale con «≈».

## 1.1.0 · 27 de diciembre de 2026

Publicada como [v1.0-30](https://github.com/robertcanoe/Dock/releases/tag/v1.0-30).

Nuevo:

- Rediseño alrededor de imágenes realistas de cada dispositivo, con el fondo de cintas de luz.
- Botón de tres puntos con las acciones de cada dispositivo.
- Primera versión que se puede descargar e instalar sin un Mac.

Mejoras:

- Las pantallas se adaptan a los tamaños de letra grandes y a VoiceOver.

## 1.0.0 · 27 de diciembre de 2026

Primera versión completa, sin descarga:

- iPhone, iPad, relojes COROS y ordenadores en cuadrícula o en lista.
- Batería del iPhone y del reloj, esta por Bluetooth.
- Última versión de iOS y de iPadOS según lo que firma Apple, y del firmware de COROS según sus notas oficiales.
- Ordenadores por Tailscale o por la red local, con accesos rápidos a SSH, VNC y web.
- Búsqueda de relojes y equipos cercanos, y modo demo.
