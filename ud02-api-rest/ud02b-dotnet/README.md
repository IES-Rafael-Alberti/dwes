# UD2b - Referencia opcional de .NET

Esta carpeta ofrece una comparación puntual con ASP.NET Core. No forma parte de
la ruta obligatoria ni de la evaluación de UD2: el itinerario canónico sigue
siendo Spring Boot con Battleship.

Material organizado como una escalera de tres pasos, sobre .NET 10:

## 1. MiApi — primer vistazo (2 minutos)

`03-ejercicios/MiApi/`: el template mínimo de Web API (`/weatherforecast`)
sin documentación ni datos. Sirve para reconocer la estructura de un proyecto
ASP.NET Core (`Program.cs`, `launchSettings.json`, Swagger) en cinco minutos.

```bash
cd 03-ejercicios/MiApi
dotnet run
# GET http://localhost:5043/weatherforecast (perfil http de launchSettings.json)
```

## 2. RecetasApi — segundo paso: leer un proyecto real

`03-ejercicios/RecetasApi/`: API REST de recetas con EF Core + SQLite, DTOs,
reglas de negocio (likes, comentarios, copias, histórico) y Swagger. No
implementa JWT: el usuario se simula con el header `X-User` (si no llega,
`demo`); el JWT real se estudia en TodoApi.

Entrada recomendada:

- `03-ejercicios/RecetasApi/IntroduccionDotNet_Csharp.md`: primer contacto con
  C# y ASP.NET Core comparándolos con lo que ya conoces de Spring.
- `03-ejercicios/RecetasApi/API_REST_Recetas_DotNet10_Alumnos_COMPLETO_v2.md`:
  guía completa paso a paso del proyecto.

```bash
cd 03-ejercicios/RecetasApi/RecetasApi.Api
dotnet run
# Swagger: http://localhost:5154/swagger
# La base de datos (recetas.db) se crea automáticamente al arrancar:
# Program.cs ejecuta las migraciones de EF Core.
```

## 3. TodoApi — proyecto completo paso a paso

La demostración verificable es
[TodoApi](03-ejercicios/ToDo_Api/todo-dotnet/src/README.md). Incluye API REST
por capas (Controller → Service → Repository), EF Core con SQLite, migraciones
al arrancar, autenticación JWT con roles (`User`/`Supervisor`/`Admin`),
frontend estático y 26 pruebas automatizadas sobre .NET 10. El desarrollo
paso a paso está documentado en `03-ejercicios/ToDo_Api/todo-dotnet/src/docs/`.

```bash
cd 03-ejercicios/ToDo_Api/todo-dotnet/src
dotnet test TodoDotNet.sln   # 26 pruebas
dotnet run --project TodoApi # http://localhost:5241 (perfil http)
```

Notas comunes:

- La base de datos SQLite se crea automáticamente al arrancar en RecetasApi y
  TodoApi (migraciones de EF Core en `Program.cs`); no hace falta ejecutar
  `dotnet ef database update` a mano para probar.
- Para producción habría que cambiar la `SigningKey` de `appsettings.json` de
  TodoApi: la incluida es una clave de ejemplo, no un secreto válido.

Material histórico en `90-archivo/`: documentos anteriores de RecetasApi y
TodoApi y guías de despliegue en la nube (AWS/Azure), conservados sin
mantenimiento.

Este material puede consultarse para comparar tecnologías, pero no sustituye
las actividades, RA/CE ni rúbricas de `ud02a-spring-boot`.
