CREATE OR REPLACE VIEW integration_finance.v_dim_gl_account AS
WITH RECURSIVE
src (account_cd, account_name, account_type, parent_account_cd, is_active) AS (
    SELECT x.account_cd, x.account_name, x.account_type, NULLIF(TRIM(x.parent_account_cd), ''), x.is_active
    FROM (
        SELECT a.*,
               ROW_NUMBER() OVER (PARTITION BY a.account_cd ORDER BY a._load_ts DESC) AS rn
        FROM ingestion_finance.raw_gl_account a
    ) x
    WHERE x.rn = 1
),
hier (account_cd, account_level, account_path) AS (
    SELECT s.account_cd, 1, CAST(s.account_cd AS VARCHAR(1024))
    FROM src s
    WHERE s.parent_account_cd IS NULL
    UNION ALL
    SELECT s.account_cd, h.account_level + 1, CAST(h.account_path || ' > ' || s.account_cd AS VARCHAR(1024))
    FROM src s
    JOIN hier h ON s.parent_account_cd = h.account_cd
    WHERE h.account_level < 10
)
SELECT
    s.account_cd,
    INITCAP(TRIM(s.account_name)) AS account_name,
    UPPER(s.account_type) AS account_type,
    s.parent_account_cd,
    h.account_level,
    h.account_path,
    (s.is_active = 'Y') AS is_active
FROM src s
LEFT JOIN hier h ON h.account_cd = s.account_cd;
