-- 1. Latest run: the status of every control
SELECT check_id, check_name, iso_control, soc2_criteria, status, detail
FROM results
WHERE run_id = (SELECT MAX(run_id) FROM runs)
ORDER BY check_id;

-- 2. Pass rate per run, the trend over time
SELECT r.run_id,
       r.started_at,
       COUNT(*) AS checks_run,
       ROUND(100.0 * SUM(CASE WHEN res.status = 'pass' THEN 1 ELSE 0 END) / COUNT(*), 1) AS pass_rate_pct
FROM runs AS r
JOIN results AS res ON res.run_id = r.run_id
GROUP BY r.run_id, r.started_at
ORDER BY r.run_id;

-- 3. How often each control failed or errored across all runs
SELECT check_id,
       check_name,
       COUNT(*) AS times_checked,
       SUM(CASE WHEN status = 'fail'  THEN 1 ELSE 0 END) AS times_failed,
       SUM(CASE WHEN status = 'error' THEN 1 ELSE 0 END) AS times_errored
FROM results
GROUP BY check_id, check_name
ORDER BY times_failed DESC, check_id;

-- 4. Controls whose status changed between the last two runs
SELECT cur.check_id,
       cur.check_name,
       prev.status AS previous_status,
       cur.status  AS current_status
FROM results AS cur
JOIN results AS prev ON prev.check_id = cur.check_id
WHERE cur.run_id  = (SELECT MAX(run_id) FROM runs)
  AND prev.run_id = (SELECT MAX(run_id) FROM runs WHERE run_id < (SELECT MAX(run_id) FROM runs))
  AND cur.status <> prev.status;