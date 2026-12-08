# Entorno reproducible con Laravel Sail

Laravel Sail es la interfaz de Laravel para su entorno Docker. Ejecuta PHP, Composer, Artisan, base de datos y otros servicios dentro de contenedores, por lo que el sistema anfitrión no determina la versión de PHP ni las extensiones disponibles.

## Requisitos por sistema

| Sistema | Necesitas |
|---|---|
| Linux | Docker Engine y Docker Compose. Configura el grupo `docker` para no ejecutar Sail con `sudo`. |
| macOS | Docker Desktop en ejecución. |
| Windows | Docker Desktop con integración WSL2 y una distribución Linux. Trabaja desde esa terminal Linux y guarda el proyecto en su sistema de archivos. |

No uses CMD, PowerShell ni Git Bash para ejecutar Sail en Windows. WSL2 evita problemas de rendimiento, permisos y montajes de volúmenes.

## Recomposición tras clonar y arranque

Un clon de este proyecto no está en condiciones de ejecutarse: `vendor/` y `.env`
no se versionan. La recomposición completa, sin instalar PHP ni Composer en el
anfitrión, desde `02-ejemplos/sail/Laravel12-api/recetas2-api-laravel12/`:

```bash
docker run --rm --user "$(id -u):$(id -g)" --volume "$PWD:/app" --workdir /app composer:2 composer install --no-interaction --prefer-dist
cp .env.example .env
./vendor/bin/sail up -d
./vendor/bin/sail artisan key:generate
./vendor/bin/sail artisan migrate --seed
./vendor/bin/sail artisan test
```

El primer comando es el bootstrap de un clon que todavía no tiene `vendor/` ni el
script de Sail: recompone las dependencias ejecutando Composer en un contenedor
temporal `composer:2`, no en el sistema anfitrión. Una vez creado
`vendor/bin/sail`, todos los comandos posteriores usan Sail. `cp .env.example
.env` crea la configuración local con el contrato del proyecto (PostgreSQL de
Sail, Redis y guard Sanctum ya ajustados en el example); `key:generate` genera la
clave que no viaja en el repositorio, y `migrate --seed` crea y puebla la base de
datos. El `.env` resultante ya no se toca más ni se entrega nunca.

Opcionalmente, define un alias para no escribir repetidamente `vendor/bin/sail`:

```bash
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'
```

### Si los puertos de tu máquina están ocupados

El contenedor publica los puertos `80` (app), `5432` (PostgreSQL) y `6379`
(Redis) en el anfitrión. Si ya hay otro servicio en esos puertos (por ejemplo,
un PostgreSQL o Redis propio), no lo pares: desvía los de Sail desde `.env`:

```bash
APP_PORT=8080
FORWARD_DB_PORT=15432
FORWARD_REDIS_PORT=16379
```

Estas variables son las que lee `compose.yaml`; el contenedor seguirá usando
internamente sus puertos normales.

## Dónde está la documentación oficial

- Documentación de Sail para la versión de este curso:
  https://laravel.com/docs/12.x/sail
- Cuidado al navegar: la portada de laravel.com sirve por defecto la
  documentación de la versión más reciente (hoy, Laravel 13.x), donde Sail ya no
  se instala por defecto en las aplicaciones nuevas y ocupa un lugar menos
  visible. Hay que elegir la versión (13.x, 12.x, 11.x…) en el menú superior de
  la propia documentación antes de copiar comandos.
- Repositorio y cambios del script de Sail: https://github.com/laravel/sail
  (su CHANGELOG indica con qué versiones de Laravel y de PHP es compatible cada
  release).

## Versión de PHP del contenedor

La versión de PHP no la decide tu máquina, sino el `compose.yaml` del proyecto:
el servicio `laravel.test` se construye desde `vendor/laravel/sail/runtimes/<versión>`.
Compruébala siempre tras el arranque con:

```bash
./vendor/bin/sail php -v
```

Este proyecto usa el runtime 8.4 (imagen `sail-8.4/app`). Cualquier versión de
trabajo debe estar parcheada frente a las vulnerabilidades críticas publicadas
(8.4.28 o superior tras los avisos de seguridad de finales de 2026); el runtime
oficial de Sail instala la última revisión de la rama al construir la imagen.

Las órdenes habituales de Laravel se ejecutan con Sail:

```bash
./vendor/bin/sail artisan route:list
./vendor/bin/sail composer show
./vendor/bin/sail php -v
./vendor/bin/sail npm run build
```

Para detener el entorno:

```bash
./vendor/bin/sail down
```

## Diagnóstico mínimo

Antes de abrir un problema de código, confirma que Docker está disponible y que Sail responde:

```bash
docker version
./vendor/bin/sail ps
./vendor/bin/sail artisan -V
```

Si el proyecto se creó desde Docker en Linux y los ficheros pertenecen a `root`, corrige la propiedad una vez desde la carpeta padre:

```bash
sudo chown -R "$USER":"$USER" recetas2-api-laravel12
```

`.env` contiene configuración local y posibles secretos: no se versiona ni se entrega. El contrato reproducible es `.env.example` más estos comandos.
