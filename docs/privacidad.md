# Datos y privacidad

Dock no tiene cuentas propias, anuncios ni analíticas, y no usa ningún servidor suyo. Todo lo que sabe está en tu iPhone.

## Qué guarda y dónde

| Qué | Dónde |
| --- | --- |
| Tus dispositivos: nombre, modelo, versión, última lectura y, en los de casa, su estado | Un fichero dentro de la app |
| La clave de Tuya | El llavero del iPhone. No entra en las copias de seguridad ni pasa a otro dispositivo |
| La sesión de Dreamehome, con tu email | También en el llavero. **La contraseña no se guarda en ningún sitio** |
| El tema, la vista de la biblioteca y el modo demo | Las preferencias de la app |

Al borrar la app se borran los dispositivos y las preferencias. iOS puede conservar lo que hay en el llavero, así que para borrar también la clave y la sesión pulsa antes **Desconectar** y **Cerrar sesión** en Ajustes.

## Con quién habla

| Servidor | Cuándo | Qué se le manda |
| --- | --- | --- |
| `api.ipsw.me` | Al comprobar la versión del iPhone o del iPad | El identificador del modelo, como `iPhone17,1` |
| `support.coros.com` | Al comprobar el firmware del reloj | El número del artículo de tu modelo |
| La nube de Tuya, en España `openapi.tuyaeu.com` u `openapi-weaz.tuyaeu.com` | Solo si conectas Smart Life | Tu clave, los identificadores de tus aparatos y las órdenes que des |
| La nube de Dreame, en España `eu.iot.dreame.tech` | Solo si entras en Dreamehome | Al entrar, tu email y una huella de tu contraseña. Después, la sesión, el identificador de tu robot y las órdenes que des |
| Los ordenadores que añadas | Al comprobar si están encendidos | Nada: solo se abre y se cierra una conexión |

Dreame no ofrece un acceso oficial para otras apps. En la [guía del robot](dreame.md#antes-de-empezar) está qué supone.

Todo lo que sale a internet va cifrado con HTTPS. Los enlaces a las notas de Apple, de COROS o de esta documentación se abren en Safari.

## Permisos

iOS los pide cuando hacen falta, nunca al arrancar, y Dock funciona sin ellos: solo pierde esa parte.

| Permiso | Cuándo lo pide | Para qué |
| --- | --- | --- |
| Bluetooth | Al buscar relojes en **Nearby** | Leer la batería y el firmware del reloj |
| Red local | Al buscar equipos en **Nearby** o comprobar uno por su dirección local | Encontrar tus ordenadores y saber si están encendidos |
| Notificaciones | Al pulsar **Activar avisos** | Avisarte de versiones nuevas |

## Imágenes y marcas

Las imágenes de los dispositivos son modelos 3D propios, no fotos de los fabricantes. Los nombres y las marcas son de sus dueños, y Dock no tiene relación con Apple, COROS, Tuya ni Dreame.
