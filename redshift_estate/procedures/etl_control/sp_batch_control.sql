/* Batch / job audit procedures used by orchestration/scripts/run_redshift_sql.sh */
CREATE OR REPLACE PROCEDURE etl_control.sp_open_batch(p_business_date DATE, INOUT p_batch_id BIGINT)
AS $$
BEGIN
    SELECT batch_id INTO p_batch_id
      FROM etl_control.batch_control
     WHERE business_date = p_business_date
       AND batch_status IN ('RUNNING', 'FAILED')
     ORDER BY batch_id DESC
     LIMIT 1;

    IF p_batch_id IS NULL THEN
        INSERT INTO etl_control.batch_control (business_date, batch_status, start_ts)
        VALUES (p_business_date, 'RUNNING', GETDATE());
        SELECT MAX(batch_id) INTO p_batch_id
          FROM etl_control.batch_control
         WHERE business_date = p_business_date;
    ELSE
        UPDATE etl_control.batch_control
           SET batch_status = 'RUNNING', end_ts = NULL
         WHERE batch_id = p_batch_id;
    END IF;
    RAISE INFO 'Batch % open for business date %', p_batch_id, p_business_date;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE etl_control.sp_close_batch(p_batch_id BIGINT, p_status VARCHAR(20))
AS $$
DECLARE
    v_failed INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_failed
      FROM etl_control.job_run_log
     WHERE batch_id = p_batch_id AND run_status = 'FAILED';

    UPDATE etl_control.batch_control
       SET batch_status = CASE WHEN v_failed > 0 THEN 'FAILED' ELSE p_status END,
           end_ts = GETDATE()
     WHERE batch_id = p_batch_id;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE etl_control.sp_job_start(p_batch_id BIGINT, p_job_name VARCHAR(64),
                                                     p_object_name VARCHAR(256), INOUT p_run_id BIGINT)
AS $$
BEGIN
    INSERT INTO etl_control.job_run_log (batch_id, business_date, job_name, object_name, run_status, start_ts)
    SELECT p_batch_id, business_date, p_job_name, p_object_name, 'RUNNING', GETDATE()
      FROM etl_control.batch_control
     WHERE batch_id = p_batch_id;

    SELECT MAX(run_id) INTO p_run_id
      FROM etl_control.job_run_log
     WHERE batch_id = p_batch_id AND job_name = p_job_name;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE etl_control.sp_job_end(p_run_id BIGINT, p_status VARCHAR(20),
                                                   p_rows BIGINT, p_error VARCHAR(4096))
AS $$
BEGIN
    UPDATE etl_control.job_run_log
       SET run_status = p_status,
           rows_affected = p_rows,
           error_message = LEFT(p_error, 4096),
           end_ts = GETDATE()
     WHERE run_id = p_run_id;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE etl_control.sp_set_watermark(p_object_name VARCHAR(256), p_watermark_ts TIMESTAMP)
AS $$
BEGIN
    DELETE FROM etl_control.load_watermark WHERE object_name = p_object_name;
    INSERT INTO etl_control.load_watermark (object_name, watermark_ts, updated_ts)
    VALUES (p_object_name, p_watermark_ts, GETDATE());
END;
$$ LANGUAGE plpgsql;
