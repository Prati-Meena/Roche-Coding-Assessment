# Question 1: SDTM Disposition (DS) domain using {sdtm.oak}
# Input : pharmaverseraw::ds_raw, question_1_sdtm/sdtm_ct.csv
# Rules : Subject Disposition annotated CRF (pharmaverseraw)
# Output: question_1_sdtm/ds.csv

library(sdtm.oak)
library(dplyr)

# Controlled terminology (from pharmaverse/examples) ----------------------------
study_ct <- read.csv("question_1_sdtm/sdtm_ct.csv")

# Raw data ----------------------------------------------------------------------
ds_raw <- pharmaverseraw::ds_raw %>%
  mutate(across(where(is.character), ~ na_if(.x, ""))) %>%
  generate_oak_id_vars(pat_var = "PATNUM", raw_src = "ds_raw")

# Topic variable and qualifiers -------------------------------------------------
# If "Other, specify" (OTHERSP) is filled, it replaces the collected reason.
ds <- assign_no_ct(
  raw_dat = ds_raw, raw_var = "IT.DSTERM",
  tgt_var = "TERM_STD", id_vars = oak_id_vars()
) %>%
  assign_no_ct(
    raw_dat = ds_raw, raw_var = "OTHERSP",
    tgt_var = "TERM_OTH", id_vars = oak_id_vars()
  ) %>%
  assign_ct(
    raw_dat = ds_raw, raw_var = "IT.DSDECOD", tgt_var = "DECOD_STD",
    ct_spec = study_ct, ct_clst = "C66727", id_vars = oak_id_vars()
  ) %>%
  assign_ct(
    raw_dat = ds_raw, raw_var = "INSTANCE", tgt_var = "VISIT_CT",
    ct_spec = study_ct, ct_clst = "VISIT", id_vars = oak_id_vars()
  ) %>%
  assign_ct(
    raw_dat = ds_raw, raw_var = "INSTANCE", tgt_var = "VISITNUM_CT",
    ct_spec = study_ct, ct_clst = "VISITNUM", id_vars = oak_id_vars()
  ) %>%
  # Dates
  assign_datetime(
    raw_dat = ds_raw, raw_var = "IT.DSSTDAT", raw_fmt = "m-d-y",
    tgt_var = "DSSTDTC", id_vars = oak_id_vars()
  ) %>%
  assign_datetime(
    raw_dat = ds_raw, raw_var = c("DSDTCOL", "DSTMCOL"),
    raw_fmt = c("m-d-y", "H:M"),
    tgt_var = "DSDTC", id_vars = oak_id_vars()
  )

# Identifiers and derived variables ---------------------------------------------
ds <- ds %>%
  left_join(
    select(ds_raw, all_of(oak_id_vars()), STUDY, PATNUM),
    by = oak_id_vars()
  ) %>%
  mutate(
    STUDYID = STUDY,
    DOMAIN = "DS",
    USUBJID = paste0("01-", PATNUM),
    DSTERM = toupper(coalesce(TERM_OTH, TERM_STD)),
    DSDECOD = toupper(coalesce(TERM_OTH, DECOD_STD)),
    DSCAT = case_when(
      !is.na(TERM_OTH) ~ "OTHER EVENT",
      toupper(DECOD_STD) == "RANDOMIZED" ~ "PROTOCOL MILESTONE",
      TRUE ~ "DISPOSITION EVENT"
    ),
    VISIT = toupper(VISIT_CT)
  )

# VISITNUM: from the codelist first. For visits it does not list, use the study's
# numbering in SDTM VS, then the number inside the visit name ("UNSCHEDULED 6.1").
visits <- pharmaversesdtm::vs %>%
  distinct(VISIT, VISITNUM) %>%
  distinct(VISIT, .keep_all = TRUE) %>%
  rename(VISITNUM_VS = VISITNUM)

ds <- ds %>%
  left_join(visits, by = "VISIT") %>%
  mutate(
    VISITNUM = coalesce(
      suppressWarnings(as.numeric(VISITNUM_CT)),
      VISITNUM_VS,
      suppressWarnings(as.numeric(stringr::str_extract(VISIT, "[0-9]+(\\.[0-9]+)?$")))
    )
  )

# Sequence number and study day -------------------------------------------------
ds <- ds %>%
  derive_seq(tgt_var = "DSSEQ", rec_vars = c("USUBJID", "DSSTDTC", "DSTERM")) %>%
  derive_study_day(
    sdtm_in = .,
    dm_domain = pharmaversesdtm::dm,
    tgdt = "DSSTDTC",
    refdt = "RFSTDTC",
    study_day_var = "DSSTDY"
  ) %>%
  select(STUDYID, DOMAIN, USUBJID, DSSEQ, DSTERM, DSDECOD, DSCAT,
         VISITNUM, VISIT, DSDTC, DSSTDTC, DSSTDY) %>%
  arrange(USUBJID, DSSEQ)

# Checks (printed to the log) ---------------------------------------------------
stopifnot(nrow(ds) == nrow(ds_raw), !anyDuplicated(ds[c("USUBJID", "DSSEQ")]))

message("DSDECOD values not found in the codelist:")
print(setdiff(ds$DSDECOD[ds$DSCAT == "DISPOSITION EVENT"], study_ct$term_value))
message("Visits without a VISITNUM:")
print(unique(ds$VISIT[is.na(ds$VISITNUM)]))
message("Rows with no DSSTDTC: ", sum(is.na(ds$DSSTDTC)), "; no DSDTC: ", sum(is.na(ds$DSDTC)))
message("Subjects not found in DM:")
print(setdiff(ds$USUBJID, pharmaversesdtm::dm$USUBJID))
print(count(ds, DSCAT, DSDECOD))

write.csv(ds, "question_1_sdtm/ds.csv", row.names = FALSE, na = "")
