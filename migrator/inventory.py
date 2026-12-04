"""Discovery: builds an inventory of a Redshift codebase from SQL files and Control-M definitions.

Works from files only (DDL, views, procedures, UDFs, COPY / UNLOAD / load scripts, Control-M JSON),
so the same code path serves a synthetic estate or a dump of a live cluster (see `redshift_dump`).
"""
from __future__ import annotations

import json
import re
from dataclasses import asdict, dataclass, field
from pathlib import Path

import sqlglot
from sqlglot import exp

_DISTKEY = re.compile(r"\bDISTKEY\s*\(\s*(\w+)\s*\)", re.I)
_DISTSTYLE = re.compile(r"\bDISTSTYLE\s+(\w+)", re.I)
_SORTKEY = re.compile(r"\b(?:COMPOUND\s+|INTERLEAVED\s+)?SORTKEY\s*\(([^)]*)\)", re.I)
_COMMENT = re.compile(r"COMMENT\s+ON\s+TABLE\s+[\w.]+\s+IS\s+'((?:[^']|'')*)'", re.I)
_CREATE_TABLE = re.compile(r"CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?([\w.]+)\s*\((.*?)\)\s*(?:DISTSTYLE|DISTKEY|"
                           r"COMPOUND|INTERLEAVED|SORTKEY|BACKUP|;)", re.I | re.S)
_VIEW = re.compile(r"CREATE\s+(?:OR\s+REPLACE\s+)?VIEW\s+([\w.]+)\s+AS\b", re.I)
_PROC = re.compile(r"CREATE\s+(?:OR\s+REPLACE\s+)?PROCEDURE\s+([\w.]+)\s*\((.*?)\)\s*AS\s*\$\$(.*?)\$\$\s*LANGUAGE\s+plpgsql\s*;",
                   re.I | re.S)
_FUNC = re.compile(r"CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+([\w.]+)\s*\((.*?)\)\s*RETURNS\s+([\w() ,]+?)\s+"
                   r"(?:STABLE|VOLATILE|IMMUTABLE)\s+AS\s*\$\$(.*?)\$\$\s*LANGUAGE\s+(\w+)", re.I | re.S)
_COPY = re.compile(r"\bCOPY\s+(\w+)\s+FROM\s+'([^']+)'(.*?);", re.I | re.S)
_INSERT_SELECT = re.compile(r"INSERT\s+INTO\s+([\w.]+)\s*\(([^)]*)\)\s*SELECT\s+(.*?)\s+FROM\s+([\w.]+)(.*?);", re.I | re.S)
_UNLOAD = re.compile(r"UNLOAD\s*\(\s*'((?:[^']|'')*)'\s*\)\s*TO\s+'([^']+)'(.*?);", re.I | re.S)
_CALL = re.compile(r"\bCALL\s+([\w.]+)\s*\(", re.I)
_DELETE = re.compile(r"DELETE\s+FROM\s+([\w.]+)\s*(?:WHERE\s+(\w+)\s+IN\s*\(\s*SELECT\s+DISTINCT\s+\w+\s+FROM\s+([\w.]+))?", re.I)
_SCRIPT_ARG = re.compile(r"\s-f\s+(\S+)")
_OBJECT_ARG = re.compile(r"\s-o\s+(\S+)")


@dataclass
class Column:
    name: str
    type: str
    identity: bool = False
    not_null: bool = False


@dataclass
class Table:
    schema: str
    name: str
    columns: list[Column]
    file: str
    diststyle: str | None = None
    distkey: str | None = None
    sortkey: list[str] = field(default_factory=list)
    comment: str | None = None

    @property
    def fqn(self) -> str:
        return f"{self.schema}.{self.name}"


@dataclass
class View:
    schema: str
    name: str
    sql: str
    file: str
    refs: list[str]

    @property
    def fqn(self) -> str:
        return f"{self.schema}.{self.name}"


@dataclass
class Procedure:
    schema: str
    name: str
    params: str
    body: str
    file: str
    writes: list[str]
    reads: list[str]

    @property
    def fqn(self) -> str:
        return f"{self.schema}.{self.name}"


@dataclass
class Function:
    schema: str
    name: str
    arg_types: list[str]
    returns: str
    body: str
    language: str
    file: str

    @property
    def fqn(self) -> str:
        return f"{self.schema}.{self.name}"


@dataclass
class CopyScript:
    target: str
    source_uri: str
    file_format: str
    options: str
    manifest: bool
    jsonpaths: str | None
    columns: list[str]
    file: str


@dataclass
class UnloadScript:
    source: str
    query: str
    target_uri: str
    file_format: str
    partition_by: list[str]
    options: str
    file: str


@dataclass
class LoadScript:
    target: str
    kind: str                 # procedure | full_refresh | delete_insert
    file: str
    procedure: str | None = None
    view: str | None = None
    key: str | None = None


@dataclass
class Job:
    name: str
    folder: str
    command: str
    script: str | None
    object: str | None
    upstream: list[str]
    description: str = ""
    rerun_times: int = 0
    rerun_every_minutes: int = 0
    notify: list[str] = field(default_factory=list)


@dataclass
class Schedule:
    week_days: list[str]
    from_time: str


@dataclass
class Inventory:
    source_dir: str
    tables: dict[str, Table] = field(default_factory=dict)
    views: dict[str, View] = field(default_factory=dict)
    procedures: dict[str, Procedure] = field(default_factory=dict)
    functions: dict[str, Function] = field(default_factory=dict)
    copies: dict[str, CopyScript] = field(default_factory=dict)
    unloads: dict[str, UnloadScript] = field(default_factory=dict)
    loads: dict[str, LoadScript] = field(default_factory=dict)
    jobs: dict[str, Job] = field(default_factory=dict)
    schedule: Schedule | None = None
    issues: list[str] = field(default_factory=list)

    # ------------------------------------------------------------------ queries
    def layer_of(self, fqn: str, layers: list[str]) -> str | None:
        schema = fqn.split(".")[0]
        return next((l for l in layers if schema == l or schema.startswith(l + "_")), None)

    def subdomain_of(self, fqn: str, layers: list[str]) -> str:
        schema = fqn.split(".")[0]
        layer = self.layer_of(fqn, layers)
        return schema[len(layer) + 1:] if layer and schema != layer else "shared"

    def view_for(self, table_fqn: str) -> View | None:
        load = self.loads.get(table_fqn)
        if load and load.view:
            return self.views.get(load.view)
        if load and load.procedure and load.procedure in self.procedures:
            for r in self.procedures[load.procedure].reads:
                if r in self.views:
                    return self.views[r]
        schema, name = table_fqn.split(".")
        return self.views.get(f"{schema}.v_{name}")

    def summary(self) -> dict[str, int]:
        return {k: len(getattr(self, k)) for k in
                ("tables", "views", "procedures", "functions", "copies", "unloads", "loads", "jobs")}

    def to_json(self) -> str:
        return json.dumps(asdict(self), indent=2, sort_keys=True)

    # ------------------------------------------------------------------ build
    @classmethod
    def from_dir(cls, source_dir: Path) -> "Inventory":
        inv = cls(source_dir=str(source_dir))
        files = sorted(p for p in source_dir.rglob("*.sql"))
        for p in files:
            text = p.read_text()
            rel = str(p.relative_to(source_dir))
            try:
                inv._ingest(text, rel)
            except Exception as e:  # keep discovering; surfaced in report
                inv.issues.append(f"{rel}: {e}")
        for p in sorted(source_dir.rglob("*.json")):
            data = json.loads(p.read_text())
            if any(isinstance(v, dict) and v.get("Type") == "Folder" for v in data.values()):
                inv._ingest_controlm(data)
        inv._resolve_job_upstream()
        return inv

    def _ingest(self, text: str, rel: str) -> None:
        if _PROC.search(text):
            for m in _PROC.finditer(text):
                self._add_procedure(m, rel)
            return
        if _FUNC.search(text):
            for m in _FUNC.finditer(text):
                schema, name = m.group(1).split(".")
                args = [a.strip() for a in m.group(2).split(",") if a.strip()] if m.group(2).strip() else []
                self.functions[m.group(1)] = Function(schema, name, _split_types(m.group(2)), m.group(3).strip(),
                                                      m.group(4).strip(), m.group(5).lower(), rel)
            return
        if re.search(r"^\s*UNLOAD\s*\(", text, re.I | re.M):
            for m in _UNLOAD.finditer(text):
                self._add_unload(m, rel)
            return
        if re.search(r"^\s*COPY\s+\w+", text, re.I | re.M):
            self._add_copy(text, rel)
            return
        if _VIEW.search(text):
            self._add_view(text, rel)
            return
        if _CREATE_TABLE.search(text):
            self._add_table(text, rel)
            return
        if _CALL.search(text) or _INSERT_SELECT.search(text):
            self._add_load(text, rel)

    def _add_table(self, text: str, rel: str) -> None:
        m = _CREATE_TABLE.search(text)
        fqn = m.group(1)
        schema, name = fqn.split(".")
        cols = []
        for line in _split_top_level(m.group(2)):
            line = re.sub(r"\s+ENCODE\s+\w+", "", line.strip(), flags=re.I)
            if not line or re.match(r"(PRIMARY|UNIQUE|FOREIGN|CONSTRAINT)\b", line, re.I):
                continue
            cname, _, rest = line.partition(" ")
            ctype = re.sub(r"\s+(NOT\s+NULL|NULL|DEFAULT\s+.*|IDENTITY\s*\([^)]*\)).*$", "", rest.strip(), flags=re.I)
            cols.append(Column(cname, ctype.strip(), identity="IDENTITY" in rest.upper(),
                               not_null="NOT NULL" in rest.upper()))
        sk = _SORTKEY.search(text)
        dk = _DISTKEY.search(text)
        ds = _DISTSTYLE.search(text)
        cm = _COMMENT.search(text)
        self.tables[fqn] = Table(schema, name, cols, rel, ds.group(1).upper() if ds else None,
                                 dk.group(1) if dk else None,
                                 [c.strip() for c in sk.group(1).split(",")] if sk else [],
                                 cm.group(1).replace("''", "'") if cm else None)

    def _add_view(self, text: str, rel: str) -> None:
        name = _VIEW.search(text).group(1)
        tree = sqlglot.parse_one(text, read="redshift")
        schema, vname = name.split(".")
        self.views[name] = View(schema, vname, text, rel, sorted(table_refs(tree) - {name}))

    def _add_procedure(self, m: re.Match, rel: str) -> None:
        schema, name = m.group(1).split(".")
        body = m.group(3)
        writes = sorted({w for w in re.findall(
            r"(?:INSERT\s+INTO|MERGE\s+INTO|UPDATE|DELETE\s+FROM|TRUNCATE\s+TABLE)\s+([a-z_]+\.[a-z_]+)", body, re.I)})
        reads = sorted({r for r in re.findall(r"(?:FROM|JOIN|USING)\s+([a-z_]+\.[a-z_]+)", body, re.I)} - set(writes)
                       | {r for r in re.findall(r"USING\s+([a-z_]+\.[a-z_]+)", body, re.I)})
        self.procedures[m.group(1)] = Procedure(schema, name, m.group(2).strip(), body, rel, writes, reads)

    def _add_copy(self, text: str, rel: str) -> None:
        m = _COPY.search(text)
        ins = _INSERT_SELECT.search(text)
        target = ins.group(1) if ins else m.group(1)
        opts = m.group(3)
        fmt = re.search(r"FORMAT\s+AS\s+(\w+)(?:\s+'([^']*)')?", opts, re.I)
        file_format = fmt.group(1).lower() if fmt else "csv"
        jsonpaths = fmt.group(2) if fmt and fmt.group(2) and fmt.group(2).startswith("s3://") else None
        stg_cols = re.search(rf"CREATE\s+TEMP\s+TABLE\s+{m.group(1)}\s*\((.*?)\)\s*;", text, re.I | re.S)
        cols = [c.strip().split()[0] for c in _split_top_level(stg_cols.group(1))] if stg_cols else []
        self.copies[target] = CopyScript(target, m.group(2), file_format, opts.strip(),
                                         bool(re.search(r"\bMANIFEST\b", opts, re.I)), jsonpaths, cols, rel)

    def _add_unload(self, m: re.Match, rel: str) -> None:
        query = m.group(1).replace("''", "'")
        src = sorted(table_refs(sqlglot.parse_one(query, read="redshift")))
        opts = m.group(3)
        fmt = re.search(r"FORMAT\s+AS\s+(\w+)", opts, re.I)
        part = re.search(r"PARTITION\s+BY\s*\(([^)]*)\)", opts, re.I)
        self.unloads[src[0]] = UnloadScript(src[0], query, m.group(2), fmt.group(1).lower() if fmt else "text",
                                            [c.strip() for c in part.group(1).split(",")] if part else [],
                                            opts.strip(), rel)

    def _add_load(self, text: str, rel: str) -> None:
        call = _CALL.search(text)
        ins = _INSERT_SELECT.search(text)
        if call:
            proc = call.group(1)
            p = self.procedures.get(proc)
            target = None
            m = re.search(r"--\s*Loads\s+([\w.]+)", text)
            if m:
                target = m.group(1)
            elif p and p.writes:
                target = p.writes[0]
            if target:
                self.loads[target] = LoadScript(target, "procedure", rel, procedure=proc)
            return
        target, view = ins.group(1), ins.group(4)
        d = _DELETE.search(text)
        if d and d.group(2):
            self.loads[target] = LoadScript(target, "delete_insert", rel, view=view, key=d.group(2))
        else:
            self.loads[target] = LoadScript(target, "full_refresh", rel, view=view)

    def _ingest_controlm(self, data: dict) -> None:
        for folder, body in data.items():
            when = body.get("When", {})
            if when and not self.schedule:
                self.schedule = Schedule(when.get("WeekDays", []), when.get("FromTime", "0000"))
            for name, job in body.items():
                if not (isinstance(job, dict) and str(job.get("Type", "")).startswith("Job:")):
                    continue
                cmd = job.get("Command", "")
                s = _SCRIPT_ARG.search(cmd)
                o = _OBJECT_ARG.search(cmd)
                waits = [e["Event"] for e in job.get("WaitForEvents", {}).get("Events", [])]
                rerun = job.get("Rerun", {})
                notify = [v["To"] for v in job.values()
                          if isinstance(v, dict) and str(v.get("Type", "")).startswith("If")
                          for v in v.values() if isinstance(v, dict) and v.get("Type") == "Action:Mail"]
                self.jobs[name] = Job(name, folder, cmd, s.group(1) if s else None, o.group(1) if o else None,
                                      waits, job.get("Description", ""), int(rerun.get("Times", 0)),
                                      int(rerun.get("Every", 0)), notify)
                self.jobs[name]._adds = [e["Event"] for e in job.get("AddEvents", {}).get("Events", [])]

    def _resolve_job_upstream(self) -> None:
        producers = {ev: j.name for j in self.jobs.values() for ev in getattr(j, "_adds", [])}
        for j in self.jobs.values():
            ups = []
            for ev in j.upstream:
                if ev in producers:
                    ups.append(producers[ev])
                else:
                    self.issues.append(f"Control-M job {j.name} waits for unknown event {ev}")
            j.upstream = sorted(set(ups))
            j.__dict__.pop("_adds", None)


def table_refs(tree: exp.Expression) -> set[str]:
    ctes = {c.alias_or_name for c in tree.find_all(exp.CTE)}
    out = set()
    for t in tree.find_all(exp.Table):
        if t.db:
            out.add(f"{t.db}.{t.name}")
        elif t.name and t.name not in ctes:
            out.add(t.name)
    return out


def _split_top_level(s: str) -> list[str]:
    parts, depth, cur = [], 0, []
    for ch in s:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    if "".join(cur).strip():
        parts.append("".join(cur))
    return [p.strip() for p in parts if p.strip()]


def _split_types(s: str) -> list[str]:
    return _split_top_level(s) if s.strip() else []
