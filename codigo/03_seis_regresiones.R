# Trabajo Econometría 1 - Jhanus Burgos, Óscar Buriticá, Rubén Poblete
library(dplyr)
library(sandwich)
library(lmtest)
library(stargazer)

# --- Parte 0: carpeta del proyecto --------------------------------------------
ruta_source <- unlist(lapply(sys.frames(), function(f) f$ofile))
ruta_script <- if (length(ruta_source) > 0) {
  tail(ruta_source, 1)                                           # con source()
} else if (requireNamespace("rstudioapi", quietly = TRUE) &&
           rstudioapi::isAvailable()) {
  rstudioapi::getSourceEditorContext()$path                      # desde RStudio
} else {
  sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)) # Rscript
}
if (length(ruta_script) == 1 && nzchar(ruta_script)) {
  setwd(dirname(dirname(normalizePath(ruta_script))))
}

# --- Parte A: limpieza de la base ---------------------------------------------

# A1. Leer los datos originales
input       <- "input"             # datos originales (no se modifican)
output      <- "output"            # resultados
archivo_zip <- "2025-12.zip"       # zip dentro de input/
archivo_csv <- "lic_2025-12.csv"   # CSV dentro del zip
dir.create(output, showWarnings = FALSE)
stopifnot(file.exists(file.path(input, archivo_zip)))

lic <- read.csv(
  unz(file.path(input, archivo_zip), archivo_csv),
  sep = ";", quote = "\"", dec = ".", check.names = FALSE,
  stringsAsFactors = FALSE, na.strings = c("NA", "")
)

# A2. Arreglar tildes y montos
lic <- lic %>%
  mutate(across(where(is.character), ~ iconv(.x, from = "latin1", to = "UTF-8")))

montos <- c("MontoEstimado", "Cantidad", "Monto Estimado Adjudicado",
            "Cantidad Ofertada", "MontoUnitarioOferta", "Valor Total Ofertado",
            "CantidadAdjudicada", "MontoLineaAdjudica")
lic <- lic %>%
  mutate(across(all_of(montos), ~ as.numeric(gsub(",", ".", .x))))

# A3. Filtros: una sola línea y adjudicadas
lic <- lic %>%
  group_by(CodigoExterno) %>%
  mutate(n_lineas = n_distinct(Codigoitem)) %>%
  ungroup()

paso0 <- lic                                       # base completa
paso1 <- paso0 %>% filter(n_lineas == 1)           # una sola línea
paso2 <- paso1 %>% filter(Estado == "Adjudicada")  # solo adjudicadas

# A4. Convertir todas las monedas a pesos (valores al 30-31 de diciembre de 2025)
tipo_cambio_usd <- 911.18     # pesos por dólar
tasa_eur_usd    <- 1.175      # dólares por euro
valor_uf        <- 39727.96   # pesos por Unidad de Fomento
valor_utm       <- 69542      # pesos por Unidad Tributaria Mensual

montos_pesos <- c("MontoEstimado", "Monto Estimado Adjudicado",
                  "MontoUnitarioOferta", "Valor Total Ofertado",
                  "MontoLineaAdjudica")

paso3 <- paso2 %>%
  mutate(
    moneda_original = CodigoMoneda,
    across(all_of(montos_pesos),
           ~ case_when(
             moneda_original == "USD" ~ .x * tipo_cambio_usd,
             moneda_original == "EUR" ~ (.x * tasa_eur_usd) * tipo_cambio_usd, # EUR -> USD -> CLP
             moneda_original == "CLF" ~ .x * valor_uf,
             moneda_original == "UTM" ~ .x * valor_utm,
             TRUE ~ .x
           )),
    CodigoMoneda = "CLP"
  )

# A5. Eliminar 7 licitaciones con montos mal reportados
licitaciones_eliminadas <- c(
  "2295-156-LP25",
  "218-42-LE25",
  "4042-16-LE25",
  "2180-24-LP25",
  "591-41-LR25",
  "4044-43-LE25",
  "620304-8-LE25"
)
paso4 <- paso3 %>% filter(!CodigoExterno %in% licitaciones_eliminadas)

# A6. Resumen de filtros y guardar la base limpia
n_lic <- function(d) n_distinct(d$CodigoExterno)
resumen <- data.frame(
  paso = c("Base completa diciembre 2025",
           "Una sola línea",
           "Una sola línea y adjudicada",
           "Montos convertidos a pesos",
           "Sin licitaciones con montos mal reportados"),
  licitaciones = c(n_lic(paso0), n_lic(paso1), n_lic(paso2), n_lic(paso3), n_lic(paso4)),
  filas        = c(nrow(paso0), nrow(paso1), nrow(paso2), nrow(paso3), nrow(paso4))
)
resumen$quedan_fuera <- c(NA, -diff(resumen$licitaciones))
print(resumen)

saveRDS(paso4, file.path(output, "lic_2025-12_una_linea.rds"))

# --- Parte B: variables de la regresión y diagnósticos ------------------------

# B1. Quedarse solo con ofertas adjudicadas y
#     licitaciones adjudicadas a un único proveedor 
adjudicadas <- paso4 %>%
  filter(!is.na(MontoLineaAdjudica) & MontoLineaAdjudica > 0) %>%
  group_by(CodigoExterno) %>%
  filter(n() == 1) %>%
  ungroup() %>%
  mutate(razon = MontoLineaAdjudica / MontoEstimado)

# B2. Diagnósticos
cat("\n--- 1. Licitaciones de una sola línea por Estado ---\n")
print(paso1 %>% distinct(CodigoExterno, Estado) %>% count(Estado, sort = TRUE))

diag_pre_filtro <- adjudicadas %>%
  summarise(
    total_licitaciones = n(),
    razon_NA           = sum(is.na(razon)),
    suministro_bajo    = sum(razon <= 0.01, na.rm = TRUE),
    extremo_alto       = sum(razon >= 5, na.rm = TRUE),
    casos_iva_084      = sum(round(razon, 2) == 0.84, na.rm = TRUE),
    pct_iva_084        = round(100 * mean(round(razon, 2) == 0.84, na.rm = TRUE), 2),
    sin_sector_NA      = sum(is.na(sector))
  )
cat("\n--- 2. Diagnóstico de razón (IVA y extremos) sobre adjudicaciones únicas ---\n")
print(as.data.frame(diag_pre_filtro))

# B3. Base final para las regresiones
datos <- adjudicadas %>%
  mutate(
    # VARIABLE DEPENDIENTE (sin imputación puntual de IVA)
    Y = log(razon),
    
    # NÚMERO DE OFERENTES (niveles, logaritmo y dummies)
    N     = NumeroOferentes,
    log_N = log(NumeroOferentes),
    N_dummies = factor(
      case_when(
        NumeroOferentes == 1 ~ "1",
        NumeroOferentes == 2 ~ "2",
        NumeroOferentes == 3 ~ "3",
        NumeroOferentes == 4 ~ "4",
        NumeroOferentes >= 5 ~ "5_o_mas"
      ),
      levels = c("1", "2", "3", "4", "5_o_mas")
    ),
    
    # MONTO VISIBLE: 1 si los oferentes podían ver el presupuesto
    Visible = VisibilidadMonto,
    
    # DUMMY MUNICIPALIDAD: 1 si el comprador es una municipalidad
    Municipalidad = as.integer(sector == "Municipalidades")
  ) %>%
  # Filtro homogéneo: razón entre 0.01 y 5, y sin NA en sector para que
  # todas las regresiones corran sobre exactamente la misma muestra
  filter(razon > 0.01 & razon < 5, !is.na(sector))

# Verificación de unicidad (debe arrojar TRUE)
cat("\n¿Exactamente 1 fila por licitación en 'datos'?:",
    nrow(datos) == n_distinct(datos$CodigoExterno),
    "| Licitaciones:", nrow(datos), "\n")

cat("\n--- 3. Licitaciones por sector (muestra final) ---\n")
print(datos %>% count(sector, sort = TRUE))

# Función para mostrar cada regresión con errores robustos HC1
ver <- function(modelo, titulo, ecuacion) {
  cat("\n\n================================================================\n")
  cat(titulo, "\n")
  cat(strwrap(ecuacion, width = 80, exdent = 6), sep = "\n")
  cat("Observaciones:", nobs(modelo), "  R2:", round(summary(modelo)$r.squared, 4), "\n")
  cat("================================================================\n")
  print(coeftest(modelo, vcov = vcovHC(modelo, type = "HC1")))
}

# --- Parte C: regresiones -----------------------------------------------------

# Regresión 1: sin control de sector, log(N)
reg1 <- lm(Y ~ log_N * Visible + factor(Tipo), data = datos)
ver(reg1, "REGRESIÓN 1: sin control de sector, log(N)",
    "log(adjudicado/estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + Tipo + u")

# Regresión 2: sin control de sector, N en niveles
reg2 <- lm(Y ~ N * Visible + factor(Tipo), data = datos)
ver(reg2, "REGRESIÓN 2: sin control de sector, N en niveles",
    "log(adjudicado/estimado) = a + b1*N + b2*Visible + b3*N*Visible + Tipo + u")

# Regresión 3: dummy municipalidad, log(N)
reg3 <- lm(Y ~ log_N * Visible + factor(Tipo) + Municipalidad, data = datos)
ver(reg3, "REGRESIÓN 3: dummy municipalidad, log(N)",
    "log(adjudicado/estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + d*Municipalidad + Tipo + u")

# Regresión 4: dummy municipalidad, N en niveles
reg4 <- lm(Y ~ N * Visible + factor(Tipo) + Municipalidad, data = datos)
ver(reg4, "REGRESIÓN 4: dummy municipalidad, N en niveles",
    "log(adjudicado/estimado) = a + b1*N + b2*Visible + b3*N*Visible + d*Municipalidad + Tipo + u")

# Regresión 5: dummies de todos los sectores, log(N)
reg5 <- lm(Y ~ log_N * Visible + factor(Tipo) + factor(sector), data = datos)
ver(reg5, "REGRESIÓN 5: dummies de todos los sectores, log(N)",
    "log(adjudicado/estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + Sector + Tipo + u")

# Regresión 6: dummies de todos los sectores, N en niveles
reg6 <- lm(Y ~ N * Visible + factor(Tipo) + factor(sector), data = datos)
ver(reg6, "REGRESIÓN 6: dummies de todos los sectores, N en niveles",
    "log(adjudicado/estimado) = a + b1*N + b2*Visible + b3*N*Visible + Sector + Tipo + u")

# Regresión 7: dummies de oferentes (base = 1 oferente)
reg7 <- lm(Y ~ N_dummies + Visible + factor(Tipo) + factor(sector), data = datos)
ver(reg7, "REGRESIÓN 7: dummies de oferentes (1, 2, 3, 4, 5+) + todos los controles",
    "log(adjudicado/estimado) = a + sum(bj*D_oferentes) + b*Visible + Sector + Tipo + u")

# --- Parte D: tabla comparativa de las 7 regresiones --------------------------
modelos <- list(reg1, reg2, reg3, reg4, reg5, reg6, reg7)
errores <- lapply(modelos, function(m) sqrt(diag(vcovHC(m, type = "HC1"))))

grupos  <- c("Sin control de sector", "Dummy municipalidad", "Dummies de todos los sectores")
forma_N <- c(rep(c("log(N)", "N en niveles"), 3), "Dummies")

# Fijar orden exacto para evitar que stargazer cruce etiquetas
orden <- c(
  "^log_N$",
  "^N$",
  "^N_dummies2$",
  "^N_dummies3$",
  "^N_dummies4$",
  "^N_dummies5_o_mas$",
  "^Visible$",
  "^Municipalidad$",
  "^log_N:Visible$",
  "^N:Visible$"
)

etiquetas <- c(
  "log(N° de oferentes)",
  "N° de oferentes",
  "2 oferentes (vs. 1)",
  "3 oferentes (vs. 1)",
  "4 oferentes (vs. 1)",
  "5 o más oferentes (vs. 1)",
  "Monto estimado visible (1/0)",
  "Municipalidad (1/0)",
  "log(N° de oferentes) x Monto visible",
  "N° de oferentes x Monto visible",
  "Constante"
)

titulo_y <- "Variable dependiente: log(monto adjudicado / monto estimado)"
omitidas <- c("factor\\(Tipo\\)", "factor\\(sector\\)")
nom_omit <- c("Control por tipo de licitación", "Dummies de sector")

# Tabla en consola
stargazer(modelos, type = "text", se = errores,
          column.labels = grupos, column.separate = c(2, 2, 3),
          dep.var.caption = titulo_y, dep.var.labels.include = FALSE,
          order = orden, covariate.labels = etiquetas,
          add.lines = list(c("Número de oferentes", forma_N)),
          omit = omitidas, omit.labels = nom_omit, omit.yes.no = c("Sí", "No"),
          omit.stat = c("ser", "f"),
          notes = "Errores estándar robustos HC1 entre paréntesis.")

# Exportar tabla a LaTeX para el informe
stargazer(modelos, type = "latex", se = errores,
          column.labels = grupos, column.separate = c(2, 2, 3),
          dep.var.caption = titulo_y, dep.var.labels.include = FALSE,
          order = orden, covariate.labels = etiquetas,
          add.lines = list(c("Número de oferentes", forma_N)),
          omit = omitidas, omit.labels = nom_omit, omit.yes.no = c("Sí", "No"),
          omit.stat = c("ser", "f"),
          notes = "Errores estándar robustos HC1 entre paréntesis.",
          out = file.path(output, "tabla_7_regresiones.tex"))
