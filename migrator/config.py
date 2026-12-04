"""Migration configuration (migrator.yml). `${VAR}` / `${VAR:-default}` are expanded from the environment."""
from __future__ import annotations

import os
import re
from dataclasses import dataclass, field
from pathlib import Path

import yaml

_ENV = re.compile(r"\$\{([A-Z0-9_]+)(?::-([^}]*))?\}")


def _expand(value):
    if isinstance(value, str):
        return _ENV.sub(lambda m: os.environ.get(m.group(1), m.group(2) or ""), value)
    if isinstance(value, dict):
        return {k: _expand(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_expand(v) for v in value]
    return value


@dataclass
class RedshiftConfig:
    host: str = ""
    port: int = 5439
    database: str = ""
    user: str = ""
    password: str = ""
    iam_role: str = ""

    @property
    def configured(self) -> bool:
        return bool(self.host and self.user and self.password)


@dataclass
class DatabricksConfig:
    host: str = ""
    token: str = ""
    http_path: str = ""
    warehouse_id: str = ""
    catalog: str = "main"
    timezone: str = "UTC"

    @property
    def configured(self) -> bool:
        return bool(self.host and self.token and self.http_path)


@dataclass
class S3Config:
    migration_bucket: str = ""          # one-off historical UNLOAD target
    landing_bucket: str = ""            # daily source-system drops (Redshift COPY sources)
    export_bucket: str = ""             # downstream extracts (Redshift UNLOAD targets)
    prefix_overrides: dict[str, str] = field(default_factory=dict)  # table -> landing prefix (manifest loads)


@dataclass
class LLMConfig:
    provider: str = ""                  # "", "openai" or "anthropic"
    model: str = ""
    api_key: str = ""
    max_fix_attempts: int = 3

    @property
    def enabled(self) -> bool:
        return bool(self.provider and self.api_key)


@dataclass
class Config:
    source_dir: Path
    output_dir: Path
    project_name: str = "redshift_migration"
    layers: list[str] = field(default_factory=lambda: ["ingestion", "integration", "insights"])
    super_as_variant: bool = False
    notify_email: str = ""
    redshift: RedshiftConfig = field(default_factory=RedshiftConfig)
    databricks: DatabricksConfig = field(default_factory=DatabricksConfig)
    s3: S3Config = field(default_factory=S3Config)
    llm: LLMConfig = field(default_factory=LLMConfig)

    @property
    def source_layer(self) -> str:
        return self.layers[0]

    @classmethod
    def load(cls, path: str | Path) -> "Config":
        path = Path(path)
        raw = _expand(yaml.safe_load(path.read_text()) or {})
        base = path.parent
        resolve = lambda p: (base / p).resolve() if not Path(p).is_absolute() else Path(p)  # noqa: E731
        return cls(
            source_dir=resolve(raw["source_dir"]),
            output_dir=resolve(raw.get("output_dir", "databricks_project")),
            project_name=raw.get("project_name", "redshift_migration"),
            layers=raw.get("layers", ["ingestion", "integration", "insights"]),
            super_as_variant=raw.get("super_as_variant", False),
            notify_email=raw.get("notify_email", ""),
            redshift=RedshiftConfig(**raw.get("redshift", {})),
            databricks=DatabricksConfig(**raw.get("databricks", {})),
            s3=S3Config(**raw.get("s3", {})),
            llm=LLMConfig(**raw.get("llm", {})),
        )
