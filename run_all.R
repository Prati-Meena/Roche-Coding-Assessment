# Run from the repository root: source("run_all.R")
# Each script runs in a fresh R session and writes its own log next to it.
scripts <- c(
  "question_1_sdtm/01_create_ds_domain.R",
  "question_2_adam/create_adsl.R",
  "question_3_tlg/01_create_ae_summary_table.R",
  "question_3_tlg/02_create_visualizations.R"
)

for (script in scripts) {
  log_file <- sub("\\.R$", ".log", script)
  status <- system2(
    file.path(R.home("bin"), "Rscript"),
    c("-e", shQuote(sprintf("source('%s', echo = TRUE, max.deparse.length = Inf); sessionInfo()", script))),
    stdout = log_file, stderr = log_file
  )
  message(if (status == 0) "OK      " else "FAILED  ", script, "  (see ", log_file, ")")
}
