# docs/08_INTEGRATION_TESTS_GUIDE.md

## Guía para alumnado - Tests de integración

### Objetivo
Entender y ejecutar tests de integración en la API para validar seguridad y comportamiento real por HTTP.

En esta guía:
- ejecutas los tests existentes,
- interpretas los resultados,
- y sabes como ampliar un test sin romper el proyecto.

---

## 1) Que es un test de integración

Un test de integración prueba varias capas juntas:
- Controller
- Service
- Repository
- Base de datos (SQLite de prueba)
- Middleware y autorización

Comparacion rapida con Spring Boot:
- En Spring se parece a `@SpringBootTest` + `MockMvc`/`TestRestTemplate`.
- Aqui usamos `WebApplicationFactory<Program>` y `HttpClient`.

---

## 2) Dónde están en este proyecto

Ruta:
- `TodoApi.Tests/Integration/TaskAuthorizationIntegrationTests.cs`

Estos tests validan principalmente:
- `401` sin autenticación.
- permisos por rol (`User`, `Supervisor`, `Admin`).
- reglas de propiedad sobre tareas.

---

## 3) Como ejecutarlos

Desde `todo-dotnet/src`:

```bash
dotnet test TodoApi.Tests/TodoApi.Tests.csproj --filter "FullyQualifiedName~Integration"
```

Para ejecutar todos los tests:

```bash
dotnet test TodoApi.Tests/TodoApi.Tests.csproj
```

---

## 4) Como leer el resultado

Si todo va bien:
- veras tests en verde.
- no habrá errores de compilación.

Si falla un test de integración:
- revisa primero el código HTTP esperado (`401`, `403`, `204`, etc.),
- revisa después si la regla de negocio ha cambiado,
- y por último revisa si los datos de prueba del test son coherentes.

---

## 5) Estructura básica del test actual

Piezas clave que debes reconocer:
- `TestWebAppFactory`:
- arranca una versión de la API para pruebas.
- reemplaza autenticación real por una de test.
- `TestAuthHandler`:
- genera un usuario autenticado leyendo cabeceras de prueba.
- `IntegrationContext`:
- prepara cliente HTTP + base de datos temporal.

Esto permite probar endpoints reales sin depender del login real en cada test.

---

## 6) Flujo recomendado al crear un nuevo test

1. Define escenario en una frase.
2. Prepara datos de prueba mínimos.
3. Lanza request HTTP real con `HttpClient`.
4. Verifica status code y contenido importante.
5. Ejecuta solo integración.
6. Ejecuta toda la suite.

Plantilla mental:
- Given: estado inicial.
- When: llamada HTTP.
- Then: código y comportamiento esperado.

---

## 7) Errores tipicos y solución

- Falla por `401` inesperado:
- faltan cabeceras de autenticación de test.
- Falla por `403` inesperado:
- el rol o `userId` usado no coincide con el escenario.
- Falla por datos:
- la tarea de prueba no se creo o no pertenece al usuario esperado.

---

## 8) Criterio de calidad mínimo

Antes de dar por buena una entrega:
- tests de integración en verde,
- tests unitarios en verde,
- y regla funcional claramente cubierta por al menos un test.

