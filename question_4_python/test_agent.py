"""Run three example queries: python test_agent.py"""
from pathlib import Path

import pandas as pd

from clinical_agent import ClinicalTrialDataAgent

agent = ClinicalTrialDataAgent(pd.read_csv(Path(__file__).parent / "adae.csv"))
print("LLM in use:", agent.llm.__name__)

for question in [
    "Give me the subjects who had adverse events of Moderate severity",
    "Which subjects had headache",
    "Show subjects with cardiac problems",
]:
    result = agent.ask(question)
    print(f"\nQuestion: {question}")
    print("Parsed  :", result["parsed"])
    print("Subjects:", result["count"])
    print("IDs     :", ", ".join(result["subject_ids"]))
