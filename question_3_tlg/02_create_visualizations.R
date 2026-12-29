# Question 3.2: Adverse event plots
# Output: plot_1_ae_severity.png, plot_2_top10_ae.png

library(dplyr)
library(ggplot2)

adae <- pharmaverseadam::adae

# Plot 1: severity by arm. Counts AE records, as in the sample output -----------
p1 <- adae %>%
  mutate(AESEV = factor(AESEV, levels = c("MILD", "MODERATE", "SEVERE"))) %>%
  ggplot(aes(x = ACTARM, fill = AESEV)) +
  geom_bar() +
  labs(title = "AE severity distribution by treatment",
       x = "Treatment Arm", y = "Count of AEs", fill = "Severity/Intensity")

ggsave("question_3_tlg/plot_1_ae_severity.png", p1, width = 8, height = 5, dpi = 300)

# Plot 2: ten most frequent AEs with exact (Clopper-Pearson) 95% CI -------------
# Denominator: subjects with at least one AE, to match the sample output.
n_subjects <- n_distinct(adae$USUBJID)

top10 <- adae %>%
  distinct(USUBJID, AETERM) %>%
  count(AETERM, name = "n") %>%
  slice_max(n, n = 10, with_ties = FALSE) %>%
  rowwise() %>%
  mutate(
    pct = n / n_subjects,
    lower = binom.test(n, n_subjects)$conf.int[1],
    upper = binom.test(n, n_subjects)$conf.int[2]
  ) %>%
  ungroup()

print(top10)

p2 <- ggplot(top10, aes(x = pct, y = reorder(AETERM, pct))) +
  geom_errorbar(aes(xmin = lower, xmax = upper), width = 0.3, orientation = "y") +
  geom_point(size = 2.5) +
  scale_x_continuous(labels = function(x) paste0(round(100 * x), "%")) +
  labs(title = "Top 10 Most Frequent Adverse Events",
       subtitle = sprintf("n = %d subjects; 95%% Clopper-Pearson CIs", n_subjects),
       x = "Percentage of Patients (%)", y = NULL)

ggsave("question_3_tlg/plot_2_top10_ae.png", p2, width = 8, height = 5, dpi = 300)
