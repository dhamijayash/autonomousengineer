"""Live connections (optional extras: redshift_connector, databricks-sql-connector)."""
from __future__ import annotations

from .config import Config


class Connections:
    def __init__(self, cfg: Config):
        self.cfg = cfg
        self._rs = None
        self._dbx = None

    def redshift(self):
        if self._rs is None:
            import redshift_connector  # type: ignore
            r = self.cfg.redshift
            self._rs = redshift_connector.connect(host=r.host, port=r.port, database=r.database,
                                                  user=r.user, password=r.password)
            self._rs.autocommit = True
        return self._rs

    def databricks(self):
        if self._dbx is None:
            from databricks import sql  # type: ignore
            d = self.cfg.databricks
            self._dbx = sql.connect(server_hostname=d.host.replace("https://", ""), http_path=d.http_path,
                                    access_token=d.token)
        return self._dbx

    def redshift_execute(self, sql: str):
        with self.redshift().cursor() as cur:
            cur.execute(sql)
            return cur.fetchall() if cur.description else None

    def databricks_execute(self, sql: str):
        with self.databricks().cursor() as cur:
            cur.execute(sql)
            return cur.fetchall() if cur.description else None
