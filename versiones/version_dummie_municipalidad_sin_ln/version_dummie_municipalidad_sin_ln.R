library(dplyr)
library(ggplot2)
library(stargazer)
library(sandwich)

# =============================================================================
# Trabajo MAE - Versión dummy municipalidad sin ln
# Basado en codigo/02_analisis1.R. Lo único que cambia entre versiones son
# estas dos opciones:
forma_N   <- "niveles"     # "ln" = log(número de oferentes); "niveles" = número de oferentes
controles <- "municipalidad"   # "original" = tipo de licitación
                               # "municipalidad" = tipo + dummy Municipalidad (1/0)
                               # "sectores" = tipo + dummies de todos los sectores
# =============================================================================

# --- Carpeta del proyecto -------------------------------------------------------
# Este script está en versiones/<carpeta>/: el proyecto está tres niveles arriba.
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
  setwd(dirname(dirname(dirname(normalizePath(ruta_script)))))
}

# Entrada: base limpia que genera codigo/01_limpieza_una_linea.R
base_limpia <- file.path("output", "lic_2025-12_una_linea.rds")
stopifnot(file.exists(base_limpia))
# Salida: carpeta output/ dentro de la carpeta de esta versión
output <- file.path("versiones", "version_dummie_municipalidad_sin_ln", "output")
dir.create(output, showWarnings = FALSE, recursive = TRUE)

# --- 1. Cargar la base limpia -------------------------------------------------
paso3 <- readRDS(base_limpia)

# --- 2. Casos excluidos (igual que 02_analisis1.R) -----------------------------
casos_excluir <- c("4044-43-LE25", "620304-8-LE25", "2180-24-LP25", "591-41-LR25")
paso4 <- paso3 %>% filter(!CodigoExterno %in% casos_excluir)

# --- 3. Variables (igual que 02_analisis1.R) ------------------------------------
paso4 <- paso4 %>%
  mutate(
    razon_original = MontoLineaAdjudica / MontoEstimado,
    # Corrección del IVA: razón exacta de 0,84 = 1/1,19
    MontoAdjudicado_Ajustado = if_else(round(razon_original, 2) == 0.84,
                                       MontoLineaAdjudica * 1.19,
                                       MontoLineaAdjudica),
    razon_ajustada = MontoAdjudicado_Ajustado / MontoEstimado,
    Y_log_razon = log(razon_ajustada),
    log_N = log(NumeroOferentes),
    N = NumeroOferentes,
    Municipalidad = as.integer(sector == "Municipalidades")
  ) %>%
  # Contratos de suministro (razón cercana a 0) y valores extremos
  filter(razon_ajustada > 0.01 & razon_ajustada < 5)

# --- 4. Estadísticas descriptivas ------------------------------------------------
grafico_descriptivo <- ggplot(paso4, aes(x = factor(NumeroOferentes), y = Y_log_razon)) +
  geom_boxplot(fill = "#F05032") +
  labs(x = "Número de Oferentes", y = "Log(Monto Adjudicado / Estimado)",
       title = "Distribución de la Razón de Adjudicación por N° de Oferentes") +
  theme_minimal()
ggsave(file.path(output, "grafico_oferentes_vs_razon.pdf"), grafico_descriptivo,
       width = 8, height = 5)
if (interactive()) print(grafico_descriptivo)

variable_N <- if (forma_N == "ln") "log_N" else "N"
descriptivas <- as.data.frame(paso4[c("Y_log_razon", variable_N, "VisibilidadMonto", "Municipalidad")])
stargazer(descriptivas,
          type = "latex", title = "Estadísticas Descriptivas", summary = TRUE,
          out = file.path(output, "tabla_descriptivas.tex"))

# --- 5. Estimación MCO ----------------------------------------------------------
control <- switch(controles,
                  original      = "factor(Tipo)",
                  municipalidad = "factor(Tipo) + Municipalidad",
                  sectores      = "factor(Tipo) + factor(sector)")
formula_mco <- as.formula(paste("Y_log_razon ~", variable_N, "* VisibilidadMonto +", control))
print(formula_mco)

modelo_mco <- lm(formula_mco, data = paso4)

# Errores estándar robustos a heterocedasticidad (HC1), como en el curso
se_hc1 <- sqrt(diag(vcovHC(modelo_mco, type = "HC1")))

stargazer(modelo_mco, type = "text", se = list(se_hc1),
          title = "Versión dummy municipalidad sin ln", omit = "factor\\(Tipo\\)",
          omit.labels = "Tipo de licitación")
stargazer(modelo_mco, type = "latex", se = list(se_hc1),
          title = "Versión dummy municipalidad sin ln", omit = "factor\\(Tipo\\)",
          omit.labels = "Tipo de licitación",
          notes = "Errores estándar robustos HC1.",
          out = file.path(output, "tabla_mco.tex"))
saveRDS(modelo_mco, file.path(output, "modelo_mco.rds"))
