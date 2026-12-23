# Agenda — Especificación Técnica, Diseño y Roadmap

> **Aplicación personal multiplataforma (Windows + Android)**  
> Arquitectura *offline-first* con base de datos SQLite local, personalización visual avanzada y sincronización directa por Wi-Fi sin servidores externos.

---

## 1. Resumen Ejecutivo y Visión de la Aplicación

**Agenda** es una aplicación de productividad y uso personal diseñada para funcionar de forma idéntica y nativa en **Windows** y **Android** desde una única base de código en **Flutter**.

Cada dispositivo almacena sus propios datos en una base de datos **SQLite** local, garantizando velocidad instantánea y funcionamiento al 100% sin conexión. Cuando ambos dispositivos están en la misma red Wi-Fi, un botón de **Sincronizar** permite intercambiar cambios directamente en segundos mediante un emparejamiento por código QR, sin cuentas en la nube ni servicios de terceros.

La aplicación se organiza inicialmente en **tres secciones principales** más un módulo transversal de **Personalización Visual** y **Sincronización Local** (preparada para crecer con más secciones en el futuro):

1. **Calendario** *(inspirado en Google Calendar)*: gestión visual de **Eventos** y **Tareas** con vistas de **Mes, Semana y Día**, repetición (diaria, semanal, mensual), **notificaciones locales** en Android y Windows, **imagen de fondo individual por celda** en la vista mensual, **colores personalizables** (letras, números y líneas) y un **Horario Semanal Estándar** independiente accesible en una **ventana emergente**.
2. **Notas** *(inspirado en JW Library)*: creación de notas de texto plano limpio con título y **múltiples etiquetas personalizadas**, con vista dedicada de etiquetas, filtrado, ordenación y buscador instantáneo.
3. **Aburrimiento (Ruleta)**: gestor de **múltiples ruletas guardables** con elementos editables, giro animado con selección aleatoria justa y opción de **excluir temporalmente** los elementos que ya han salido.
4. **Personalización Visual (Global y por Sección)**: posibilidad de colocar una **imagen de fondo** propia (desde galería/archivos o tomando una foto al momento con la cámara) aplicada a **todas las secciones a la vez** o configurada **individualmente por sección**.

---

## 2. Arquitectura Técnica y Decisiones de Ejecución

### 2.1 Stack Tecnológico

| Capa | Tecnología | Motivo de elección |
|---|---|---|
| **Framework / Lenguaje** | **Flutter 3.50 (Dart 3.14)** | Un solo código compilado de forma nativa a `.exe` (Windows) y `.apk` (Android). |
| **Diseño e Interfaz** | **Material Design 3** | Tema **Claro / Oscuro automático** según el sistema (con opción manual en Ajustes) y layout adaptativo. |
| **Base de Datos Local** | **SQLite con `drift`** | Tipado seguro en Dart, consultas reactivas (`Stream`), migraciones controladas y rendimiento nativo en Windows y Android. |
| **Gestión de Estado** | **`flutter_riverpod`** | Arquitectura limpia, desacoplada y fácil de mantener y probar. |
| **Notificaciones Locales** | **`flutter_local_notifications` + `timezone`** | Recordatorios programados offline tanto en Android como en Windows. |
| **Imágenes, Cámara y Colores** | **`image_picker` + `file_picker` + `camera` + `image` + `flex_color_picker`** | Selección desde galería/archivos, captura con cámara al momento, compresión automática de miniaturas y selector de colores. |
| **Sincronización Wi-Fi** | **`shelf` + `qr_flutter` + `mobile_scanner` + `http`** | Mini servidor HTTP bajo demanda en Windows (datos + miniaturas) y lector QR + cliente HTTP en Android. |
| **Identificadores** | **`uuid` (v4)** | Evita colisiones de IDs al crear registros simultáneamente sin conexión en PC y móvil. |

### 2.2 Diseño Adaptativo (Windows vs. Android)

* **Android (pantalla vertical):**
  * Barra de navegación inferior (`NavigationBar`) con las 3 secciones: **Calendario**, **Notas** y **Ruleta**.
  * Accesos rápidos en la barra superior (`AppBar`) para **Personalizar fondo/colores**, **Sincronizar** y **Ajustes**.
* **Windows (pantalla ancha):**
  * Barra lateral izquierda (`NavigationRail`) con las 3 secciones + accesos fijos a **Apariencia/Fondos**, **Sincronizar** y **Ajustes**.
  * Aprovechamiento del espacio horizontal: calendario más amplio con panel lateral de detalle del día/evento y vista maestro-detalle en Notas (lista a la izquierda, editor a la derecha).

### 2.3 Arquitectura General del Sistema

```mermaid
flowchart LR
    subgraph UI["Capa de Interfaz (Flutter Material 3)"]
        BG["Contenedor de Fondos (Global / Por Sección)"]
        CAL["Sección Calendario + Modal Horario Semanal"]
        NOT["Sección Notas"]
        RUL["Sección Aburrimiento (Ruleta)"]
        APPEAR["Panel Personalización (Fondos, Cámara y Colores)"]
        SYN_UI["Pantalla Sincronización / QR"]
    end

    subgraph LOGIC["Lógica de Negocio (Riverpod)"]
        CAL_SVC["Servicio Calendario + Recurrencias + Horario Estándar"]
        NOTIF["Gestor Notificaciones Locales"]
        NOT_SVC["Servicio Notas y Etiquetas"]
        RUL_SVC["Motor Ruleta (Random.secure)"]
        MEDIA_SVC["Gestor de Imágenes y Miniaturas"]
        SYNC_ENG["Motor Sync (Last-Write-Wins + Media)"]
    end

    subgraph DATA["Persistencia Local"]
        DB["SQLite (Drift) con UUID + updated_at + deleted_at"]
        FS["Almacenamiento Local de Imágenes (backgrounds/ y cell_thumbs/)"]
    end

    BG --> CAL
    BG --> NOT
    BG --> RUL
    CAL --> CAL_SVC
    CAL_SVC --> NOTIF
    NOT --> NOT_SVC
    RUL --> RUL_SVC
    APPEAR --> MEDIA_SVC
    SYN_UI --> SYNC_ENG

    CAL_SVC --> DB
    NOT_SVC --> DB
    RUL_SVC --> DB
    MEDIA_SVC --> DB
    MEDIA_SVC --> FS
    SYNC_ENG --> DB
    SYNC_ENG --> FS
    SYNC_ENG -.->|"Reprogramar avisos tras sync"| NOTIF
```

---

## 3. Especificación Detallada por Secciones

### 3.1 Sección 1: Calendario (Estilo Google Calendar)

#### Vistas disponibles
* **Vista Mensual:**
  * Cuadrícula completa del mes con los números de cada día (lunes a domingo), día actual resaltado y navegación rápida entre meses + botón **"Hoy"**.
  * Muestra bloques/etiquetas compactas con el color de cada evento o tarea dentro de cada celda.
  * Al pulsar un día, se muestran sus elementos en detalle o se puede crear uno nuevo en ese día.
* **Vista Semanal:**
  * 7 columnas (lunes a domingo) con eje vertical de horas (`00:00` a `23:59`) y una franja superior para eventos de "todo el día" y tareas sin hora fija.
  * Bloques posicionados y dimensionados según su hora de inicio y duración, con indicador visual de la hora actual.
* **Vista Diaria:**
  * Agenda detallada de 24 horas para el día seleccionado; permite tocar cualquier franja horaria para crear un evento/tarea directamente a esa hora.

#### Imagen de fondo individual por celda (Vista Mensual)
* Cada celda de la vista mensual puede tener su **propia imagen de fondo independiente** asociada a su fecha (`YYYY-MM-DD`), elegida desde la galería/archivos o tomada al momento con la cámara (accesible desde el menú contextual/pulsación larga o el panel de detalle de ese día, con opción de quitarla en cualquier momento).
* **Arquitectura por capas (`Stack`) sin afectar al funcionamiento:**
  1. **Capa base:** imagen de fondo de la celda recortada con `BoxFit.cover` + un velo semitransparente ajustable (*scrim*) para mantener el contraste.
  2. **Capa superior intacta:** el número de la celda y las pastillas/bloques de eventos y tareas se renderizan exactamente igual que en una celda normal, con contraste garantizado y todas las interacciones (tocar día, abrir evento, marcar tarea) intactas.
* **Rendimiento optimizado:** al asignar una foto a una celda se genera automáticamente una **miniatura ligera** (aprox. `360px`) guardada en el almacenamiento privado de la app, garantizando desplazamiento y renderizado fluidos incluso con fotos distintas en los 31 días del mes.

#### Personalización de colores del Calendario
* Desde el botón de **Personalizar Calendario**, el usuario puede elegir el color exacto (mediante paleta rápida o selector libre) de:
  * **Números de los días** (días del mes, días fuera de mes y resaltado del día actual).
  * **Letras y textos del calendario** (cabeceras de días de la semana, nombre del mes y etiquetas horarias).
  * **Líneas y bordes de las celdas** (con ajuste de grosor/opacidad suave).
* Incluye un botón **"Restablecer por defecto"** para volver instantáneamente a los colores del tema Material 3.

#### Horario Semanal Estándar (Ventana Emergente Independiente)
* Botón dedicado en la barra superior del Calendario (**"Horario semanal"**).
* Al pulsarlo, abre una **ventana emergente** (`Dialog` amplio en Windows / modal a pantalla casi completa en Android) que reutiliza el mismo diseño visual de la **vista de semana** (lunes a domingo con eje vertical de horas).
* **Totalmente independiente del calendario real:** los bloques configurados aquí **no se muestran ni ensucian el calendario principal**; sirven como plantilla de referencia personal (clases, trabajo, gimnasio, rutinas, etc.).
* Dentro de la ventana emergente el usuario puede:
  * **Consultar** de un vistazo su semana tipo.
  * **Crear, editar y eliminar** bloques indicando día de la semana (lunes–domingo), hora de inicio, duración, título, notas breves y color.

#### Diferenciación entre Eventos y Tareas
* **Evento:** título, descripción opcional, fecha/hora de inicio, duración (o fecha/hora de fin), interruptor "Todo el día", color de categoría y ubicación opcional.
* **Tarea:** título, descripción opcional, fecha (y hora opcional), color y **casilla de verificación interactiva** (`completada` / `pendiente`) con tachado visual al completarse.

#### Recurrencia y Recordatorios
* **Recurrencia:** repetición **Diaria**, **Semanal** o **Mensual**, con intervalo personalizable y fecha de finalización opcional. Las ocurrencias futuras se expanden dinámicamente en el rango de fechas visible.
* **Notificaciones locales (Android y Windows):** selector de aviso (*sin aviso*, *a la hora exacta*, *10 min antes*, *30 min antes*, *1 hora antes*, *1 día antes*,*2 días antes*), reprogramadas automáticamente al crear, editar, borrar o sincronizar.

---

### 3.2 Sección 2: Notas (Base JW Library)

Inspirada en el flujo limpio y directo de las notas de **JW Library**:

* **Estructura de cada nota:**
  * **Título** (destacado en cabecera).
  * **Cuerpo** en texto plano limpio (cómodo para escribir rápido sin distracciones).
  * **Múltiples etiquetas** creadas por el usuario (ej. `Personal`, `Ideas`, `Trabajo`, `Lectura`).
  * Metadatos visibles: fecha de creación y última actualización.
* **Organización y vistas:**
  * **Vista "Todas las notas":** tarjetas translúcidas/legibles (adaptadas cuando hay imagen de fondo) con título, extracto del texto, fecha y chips de etiquetas.
  * **Vista "Etiquetas":** listado de todas las etiquetas existentes con el **contador de notas** de cada una. Al pulsar una etiqueta se muestran las notas filtradas; también permite filtrar por varias etiquetas o ver notas *Sin etiqueta*.
  * **Buscador y ordenación:** barra de búsqueda instantánea (título, contenido y etiquetas) + selector de ordenación (*Más recientes*, *Más antiguas*, *Título A–Z*, *Título Z–A*).
  * **Gestión de etiquetas:** creación rápida al vuelo dentro del editor + opción de renombrar o eliminar etiquetas desde la vista de etiquetas.

---

### 3.3 Sección 3: Aburrimiento (Ruleta de Decisiones)

* **Múltiples ruletas guardables:** crear y guardar tantas ruletas como se quiera (ej. *"Qué hacer hoy"*, *"Qué cenar"*, *"Juegos"*, *"Películas"*), cambiar entre ellas, renombrarlas o eliminarlas.
* **Gestión de elementos:** añadir y eliminar opciones rápidamente en cada ruleta, con asignación automática de colores contrastados por gajo.
* **Giro y algoritmo de aleatoriedad:**
  * Ruleta renderizada con `CustomPainter` (gajos iguales por cada elemento activo, texto legible rotado hacia el centro y puntero fijo).
  * Botón **"Girar"** que selecciona el ganador sobre los elementos activos mediante **`Random.secure()`** (aleatoriedad uniforme criptográficamente segura) y calcula el ángulo exacto de parada con animación física (`Curves.easeOutCubic`).
* **Exclusión temporal para no repetir:**
  * Al salir un ganador, diálogo destacado con **"Aceptar"** y **"Excluir temporalmente"** (más interruptor opcional *"Excluir automáticamente al salir"* por ruleta).
  * Sección secundaria con elementos excluidos para **restaurar individualmente** o **"Restaurar todos"**.

---

### 3.4 Personalización Visual de Fondos (Global y por Sección)

* **Alcance flexible:** el usuario puede configurar:
  * Un **fondo global** que se aplica automáticamente a las **3 secciones a la vez** (Calendario, Notas y Ruleta).
  * O bien activar un **fondo personalizado independiente** en cualquiera de las secciones por separado (sobrescribiendo el global solo en esa sección, y pudiendo revertirlo al global o quitar el fondo en 1 toque).
* **Origen de la imagen:**
  * **Desde galería / archivos:** galería nativa en Android (`image_picker`) y explorador de archivos en Windows (`file_picker`).
  * **Tomar foto al momento:** cámara nativa en Android (`image_picker` con `ImageSource.camera`) y captura con cámara web en Windows (`camera` / `camera_windows` si el equipo dispone de webcam).
* **Legibilidad garantizada:**
  * Control deslizante de **opacidad / velo (scrim)** adaptable al tema Claro u Oscuro para que textos, botones, tarjetas y la ruleta se lean siempre con claridad sobre cualquier fotografía.
  * Las imágenes seleccionadas se copian y optimizan (redimensionado inteligente para pantalla) dentro del directorio privado de la app para no depender de si el usuario mueve o borra la foto original de su galería.

---

## 4. Modelo de Datos SQLite y Sincronización Local

### 4.1 Reglas de Diseño para Offline-First
Todas las tablas sincronizables incluyen obligatoriamente:
* `id` (`TEXT PRIMARY KEY`): UUID v4 generado localmente.
* `updated_at` (`INTEGER`): marca temporal UTC en milisegundos de la última modificación.
* `deleted_at` (`INTEGER NULL`): borrado lógico (*soft delete*) para propagar eliminaciones entre PC y móvil.

### 4.2 Esquema Relacional

```mermaid
erDiagram
    CALENDAR_ITEMS {
        text id PK
        text type "event | task"
        text title
        text description
        int start_at "UTC ms"
        int end_at "UTC ms (nullable)"
        int all_day "0 | 1"
        int color "ARGB int"
        int is_completed "0 | 1"
        text recurrence_type "none | daily | weekly | monthly"
        int recurrence_interval
        int recurrence_until "UTC ms (nullable)"
        int reminder_minutes "nullable"
        int updated_at
        int deleted_at "nullable"
    }

    WEEKLY_SCHEDULE_BLOCKS {
        text id PK
        int day_of_week "1=Lun .. 7=Dom"
        int start_minute "0..1439"
        int end_minute "1..1440"
        text title
        text notes
        int color "ARGB int"
        int updated_at
        int deleted_at "nullable"
    }

    CALENDAR_DAY_BACKGROUNDS {
        text id PK
        text date_key "YYYY-MM-DD (unique)"
        text media_id "UUID archivo miniatura"
        real overlay_opacity "0.0..0.85"
        int updated_at
        int deleted_at "nullable"
    }

    CALENDAR_STYLE_SETTINGS {
        text id PK "singleton: default"
        int text_color "nullable ARGB"
        int number_color "nullable ARGB"
        int grid_line_color "nullable ARGB"
        int updated_at
    }

    NOTES {
        text id PK
        text title
        text content
        int created_at
        int updated_at
        int deleted_at "nullable"
    }

    TAGS {
        text id PK
        text name
        int updated_at
        int deleted_at "nullable"
    }

    NOTE_TAGS {
        text id PK
        text note_id FK
        text tag_id FK
        int updated_at
        int deleted_at "nullable"
    }

    WHEELS {
        text id PK
        text name
        int auto_exclude "0 | 1"
        int updated_at
        int deleted_at "nullable"
    }

    WHEEL_ITEMS {
        text id PK
        text wheel_id FK
        text label
        int color "ARGB int"
        int is_excluded "0 | 1"
        int updated_at
        int deleted_at "nullable"
    }

    NOTES ||--o{ NOTE_TAGS : "tiene"
    TAGS ||--o{ NOTE_TAGS : "clasifica"
    WHEELS ||--o{ WHEEL_ITEMS : "contiene"
```

*(Además existen dos tablas **estrictamente locales** —no sincronizadas por defecto—: `local_section_backgrounds` para guardar las rutas locales y opacidad de los fondos de pantalla de cada dispositivo —respetando la diferente orientación horizontal de Windows y vertical de Android— y `sync_meta` para `device_id`, `last_sync_at` y los datos del equipo emparejado).*

### 4.3 Flujo de Sincronización Local por Wi-Fi (Datos + Miniaturas de Celdas)

```mermaid
sequenceDiagram
    participant Win as App Windows (Servidor temporal)
    participant And as App Android (Cliente)

    Win->>Win: Usuario pulsa "Sincronizar" (abre HTTP local + genera QR)
    And->>Win: Escanea QR (1a vez) o pulsa "Sincronizar ahora"
    And->>Win: POST /sync (token + lastSyncAt + cambios locales de Android)
    Win->>Win: Fusiona cambios en SQLite (Last-Write-Wins por updated_at)
    Win-->>And: 200 OK (cambios de Windows + lista de mediaIds faltantes)
    And->>Win: POST /media/{id} (sube miniaturas de celdas nuevas de Android)
    And->>Win: GET /media/{id} (descarga miniaturas de celdas nuevas de Windows)
    And->>And: Guarda cambios + reprograma notificaciones locales
    Win->>Win: Reprograma notificaciones y muestra "Sincronizado"
```

* **Qué se sincroniza automáticamente:** todos los eventos, tareas, horario semanal estándar, colores del calendario, **miniaturas de celdas del calendario**, notas, etiquetas y ruletas.
* **Qué permanece independiente por dispositivo:** los fondos de pantalla completos de cada sección (para que puedas usar fondos panorámicos en Windows y verticales en Android sin distorsiones).
* **Seguridad local:** todas las rutas (`/sync` y `/media/*`) exigen el token secreto del QR en `Authorization: Bearer <token>`.
* **Resolución de conflictos:** *Last-Write-Wins* basado en `updated_at` (el cambio más reciente prevalece). Al ser uso personal, evita diálogos complejos de conflictos.

---

## 5. Estructura de Carpetas del Proyecto

```text
lib/
├── main.dart
├── app.dart                          # MaterialApp, tema Claro/Oscuro y NavigationShell
├── core/
│   ├── database/
│   │   ├── app_database.dart         # Definición Drift + tablas + migraciones
│   │   └── tables/                   # Tablas por módulo (calendar, weekly, notes, wheel, appearance)
│   ├── media/
│   │   └── media_storage_service.dart # Galería, cámara, compresión y miniaturas locales
│   ├── notifications/
│   │   └── notification_service.dart # Abstracción Android + Windows
│   ├── theme/
│   │   ├── app_theme.dart            # Material 3 Light & Dark themes
│   │   └── section_background.dart   # Contenedor reutilizable de fondo + scrim
│   └── utils/
│       └── date_utils.dart
└── features/
    ├── appearance/                   # Pantalla de fondos (global/sección) y colores del calendario
    ├── calendar/                     # Vistas Mes/Semana/Día, fondos de celda, horario semanal modal, recurrencia
    ├── notes/                        # Lista notas, editor, vista etiquetas, búsqueda
    ├── wheel/                        # Ruleta CustomPainter, Random.secure, múltiples listas
    └── sync/                         # Servidor shelf (Win), escáner QR (And), motor merge + media sync
```

---

## 6. Roadmap de Desarrollo (8 Días — Dividido por Secciones)

> Se ha ajustado el plan a **8 días** para integrar con comodidad y sin prisas la personalización de fondos (galería/cámara), las imágenes por celda, los colores del calendario y el horario semanal estándar emergente.

### Día 1 — Cimientos, Arquitectura y Base de Datos
* **Objetivo:** dejar el proyecto Flutter operativo en Windows y Android con toda la base de datos y la estructura visual preparadas.
* **Tareas:**
  1. Inicializar proyecto Flutter (`windows`, `android`) y configurar dependencias en `pubspec.yaml`.
  2. Configurar tema **Material 3 Claro/Oscuro automático**, contenedor `SectionBackground` (soporte para fondo global o por sección con opacidad) y shell de navegación adaptativo (`NavigationRail` en Windows, `NavigationBar` en Android).
  3. Crear el esquema completo de **SQLite (`drift`)**: `calendar_items`, `weekly_schedule_blocks`, `calendar_day_backgrounds`, `calendar_style_settings`, `notes`, `tags`, `note_tags`, `wheels`, `wheel_items`, `local_section_backgrounds` y `sync_meta`.
  4. Escribir pruebas unitarias básicas de lectura/escritura y borrado lógico (*soft delete*).
* **Entregable:** app arrancando en Windows con las 3 pestañas navegables y base de datos local verificada.

### Día 2 — Sección Calendario (Parte 1: Vistas Mes / Semana / Día + Personalización del Calendario)
* **Objetivo:** construir las 3 vistas estilo Google Calendar con soporte de fotos por celda y colores personalizables.
* **Tareas:**
  1. Implementar el repositorio de `calendar_items` y el motor de expansión de recurrencias (diaria, semanal, mensual).
  2. Construir la **Vista Mensual** con arquitectura por capas (`Stack`) que permite asignar una **imagen de fondo individual a cada celda** manteniendo intactos el número del día y las pastillas de eventos/tareas.
  3. Construir la **Vista Semanal** (componente reutilizable de 7 columnas por horas) y la **Vista Diaria** (timeline 24 h) + botón "Hoy".
  4. Implementar el panel de **colores del calendario** (color de números, letras y líneas de celdas + botón "Restablecer por defecto").
* **Entregable:** calendario navegable en sus 3 vistas, con colores personalizables y soporte de imagen por celda mensual.

### Día 3 — Sección Calendario (Parte 2: Eventos, Tareas, Horario Semanal Emergente y Notificaciones)
* **Objetivo:** completar toda la lógica funcional del calendario, el horario semanal estándar y los recordatorios.
* **Tareas:**
  1. Crear formulario completo para añadir y editar **Eventos** (hora inicio, duración, color, todo el día, recurrencia) y **Tareas** (casilla de completado).
  2. Implementar el apartado de **Horario Semanal Estándar**: botón en la barra del Calendario que abre una **ventana emergente** con la vista semanal reutilizada (independiente del calendario real) para crear, consultar, editar y borrar bloques habituales.
  3. Integrar `flutter_local_notifications` + `timezone` para programar, actualizar y cancelar recordatorios en **Android y Windows**.
  4. Probar creación, recurrencia, horario semanal emergente y notificaciones locales.
* **Entregable:** sección **Calendario** 100% funcional.

### Día 4 — Sección Notas (Base JW Library)
* **Objetivo:** implementar el módulo completo de notas con etiquetas múltiples, filtros y búsqueda.
* **Tareas:**
  1. Implementar DAOs y servicios para `notes`, `tags` y `note_tags` (relación muchos a muchos).
  2. Construir la pantalla principal de **Notas** con tarjetas limpias (legibles sobre fondos personalizados), barra de búsqueda instantánea y selector de ordenación.
  3. Construir la **Vista de Etiquetas** (estilo JW Library) con contadores por etiqueta, filtrado rápido y edición/eliminación de etiquetas.
  4. Crear el editor de notas (título, texto plano limpio, selector/creador de múltiples etiquetas) y layout maestro-detalle para Windows.
* **Entregable:** sección **Notas** 100% funcional.

### Día 5 — Sección Aburrimiento (Ruleta de Decisiones)
* **Objetivo:** construir la ruleta interactiva con soporte de múltiples listas y exclusión temporal.
* **Tareas:**
  1. Implementar DAOs y servicios para `wheels` y `wheel_items` (múltiples ruletas guardables).
  2. Desarrollar el widget visual de la ruleta con `CustomPainter` (gajos, colores automáticos, etiquetas radiales y puntero).
  3. Implementar la animación de giro suave y el algoritmo de selección justa con `Random.secure()`.
  4. Añadir el diálogo de resultado ganador, la **exclusión temporal** de elementos (manual o automática) y el botón **"Restaurar todos"**.
* **Entregable:** sección **Aburrimiento (Ruleta)** 100% funcional.

### Día 6 — Personalización Completa de Fondos (Galería, Cámara y Optimización de Imágenes)
* **Objetivo:** completar la experiencia de personalización visual en Android y Windows.
* **Tareas:**
  1. Implementar `MediaStorageService`: selección desde galería/archivos, **captura directa con cámara** (móvil y soporte webcam en Windows), redimensionado/compresión automática y generación de miniaturas para celdas del mes.
  2. Construir la pantalla de **Apariencia y Fondos**: asignar un fondo **global** (a las 3 secciones a la vez) o **individual por sección**, ajustar la opacidad/velo (*scrim*) y quitar fondos en 1 toque.
  3. Conectar el selector de foto (galería o cámara) directamente en cada celda de la Vista Mensual del calendario.
  4. Añadir limpieza automática de imágenes huérfanas para evitar acumular basura en el almacenamiento.
* **Entregable:** personalización visual completa (fondos globales/por sección, fotos por celda y colores del calendario) operativa en ambos sistemas.

### Día 7 — Sincronización Local por Wi-Fi (Datos + Miniaturas de Celdas)
* **Objetivo:** conectar ambas instalaciones para mantener los datos y miniaturas idénticos en red local.
* **Tareas:**
  1. Implementar el motor de serialización JSON incremental (`since`) y fusión **Last-Write-Wins** sobre todas las tablas sincronizables (incluyendo horario semanal estándar, colores y referencias de fotos de celdas).
  2. Implementar en Windows el mini servidor HTTP (`shelf`) bajo demanda con endpoints `/sync` y `/media/{id}`, detección de IP Wi-Fi local y generación del código QR con token de seguridad.
  3. Implementar en Android el escáner QR (`mobile_scanner`), guardado de emparejamiento, sincronización en 1 toque y transferencia automática de miniaturas faltantes.
  4. Conectar la reprogramación automática de notificaciones locales al finalizar cada sincronización y probar sincronización bidireccional real.
* **Entregable:** sincronización local operativa entre Windows y Android.

### Día 8 — Pulido Final, Pruebas End-to-End y Empaquetado (`.exe` y `.apk`)
* **Objetivo:** validar rendimiento, calidad visual y generar los instalables listos para uso diario.
* **Tareas:**
  1. Pruebas de casos borde y rendimiento: mes con 30 celdas con imagen, contraste en modo Claro/Oscuro con distintos fondos y colores, horario semanal emergente en pantallas pequeñas y grandes, conflictos de sincronización, ruleta con 0 o 1 elementos activos.
  2. Pulido de UI, icono de la app y nombre definitivo.
  3. Compilación de versiones de producción:
     * Windows: `flutter build windows --release`
     * Android: `flutter build apk --release`
  4. Redactar guía corta de instalación en Android y uso diario de la sincronización (incluyendo nota sobre permiso de red privada en el Firewall de Windows).
* **Entregable:** app lista para instalar y usar en tu PC Windows y tu teléfono Android.

---

## 7. Puntos Técnicos a Vigilar Durante la Ejecución

1. **Firewall de Windows Defender:** la primera vez que Windows abra el servidor local de sincronización, aparecerá un aviso de Windows Defender; bastará con permitir acceso en **Redes privadas** (tu Wi-Fi de casa).
2. **Permisos en Android (Cámara, Galería y Notificaciones):** declarar en `AndroidManifest.xml` los permisos `CAMERA`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM` y el acceso moderno de Android Photo Picker (que no exige permisos invasivos de almacenamiento).
3. **Cámara en Windows:** si el PC tiene webcam se habilitará la toma de foto en directo; si un equipo Windows no tiene cámara conectada, la opción se ocultará limpiamente dejando siempre disponible el selector de archivos.
4. **Rendimiento con imágenes:** todas las imágenes de fondo y de celdas se comprimen y redimensionan al guardarse (y las celdas usan miniaturas dedicadas) para evitar picos de RAM y mantener animaciones fluidas.
5. **Coherencia horaria:** todos los `updated_at` se guardarán en UTC (milisegundos desde epoch) para que las comparaciones *Last-Write-Wins* sean consistentes entre dispositivos.
