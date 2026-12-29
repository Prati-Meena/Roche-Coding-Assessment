# Analytical Data Science Programmer Coding Assessment

| Folder | Contents |
|---|---|
| `question_1_sdtm/` | SDTM DS domain with {sdtm.oak}: script, `ds.csv`, log |
| `question_2_adam/` | ADSL with {admiral}: script, `adsl.csv`, log |
| `question_3_tlg/` | TEAE table with {gtsummary} and two {ggplot2} plots, with logs |
| `question_4_python/` | LLM agent that turns a question into a pandas filter |

## How to run
From the repository root, in R 4.2 or above:

```r
source("install_packages.R")
source("run_all.R")
source("question_4_python/export_ae.R")
```

Then, for Question 4:

```bash
pip install -r question_4_python/requirements.txt
python question_4_python/test_agent.py > question_4_python/test_agent.log
```

Set `OPENAI_API_KEY` to use a real model. Without it, an offline mock is used.

## Choices and assumptions
- **DS:** when "Other, specify" is filled, it populates DSTERM and DSDECOD, and DSCAT is `OTHER EVENT`. Randomisation is a `PROTOCOL MILESTONE`.
- **DS:** DSTERM and DSDECOD are upper case. VISIT and VISITNUM come from `sdtm_ct.csv`, with a fallback for visits it does not list.
- **ADSL:** ITTFL follows the specification literally (ARM populated). Screen failures with a populated ARM are therefore flagged `Y`. In a real study I would raise this with the statistician.
- **TEAE table:** screen failures are excluded from the denominators.
- **Top 10 plot:** the denominator is subjects with at least one AE, to match the sample output. Using the whole safety population would give lower percentages.
- **Agent:** model output is checked against the schema before it touches the data. The offline mock is keyword-based and only demonstrates the flow.
