"""Optional LLM fallback for constructs sqlglot cannot translate and for fixing dbt errors.

Disabled unless llm.provider and llm.api_key are configured. Uses plain HTTPS (no SDK dependency).
"""
from __future__ import annotations

import json
import re
import urllib.request

from .config import LLMConfig

SYSTEM = ("You are a senior data engineer migrating Amazon Redshift SQL to Databricks SQL inside a dbt-databricks "
          "project. Keep Jinja ({{ ref() }}, {{ source() }}, {{ config() }}, macros) intact. Reply with the complete "
          "corrected file in one ```sql block and nothing else.")


class LLMClient:
    def __init__(self, cfg: LLMConfig):
        self.cfg = cfg

    @property
    def enabled(self) -> bool:
        return self.cfg.enabled

    def _post(self, url: str, payload: dict, headers: dict) -> dict:
        req = urllib.request.Request(url, data=json.dumps(payload).encode(), headers={
            "content-type": "application/json", **headers})
        with urllib.request.urlopen(req, timeout=120) as r:  # noqa: S310 - fixed https endpoints
            return json.loads(r.read())

    def complete(self, prompt: str) -> str:
        if self.cfg.provider == "anthropic":
            data = self._post("https://api.anthropic.com/v1/messages",
                              {"model": self.cfg.model or "claude-sonnet-4-5", "max_tokens": 8000, "system": SYSTEM,
                               "messages": [{"role": "user", "content": prompt}]},
                              {"x-api-key": self.cfg.api_key, "anthropic-version": "2023-06-01"})
            text = "".join(b.get("text", "") for b in data.get("content", []))
        elif self.cfg.provider == "openai":
            data = self._post("https://api.openai.com/v1/chat/completions",
                              {"model": self.cfg.model or "gpt-4.1", "messages": [
                                  {"role": "system", "content": SYSTEM}, {"role": "user", "content": prompt}]},
                              {"authorization": f"Bearer {self.cfg.api_key}"})
            text = data["choices"][0]["message"]["content"]
        else:
            raise ValueError(f"unsupported LLM provider: {self.cfg.provider}")
        m = re.search(r"```(?:sql|jinja)?\s*\n(.*?)```", text, re.S)
        return (m.group(1) if m else text).strip() + "\n"

    def fix_file(self, path: str, content: str, error: str) -> str:
        return self.complete(f"dbt reported this error for `{path}`:\n\n{error}\n\nCurrent file:\n```sql\n{content}\n```")

    def translate(self, redshift_sql: str, issues: list[str]) -> str:
        return self.complete("Translate this Redshift SQL to a Databricks SQL SELECT for a dbt model. Problems found by "
                             f"the rule-based translator: {'; '.join(issues)}\n```sql\n{redshift_sql}\n```")
