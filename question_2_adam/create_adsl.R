# Question 2: ADaM ADSL using {admiral}
# Input : pharmaversesdtm dm, vs, ex, ds, ae
# Output: question_2_adam/adsl.csv

library(admiral)
library(dplyr)
library(stringr)
library(lubridate)

dm <- convert_blanks_to_na(pharmaversesdtm::dm)
vs <- convert_blanks_to_na(pharmaversesdtm::vs)
ex <- convert_blanks_to_na(pharmaversesdtm::ex)
ds <- convert_blanks_to_na(pharmaversesdtm::ds)
ae <- convert_blanks_to_na(pharmaversesdtm::ae)

# DM is the basis of ADSL
adsl <- dm %>%
  select(-DOMAIN)

# Age groups and randomised flag ------------------------------------------------
adsl <- adsl %>%
  mutate(
    AGEGR9 = case_when(
      AGE < 18 ~ "<18",
      AGE <= 50 ~ "18 - 50",
      AGE > 50 ~ ">50"
    ),
    AGEGR9N = case_when(
      AGE < 18 ~ 1,
      AGE <= 50 ~ 2,
      AGE > 50 ~ 3
    ),
    ITTFL = if_else(!is.na(ARM), "Y", "N")
  )

# Treatment start and end -------------------------------------------------------
# highest_imputation = "h": time parts may be imputed, date parts never are.
# ignore_seconds_flag = TRUE: no flag when only seconds were imputed.
ex_ext <- ex %>%
  derive_vars_dtm(
    new_vars_prefix = "EXST", dtc = EXSTDTC,
    highest_imputation = "h", time_imputation = "first",
    ignore_seconds_flag = TRUE
  ) %>%
  derive_vars_dtm(
    new_vars_prefix = "EXEN", dtc = EXENDTC,
    highest_imputation = "h", time_imputation = "last",
    ignore_seconds_flag = TRUE
  )

# Valid dose: dose > 0, or a zero dose of placebo
valid_dose <- exprs((EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))))[[1]]

adsl <- adsl %>%
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add = !!valid_dose & !is.na(EXSTDTM),
    new_vars = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
    order = exprs(EXSTDTM, EXSEQ),
    mode = "first",
    by_vars = exprs(STUDYID, USUBJID)
  ) %>%
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add = !!valid_dose & !is.na(EXENDTM),
    new_vars = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
    order = exprs(EXENDTM, EXSEQ),
    mode = "last",
    by_vars = exprs(STUDYID, USUBJID)
  )

# Last known alive date ---------------------------------------------------------
# convert_dtc_to_dt() returns NA for partial dates, so only complete dates count.
adsl <- adsl %>%
  derive_vars_extreme_event(
    by_vars = exprs(STUDYID, USUBJID),
    events = list(
      event(
        dataset_name = "vs",
        order = exprs(VSDTC, VSSEQ),
        condition = !is.na(convert_dtc_to_dt(VSDTC)) &
          !(is.na(VSSTRESN) & is.na(VSSTRESC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(VSDTC), seq = VSSEQ)
      ),
      event(
        dataset_name = "ae",
        order = exprs(AESTDTC, AESEQ),
        condition = !is.na(convert_dtc_to_dt(AESTDTC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(AESTDTC), seq = AESEQ)
      ),
      event(
        dataset_name = "ds",
        order = exprs(DSSTDTC, DSSEQ),
        condition = !is.na(convert_dtc_to_dt(DSSTDTC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(DSSTDTC), seq = DSSEQ)
      ),
      event(
        dataset_name = "adsl",
        condition = !is.na(TRTEDTM),
        set_values_to = exprs(LSTAVLDT = as_date(TRTEDTM), seq = 0)
      )
    ),
    source_datasets = list(vs = vs, ae = ae, ds = ds, adsl = adsl),
    tmp_event_nr_var = event_nr,
    order = exprs(LSTAVLDT, seq, event_nr),
    mode = "last",
    new_vars = exprs(LSTAVLDT)
  )

# Checks (printed to the log) ---------------------------------------------------
stopifnot(nrow(adsl) == nrow(dm), !anyDuplicated(adsl$USUBJID))

print(count(adsl, AGEGR9, AGEGR9N))
print(count(adsl, ARM, ITTFL))
print(count(adsl, TRTSTMF))
print(summary(adsl$LSTAVLDT))

write.csv(adsl, "question_2_adam/adsl.csv", row.names = FALSE, na = "")
