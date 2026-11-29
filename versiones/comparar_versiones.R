library(stargazer)
library(sandwich)

# =============================================================================
# Trabajo MAE - Corre las 6 versiones y las compara en una sola tabla
# Salida: versiones/comparacion_versiones.tex (y la tabla en la consola)
# =============================================================================

# --- Carpeta del proyecto -------------------------------------------------------
# Este script está en versiones/: el proyecto está dos niveles arriba.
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
raiz <- getwd()

versiones <- c("version_original_con_ln",
               "version_original_sin_ln",
               "version_dummie_municipalidad_con_ln",
               "version_dummie_municipalidad_sin_ln",
               "version_dummie_sectores_con_ln",
               "version_dummie_sectores_sin_ln")

# --- Correr cada versión --------------------------------------------------------
for (v in versiones) {
  cat("\n=====", v, "=====\n")
  source(file.path(raiz, "versiones", v, paste0(v, ".R")), local = new.env())
  setwd(raiz)
}

# --- Tabla comparativa ----------------------------------------------------------
modelos <- lapply(versiones, function(v)
  readRDS(file.path("versiones", v, "output", "modelo_mco.rds")))
errores <- lapply(modelos, function(m) sqrt(diag(vcovHC(m, type = "HC1"))))
# Encabezados: arriba el control de sector (2 columnas cada uno);
# abajo cómo entra el número de oferentes (se agrega más abajo en el LaTeX)
grupos <- c("Sin control de sector", "Dummy municipalidad", "Dummies de todos los sectores")
forma_N <- c("log(N)", "N en niveles", "log(N)", "N en niveles", "log(N)", "N en niveles")

# Nombres de las variables, en el orden en que aparecen en la tabla
etiquetas <- c("log(N° de oferentes)",
               "N° de oferentes",
               "Monto estimado visible (1/0)",
               "Municipalidad (1/0)",
               "log(N° de oferentes) $\\times$ Monto visible",
               "N° de oferentes $\\times$ Monto visible",
               "Constante")

titulo_dep <- "Variable dependiente: log(monto adjudicado / monto estimado)"
omitidas   <- c("factor\\(Tipo\\)", "factor\\(sector\\)")
nombres_om <- c("Control por tipo de licitación", "Dummies de sector")
notas <- c("Errores estándar robustos HC1 entre paréntesis. $^{*}$p$<$0,1; $^{**}$p$<$0,05; $^{***}$p$<$0,01.",
           "N = número de oferentes. Columnas 3 a 6: 3.429 obs., sin las 144 licitaciones que no tienen sector.")

# Tabla en la consola
stargazer(modelos, type = "text", se = errores,
          column.labels = grupos, column.separate = c(2, 2, 2),
          dep.var.caption = titulo_dep, dep.var.labels.include = FALSE,
          covariate.labels = gsub("\\$\\\\times\\$", "x", etiquetas),
          add.lines = list(c("Número de oferentes", forma_N)),
          omit = omitidas, omit.labels = nombres_om, omit.yes.no = c("Sí", "No"),
          omit.stat = c("ser", "f"))

# Tabla en LaTeX (solo la tabla, para pegarla en el informe con \input{})
tabla <- capture.output(
  stargazer(modelos, type = "latex", se = errores, header = FALSE,
            title = "Efecto del número de oferentes: comparación de versiones",
            label = "tab:versiones",
            column.labels = grupos, column.separate = c(2, 2, 2),
            dep.var.caption = titulo_dep, dep.var.labels.include = FALSE,
            covariate.labels = etiquetas,
            omit = omitidas, omit.labels = nombres_om, omit.yes.no = c("Sí", "No"),
            omit.stat = c("ser", "f"),          # sin filas muy anchas
            notes.label = "Notas:", notes.align = "l", notes.append = FALSE,
            notes = notas)
)
# Segunda fila de encabezado: cómo entra el número de oferentes
fila_N <- paste0(" & ", paste(forma_N, collapse = " & "), " \\\\ ")
i <- grep("& \\(1\\) & \\(2\\)", tabla)[1]
tabla <- append(tabla, fila_N, after = i - 1)
# Traducir lo que stargazer deja en inglés
tabla <- gsub("Observations", "Observaciones", tabla, fixed = TRUE)
tabla <- gsub("Adjusted R$^{2}$", "R$^{2}$ ajustado", tabla, fixed = TRUE)
# Ajustar el ancho de la tabla a la página
tabla <- sub("^\\\\begin\\{tabular\\}(.*)$", "\\\\resizebox{\\\\textwidth}{!}{\\\\begin{tabular}\\1", tabla)
tabla <- sub("^\\\\end\\{tabular\\}(.*)$", "\\\\end{tabular}}", tabla)
writeLines(tabla, file.path("versiones", "comparacion_versiones_tabla.tex"), useBytes = TRUE)

# Documento completo, listo para abrir y compilar en TeXstudio
documento <- c(
  "\\documentclass[11pt]{article}",
  "\\usepackage[utf8]{inputenc}",
  "\\usepackage[T1]{fontenc}",
  "\\usepackage{lmodern}",
  "\\usepackage[spanish,es-noquoting]{babel}",
  "\\usepackage[landscape,margin=2cm]{geometry}",
  "\\usepackage{graphicx}",
  "\\begin{document}",
  "\\input{comparacion_versiones_tabla.tex}",
  "\\end{document}"
)
writeLines(documento, file.path("versiones", "comparacion_versiones.tex"), useBytes = TRUE)

# Compilar a PDF si hay LaTeX instalado
if (nzchar(Sys.which("pdflatex"))) {
  dir_actual <- setwd("versiones")
  system2("pdflatex", c("-interaction=nonstopmode", "comparacion_versiones.tex"),
          stdout = FALSE, stderr = FALSE)
  unlink(c("comparacion_versiones.aux", "comparacion_versiones.log"))
  setwd(dir_actual)
  cat("PDF generado: versiones/comparacion_versiones.pdf\n")
}
