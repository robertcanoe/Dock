# Datos y privacidad

Dock no tiene cuentas propias, anuncios ni analíticas, y no usa ningún servidor suyo. Todo lo que sabe está en tu iPhone.

## Qué guarda y dónde

| Qué | Dónde |
| --- | --- |
| Tus dispositivos: nombre, modelo, versión, última lectura y, en los de casa, su estado | Un fichero dentro de la app |
| La clave de Tuya | El llavero del iPhone. No entra en las copias de seguridad ni pasa a otro dispositivo |
| La sesión de Dreamehome, con tu email | También en el llavero. **La contraseña no se guarda en ningún sitio** |
| La sesión de Starlink: las cookies de su web y tu email | También en el llavero. **La contraseña se escribe en la web de Starlink y Dock no la ve** |
| El tema, la vista de la biblioteca y el modo demo | Las preferencias de la app |

Al borrar la app se borran los dispositivos y las preferencias. iOS puede conservar lo que hay en el llavero, así que para borrar también la clave y las sesiones pulsa antes **Desconectar** y **Cerrar sesión** en Ajustes.

## Con quién habla

| Servidor | Cuándo | Qué se le manda |
| --- | --- | --- |
| `api.ipsw.me` | Al comprobar la versión del iPhone o del iPad | El identificador del modelo, como `iPhone17,1` |
| `support.coros.com` | Al comprobar el firmware del reloj | El número del artículo de tu modelo |
| La nube de Tuya, en España `openapi.tuyaeu.com` u `openapi-weaz.tuyaeu.com` | Solo si conectas Smart Life | Tu clave, los identificadores de tus aparatos y las órdenes que des |
| La nube de Dreame, en España `eu.iot.dreame.tech` | Solo si entras en Dreamehome | Al entrar, tu email y una huella de tu contraseña. Después, la sesión, el identificador de tu robot y las órdenes que des. El mapa de tu casa se baja de ahí al abrir la ficha del robot, no se guarda y no sale del iPhone |
| `starlink.com` y `api.starlink.com` | Solo si inicias sesión en Starlink y la antena no contesta en casa. El plan y los datos gastados se piden también en casa | La sesión y los identificadores de tu antena y de tu router |
| La antena y el router de Starlink, en `192.168.100.1` y `192.168.1.1` | Si has añadido la antena, al abrir Dock o su ficha | Una pregunta sobre cómo están. No sale de tu red |
| Los ordenadores que añadas | Al comprobar si están encendidos | Nada: solo se abre y se cierra una conexión |

Ni Dreame ni Starlink ofrecen a los particulares un acceso oficial para otras apps. En la [guía del robot](dreame.md#antes-de-empezar) y en la [de Starlink](starlink.md#qué-debes-saber) está qué supone.

De Starlink, Dock solo lee. Los nombres de tus redes, de tus routers y de lo que tienes conectado se enseñan mientras la ficha está abierta y no se guardan.

Todo lo que sale a internet va cifrado con HTTPS. La antena y el router de Starlink solo hablan sin cifrar, y Dock les pregunta así únicamente dentro de casa. Los enlaces a las notas de Apple, de COROS o de esta documentación se abren en Safari.

## Permisos

iOS los pide cuando hacen falta, nunca al arrancar, y Dock funciona sin ellos: solo pierde esa parte.

| Permiso | Cuándo lo pide | Para qué |
| --- | --- | --- |
| Bluetooth | Al buscar relojes en **Nearby** | Leer la batería y el firmware del reloj |
| Red local | Al buscar equipos en **Nearby**, comprobar uno por su dirección local o abrir la ficha de Starlink | Encontrar tus ordenadores, saber si están encendidos y preguntar al router de Starlink qué hay conectado |
| Notificaciones | Al pulsar **Activar avisos** | Avisarte de versiones nuevas |

## Imágenes y marcas

Las imágenes de los dispositivos son modelos 3D propios, no fotos de los fabricantes. Los nombres y las marcas son de sus dueños, y Dock no tiene relación con Apple, COROS, Tuya, Dreame ni Starlink.
