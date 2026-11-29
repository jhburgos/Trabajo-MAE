# Guía Básica: Uso de GitHub y Conexión con RStudio

Este repositorio contiene una guía rápida para entender los conceptos básicos de GitHub y cómo integrar tus repositorios directamente con RStudio para el control de versiones en tus proyectos de análisis de datos.

## 1. Conceptos Básicos de GitHub

GitHub es una plataforma de alojamiento de código en la nube que utiliza el sistema de control de versiones Git. Te permite mantener un historial de tus archivos y colaborar con otros.

### Términos Clave
* **Repositorio (Repo):** El directorio o carpeta principal donde se almacena tu proyecto y su historial de cambios.
* **Commit:** Un registro de los cambios realizados en los archivos. Funciona como un "punto de guardado" acompañado de un mensaje descriptivo.
* **Push:** Enviar tus *commits* locales al repositorio remoto en GitHub.
* **Pull:** Traer los cambios más recientes del repositorio remoto en GitHub a tu computadora local.
* **Branch (Rama):** Una línea de desarrollo paralela donde puedes hacer pruebas o cambios sin alterar la versión principal del proyecto (la rama `main`).

---

## 2. Requisitos Previos

Antes de conectar RStudio con GitHub, asegúrate de tener instalados y configurados los siguientes elementos:

1. Una cuenta activa en [GitHub](https://github.com/).
2. [Git](https://git-scm.com/downloads) instalado en tu computadora.
3. [R y RStudio](https://posit.co/download/rstudio-desktop/) instalados.

---

## 3. Configuración de Git y Generación de Token

GitHub requiere un Token de Acceso Personal (PAT, por sus siglas en inglés) en lugar de una contraseña estándar para conectar aplicaciones externas como RStudio.

### Paso 1: Configurar tu identidad en Git
Abre la pestaña **Terminal** (junto a la consola) en RStudio y ejecuta estos comandos con tus datos:

```bash
git config --global user.name "Tu Nombre"
git config --global user.email "tu_correo@ejemplo.com"
```

### Paso 2: Crear el Token en GitHub
1. Inicia sesión en GitHub y ve a **Settings** (Configuración de tu perfil).
2. En el menú lateral izquierdo, baja hasta el final y haz clic en **Developer settings**.
3. Selecciona **Personal access tokens** > **Tokens (classic)**.
4. Haz clic en **Generate new token (classic)**.
5. Asigna un nombre (ej. `RStudio`), define un tiempo de expiración (ej. 90 días) y **marca la casilla `repo`** para dar permisos sobre tus repositorios.
6. Haz clic en generar y **copia el token inmediatamente** (no volverá a mostrarse).

---

## 4. Conectar GitHub a RStudio

### Metodo para el trabajo.
Vallan a arriba a la derecha en "new proyect" y apretan version control, en ese lugar le van a pedir la url del archivo es decir del github https://github.com/jhburgos/Trabajo-MAE, y listo ya estarian anclado al github, 

### Ahora para subir los codigos y etc
Tienen que apretar el codigo en files les va a aparecer todo los archivos del trabajo, apretan el codigo a modificar y en el codigo pueden editarlo y desp subirlos con ctrl+s (guardado) y desp apretan en la parte de environment les va a aparecer el git apretan ahi, 
van a commit ahi en la caja de commit message dejan algo como cambio o utilizar el anterior, apretan commit denuevo que estara debajo posteriormente pull y desp push pa subirlo

> **Nota:** La primera vez que hagas Push/Pull, RStudio te pedirá credenciales. Tu usuario es tu nombre de usuario de GitHub y la contraseña es el Token que generaste en el paso anterior.



---

## 5. El Flujo de Trabajo Diario en RStudio

Una vez que tu proyecto está conectado, aparecerá una nueva pestaña llamada **Git** en el panel superior derecho de RStudio (donde está el Environment). Sigue este orden cada vez que trabajes:

1. **Pull (Flecha azul hacia abajo):** Haz clic siempre aquí al iniciar tu sesión de trabajo para asegurarte de tener la última versión del código.
2. **Stage (Casillas de verificación):** En la pestaña Git, marca las casillas bajo la columna *Status* correspondientes a los archivos que modificaste y deseas guardar.
3. **Commit:** Haz clic en el botón **Commit**. Se abrirá una ventana nueva. Escribe un resumen de tus cambios en la caja *Commit message* y haz clic en el botón *Commit*.
4. **Push (Flecha verde hacia arriba):** Haz clic en *Push* para subir permanentemente tus cambios locales al repositorio remoto en GitHub.

---

## 6. Cómo usar el código del trabajo en RStudio

### Estructura de carpetas

```
Trabajo-MAE/
├── Trabajo-MAE.Rproj                  <- abrir este archivo en RStudio
├── input/                             <- ENTRADA: datos originales (no se modifican)
│   └── 2025-12.zip                       (lic_2025-12.csv, ChileCompra diciembre 2025)
├── codigo/
│   ├── 01_limpieza_una_linea.R        <- limpieza de la base
│   ├── 02_analisis1.R                 <- primera estimación
│   └── 03_seis_regresiones.R          <- TODO EN UNO: limpieza + las 6 regresiones
├── versiones/                         <- las 6 regresiones, cada una en su carpeta
│   ├── version_original_con_ln/
│   ├── version_original_sin_ln/
│   ├── version_dummie_municipalidad_con_ln/
│   ├── version_dummie_municipalidad_sin_ln/
│   ├── version_dummie_sectores_con_ln/
│   ├── version_dummie_sectores_sin_ln/
│   ├── comparar_versiones.R           <- corre las 6 y arma la tabla comparativa
│   └── comparacion_versiones.pdf      <- tabla comparativa de las 6 regresiones
└── output/                            <- SALIDA: lo que genera el código
    ├── lic_2025-12_una_linea.rds/.csv    (base limpia; se genera al correr el código)
    ├── resumen_filtros.csv               (cuántas licitaciones quedan en cada filtro)
    ├── tabla_6_regresiones.pdf/.tex      (tabla de las 6 regresiones)
    └── bitacora.pdf / bitacora.tex       (registro de todo lo que se le ha hecho a la base)
```

**No se suben a GitHub** porque pesan mucho: la base limpia (`output/*.rds`, `output/*.csv`) y los modelos guardados (`versiones/*/output/*.rds`). Cada uno los genera en su computador corriendo el código.

### Paquetes (instalar solo la primera vez)

```r
install.packages(c("dplyr", "rstudioapi", "sandwich", "lmtest", "stargazer", "ggplot2"))
```

### Forma más rápida: todo en un script

1. En la pestaña *Git* de RStudio, apretar **Pull**.
2. Abrir `Trabajo-MAE.Rproj` (*File > Open Project...*).
3. Abrir `codigo/03_seis_regresiones.R` y apretar **Source** (`Ctrl + Shift + S`). Toma cerca de un minuto.
4. El script parte desde `input/2025-12.zip` y hace todo:
   - **Parte A:** limpieza de la base (lo mismo que `01_limpieza_una_linea.R`). Muestra el resumen de filtros y abre en RStudio las tablas de montos antes y después de convertir a pesos.
   - **Parte B:** crea las variables de la regresión.
   - **Parte C:** corre las 6 regresiones (`# Regresión 1` a `# Regresión 6`), cada una con su ecuación y errores robustos HC1.
   - **Parte D:** datos para la tabla comparativa.

### Por versiones

Cada carpeta de `versiones/` tiene su script y su `output/` (gráfico, tabla de descriptivas y tabla de la regresión). Para correr las 6 y generar `versiones/comparacion_versiones.pdf`, abrir y correr `versiones/comparar_versiones.R`. Necesita la base limpia, así que antes hay que correr el script 01 o el 03.

### Cómo cambiar las carpetas o el archivo de entrada

Al inicio de la limpieza (scripts 01 y 03) están las rutas:

```r
input  <- "input"                  # datos originales (no se modifican)
output <- "output"                 # resultados
archivo_zip <- "2025-12.zip"       # zip dentro de input/
archivo_csv <- "lic_2025-12.csv"   # CSV dentro del zip
```

- **Otra base (por ejemplo, otro mes):** descargarla de [Datos Abiertos ChileCompra](https://datos-abiertos.chilecompra.cl/descargas/ordenes-y-licitaciones), dejar el `.zip` en `input/` y cambiar `archivo_zip` y `archivo_csv`.
- **Otras carpetas:** cambiar `input` u `output` (rutas relativas a la carpeta del proyecto).

Los scripts fijan solos la carpeta del proyecto, así que funcionan aunque se abran sin el `.Rproj`.

---

## 7. Qué se hizo

El detalle completo, con fechas, está en `output/bitacora.pdf`.

### 7.1 Limpieza de la base

Datos: licitaciones de ChileCompra de diciembre de 2025. La base trae una fila por oferta de un proveedor a cada línea de cada licitación.

1. **Lectura:** se pasan los textos de latin1 a UTF-8 (tildes y eñes). Los montos venían como texto con coma decimal (`"1,04e+08"`) y se convierten a número.
2. **Una sola línea** (comentario 1 del profesor): solo licitaciones con un producto. En las de varias líneas el número de oferentes es de toda la licitación y no de cada línea.
3. **Solo adjudicadas.**
4. **Montos a pesos**, con valores al 30 de diciembre de 2025:

   | Moneda | Licitaciones | Valor usado |
   |---|---|---|
   | Unidad de Fomento | 60 | $39.727,96 |
   | Dólar | 22 | $911,18 |
   | Unidad Tributaria Mensual | 4 | $69.542 |
   | Euro | 1 | 1,175 dólares |

5. **Se eliminan 7 licitaciones** con montos mal reportados en la base original, acordado con el profesor: `2295-156-LP25`, `218-42-LE25`, `4042-16-LE25`, `2180-24-LP25`, `591-41-LR25` (en UF con montos en pesos) y `4044-43-LE25`, `620304-8-LE25` (cantidad adjudicada igual al monto, con montos adjudicados de cientos de billones).

| Paso | Licitaciones | Quedan fuera |
|---|---|---|
| Base completa, diciembre 2025 | 7.070 | — |
| Una sola línea | 5.209 | 1.861 |
| Una sola línea y adjudicada | 3.950 | 1.259 |
| Montos convertidos a pesos | 3.950 | 0 |
| Sin licitaciones con montos mal reportados | **3.943** | 7 |

### 7.2 Variables

- **Variable dependiente:** `Y = log(monto adjudicado / monto estimado)`. Si es negativa, hubo descuento. Cuando la razón es exactamente 0,84 (= 1/1,19), el presupuesto venía con IVA y la oferta sin IVA, y se corrige multiplicando lo adjudicado por 1,19.
- **Muestra de estimación:** razón entre 0,01 y 5. Quedan fuera los contratos de suministro (razón casi 0) y los valores extremos.
- **Número de oferentes (N):** en logaritmo, log(N), o en niveles.
- **Monto visible:** 1 si los oferentes podían ver el monto estimado.
- **Controles:** tipo de licitación (L1, LE, LP, LQ, LR, O1 públicas; E2, CO, B2, I2 privadas, por tramo de monto en UTM) y, según la regresión, una dummy de municipalidad o dummies de todos los sectores.

### 7.3 Las 6 regresiones

Todas incluyen N, monto visible, su interacción y el tipo de licitación, con errores estándar robustos HC1.

| Regresión | Control de sector | N | Coef. de N | Obs. |
|---|---|---|---|---|
| 1 | Sin control de sector | log(N) | −0,092*** | 3.573 |
| 2 | Sin control de sector | Niveles | −0,020*** | 3.573 |
| 3 | Dummy municipalidad | log(N) | −0,066** | 3.429 |
| 4 | Dummy municipalidad | Niveles | −0,014** | 3.429 |
| 5 | Dummies de todos los sectores | log(N) | −0,067** | 3.429 |
| 6 | Dummies de todos los sectores | Niveles | −0,014** | 3.429 |

\*p<0,1; \*\*p<0,05; \*\*\*p<0,01. Las regresiones 3 a 6 tienen menos observaciones porque 144 licitaciones no tienen sector en la base.

**Principales resultados:**
- Más oferentes se asocian a un mayor descuento en las 6 regresiones. Con log(N), duplicar el número de oferentes baja la razón cerca de un 4,5 % (regresiones 3 y 5).
- La forma con log(N) ajusta algo mejor que en niveles: pasar de 1 a 2 oferentes importa más que pasar de 10 a 11.
- Las municipalidades adjudican más cerca del presupuesto, con menos descuento: el coeficiente de la dummy es 0,127***.
- El monto visible y su interacción con N no son significativos en ninguna regresión.
- La diferencia entre la regresión 1 (−0,092) y la 3 (−0,066) se debe sobre todo al cambio de muestra: la regresión 1 con las mismas 3.429 observaciones da −0,059.
- El sector base de las regresiones 5 y 6 (Fuerzas Armadas, primero en orden alfabético) no cambia el coeficiente de N. Solo cambia la constante y qué sectores salen significativos. En conjunto, los sectores sí importan: prueba conjunta HC1 con χ² = 20,2, 6 g.l., p = 0,003.

### 7.4 Pendientes

- Decidir si las regresiones 1 y 2 se restringen a las mismas 3.429 observaciones que las demás.
- Evaluar cambiar las categorías base: Municipalidades para el sector y LE para el tipo de licitación.
