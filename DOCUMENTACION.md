# Calendario de Adviento · documentación

Estado a 1 de diciembre de 2026. Este documento no contiene contraseñas, el código de invitación ni correos de nadie.

## 1. El producto

**Qué es.** Una web con 24 ventanitas, una por día del 1 al 24 de diciembre. Cada ventana se abre a partir de su día (hora de España) y muestra cinco actividades pequeñas y positivas. Hay siempre una corta, una de un rato, una de media hora, una de una hora y una de más tiempo, pero la duración no se muestra. Todo el mundo ve las mismas cinco el mismo día.

**Sin cuenta.** Cualquiera con el enlace ve el calendario, abre las ventanas del día y elige una actividad. Lo que elige se guarda solo en su navegador.

**Con cuenta** (hace falta el código de invitación):
- Elegir una o varias actividades del día (hasta 8), la sexta opción «a mi manera» con texto propio (hasta 200 caracteres) y actividades de días anteriores ya abiertos («Elegir de un día anterior», marca las que ya hiciste). Nota y foto, todo con un solo botón «Guardar».
- Lo guardado se sincroniza entre dispositivos.
- Cada persona solo ve lo suyo y lo de sus amigos. El organizador (admin) ve lo de todos.
- «Amigos»: se envía una solicitud por el nombre con el que entra la otra persona; si la acepta, las dos ven las entradas y fotos de la otra. Se puede quitar en cualquier momento. Enviar una solicitud a un nombre que no existe responde igual, así que no sirve para averiguar quién está dentro. Máximo 20 solicitudes sin responder y 30 al día por persona. (La columna `grupo` de `miembros` sigue funcionando si algún día se quiere usar.)
- «Proponer actividad»: texto, día opcional y tiempo aproximado. Queda pendiente hasta que el admin la aprueba. Entra en un día que aún no se haya abierto y sustituye a la actividad de duración parecida. Nadie más sabe quién la propuso.
- El admin tiene un botón «Revisar propuestas» con Aprobar o Rechazar.

**Flujo de una persona nueva.** Recibe el enlace y el código. Pulsa «Entrar» y luego «crear cuenta», y escribe su correo, su contraseña, su nombre y el código. Después entra solo con su nombre y su contraseña.

**Días fijados por el admin.** El día 1 lo eligió Biel. El día 11 tiene fija «Ve a patinar sobre hielo o prueba algo divertido que no hagas nunca».

**Detalles.** La guirnalda de luces se enciende con los días guardados. Con `?probar` en la dirección se abren todas las puertas para probar, solo en ese navegador; con cuenta no se guarda nada de un día que aún no ha llegado. El estilo es «Noche nevada», con el 24 grande en el centro.

## 2. Infraestructura

| Pieza | Dónde | Qué hace |
|---|---|---|
| Código | GitHub, repositorio público `bieljrb/calendario-adviento`, rama `main` | HTML, CSS y JS estáticos, sin compilación |
| Web | GitHub Pages, `https://bieljrb.github.io/calendario-adviento/` | Sirve el repositorio tal cual |
| Datos | Supabase, proyecto `calendario-adviento` (región Europa, plan Free) | Cuentas, base de datos Postgres y almacén de fotos |
| Librería | `vendor/supabase-2.119.0.js`, copiada del paquete oficial de npm | Servida desde el propio repositorio, sin CDN de terceros |
| Tipografías | Google Fonts | Solo estilos y fuentes |

### Archivos del repositorio
- `index.html`: toda la web (estructura, estilos y lógica).
- `actividades.js`: las 120 actividades, en 5 niveles de 24.
- `config.js`: la URL de Supabase y la clave publicable.
- `supabase*.sql`: los scripts de la base de datos, que no se ejecutan solos.
- `vendor/`: la librería de Supabase.

### SQL, en el orden en que se ejecuta
1. `supabase.sql`: tablas `miembros` y `entradas`, RLS, bucket `fotos` privado.
2. `supabase-invitacion.sql`: tabla privada `ajustes` con el código y función `unirse()`.
3. `supabase-privacidad.sql`: columnas `user_id`, `admin` y `grupo`, admin, y reglas de «cada uno lo suyo».
4. `supabase-propuestas.sql`: tabla `propuestas` y funciones `proponer()` y `actividades_propuestas()`.
5. `supabase-aprobar.sql`: aprobación previa, `propuestas_pendientes()` y `revisar_propuesta()`.
6. `supabase-limite.sql`: máximo de 50 personas.
7. `supabase-nombre.sql`: nombres únicos y `correo_para_entrar()`.
8. `supabase-seguridad.sql`: límite de intentos, máximo de fotos, nombre puesto por el servidor y permisos de funciones cerrados.
9. `supabase-amigos.sql`: tabla `conexiones` y funciones `pedir_amistad()`, `mis_amigos()`, `responder_amistad()` y `quitar_amistad()`; amplía `puede_ver()` con los amigos aceptados.

10. `supabase-bloqueos.sql`: funciones de admin `bloqueos()` y `desbloquear()`.
11. `supabase-amigos-arreglo.sql`: las solicitudes enviadas a un nombre que aún no existía llegan a esa persona en cuanto se registra con ese nombre.
12. `supabase-libre.sql`: columna `actividad_libre` y opción 6 en `entradas`.
13. `supabase-varias.sql`: columna `elegidas` (lista de {día de origen, actividad}) con migración de lo guardado, validación en el servidor, y reserva fija del día 11 (actividad larga) frente a propuestas.
14. `supabase-horas.sql`: columnas `registrado`, `ultima_visita` (abrió la web con sesión) y `ultima_actividad` (guardó algo) en `miembros`, en hora de España y rellenadas solas.
15. `supabase-clave.sql`: función `admin_nueva_clave()` para que el admin ponga contraseñas provisionales.
16. `supabase-personas.sql`: función `admin_personas()` con la lista de quién se ha unido (solo admin).

Todos se pueden volver a ejecutar sin romper nada. El 8 y el 9 vuelven a definir funciones de los anteriores, así que, si se repite alguno de los anteriores, hay que repetir también el 8 y el 9 después, en ese orden.

### Base de datos (esquema `public`, RLS activado en todas las tablas)

| Tabla | Contenido | Quién lee | Quién escribe |
|---|---|---|---|
| `miembros` | correo, nombre, user_id, admin, grupo, registrado, ultima_visita, ultima_actividad | cada uno su fila | solo mediante `unirse()` |
| `entradas` | día, actividad, hecho, mensaje, foto | uno mismo, sus amigos aceptados y el admin | cada uno lo suyo, solo días ya abiertos |
| `propuestas` | texto, día, hueco, minutos, aprobada | quien la hizo y el admin (las aprobadas se leen sin autor mediante función) | solo mediante `proponer()` y `revisar_propuesta()` |
| `ajustes` | código de invitación | nadie desde la web | solo desde el panel de Supabase |
| `conexiones` | solicitudes y amistades | nadie directamente; cada uno ve las suyas mediante `mis_amigos()` | solo mediante las funciones de amigos |
| `intentos` | registro de intentos fallidos | nadie desde la web | solo las funciones |

**Funciones `security definer`.** Todas fijan `search_path`. Sin sesión solo se puede llamar a `correo_para_entrar()`. El resto exige sesión y, salvo `unirse()`, ser miembro.

**Almacén `fotos`.** Es privado, con un máximo de 5 MB por foto y solo JPG, PNG o WebP, así que no admite SVG. Cada persona sube a su carpeta, con un máximo de 30 fotos, y solo borra lo suyo. Se ven con enlaces firmados que caducan en 1 hora, y solo quien puede ver la entrada.

**Ajustes de Auth.** Correo y contraseña, con «Confirm email» desactivado. Las contraseñas necesitan 8 caracteres o más, con minúscula, mayúscula, número y símbolo.

## 3. Credenciales y claves: dónde está cada una

| Qué | Dónde | ¿Secreto? |
|---|---|---|
| Clave publicable de Supabase (`sb_publishable_…`) | `config.js`, en el repositorio público | **No.** Está pensada para ir en la web; la seguridad la ponen RLS y las funciones |
| URL del proyecto Supabase | `config.js` | No |
| Contraseña de la base de datos Postgres | Solo Biel (la eligió al crear el proyecto) | **Sí.** No está en ningún archivo |
| Clave `service_role` / secreta de Supabase | Panel de Supabase, sin usar | **Sí.** No debe ir nunca a la web ni al repositorio |
| Código de invitación | Tabla `ajustes` de Supabase | **Sí.** Se pasa en persona o por mensaje privado |
| Contraseñas de los usuarios | Supabase Auth (cifradas con bcrypt) | Sí. Nadie, ni el admin, las ve |
| Correos de los usuarios | Supabase Auth y tabla `miembros` | Datos personales. No están en el repositorio |

## 4. Qué se ha conectado

- **App de Claude en GitHub**, con acceso al repositorio `calendario-adviento`. Se usó para subir el código. Cuando ya no haga falta, se puede quitar en GitHub → Settings → Applications → Claude.
- **GitHub Pages**, activado en el repositorio, rama `main`, carpeta raíz.
- **Supabase**: cuenta de Biel, organización gratuita, un proyecto. No está conectado a GitHub.
- No hay analítica, cookies de terceros ni otros servicios.

## 5. Revisión de seguridad y riesgos que quedan

Comprobado:
- Las reglas se probaron en una copia local de Postgres con tres usuarios: admin, invitada y alguien sin código. Cada uno ve solo lo que debe, y los amigos se ven solo tras aceptar y dejan de verse al quitarse. Sin código no se lee ni se escribe nada, y una invitada no puede hacerse admin, leer el código ni aprobar propuestas.
- Todo lo que escriben los usuarios (nombres, notas, propuestas) se muestra como texto, nunca como HTML, así que no se puede inyectar código en la página.
- La web declara una política de contenido (CSP) que solo permite hablar con el propio proyecto de Supabase.
- El nombre que aparece en cada entrada lo pone el servidor: nadie puede firmar como otra persona.

Riesgos que quedan y cómo se mitigan:

| Riesgo | Probabilidad | Mitigación / qué hacer |
|---|---|---|
| El código de invitación se filtra (alguien lo reenvía) | Media | Cámbialo cuando quieras con `supabase-invitacion.sql` y borra de `miembros` a quien no conozcas. Aunque entre alguien, solo ve lo suyo |
| Adivinar contraseñas por nombre | Baja | Como mucho 5 fallos por nombre cada hora (y 5 códigos fallidos por cuenta), y contraseñas fuertes. Alguien con mala intención podría bloquear a propósito el acceso por nombre de otra persona; esa persona puede entrar con su correo, y el admin puede desbloquearla desde «Bloqueos» |
| Crear muchas cuentas sin código (spam de registros) | Baja | No pueden ver ni escribir nada. Supabase limita los registros por IP. Si pasa, borra esas cuentas en Authentication → Users |
| Alguien se registra con el correo de otra persona (no se confirma el correo) | Baja | Solo quien tenga el código, y no ve datos de nadie más. Para evitarlo del todo habría que activar la confirmación por correo con un SMTP propio |
| Llenar el almacenamiento con fotos | Baja | 30 fotos de 5 MB como máximo por persona y 50 personas. El plan Free tiene 1 GB |
| Plan Free de Supabase: el proyecto se pausa tras 7 días sin uso y no hay copias de seguridad automáticas | Media en enero | Durante diciembre habrá uso. Si quieres guardar los recuerdos, exporta las tablas y las fotos antes de que se pause |
| Pérdida de la cuenta de GitHub o de Supabase de Biel | Baja | Activa la verificación en dos pasos en ambas |
| Fallos en Supabase o GitHub | Baja | El calendario sigue funcionando sin cuentas si Supabase no responde |

No existe una web imposible de hackear. Esta tiene muy poca superficie: no hay servidor propio, los datos están protegidos por reglas en la base de datos y no por la web, y lo único público es el código y las actividades. Para unas 50 personas de confianza, el riesgo es bajo.

## 6. Tareas habituales del admin
- **Ver quién se ha unido y añadirle como amigo:** botón «Cuentas» → «Personas» → «Añadir». Solo lo ve el admin.
- **Contraseña olvidada:** botón «Cuentas» → «Contraseña provisional». Díselo en privado; la persona la cambia con «Cambiar contraseña». (No hay recuperación por correo porque el correo gratuito de Supabase solo llega al equipo del proyecto.) Si eres tú quien la ha olvidado, usa el SQL del apartado siguiente.
- **Desbloquear a alguien:** botón «Bloqueos» de la web y «Desbloquear». También desde Table Editor → `intentos`: borra las filas con su nombre en minúsculas (tipo `entrar`) o con su id de cuenta (tipo `codigo`).
- **Invitar a alguien:** pasarle el enlace y el código.
- **Cambiar el código:** volver a ejecutar la línea `insert … on conflict` de `supabase-invitacion.sql` con el nuevo código.
- **Echar a alguien:** borrar su fila en `miembros`, o su usuario en Authentication → Users.
- **Conexiones:** cada persona gestiona sus amigos desde el botón «Amigos». Si hace falta, puedes borrar una fila en la tabla `conexiones`.
- **Moderar propuestas:** usar el botón «Revisar propuestas» de la web.
- **Editar las actividades base:** cambiar `actividades.js` en GitHub. No cambies los textos de un día que ya esté abierto.

## 7. Si el admin olvida su contraseña
En SQL Editor (cambia la contraseña y el correo):
```sql
update auth.users
set encrypted_password = extensions.crypt('NuevaClave-2026', extensions.gen_salt('bf'))
where email = 'tu-correo@ejemplo.com';
```
