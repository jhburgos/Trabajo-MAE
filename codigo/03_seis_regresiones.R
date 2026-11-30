#Trabajo econometria 1 Jhanus Burgos - Óscar Buriticá - Rubén Poblete
library(dplyr)      
library(sandwich)  
library(lmtest)     
library(stargazer)  


# Parte 0: carpeta del proyecto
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


# Parte A: limpieza de la base

# A1. Leer los datos originales
# Datos de licitaciones de ChileCompra, diciembre 2025 (input/2025-12.zip).
input  <- "input"                  # datos originales (no se modifican)
output <- "output"                 # resultados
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
# Tildes y eñes: el archivo viene en latin1 -> se pasa a UTF-8
lic <- lic %>% mutate(across(where(is.character),
                             ~ iconv(.x, from = "latin1", to = "UTF-8")))
# Los montos y cantidades vienen como texto con coma decimal ("1,04e+08")
montos <- c("MontoEstimado", "Cantidad", "Monto Estimado Adjudicado",
            "Cantidad Ofertada", "MontoUnitarioOferta", "Valor Total Ofertado",
            "CantidadAdjudicada", "MontoLineaAdjudica")
lic <- lic %>% mutate(across(all_of(montos), ~ as.numeric(gsub(",", ".", .x))))

# A3. Filtros: una sola línea y adjudicadas
# licitaciones de UNA SOLA LÍNEA
lic <- lic %>%
  group_by(CodigoExterno) %>%
  mutate(n_lineas = n_distinct(Codigoitem)) %>%   # n° de productos distintos
  ungroup()

paso0 <- lic                                       # base completa
paso1 <- paso0 %>% filter(n_lineas == 1)          # una sola línea
paso2 <- paso1 %>% filter(Estado == "Adjudicada") # solo adjudicadas

# A4. Convertir todas las monedas a pesos
# Valores al 30 de diciembre de 2025. En las licitaciones en otra moneda, el
# monto estimado y las ofertas vienen en esa misma moneda.
tipo_cambio_usd <- 911.18                    # pesos por dólar
tipo_cambio_eur <- 1.175 * tipo_cambio_usd
valor_uf        <- 39727.96                  # pesos por Unidad de Fomento
valor_utm       <- 69542                     # pesos por Unidad Tributaria Mensual
montos_pesos <- c("MontoEstimado", "Monto Estimado Adjudicado",
                  "MontoUnitarioOferta", "Valor Total Ofertado",
                  "MontoLineaAdjudica")

# Tabla ANTES de convertir 
columnas_ver <- c("CodigoExterno", "Nombre", "CodigoMoneda", "Moneda de la Oferta",
                  "Oferta seleccionada", montos_pesos)
if (interactive()) View(paso2[columnas_ver], "Montos ANTES de convertir")

paso3 <- paso2 %>%
  mutate(moneda_original = CodigoMoneda,     # para saber de qué moneda venía
         across(all_of(montos_pesos),
                ~ case_when(moneda_original == "USD" ~ .x * tipo_cambio_usd,
                            moneda_original == "EUR" ~ .x * tipo_cambio_eur,
                            moneda_original == "CLF" ~ .x * valor_uf,
                            moneda_original == "UTM" ~ .x * valor_utm,
                            TRUE ~ .x)),
         CodigoMoneda = "CLP")

# Tabla DESPUÉS de convertir
if (interactive()) View(paso3[c(columnas_ver, "moneda_original")], "Montos DESPUÉS de convertir")

# A5. Eliminar 7 licitaciones con montos mal reportados
# Fila = fila del CSV original abierto en Excel.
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

# Se guarda la base limpia
saveRDS(paso4, file.path(output, "lic_2025-12_una_linea.rds"))


# Parte B: variables de la regresión
datos <- paso4 %>%
  # Casos excluidos
  filter(!CodigoExterno %in% c("4044-43-LE25", "620304-8-LE25",
                               "2180-24-LP25", "591-41-LR25")) %>%
  mutate(
    # Razón entre lo adjudicado y lo presupuestado
    razon = MontoLineaAdjudica / MontoEstimado,
    # Corrección del IVA: si la razón es 0,84 (= 1/1,19), el presupuesto venía
    # con IVA y la oferta sin IVA -> se le suma el IVA a lo adjudicado
    adjudicado_ajustado = if_else(round(razon, 2) == 0.84,
                                  MontoLineaAdjudica * 1.19, MontoLineaAdjudica),
    razon_ajustada = adjudicado_ajustado / MontoEstimado,

    # VARIABLE DEPENDIENTE
    Y = log(razon_ajustada),

    # NÚMERO DE OFERENTES, en las dos formas
    N     = NumeroOferentes,         # en niveles   (regresiones 2, 4 y 6)
    log_N = log(NumeroOferentes),    # en logaritmo (regresiones 1, 3 y 5)

    # MONTO VISIBLE: 1 si los oferentes podían ver el presupuesto
    Visible = VisibilidadMonto,

    # DUMMY MUNICIPALIDAD: 1 si el comprador es una municipalidad (reg. 3 y 4)
    Municipalidad = as.integer(sector == "Municipalidades")
  ) %>%
  # Se quedan las ofertas ganadoras con razón entre 0,01 y 5: fuera los
  # contratos de suministro (razón casi 0) y los valores extremos
  filter(razon_ajustada > 0.01 & razon_ajustada < 5)

# Función para mostrar cada regresión con errores robustos HC1
ver <- function(modelo, titulo, ecuacion) {
  cat("\n\n================================================================\n")
  cat(titulo, "\n")
  cat(strwrap(ecuacion, width = 80, exdent = 6), sep = "\n")
  cat("Observaciones:", nobs(modelo), "  R2:", round(summary(modelo)$r.squared, 3), "\n")
  cat("================================================================\n")
  print(coeftest(modelo, vcov = vcovHC(modelo, type = "HC1")))
}

# Parte C: regresiones

# Regresión 1
reg1 <- lm(Y ~ log_N * Visible + factor(Tipo), data = datos)
ver(reg1, "REGRESIÓN 1: sin control de sector, log(N)",
    "log(monto adjudicado / monto estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")

# Regresión 2
reg2 <- lm(Y ~ N * Visible + factor(Tipo), data = datos)
ver(reg2, "REGRESIÓN 2: sin control de sector, N en niveles",
    "log(monto adjudicado / monto estimado) = a + b1*N + b2*Visible + b3*N*Visible + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")

# Regresión 3
reg3 <- lm(Y ~ log_N * Visible + factor(Tipo) + Municipalidad, data = datos)
ver(reg3, "REGRESIÓN 3: dummy municipalidad, log(N)",
    "log(monto adjudicado / monto estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + d*Municipalidad + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")

# Regresión 4
reg4 <- lm(Y ~ N * Visible + factor(Tipo) + Municipalidad, data = datos)
ver(reg4, "REGRESIÓN 4: dummy municipalidad, N en niveles",
    "log(monto adjudicado / monto estimado) = a + b1*N + b2*Visible + b3*N*Visible + d*Municipalidad + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")

# Regresión 5
reg5 <- lm(Y ~ log_N * Visible + factor(Tipo) + factor(sector), data = datos)
ver(reg5, "REGRESIÓN 5: dummies de todos los sectores, log(N)",
    "log(monto adjudicado / monto estimado) = a + b1*log(N) + b2*Visible + b3*log(N)*Visible + GobCentral + Legislativo + Municipal + ObrasPub + Otros + Salud (sector) + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")

# Regresión 6
reg6 <- lm(Y ~ N * Visible + factor(Tipo) + factor(sector), data = datos)
ver(reg6, "REGRESIÓN 6: dummies de todos los sectores, N en niveles",
    "log(monto adjudicado / monto estimado) = a + b1*N + b2*Visible + b3*N*Visible + GobCentral + Legislativo + Municipal + ObrasPub + Otros + Salud (sector) + CO + E2 + I2 + L1 + LE + LP + LQ + LR + O1 (tipo) + u")



# Parte D: tabla comparativa de las 6 regresiones

modelos <- list(reg1, reg2, reg3, reg4, reg5, reg6)
errores <- lapply(modelos, function(m) sqrt(diag(vcovHC(m, type = "HC1"))))

grupos    <- c("Sin control de sector", "Dummy municipalidad", "Dummies de todos los sectores")
forma_N   <- rep(c("log(N)", "N en niveles"), 3)
etiquetas <- c("log(N° de oferentes)", "N° de oferentes", "Monto estimado visible (1/0)",
               "Municipalidad (1/0)", "log(N° de oferentes) x Monto visible",
               "N° de oferentes x Monto visible", "Constante")
titulo_y  <- "Variable dependiente: log(monto adjudicado / monto estimado)"
omitidas  <- c("factor\\(Tipo\\)", "factor\\(sector\\)")
nom_omit  <- c("Control por tipo de licitación", "Dummies de sector")

# Tabla en la consola
stargazer(modelos, type = "text", se = errores,
          column.labels = grupos, column.separate = c(2, 2, 2),
          dep.var.caption = titulo_y, dep.var.labels.include = FALSE,
          covariate.labels = etiquetas,
          add.lines = list(c("Número de oferentes", forma_N)),
          omit = omitidas, omit.labels = nom_omit, omit.yes.no = c("Sí", "No"),
          omit.stat = c("ser", "f"),
          notes = "Errores estándar robustos HC1 entre paréntesis.")


