/* DBOS CUSTOMER 360 - one row per customer.
   Read-only: a single SELECT on the source tables, nothing is created.
   Same columns and rules as rpt.vw_dbos_customer_360.                     */
;WITH
/* ---------- parameters ------------------------------------------------- */
p AS (
    SELECT x.as_of_ts,
           DATEADD(DAY,   -7, x.as_of_ts) AS d7_start,
           DATEADD(DAY,  -30, x.as_of_ts) AS d30_start,
           DATEADD(MONTH, -3, x.as_of_ts) AS m3_start,
           DATEADD(MONTH, -6, x.as_of_ts) AS m6_start,
           DATEADD(DAY,   90, x.as_of_ts) AS d90_ahead
    FROM (SELECT GETDATE() AS as_of_ts) x
    /* Data not loaded up to today? Replace the line above with:
    FROM (SELECT MAX(login_at) AS as_of_ts
          FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_LOGIN_EVENT]) x      */
),

/* ---------- customers (no PII in the output) --------------------------- */
cust AS (
    SELECT CAST(c.cif AS nvarchar(64)) AS cif,
           c.status AS customer_status,
           c.master_system_code,
           c.client_category_code,
           c.legal_category_code,
           c.segment_code,
           a.age_years,
           CASE WHEN a.age_years IS NULL THEN 'Unknown'
                WHEN a.age_years < 18 THEN '<18'
                WHEN a.age_years < 25 THEN '18-24'
                WHEN a.age_years < 35 THEN '25-34'
                WHEN a.age_years < 45 THEN '35-44'
                WHEN a.age_years < 55 THEN '45-54'
                WHEN a.age_years < 65 THEN '55-64'
                ELSE '65+' END AS age_band,
           CASE WHEN NULLIF(LTRIM(RTRIM(c.contact_email)), '') IS NOT NULL THEN 1 ELSE 0 END AS has_email,
           CASE WHEN NULLIF(LTRIM(RTRIM(c.contact_phone)), '') IS NOT NULL THEN 1 ELSE 0 END AS has_phone,
           CASE WHEN c.is_staff IN ('1','true','Y') THEN 1 ELSE 0 END AS is_staff,
           CASE WHEN LEN(c.cif) <> 9 OR c.cif LIKE '%[^0-9]%' THEN 1 ELSE 0 END AS is_test_record,
           c.created_at AS customer_created_at
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_CUSTOMER] c
    CROSS JOIN p
    CROSS APPLY (SELECT CASE
                     WHEN c.date_of_birth IS NULL OR c.date_of_birth > p.as_of_ts THEN NULL
                     ELSE DATEDIFF(YEAR, c.date_of_birth, p.as_of_ts)
                          - CASE WHEN DATEADD(YEAR, DATEDIFF(YEAR, c.date_of_birth, p.as_of_ts), c.date_of_birth) > p.as_of_ts
                                 THEN 1 ELSE 0 END
                 END AS raw_age) r
    CROSS APPLY (SELECT CASE WHEN r.raw_age BETWEEN 0 AND 110 THEN r.raw_age END AS age_years) a
),

/* ---------- digital users ---------------------------------------------- */
usr AS (
    SELECT u.dbos_user_id,
           CAST(u.cif AS nvarchar(64)) AS cif,
           u.status AS user_status,
           CASE WHEN u.status = 'Active' THEN 1 ELSE 0 END AS is_user_active,
           CASE WHEN u.first_enrolled_at IS NOT NULL THEN 1 ELSE 0 END AS is_enrolled,
           u.created_at AS user_created_at,
           u.first_enrolled_at
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_USERS] u
),

/* ---------- registered devices (DEVREG only) --------------------------- */
dev AS (
    SELECT d.device_id,
           d.dbos_user_id,
           CAST(d.device_unique_id AS nvarchar(100)) AS device_unique_id,
           d.device_type_code,
           d.device_status_code,
           d.os_version,
           d.device_model,
           d.registered_at,
           d.last_used_at,
           pf.platform,
           CASE WHEN d.device_model LIKE 'sdk[_]gphone%' OR d.device_model LIKE 'OBA-E2E%'
                THEN 1 ELSE 0 END AS is_test_device
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_SECURITY_DEVICE] d
    CROSS APPLY (SELECT CASE
                     WHEN d.os_name = 'iOS' OR d.device_model LIKE 'iPhone%' OR d.device_model LIKE 'iPad%' THEN 'iOS'
                     WHEN d.os_name = 'Android' OR d.os_name LIKE '%release-keys%' THEN 'Android'
                     ELSE 'Unknown' END AS platform) pf
    WHERE d.device_class_code = 'DEVREG'
),
dev_agg AS (
    SELECT x.dbos_user_id,
           COUNT(*) AS devices_registered_total,
           SUM(CASE WHEN x.device_status_code = 'ACTIVE' THEN 1 ELSE 0 END) AS devices_active,
           SUM(CASE WHEN x.registered_at >= p.d30_start THEN 1 ELSE 0 END) AS devices_registered_30d,
           MAX(CASE WHEN x.device_type_code IN ('FINGERPRINTDEVREG','FACEIDDEVREG') THEN 1 ELSE 0 END) AS has_biometric_device,
           MAX(CASE WHEN x.device_type_code = 'PINDEVREG' THEN 1 ELSE 0 END) AS has_pin_device,
           CASE WHEN SUM(CASE WHEN x.platform = 'iOS' THEN 1 ELSE 0 END) > 0
                 AND SUM(CASE WHEN x.platform = 'Android' THEN 1 ELSE 0 END) > 0 THEN 'Both'
                WHEN SUM(CASE WHEN x.platform = 'iOS' THEN 1 ELSE 0 END) > 0 THEN 'iOS'
                WHEN SUM(CASE WHEN x.platform = 'Android' THEN 1 ELSE 0 END) > 0 THEN 'Android'
                ELSE 'Unknown' END AS platform_group,
           MAX(CASE WHEN x.rn = 1 AND x.platform <> 'Unknown' THEN x.platform     END) AS platform_latest,
           MAX(CASE WHEN x.rn = 1 AND x.platform <> 'Unknown' THEN x.os_version   END) AS os_version_latest,
           MAX(CASE WHEN x.rn = 1 AND x.platform <> 'Unknown' THEN x.device_model END) AS device_model_latest,
           MAX(x.last_used_at) AS last_device_used_at
    FROM (SELECT dev.*,
                 ROW_NUMBER() OVER (PARTITION BY dev.dbos_user_id
                                    ORDER BY CASE WHEN dev.platform = 'Unknown' THEN 1 ELSE 0 END,
                                             dev.registered_at DESC, dev.device_id DESC) AS rn
          FROM dev
          WHERE dev.is_test_device = 0) x
    CROSS JOIN p
    GROUP BY x.dbos_user_id
),
/* one platform per user + device, so login rows are never multiplied */
dev_lookup AS (
    SELECT dbos_user_id, device_unique_id, platform
    FROM (SELECT dbos_user_id, device_unique_id, platform,
                 ROW_NUMBER() OVER (PARTITION BY dbos_user_id, device_unique_id
                                    ORDER BY registered_at DESC, device_id DESC) AS rn
          FROM dev) x
    WHERE x.rn = 1
),

/* ---------- logins ------------------------------------------------------ */
lg AS (
    SELECT l.dbos_user_id,
           l.login_at,
           CAST(l.login_at AS date) AS login_date,
           r.is_real_login,
           CASE WHEN l.auth_result = 'FAILED' THEN 1 ELSE 0 END AS is_failed,
           CASE WHEN l.security_method_code IN ('LN_FINGERPRINTDEVREG','LN_FACEIDDEVREG') THEN 1 ELSE 0 END AS is_biometric,
           CASE WHEN l.security_method_code LIKE '%DEVREG' THEN 1 ELSE 0 END AS is_device_login,
           CASE l.security_method_code
                WHEN 'LN_PWD'               THEN 'Password'
                WHEN 'LN_PWD_SMS'           THEN 'Password + SMS'
                WHEN 'LN_PINDEVREG'         THEN 'PIN (registered device)'
                WHEN 'LN_FINGERPRINTDEVREG' THEN 'Fingerprint (registered device)'
                WHEN 'LN_FACEIDDEVREG'      THEN 'Face ID (registered device)'
                ELSE COALESCE(l.security_method_code, 'Unknown') END AS auth_method,
           COALESCE(dl.platform,
                    CASE WHEN l.device_unique_id IS NULL THEN 'No registered device' ELSE 'Unknown' END) AS platform,
           /* rn = 1 is the latest real login of the user */
           ROW_NUMBER() OVER (PARTITION BY l.dbos_user_id
                              ORDER BY r.is_real_login DESC, l.login_at DESC, l.login_event_id DESC) AS rn
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_LOGIN_EVENT] l
    CROSS APPLY (SELECT CASE WHEN l.auth_result = 'SUCCESS'
                              AND ISNULL(l.reauthentication, '0') NOT IN ('1','true')
                             THEN 1 ELSE 0 END AS is_real_login) r
    LEFT JOIN dev_lookup dl
           ON dl.dbos_user_id     = l.dbos_user_id
          AND dl.device_unique_id = l.device_unique_id
),
login_agg AS (
    SELECT lg.dbos_user_id,
           SUM(lg.is_real_login) AS logins_total,
           MIN(CASE WHEN lg.is_real_login = 1 THEN lg.login_at END) AS first_login_at,
           MAX(CASE WHEN lg.is_real_login = 1 THEN lg.login_at END) AS last_login_at,
           SUM(CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.d7_start  THEN 1 ELSE 0 END) AS logins_7d,
           SUM(CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.d30_start THEN 1 ELSE 0 END) AS logins_30d,
           SUM(CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.m3_start  THEN 1 ELSE 0 END) AS logins_3m,
           SUM(CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.m6_start  THEN 1 ELSE 0 END) AS logins_6m,
           COUNT(DISTINCT CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.d30_start THEN lg.login_date END) AS active_days_30d,
           COUNT(DISTINCT CASE WHEN lg.is_real_login = 1 AND lg.login_at >= p.m3_start  THEN lg.login_date END) AS active_days_3m,
           SUM(CASE WHEN lg.login_at >= p.d30_start THEN 1 ELSE 0 END) AS login_attempts_30d,
           SUM(CASE WHEN lg.is_failed = 1 AND lg.login_at >= p.d30_start THEN 1 ELSE 0 END) AS failed_logins_30d,
           SUM(CASE WHEN lg.is_real_login = 1 AND lg.is_biometric = 1 AND lg.login_at >= p.m3_start THEN 1 ELSE 0 END) AS biometric_logins_3m,
           MAX(CASE WHEN lg.rn = 1 AND lg.is_real_login = 1 THEN lg.auth_method END) AS last_auth_method,
           MAX(CASE WHEN lg.rn = 1 AND lg.is_real_login = 1 THEN lg.platform    END) AS last_login_platform
    FROM lg
    CROSS JOIN p
    GROUP BY lg.dbos_user_id
),

/* ---------- payments ---------------------------------------------------- */
pay_agg AS (
    SELECT CAST(po.cif AS nvarchar(64)) AS cif,
           COUNT(*) AS payment_orders_total,
           SUM(s.is_success) AS payments_success_total,
           SUM(s.is_failed)  AS payments_failed_total,
           SUM(CASE WHEN po.status_code = 'FOR_SIGN' THEN 1 ELSE 0 END) AS payments_pending_signature,
           SUM(CASE WHEN po.created_at >= p.d30_start THEN 1 ELSE 0 END) AS payment_orders_30d,
           SUM(CASE WHEN s.is_success = 1 AND po.created_at >= p.d30_start THEN 1 ELSE 0 END) AS payments_success_30d,
           SUM(CASE WHEN s.is_failed  = 1 AND po.created_at >= p.d30_start THEN 1 ELSE 0 END) AS payments_failed_30d,
           SUM(CASE WHEN s.is_success = 1 AND po.created_at >= p.m3_start  THEN 1 ELSE 0 END) AS payments_success_3m,
           SUM(CASE WHEN s.is_success = 1 AND po.payment_type = 'Internal'      THEN 1 ELSE 0 END) AS success_internal,
           SUM(CASE WHEN s.is_success = 1 AND po.payment_type = 'Domestic'      THEN 1 ELSE 0 END) AS success_domestic,
           SUM(CASE WHEN s.is_success = 1 AND po.payment_type = 'International' THEN 1 ELSE 0 END) AS success_international,
           SUM(CASE WHEN s.is_success = 1 AND po.currency = 'EUR' AND po.created_at >= p.m3_start THEN po.amount ELSE 0 END) AS success_volume_eur_3m,
           SUM(CASE WHEN s.is_success = 1 AND po.currency = 'ALL' AND po.created_at >= p.m3_start THEN po.amount ELSE 0 END) AS success_volume_all_3m,
           MIN(CASE WHEN s.is_success = 1 THEN po.created_at END) AS first_success_payment_at,
           MAX(CASE WHEN s.is_success = 1 THEN po.created_at END) AS last_success_payment_at
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_PAYMENT_ORDER] po
    CROSS JOIN p
    CROSS APPLY (SELECT CASE WHEN po.status_code IN ('DONE','PASSED') THEN 1 ELSE 0 END AS is_success,
                        CASE WHEN po.status_code = 'ERROR'            THEN 1 ELSE 0 END AS is_failed) s
    GROUP BY CAST(po.cif AS nvarchar(64))
),

/* ---------- accounts ---------------------------------------------------- */
acc_agg AS (
    SELECT CAST(ac.owner_cif AS nvarchar(64)) AS cif,
           COUNT(*) AS accounts_total,
           SUM(CASE WHEN ac.closed_at IS NULL THEN 1 ELSE 0 END) AS accounts_open,
           SUM(CASE WHEN ac.closed_at IS NULL AND ac.account_status_code = 'Active' THEN 1 ELSE 0 END) AS accounts_active,
           SUM(CASE WHEN ac.closed_at IS NULL AND ac.account_status_code = 'Active' AND ac.account_type_code = 'CURRENT'
                     AND ISNULL(ac.is_blocked, '0') NOT IN ('1','true') THEN 1 ELSE 0 END) AS payable_accounts,
           SUM(CASE WHEN ac.closed_at IS NULL AND ac.account_status_code = 'Cannot make payment' THEN 1 ELSE 0 END) AS accounts_no_payment,
           SUM(CASE WHEN ac.account_status_code = 'Blocked' OR ac.is_blocked IN ('1','true') THEN 1 ELSE 0 END) AS accounts_blocked,
           SUM(CASE WHEN ac.account_type_code = 'CURRENT' THEN 1 ELSE 0 END) AS current_accounts,
           SUM(CASE WHEN ac.account_type_code = 'SAVINGS' THEN 1 ELSE 0 END) AS savings_accounts,
           SUM(CASE WHEN ac.currency = 'ALL' THEN 1 ELSE 0 END) AS accounts_all_ccy,
           SUM(CASE WHEN ac.currency = 'EUR' THEN 1 ELSE 0 END) AS accounts_eur_ccy,
           SUM(CASE WHEN ac.ownership_type_code = 'JOINT' THEN 1 ELSE 0 END) AS joint_accounts,
           SUM(CASE WHEN ac.has_overdraft IN ('1','true') THEN 1 ELSE 0 END) AS accounts_with_overdraft,
           MIN(ac.opened_at) AS first_account_opened_at,
           SUM(CASE WHEN ac.opened_at >= p.m3_start THEN 1 ELSE 0 END) AS accounts_opened_3m,
           SUM(CASE WHEN ac.maturity_date >= p.as_of_ts AND ac.maturity_date < p.d90_ahead THEN 1 ELSE 0 END) AS accounts_maturing_90d
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_ACCOUNTS] ac
    CROSS JOIN p
    GROUP BY CAST(ac.owner_cif AS nvarchar(64))
),

/* ---------- enrollment -------------------------------------------------- */
enr_agg AS (
    SELECT CAST(e.cif AS nvarchar(64)) AS cif,
           COUNT(*) AS enrollment_attempts,
           MAX(CASE WHEN e.outcome = 'COMPLETED' THEN 1 ELSE 0 END) AS enrollment_completed,
           SUM(CASE WHEN e.outcome = 'FAILED' AND e.last_step = 'CORE_BANKING_ENROLL' THEN 1 ELSE 0 END) AS core_banking_enroll_failures
    FROM [Reporting].[OTPBANK\BJ002133].[DBOS_ST1_ENROLLMENT_ATTEMPT] e
    WHERE e.cif IS NOT NULL
    GROUP BY CAST(e.cif AS nvarchar(64))
)

/* ---------- final result ------------------------------------------------ */
SELECT
    c.cif, c.customer_status, c.master_system_code, c.client_category_code,
    c.legal_category_code, c.segment_code, c.age_years, c.age_band,
    c.has_email, c.has_phone, c.is_staff, c.is_test_record, c.customer_created_at,

    /* digital user */
    u.dbos_user_id,
    CASE WHEN u.dbos_user_id IS NOT NULL THEN 1 ELSE 0 END AS has_digital_user,
    u.user_status,
    ISNULL(u.is_user_active, 0) AS is_user_active,
    ISNULL(u.is_enrolled, 0)    AS is_enrolled,
    u.user_created_at,
    u.first_enrolled_at,
    DATEDIFF(DAY, u.user_created_at, p.as_of_ts) AS user_age_days,

    /* login activity */
    ISNULL(la.logins_total, 0) AS logins_total,
    la.first_login_at,
    la.last_login_at,
    DATEDIFF(DAY, la.last_login_at, p.as_of_ts) AS days_since_last_login,
    ISNULL(la.logins_7d, 0)       AS logins_7d,
    ISNULL(la.logins_30d, 0)      AS logins_30d,
    ISNULL(la.logins_3m, 0)       AS logins_3m,
    ISNULL(la.logins_6m, 0)       AS logins_6m,
    ISNULL(la.active_days_30d, 0) AS active_days_30d,
    ISNULL(la.active_days_3m, 0)  AS active_days_3m,
    CASE WHEN la.logins_total > 0 THEN 1 ELSE 0 END AS has_logged_in_ever,
    CASE WHEN la.logins_7d    > 0 THEN 1 ELSE 0 END AS logged_in_last_7d,
    CASE WHEN la.logins_30d   > 0 THEN 1 ELSE 0 END AS logged_in_last_30d,
    CASE WHEN la.logins_3m    > 0 THEN 1 ELSE 0 END AS logged_in_last_3m,
    CASE WHEN la.logins_6m    > 0 THEN 1 ELSE 0 END AS logged_in_last_6m,
    ISNULL(la.login_attempts_30d, 0) AS login_attempts_30d,
    ISNULL(la.failed_logins_30d, 0)  AS failed_logins_30d,
    CAST(la.failed_logins_30d * 1.0 / NULLIF(la.login_attempts_30d, 0) AS decimal(9,4)) AS failed_login_rate_30d,
    CAST(la.biometric_logins_3m * 1.0 / NULLIF(la.logins_3m, 0) AS decimal(9,4))        AS biometric_share_3m,
    la.last_auth_method,
    la.last_login_platform,

    /* lifecycle stage */
    CASE
        WHEN u.dbos_user_id IS NULL        THEN '0 Not a digital user'
        WHEN u.is_user_active = 0          THEN '1 Archived / inactive user'
        WHEN u.is_enrolled = 0             THEN '2 Registered, not enrolled'
        WHEN ISNULL(la.logins_total, 0) = 0 THEN '3 Enrolled, never logged in'
        WHEN la.logins_30d > 0             THEN '4 Active (last 30d)'
        WHEN la.logins_3m  > 0             THEN '5 Active (31d - 3m)'
        WHEN la.logins_6m  > 0             THEN '6 Dormant (3m - 6m)'
        ELSE                                    '7 Churned (> 6m)'
    END AS digital_lifecycle_stage,

    /* engagement tier: High = 10+ active days or 3+ payments in 30d, Medium = 3+ days */
    CASE
        WHEN u.dbos_user_id IS NULL           THEN 'Not digital'
        WHEN ISNULL(la.logins_3m, 0) = 0      THEN 'Inactive'
        WHEN ISNULL(la.active_days_30d, 0) >= 10
          OR ISNULL(pa.payments_success_30d, 0) >= 3 THEN 'High'
        WHEN ISNULL(la.active_days_30d, 0) >= 3      THEN 'Medium'
        ELSE 'Low'
    END AS engagement_tier,

    /* activation: first login within 7 days of user creation */
    DATEDIFF(DAY, u.user_created_at, la.first_login_at) AS days_to_first_login,
    CASE WHEN la.first_login_at <= DATEADD(DAY, 7, u.user_created_at) THEN 1 ELSE 0 END AS is_activated_in_window,
    DATEDIFF(DAY, u.user_created_at, pa.first_success_payment_at) AS days_to_first_success_payment,

    /* payments */
    ISNULL(pa.payment_orders_total, 0)       AS payment_orders_total,
    ISNULL(pa.payments_success_total, 0)     AS payments_success_total,
    ISNULL(pa.payments_failed_total, 0)      AS payments_failed_total,
    ISNULL(pa.payments_pending_signature, 0) AS payments_pending_signature,
    ISNULL(pa.payment_orders_30d, 0)         AS payment_orders_30d,
    ISNULL(pa.payments_success_30d, 0)       AS payments_success_30d,
    ISNULL(pa.payments_failed_30d, 0)        AS payments_failed_30d,
    ISNULL(pa.payments_success_3m, 0)        AS payments_success_3m,
    ISNULL(pa.success_internal, 0)           AS success_internal,
    ISNULL(pa.success_domestic, 0)           AS success_domestic,
    ISNULL(pa.success_international, 0)      AS success_international,
    ISNULL(pa.success_volume_eur_3m, 0)      AS success_volume_eur_3m,
    ISNULL(pa.success_volume_all_3m, 0)      AS success_volume_all_3m,
    pa.first_success_payment_at,
    pa.last_success_payment_at,
    DATEDIFF(DAY, pa.last_success_payment_at, p.as_of_ts) AS days_since_last_success_payment,
    CAST(pa.payments_failed_total * 1.0
         / NULLIF(pa.payments_success_total + pa.payments_failed_total, 0) AS decimal(9,4)) AS payment_failure_rate_total,
    CASE WHEN pa.payments_success_total > 0 THEN 1 ELSE 0 END AS has_made_payment_ever,
    CASE WHEN pa.payments_success_30d   > 0 THEN 1 ELSE 0 END AS paid_last_30d,
    CASE WHEN pa.payments_success_3m    > 0 THEN 1 ELSE 0 END AS paid_last_3m,

    /* accounts */
    ISNULL(aa.accounts_total, 0)          AS accounts_total,
    ISNULL(aa.accounts_open, 0)           AS accounts_open,
    ISNULL(aa.accounts_active, 0)         AS accounts_active,
    ISNULL(aa.payable_accounts, 0)        AS payable_accounts,
    ISNULL(aa.accounts_no_payment, 0)     AS accounts_no_payment,
    ISNULL(aa.accounts_blocked, 0)        AS accounts_blocked,
    ISNULL(aa.current_accounts, 0)        AS current_accounts,
    ISNULL(aa.savings_accounts, 0)        AS savings_accounts,
    ISNULL(aa.accounts_all_ccy, 0)        AS accounts_all_ccy,
    ISNULL(aa.accounts_eur_ccy, 0)        AS accounts_eur_ccy,
    ISNULL(aa.joint_accounts, 0)          AS joint_accounts,
    ISNULL(aa.accounts_with_overdraft, 0) AS accounts_with_overdraft,
    aa.first_account_opened_at,
    ISNULL(aa.accounts_opened_3m, 0)      AS accounts_opened_3m,
    ISNULL(aa.accounts_maturing_90d, 0)   AS accounts_maturing_90d,

    /* devices */
    ISNULL(da.devices_registered_total, 0) AS devices_registered_total,
    ISNULL(da.devices_active, 0)           AS devices_active,
    ISNULL(da.devices_registered_30d, 0)   AS devices_registered_30d,
    ISNULL(da.has_biometric_device, 0)     AS has_biometric_device,
    ISNULL(da.has_pin_device, 0)           AS has_pin_device,
    ISNULL(da.platform_group, 'No device') AS platform_group,
    da.platform_latest,
    da.os_version_latest,
    da.device_model_latest,
    da.last_device_used_at,

    /* enrollment */
    ISNULL(ea.enrollment_attempts, 0)          AS enrollment_attempts,
    ISNULL(ea.enrollment_completed, 0)         AS enrollment_completed,
    ISNULL(ea.core_banking_enroll_failures, 0) AS core_banking_enroll_failures,

    /* customer level flags */
    CASE WHEN aa.accounts_open > 0 THEN 1 ELSE 0 END AS has_open_account,
    CASE WHEN la.logins_3m > 0 AND ISNULL(pa.payments_success_3m, 0) = 0 THEN 1 ELSE 0 END AS is_active_but_never_pays_3m,
    CASE WHEN pa.payments_success_total > 0 AND ISNULL(la.logins_3m, 0) = 0 THEN 1 ELSE 0 END AS is_payer_lapsed_3m
FROM cust c
CROSS JOIN p
LEFT JOIN usr       u  ON u.cif           = c.cif
LEFT JOIN login_agg la ON la.dbos_user_id = u.dbos_user_id
LEFT JOIN dev_agg   da ON da.dbos_user_id = u.dbos_user_id
LEFT JOIN pay_agg   pa ON pa.cif          = c.cif
LEFT JOIN acc_agg   aa ON aa.cif          = c.cif
LEFT JOIN enr_agg   ea ON ea.cif          = c.cif
-- WHERE c.is_test_record = 0 AND c.is_staff = 0   -- remove the leading "--" to drop test and staff records
;
