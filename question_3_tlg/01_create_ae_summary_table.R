# Question 3.1: Treatment-emergent adverse events by SOC and preferred term
# Output: question_3_tlg/ae_summary_table.html

library(dplyr)
library(gtsummary)

# Safety population: screen failures were never treated
adsl <- pharmaverseadam::adsl %>%
  filter(ACTARM != "Screen Failure")

adae <- pharmaverseadam::adae %>%
  filter(TRTEMFL == "Y", USUBJID %in% adsl$USUBJID)

# Each subject counts once per term; percentages use all subjects in the arm
ae_table <- adae %>%
  tbl_hierarchical(
    variables = c(AESOC, AETERM),
    by = ACTARM,
    id = USUBJID,
    denominator = adsl,
    overall_row = TRUE,
    label = list(
      ..ard_hierarchical_overall.. ~ "Treatment Emergent AEs",
      AESOC ~ "Primary System Organ Class",
      AETERM ~ "Reported Term for the Adverse Event"
    )
  ) %>%
  add_overall(last = TRUE, col_label = "**Total**  \nN = {N}") %>%
  sort_hierarchical()

ae_table %>%
  as_gt() %>%
  gt::gtsave("question_3_tlg/ae_summary_table.html")

message("Table saved.")
