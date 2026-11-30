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
3. Añade a cada persona en Table Editor → `miembros` (correo en minúsculas y nombre).
4. Rellena `config.js` con la Project URL y la anon public key (Project Settings → API).

Los datos no están en este repositorio: solo las personas de `miembros` pueden leerlos, y las fotos están en un bucket privado con enlaces que caducan en una hora.
