"""Question 4: turn a free-text safety question into a pandas filter.

Flow: prompt -> LLM -> JSON -> validate -> pandas filter.
With OPENAI_API_KEY set, the LLM is OpenAI through LangChain.
Without a key, a small offline mock stands in so the flow can still be run.
"""
import json
import os
import re

import pandas as pd

SCHEMA = {
    "AESEV": "Severity or intensity of the event. Values: MILD, MODERATE, SEVERE.",
    "AETERM": "The specific condition reported, e.g. HEADACHE, NAUSEA.",
    "AESOC": "Body system (system organ class), e.g. CARDIAC DISORDERS, "
             "SKIN AND SUBCUTANEOUS TISSUE DISORDERS.",
}

PROMPT = """You map a clinical safety reviewer's question to one column of an adverse event dataset.

Columns:
{schema}

Reply with JSON only: {{"target_column": "<column>", "filter_value": "<value to search for, upper case>"}}

Question: {question}"""


def openai_llm(prompt: str) -> str:
    from langchain_openai import ChatOpenAI

    llm = ChatOpenAI(
        model=os.getenv("OPENAI_MODEL", "gpt-4o-mini"),
        temperature=0,
        model_kwargs={"response_format": {"type": "json_object"}},
    )
    return llm.invoke(prompt).content


def mock_llm(prompt: str) -> str:
    """Offline stand-in for the LLM. It only understands simple phrasings."""
    question = prompt.rsplit("Question:", 1)[1].strip().lower()

    severity = re.search(r"\b(mild|moderate|severe)\b", question)
    body_system = re.search(r"\b(cardiac|skin|nervous|gastrointestinal|psychiatric)\b", question)

    if severity:
        column, value = "AESEV", severity.group(1)
    elif body_system:
        column, value = "AESOC", body_system.group(1)
    else:
        term = re.search(r"(?:had|with|of|experienced)\s+([a-z ]+?)\W*$", question)
        if not term:
            raise ValueError("The offline mock cannot read this question. Set OPENAI_API_KEY.")
        column, value = "AETERM", term.group(1)

    return json.dumps({"target_column": column, "filter_value": value.upper()})


class ClinicalTrialDataAgent:
    def __init__(self, ae: pd.DataFrame, llm=None):
        self.ae = ae
        self.llm = llm or (openai_llm if os.getenv("OPENAI_API_KEY") else mock_llm)

    def parse(self, question: str) -> dict:
        schema = "\n".join(f"- {col}: {desc}" for col, desc in SCHEMA.items())
        reply = self.llm(PROMPT.format(schema=schema, question=question))
        parsed = json.loads(reply)
        # Never trust model output blindly
        if parsed.get("target_column") not in SCHEMA:
            raise ValueError(f"Unknown column in model output: {parsed}")
        if not str(parsed.get("filter_value", "")).strip():
            raise ValueError(f"Empty filter value in model output: {parsed}")
        return parsed

    def execute(self, parsed: dict) -> dict:
        column = parsed["target_column"]
        value = str(parsed["filter_value"]).strip()
        matches = self.ae[column].fillna("").str.contains(value, case=False, regex=False)
        ids = sorted(self.ae.loc[matches, "USUBJID"].unique().tolist())
        return {"count": len(ids), "subject_ids": ids}

    def ask(self, question: str) -> dict:
        parsed = self.parse(question)
        return {"question": question, "parsed": parsed, **self.execute(parsed)}
