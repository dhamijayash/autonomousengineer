"""Collects per-object findings and renders the migration report."""
from __future__ import annotations

import json
from collections import Counter
from dataclasses import asdict, dataclass, field
from pathlib import Path

LEVELS = ("info", "warning", "needs_review", "error")


@dataclass
class Finding:
    object: str
    stage: str
    level: str
    message: str


@dataclass
class Report:
    findings: list[Finding] = field(default_factory=list)
    artefacts: dict[str, str] = field(default_factory=dict)     # source object -> generated artefact
    stats: dict[str, dict] = field(default_factory=dict)

    def add(self, obj: str, stage: str, level: str, message: str) -> None:
        assert level in LEVELS, level
        f = Finding(obj, stage, level, message)
        if f not in self.findings:
            self.findings.append(f)

    def map(self, source: str, target: str) -> None:
        self.artefacts[source] = target

    def counts(self) -> Counter:
        return Counter(f.level for f in self.findings)

    def blocking(self) -> list[Finding]:
        return [f for f in self.findings if f.level in ("needs_review", "error")]

    def write(self, out_dir: Path, inventory_summary: dict | None = None, stem: str = "migration_report") -> Path:
        out_dir.mkdir(parents=True, exist_ok=True)
        (out_dir / f"{stem}.json").write_text(json.dumps(
            {"inventory": inventory_summary, "stats": self.stats, "artefacts": self.artefacts,
             "findings": [asdict(f) for f in self.findings]}, indent=2, sort_keys=True) + "\n")
        lines = ["# Redshift -> Databricks migration report", ""]
        if inventory_summary:
            lines += ["## Inventory", "", "| Object type | Count |", "|---|---|"]
            lines += [f"| {k} | {v} |" for k, v in inventory_summary.items()] + [""]
        for stage, st in self.stats.items():
            lines += [f"## {stage}", "", "| Metric | Value |", "|---|---|"]
            lines += [f"| {k} | {v} |" for k, v in st.items()] + [""]
        c = self.counts()
        lines += ["## Findings", "", " | ".join(f"{lvl}: {c.get(lvl, 0)}" for lvl in LEVELS), ""]
        for lvl in reversed(LEVELS):
            items = [f for f in self.findings if f.level == lvl]
            if items:
                lines += [f"### {lvl} ({len(items)})", "", "| Object | Stage | Detail |", "|---|---|---|"]
                lines += [f"| `{f.object}` | {f.stage} | {f.message.replace('|', '/')} |" for f in items] + [""]
        lines += ["## Artefact map", "", "| Redshift object | Databricks artefact |", "|---|---|"]
        lines += [f"| `{k}` | `{v}` |" for k, v in sorted(self.artefacts.items())] + [""]
        path = out_dir / f"{stem}.md"
        path.write_text("\n".join(lines))
        return path
