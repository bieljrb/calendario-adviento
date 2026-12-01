# Calendario de Adviento

Un calendario de Adviento web para compartir con la familia: 24 ventanitas, una por día del 1 al 24 de diciembre. Cada ventana se abre a partir de su fecha y propone cinco planes pequeños y positivos de distinta duración (de 5 minutos a más de una hora). Eliges uno, lo marcas como hecho y se enciende una luz de la guirnalda.

- `index.html`: la web (HTML, CSS y JS sin dependencias).
- `actividades.js`: el banco de 120 actividades, en 5 niveles de duración. Cada día recibe una de cada nivel, el reparto es igual para todos. Edita los textos libremente.
- Añade `?probar` a la dirección para abrir todas las puertas y probar.
- Las elecciones se guardan en el navegador de cada persona (localStorage).

Publicado con GitHub Pages desde la rama `main`.

## Modo familia (opcional)

Con Supabase cada persona invitada tiene su cuenta, ve lo que eligen los demás y puede dejar mensajes y fotos.

1. En Supabase, abre SQL Editor y ejecuta `supabase.sql`.
2. En Authentication → Sign In / Providers → Email, desactiva «Confirm email». El correo gratuito de Supabase solo llega al equipo del proyecto; la lista `miembros` es la que decide quién entra.
3. Ejecuta `supabase-invitacion.sql` con tu propio código de invitación y pásaselo a la familia. Al crear su cuenta, cada persona escribe su nombre y el código. Si el código cambia, quien ya está dentro sigue dentro; para echar a alguien, borra su fila en `miembros`.
4. Ejecuta `supabase-privacidad.sql` poniendo tu correo como admin. Cada persona solo ve lo suyo; el admin lo ve todo. Si das el mismo valor en la columna `grupo` de `miembros` a varias personas, se verán entre ellas.
5. Ejecuta `supabase-propuestas.sql` para que cada persona pueda proponer actividades. Se colocan en días aún cerrados y nadie ve quién las propuso salvo el admin. Con `supabase-aprobar.sql` quedan pendientes hasta que el admin las aprueba desde el botón «Revisar propuestas».
6. Opcional: `supabase-limite.sql` limita el calendario a 50 personas (cámbialo en el archivo).
7. `supabase-nombre.sql`: nombres únicos y entrada con nombre y contraseña (la web solo obtiene el correo si la contraseña es correcta).
8. `supabase-seguridad.sql`: límite de intentos, máximo de fotos por persona y permisos cerrados. Ejecútalo el último.
9. `supabase-amigos.sql`: solicitudes de amistad; los amigos aceptados se ven lo que guardan.
10. `supabase-bloqueos.sql`: el admin ve y desbloquea cuentas bloqueadas por intentos fallidos.
11. `supabase-amigos-arreglo.sql`: las solicitudes a nombres que aún no existían llegan cuando esa persona se registra.
12. `supabase-libre.sql`: sexta opción «a mi manera» con texto propio.
13. `supabase-varias.sql`: varias actividades por día y de días anteriores.
14. `supabase-horas.sql`: hora de registro, última visita y última actividad en `miembros`.
15. `supabase-clave.sql`: el admin pone contraseñas provisionales a quien las olvide.
16. `supabase-personas.sql`: el admin ve en la web quién se ha unido.
17. `supabase-sugerencias.sql`: buzón de bugs y mejoras (menú → «Bugs y mejoras»). El admin lo ve todo, cambia el estado y contesta.
18. `supabase-intentos.sql`: el bloqueo salta al 10.º fallo en una hora en vez de al 5.º.
17. Rellena `config.js` con la Project URL y la anon public key (Project Settings → API).

Los datos no están en este repositorio: solo las personas que entraron con el código (tabla `miembros`) pueden leerlos; el código vive en una tabla privada de Supabase, no aquí, y las fotos están en un bucket privado con enlaces que caducan en una hora.

Más detalle (infraestructura, credenciales y riesgos) en [DOCUMENTACION.md](DOCUMENTACION.md).
