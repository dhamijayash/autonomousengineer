"""Redshift -> Databricks SQL translation (sqlglot + Redshift-specific rewrites + dbt templating)."""
from __future__ import annotations

import logging
import re
from dataclasses import dataclass, field
from typing import Callable

import sqlglot
from sqlglot import exp

_STRING_TYPES = {exp.DataType.Type.VARCHAR, exp.DataType.Type.CHAR, exp.DataType.Type.NVARCHAR,
                 exp.DataType.Type.NCHAR, exp.DataType.Type.TEXT, exp.DataType.Type.BPCHAR}
_RESIDUAL = re.compile(r"\b(GETDATE|SYSDATE|NVL2|DECODE|LISTAGG|CONVERT_TIMEZONE|APPROXIMATE|STRTOL|"
                       r"JSON_EXTRACT_PATH_TEXT|RATIO_TO_REPORT|IDENTITY)\b\s*\(|::", re.I)
_PLACEHOLDER = "__dbt_{}__"


@dataclass
class Translation:
    sql: str
    warnings: list[str] = field(default_factory=list)
    errors: list[str] = field(default_factory=list)
    used_llm: bool = False

    @property
    def ok(self) -> bool:
        return not self.errors


class _WarningCollector(logging.Handler):
    def __init__(self):
        super().__init__(logging.WARNING)
        self.messages: list[str] = []

    def emit(self, record):
        self.messages.append(record.getMessage())


def _decode_to_case(node: exp.Expression) -> exp.Expression:
    if isinstance(node, exp.DecodeCase):
        args = node.expressions
        subject, rest = args[0], args[1:]
        case = exp.Case()
        for i in range(0, len(rest) - 1, 2):
            search, result = rest[i], rest[i + 1]
            cond = (exp.Is(this=subject.copy(), expression=exp.Null()) if isinstance(search, exp.Null)
                    else exp.EQ(this=subject.copy(), expression=search))
            case = case.when(cond, result)
        if len(rest) % 2 == 1:
            case = case.else_(rest[-1])
        return case
    return node


def _trunc_to_date(node: exp.Expression) -> exp.Expression:
    # Redshift TRUNC(timestamp) truncates to a DATE; sqlglot reads it as numeric truncation.
    if isinstance(node, exp.Trunc) and not node.args.get("decimals") and not node.this.is_number:
        return exp.Cast(this=node.this, to=exp.DataType.build("DATE"))
    return node


_INT_TYPES = {exp.DataType.Type.INT, exp.DataType.Type.BIGINT, exp.DataType.Type.SMALLINT, exp.DataType.Type.TINYINT}


def _is_int(node: exp.Expression) -> bool:
    if isinstance(node, exp.Paren):
        return _is_int(node.this)
    if isinstance(node, exp.Literal):
        return node.is_int
    if isinstance(node, exp.Cast):
        return node.to.this in _INT_TYPES
    if isinstance(node, (exp.Add, exp.Sub, exp.Mul, exp.Mod)):
        return _is_int(node.left) and _is_int(node.right)
    return False


def _integer_division(node: exp.Expression) -> exp.Expression:
    # Redshift INT / INT truncates; Databricks "/" returns a fractional result.
    if isinstance(node, exp.Div) and _is_int(node.left) and _is_int(node.right):
        return exp.IntDiv(this=node.left, expression=node.right)
    return node


def _string_casts(node: exp.Expression) -> exp.Expression:
    if isinstance(node, exp.DataType) and node.this in _STRING_TYPES:
        return exp.DataType.build("STRING")
    return node


def _super_path(node: exp.Column, super_columns: set[str]) -> exp.Expression | None:
    """Redshift SUPER navigation (alias.col.a.b) -> Databricks JSON path (alias.col:a.b), valid on STRING and VARIANT."""
    parts = [p.name for p in (node.args.get("catalog"), node.args.get("db"), node.args.get("table"), node.this) if p]
    for i, part in enumerate(parts[:-1]):
        if part in super_columns:
            base = exp.column(part, table=parts[i - 1] if i else None)
            keys = [exp.JSONPathKey(this=k) for k in parts[i + 1:]]
            return exp.JSONExtract(this=base, expression=exp.JSONPath(expressions=[exp.JSONPathRoot(), *keys]))
    return None


class Templater:
    """Swaps table references and UDF calls for placeholders, restored as Jinja after generation."""

    def __init__(self, resolve_table: Callable[[str], str | None], macros: dict[str, str],
                 super_columns: set[str] | None = None):
        self.resolve_table = resolve_table
        self.macros = macros          # "schema.func" -> macro name
        self.super_columns = super_columns or set()
        self.slots: dict[str, str] = {}

    def _slot(self, jinja: str) -> str:
        key = _PLACEHOLDER.format(len(self.slots))
        self.slots[key] = jinja
        return key

    def transform(self, node: exp.Expression) -> exp.Expression:
        if isinstance(node, exp.Table) and node.db:
            jinja = self.resolve_table(f"{node.db}.{node.name}")
            if jinja:
                new = exp.Table(this=exp.to_identifier(self._slot(jinja)))
                if node.alias:
                    new.set("alias", node.args["alias"])
                return new
        if isinstance(node, exp.Dot) and isinstance(node.expression, exp.Anonymous):
            fqn = f"{node.this.name}.{node.expression.name}"
            if fqn in self.macros:
                args = ", ".join(repr(a.sql("databricks")) for a in node.expression.expressions)
                return exp.column(self._slot(f"{{{{ {self.macros[fqn]}({args}) }}}}"))
        if isinstance(node, exp.Column) and self.super_columns:
            path = _super_path(node, self.super_columns)
            if path is not None:
                return path
        if isinstance(node, exp.Column) and node.name == "__business_date__":
            return exp.column(self._slot("{{ business_date() }}"))
        return node

    def restore(self, sql: str) -> str:
        for key, jinja in self.slots.items():
            sql = sql.replace(f"`{key}`", jinja).replace(key, jinja)
        return sql


def to_databricks(redshift_sql: str, templater: Templater | None = None, pretty: bool = True) -> Translation:
    """Translate a Redshift statement/expression to Databricks SQL. CREATE VIEW wrappers are unwrapped."""
    collector = _WarningCollector()
    logger = logging.getLogger("sqlglot")
    logger.addHandler(collector)
    tr = Translation(sql="")
    try:
        tree = sqlglot.parse_one(redshift_sql, read="redshift")
        if isinstance(tree, exp.Create) and tree.expression is not None:
            tree = tree.expression
        tree = (tree.transform(_decode_to_case).transform(_trunc_to_date)
                .transform(_integer_division).transform(_string_casts))
        if templater:
            tree = tree.transform(templater.transform)
        sql = tree.sql(dialect="databricks", pretty=pretty)
    except sqlglot.errors.SqlglotError as e:
        tr.errors.append(f"sqlglot: {str(e).splitlines()[0]}")
        return tr
    finally:
        logger.removeHandler(collector)
    try:
        sqlglot.parse_one(sql, read="databricks")
    except sqlglot.errors.SqlglotError as e:
        tr.errors.append(f"generated SQL does not re-parse: {str(e).splitlines()[0]}")
    if re.search(r"\bWITH\s+RECURSIVE\b", sql, re.I):
        tr.warnings.append("recursive CTE: requires Databricks Runtime 17.0+ / current SQL warehouse channel")
    residual = sorted({m.group(1) or "::" for m in _RESIDUAL.finditer(sql)})
    if residual:
        tr.errors.append(f"Redshift-only constructs remain: {', '.join(residual)}")
    tr.warnings += sorted(set(collector.messages))
    tr.sql = templater.restore(sql) if templater else sql
    return tr


def expression_to_databricks(expr_sql: str, templater: Templater | None = None) -> str:
    """Translate a scalar expression / predicate."""
    tr = to_databricks(f"SELECT 1 WHERE {expr_sql}", templater or Templater(lambda _: None, {}), pretty=False)
    if not tr.ok:
        raise ValueError("; ".join(tr.errors))
    return re.sub(r"^SELECT 1 WHERE ", "", tr.sql)


def scalar_to_databricks(expr_sql: str) -> str:
    tr = to_databricks(f"SELECT {expr_sql} AS __value__", pretty=False)
    if not tr.ok:
        raise ValueError("; ".join(tr.errors))
    return re.sub(r"^SELECT (.*) AS __value__$", r"\1", tr.sql, flags=re.S)


# ---------------------------------------------------------------- types
_TYPE_MAP = [
    (r"^(VARCHAR|CHARACTER VARYING|NVARCHAR|TEXT|CHAR|CHARACTER|NCHAR|BPCHAR)\b.*", "STRING"),
    (r"^(INTEGER|INT|INT4)$", "INT"),
    (r"^(BIGINT|INT8)$", "BIGINT"),
    (r"^(SMALLINT|INT2)$", "SMALLINT"),
    (r"^(REAL|FLOAT4)$", "FLOAT"),
    (r"^(DOUBLE PRECISION|FLOAT8|FLOAT)$", "DOUBLE"),
    (r"^(BOOLEAN|BOOL)$", "BOOLEAN"),
    (r"^DATE$", "DATE"),
    (r"^(TIMESTAMP|TIMESTAMP WITHOUT TIME ZONE|TIMESTAMPTZ|TIMESTAMP WITH TIME ZONE)$", "TIMESTAMP"),
    (r"^(TIME|TIMETZ)\b.*", "STRING"),
    (r"^(NUMERIC|DECIMAL)\s*(\(.*\))?$", None),
]


def map_type(redshift_type: str, super_as_variant: bool = False) -> str:
    t = re.sub(r"\s+", " ", redshift_type.strip().upper())
    if t == "SUPER":
        return "VARIANT" if super_as_variant else "STRING"
    for pat, target in _TYPE_MAP:
        m = re.match(pat, t)
        if m:
            if target is None:
                return f"DECIMAL{(m.group(2) or '(18,0)').replace(' ', '')}"
            return target
    return "STRING"
