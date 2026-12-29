<?code --
-- FILE 04_procedures.sql | database DataHub | objects 11 | extracted 2026-12-29 10:10:56
USE [DataHub];
GO

--#BEGIN [sec].[usp_refresh_customer_class] | SQL_STORED_PROCEDURE | modified 2026-09-13 15:38:08 | chars 4217 | sha256 F620A4335FD6E2B9EA7749FC8637C70C8AEE6C891DCD1711CC36B1B08E8A60E4
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/*------------------------------------------------------------------------------
  3.3  REFRESH CUSTOMER CLASSIFICATION FROM DimMapClient
  Class definitions are data. Terms inside a term_group are ANDed; term_groups
  are ORed. Columns are whitelisted by sec.customer_source_column AND verified
  against sys.columns; literals are escaped. Comparison is done on the string
  form so the class definition does not need to know the column's SQL type.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE [sec].[usp_refresh_customer_class]
    @customer_class_code VARCHAR(60) = NULL,
    @debug               BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @started DATETIME2(3) = SYSUTCDATETIME();
    DECLARE @src_object SYSNAME = 'rpt.vw_dim_map_client';
    DECLARE @bad NVARCHAR(1000), @sql NVARCHAR(MAX), @class VARCHAR(60), @where NVARCHAR(MAX);

    SELECT @bad = STRING_AGG(s.source_column, ', ')
    FROM   sec.customer_source_column AS s
    WHERE  NOT EXISTS (SELECT 1 FROM sys.columns AS c
                       WHERE c.object_id = OBJECT_ID(@src_object) AND c.name = s.source_column);
    IF @bad IS NOT NULL
        THROW 60011, 'sec.customer_source_column references columns absent from rpt.vw_dim_map_client.', 1;

    DECLARE class_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT cc.customer_class_code
        FROM   sec.customer_class AS cc
        WHERE  cc.is_active = 1
          AND  (@customer_class_code IS NULL OR cc.customer_class_code = @customer_class_code)
        ORDER BY cc.customer_class_code;

    OPEN class_cur;
    FETCH NEXT FROM class_cur INTO @class;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @where = NULL;

        -- OR across term groups, AND within a term group
        SELECT @where = STRING_AGG(g.grp_predicate, ' OR ')
        FROM (
            SELECT '(' + STRING_AGG(
                        'CAST(' + QUOTENAME(t.source_column) + ' AS VARCHAR(100)) '
                      + CASE t.operator WHEN 'EQ' THEN '= ' ELSE '<> ' END
                      + '''' + REPLACE(t.value, '''', '''''') + ''''
                   , ' AND ') + ')' AS grp_predicate
            FROM   sec.customer_class_term AS t
            WHERE  t.customer_class_code = @class
            GROUP BY t.term_group
        ) AS g;

        IF @where IS NULL
        BEGIN
            -- A class with no terms would classify everybody. Fail closed.
            DELETE FROM sec.customer_class_member WHERE customer_class_code = @class;
            INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status, message)
            VALUES ('CUSTOMER_CLASS', @started, SYSUTCDATETIME(), 0, 'WARN',
                    'Class ' + @class + ' has no terms; membership emptied.');
        END
        ELSE
        BEGIN
            SET @sql =
				N'WITH src AS (SELECT DISTINCT ' + QUOTENAME(@class, '''')
			  + N' AS customer_class_code, CAST(customer_no AS VARCHAR(50)) AS customer_no,'
			  + N' customer_key'
			  + N' FROM ' + @src_object + N' WHERE customer_no IS NOT NULL AND customer_key IS NOT NULL AND (' + @where + N'))'
			  + CHAR(13) + CHAR(10)
			  + N'MERGE sec.customer_class_member AS tgt' + CHAR(13) + CHAR(10)
			  + N'USING src ON tgt.customer_class_code = src.customer_class_code'
			  + N' AND tgt.customer_key = src.customer_key' + CHAR(13) + CHAR(10)
			  + N'WHEN NOT MATCHED BY TARGET THEN INSERT (customer_class_code, customer_no, customer_key)'
			  + N'  VALUES (src.customer_class_code, src.customer_no, src.customer_key)' + CHAR(13) + CHAR(10)
			  + N'WHEN NOT MATCHED BY SOURCE AND tgt.customer_class_code = '
			  + QUOTENAME(@class, '''') + N' THEN DELETE;';

            IF @debug = 1 PRINT @sql;
            EXEC sys.sp_executesql @sql;

            INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status, message)
            SELECT 'CUSTOMER_CLASS', @started, SYSUTCDATETIME(),
                   (SELECT COUNT(*) FROM sec.customer_class_member WHERE customer_class_code = @class),
                   'OK', @class;
        END

        FETCH NEXT FROM class_cur INTO @class;
    END

    CLOSE class_cur;
    DEALLOCATE class_cur;
END;


GO
--#END [sec].[usp_refresh_customer_class]

--#BEGIN [sec].[usp_refresh_employee_directory] | SQL_STORED_PROCEDURE | modified 2026-09-07 19:58:04 | chars 5812 | sha256 98A178F488EF928B5C87396954F6E0DCE615A005A4425EFBFBCB7980EEE1390B
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/*------------------------------------------------------------------------------
  3.1  REFRESH THE EMPLOYEE DIRECTORY AND ATTRIBUTES FROM rep.dim_user
  Adding a new hierarchy attribute = one row in sec.user_attribute_def + rerun.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE [sec].[usp_refresh_employee_directory]
    @debug BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @started DATETIME2(3) = SYSUTCDATETIME(), @rows INT = 0;
    DECLARE @sql NVARCHAR(MAX), @bad NVARCHAR(1000);

    -- Guard 1: every configured source column must actually exist on dim_user.
    SELECT @bad = STRING_AGG(d.source_column, ', ')
    FROM   sec.user_attribute_def AS d
    WHERE  d.is_active = 1
      AND  NOT EXISTS (SELECT 1 FROM sys.columns AS c
                       WHERE c.object_id = OBJECT_ID('rep.dim_user')
                         AND c.name = d.source_column);
    IF @bad IS NOT NULL
        THROW 60001, 'sec.user_attribute_def references columns absent from rep.dim_user.', 1;

    -- Guard 2: the login key must be unique among current, active employees.
    -- Failing loudly here is the whole point: a duplicate would silently union
    -- two people's access together.
    IF EXISTS (
        SELECT 1
        FROM   rep.dim_user AS u
        WHERE  u.is_current = 1
          ----AND  UPPER(LTRIM(RTRIM(u.status))) = 'ACTIVE'
          AND  u.flex_user_code IS NOT NULL
        GROUP BY UPPER(LTRIM(RTRIM(u.flex_user_code)))
        HAVING COUNT(*) > 1)
        THROW 60002, 'rep.dim_user contains duplicate current+active flex_user_code values. Refresh aborted.', 1;

    BEGIN TRAN;

        -- 3.1a  directory. Children are removed first: sec.employee is the FK
        --       parent of user_attribute and condition_set_member.
        SELECT CAST(UPPER(LTRIM(RTRIM(u.flex_user_code))) AS VARCHAR(50))  AS flex_user_code,
               CAST(UPPER(LTRIM(RTRIM(u.flex_user_code))) AS VARCHAR(128)) AS login_name
        INTO   #src_employee
        FROM   rep.dim_user AS u
        WHERE  u.is_current = 1
          ---AND  UPPER(LTRIM(RTRIM(u.status))) = 'ACTIVE'
          AND  u.flex_user_code IS NOT NULL
          AND  LEN(LTRIM(RTRIM(u.flex_user_code))) > 0;

        CREATE UNIQUE CLUSTERED INDEX ix_src_employee ON #src_employee(flex_user_code);

        DELETE ua FROM sec.user_attribute AS ua
        WHERE NOT EXISTS (SELECT 1 FROM #src_employee AS s WHERE s.flex_user_code = ua.flex_user_code);

        DELETE csm FROM sec.condition_set_member AS csm
        WHERE NOT EXISTS (SELECT 1 FROM #src_employee AS s WHERE s.flex_user_code = csm.flex_user_code);

        DELETE e FROM sec.employee AS e
        WHERE NOT EXISTS (SELECT 1 FROM #src_employee AS s WHERE s.flex_user_code = e.flex_user_code);

        MERGE sec.employee AS tgt
        USING #src_employee AS src ON tgt.flex_user_code = src.flex_user_code
        WHEN MATCHED AND tgt.login_name <> src.login_name
            THEN UPDATE SET tgt.login_name = src.login_name, tgt.refreshed_utc = SYSUTCDATETIME()
        WHEN NOT MATCHED BY TARGET
            THEN INSERT (flex_user_code, login_name) VALUES (src.flex_user_code, src.login_name);

        -- 3.1b  attributes: built from configuration, one UNION ALL branch per
        --       active attribute definition.
        SELECT @sql = STRING_AGG(CAST(x.branch AS NVARCHAR(MAX)),
                                 CHAR(13) + CHAR(10) + N'    UNION ALL' + CHAR(13) + CHAR(10))
                      WITHIN GROUP (ORDER BY x.attribute_code)
        FROM (
            SELECT d.attribute_code,
                   N'    SELECT e.flex_user_code, ' + QUOTENAME(d.attribute_code, '''')
                 + N' AS attribute_code,' + CHAR(13) + CHAR(10)
                 + N'           CAST(LTRIM(RTRIM(CAST(u.' + QUOTENAME(d.source_column)
                 + N' AS NVARCHAR(100)))) AS VARCHAR(50)) AS attribute_value' + CHAR(13) + CHAR(10)
                 + N'    FROM   rep.dim_user AS u' + CHAR(13) + CHAR(10)
                 + N'    JOIN   sec.employee AS e ON e.flex_user_code = UPPER(LTRIM(RTRIM(u.flex_user_code)))'
                 + CHAR(13) + CHAR(10)
                 + N'    WHERE  u.is_current = 1 '
                 + CHAR(13) + CHAR(10)
                 + N'      AND  LEN(LTRIM(RTRIM(CAST(u.' + QUOTENAME(d.source_column)
                 + N' AS NVARCHAR(100))))) > 0' AS branch
            FROM   sec.user_attribute_def AS d
            WHERE  d.is_active = 1
        ) AS x;

        IF @sql IS NULL OR LEN(@sql) = 0
            THROW 60003, 'No active rows in sec.user_attribute_def. Nothing to refresh.', 1;

        SET @sql = N'WITH src AS (' + CHAR(13) + CHAR(10) + @sql + N')' + CHAR(13) + CHAR(10)
                 + N'MERGE sec.user_attribute AS tgt' + CHAR(13) + CHAR(10)
                 + N'USING src ON tgt.flex_user_code = src.flex_user_code'
                 + N' AND tgt.attribute_code = src.attribute_code' + CHAR(13) + CHAR(10)
                 + N'WHEN MATCHED AND tgt.attribute_value <> src.attribute_value'
                 + N'  THEN UPDATE SET tgt.attribute_value = src.attribute_value' + CHAR(13) + CHAR(10)
                 + N'WHEN NOT MATCHED BY TARGET'
                 + N'  THEN INSERT (flex_user_code, attribute_code, attribute_value)'
                 + N'       VALUES (src.flex_user_code, src.attribute_code, src.attribute_value)' + CHAR(13) + CHAR(10)
                 + N'WHEN NOT MATCHED BY SOURCE THEN DELETE;';

        IF @debug = 1 PRINT @sql;
        EXEC sys.sp_executesql @sql;
        SET @rows = @@ROWCOUNT;

    COMMIT;

    INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status)
    SELECT 'EMPLOYEE_DIRECTORY', @started, SYSUTCDATETIME(),
           (SELECT COUNT(*) FROM sec.user_attribute), 'OK';
END;


GO
--#END [sec].[usp_refresh_employee_directory]

--#BEGIN [sec].[usp_deploy_report_view] | SQL_STORED_PROCEDURE | modified 2026-08-29 14:07:56 | chars 467 | sha256 3BF1EBDB2546674E33BC8C999133C57E0F3864407DC90482D562ACFCCE5E6EA6
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE   PROCEDURE sec.usp_deploy_report_view
    @report_code VARCHAR(60),
    @print_only  BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sql NVARCHAR(MAX) =
        (SELECT TOP (1) view_sql FROM sec.fn_generate_report_view(@report_code));

    IF @sql IS NULL THROW 60021, 'Unknown or inactive report_code.', 1;

    IF @print_only = 1 BEGIN PRINT @sql; RETURN; END;
    EXEC sys.sp_executesql @sql;
    PRINT 'Deployed secured view for ' + @report_code;
END;

GO
--#END [sec].[usp_deploy_report_view]

--#BEGIN [sec].[usp_refresh_condition_membership] | SQL_STORED_PROCEDURE | modified 2026-08-29 13:50:34 | chars 1505 | sha256 4A1E2BEB92D7ED9CB8C0886BCEC85941554522219174DD1A76E6C7B6A959640F
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/*------------------------------------------------------------------------------
  3.2  REFRESH AUDIENCE / MEMBER-FILTER MEMBERSHIP
  Single evaluator (sec.fn_condition_set_members) materialised for fast,
  auditable runtime lookups. Pass a code to refresh one set after a config edit.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE sec.usp_refresh_condition_membership
    @condition_set_code VARCHAR(60) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @started DATETIME2(3) = SYSUTCDATETIME();

    BEGIN TRAN;

        MERGE sec.condition_set_member AS t
        USING (SELECT m.condition_set_code, m.flex_user_code
               FROM   sec.fn_condition_set_members(@condition_set_code) AS m) AS s
           ON  t.condition_set_code = s.condition_set_code
           AND t.flex_user_code     = s.flex_user_code
        WHEN NOT MATCHED BY TARGET
            THEN INSERT (condition_set_code, flex_user_code)
                 VALUES (s.condition_set_code, s.flex_user_code)
        WHEN NOT MATCHED BY SOURCE
             AND (@condition_set_code IS NULL OR t.condition_set_code = @condition_set_code)
            THEN DELETE;

    COMMIT;

    INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status, message)
    SELECT 'CONDITION_MEMBERSHIP', @started, SYSUTCDATETIME(),
           (SELECT COUNT(*) FROM sec.condition_set_member), 'OK',
           ISNULL(@condition_set_code, '(all sets)');
END;

GO
--#END [sec].[usp_refresh_condition_membership]

--#BEGIN [sec].[usp_validate_configuration] | SQL_STORED_PROCEDURE | modified 2026-08-29 14:08:08 | chars 5971 | sha256 138C65A2012C84A5E940BF3062EC5F5E37705134E1571DE3481389F7CF7564A2
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/*------------------------------------------------------------------------------
  3.9  CONFIGURATION VALIDATION AND DRIFT DETECTION
  Run in CI and before every release. This is the control that stops
  configuration and enforcement from silently diverging.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE sec.usp_validate_configuration
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @findings TABLE (severity VARCHAR(10), check_name VARCHAR(60), detail NVARCHAR(500));

    -- A condition set with no conditions matches nobody; almost always a mistake.
    INSERT @findings
    SELECT 'ERROR', 'EMPTY_CONDITION_SET',
           'Condition set ' + s.condition_set_code + ' has no conditions and will match nobody.'
    FROM   sec.condition_set AS s
    WHERE  s.is_active = 1
      AND  NOT EXISTS (SELECT 1 FROM sec.condition AS c WHERE c.condition_set_code = s.condition_set_code);

    -- IN / NOT_IN with no values.
    INSERT @findings
    SELECT 'ERROR', 'CONDITION_WITHOUT_VALUES',
           'Condition ' + c.condition_set_code + '.' + c.attribute_code + ' uses ' + c.operator + ' with no values.'
    FROM   sec.condition AS c
    WHERE  c.operator IN ('IN','NOT_IN')
      AND  NOT EXISTS (SELECT 1 FROM sec.condition_value AS v
                       WHERE v.condition_set_code = c.condition_set_code
                         AND v.attribute_code     = c.attribute_code);

    -- An audience nobody is in: valid, but usually a typo in a code value.
    INSERT @findings
    SELECT 'WARN', 'AUDIENCE_WITH_NO_MEMBERS',
           'Audience ' + s.condition_set_code + ' currently matches no employees.'
    FROM   sec.condition_set AS s
    WHERE  s.is_active = 1
      AND  EXISTS (SELECT 1 FROM sec.access_rule AS r WHERE r.audience_code = s.condition_set_code AND r.is_active = 1)
      AND  NOT EXISTS (SELECT 1 FROM sec.condition_set_member AS m WHERE m.condition_set_code = s.condition_set_code);

    -- A rule clause whose predicate code does not exist.
    INSERT @findings
    SELECT 'ERROR', 'DANGLING_PREDICATE',
           'Rule ' + c.rule_code + ' references ' + c.predicate_type + ' ' + c.predicate_code + ' which does not exist or is inactive.'
    FROM   sec.access_rule_clause AS c
    JOIN   sec.predicate_type AS pt ON pt.predicate_type = c.predicate_type
    WHERE  (pt.resolves_from = 'ACTOR_SCOPE'
            AND NOT EXISTS (SELECT 1 FROM sec.actor_scope AS a
                            WHERE a.actor_scope_code = c.predicate_code AND a.is_active = 1))
       OR  (pt.resolves_from = 'CUSTOMER_CLASS'
            AND NOT EXISTS (SELECT 1 FROM sec.customer_class AS k
                            WHERE k.customer_class_code = c.predicate_code AND k.is_active = 1));

    -- A rule needs a column in the role its predicate targets.
    INSERT @findings
    SELECT 'ERROR', 'MISSING_REPORT_COLUMN',
           'Rule ' + r.rule_code + ' uses ' + c.predicate_type + ' but report ' + r.report_code
           + ' has no active column in role ' + pt.column_role + '.'
    FROM   sec.access_rule AS r
    JOIN   sec.access_rule_clause AS c ON c.rule_code = r.rule_code
    JOIN   sec.predicate_type AS pt ON pt.predicate_type = c.predicate_type
    WHERE  r.is_active = 1
      AND  NOT EXISTS (SELECT 1 FROM sec.report_column AS rc
                       WHERE rc.report_code = r.report_code
                         AND rc.column_role = pt.column_role
                         AND rc.is_active   = 1);

    -- A SCOPED rule with no clauses would grant everything. Fail loudly.
    INSERT @findings
    SELECT 'ERROR', 'SCOPED_RULE_WITHOUT_CLAUSES',
           'Rule ' + r.rule_code + ' has effect SCOPED but no clauses; it would return every row.'
    FROM   sec.access_rule AS r
    WHERE  r.is_active = 1 AND r.effect = 'SCOPED'
      AND  NOT EXISTS (SELECT 1 FROM sec.access_rule_clause AS c WHERE c.rule_code = r.rule_code);

    -- A report with rules but no deployed secured view.
    INSERT @findings
    SELECT 'ERROR', 'SECURED_VIEW_MISSING',
           'Report ' + p.report_code + ' has active rules but ' + p.secured_object + ' does not exist.'
    FROM   sec.report AS p
    WHERE  p.is_active = 1
      AND  EXISTS (SELECT 1 FROM sec.access_rule AS r WHERE r.report_code = p.report_code AND r.is_active = 1)
      AND  OBJECT_ID(p.secured_object) IS NULL;

    -- DRIFT: the deployed view no longer matches what the configuration generates.
    INSERT @findings
    SELECT 'ERROR', 'SECURED_VIEW_DRIFT',
           'Report ' + p.report_code + ': deployed view differs from the generated definition. Redeploy it.'
    FROM   sec.report AS p
    CROSS  APPLY sec.fn_generate_report_view(p.report_code) AS g
    WHERE  p.is_active = 1
      AND  OBJECT_ID(p.secured_object) IS NOT NULL
      AND  REPLACE(REPLACE(REPLACE(REPLACE(OBJECT_DEFINITION(OBJECT_ID(p.secured_object)),
                                            'CREATE OR ALTER VIEW', 'CREATE VIEW'),
                                    CHAR(13), ''), CHAR(10), ''), ' ', '')
        <> REPLACE(REPLACE(REPLACE(REPLACE(g.view_sql,
                                            'CREATE OR ALTER VIEW', 'CREATE VIEW'),
                                    CHAR(13), ''), CHAR(10), ''), ' ', '');

    -- Staleness of the materialised sets.
    INSERT @findings
    SELECT 'WARN', 'STALE_REFRESH',
           'Component ' + x.component + ' last refreshed ' + CONVERT(VARCHAR(19), x.last_ok, 120) + ' UTC.'
    FROM (
        SELECT component, MAX(finished_utc) AS last_ok
        FROM   sec.refresh_log
        WHERE  status = 'OK'
        GROUP BY component
    ) AS x
    WHERE  x.last_ok < DATEADD(HOUR, -26, SYSUTCDATETIME());

    SELECT severity, check_name, detail FROM @findings ORDER BY CASE severity WHEN 'ERROR' THEN 1 ELSE 2 END, check_name;

    IF EXISTS (SELECT 1 FROM @findings WHERE severity = 'ERROR')
        RAISERROR('sec.usp_validate_configuration found ERROR-level findings. See result set.', 11, 1);
END;

GO
--#END [sec].[usp_validate_configuration]

--#BEGIN [sec].[usp_refresh_customer_portfolio] | SQL_STORED_PROCEDURE | modified 2026-10-19 12:01:18 | chars 2106 | sha256 4154AE53EB57DEBA0ADDEE4765CE77262500C1F828A79B677E8FC3C04AAEBA13
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE   PROCEDURE [sec].[usp_refresh_customer_portfolio]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @started DATETIME2(3) = SYSUTCDATETIME();

    IF OBJECT_ID('rep.vw_Routing') IS NULL
    BEGIN
        INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status, message)
        VALUES ('CUSTOMER_PORTFOLIO', @started, SYSUTCDATETIME(), 0, 'SKIPPED',
                'rep.vw_Routing not present; portfolio source not configured.');
        RETURN;
    END;

    BEGIN TRAN;

        ;WITH src AS
        (
            SELECT DISTINCT
                   CAST(r.Customer_ID AS VARCHAR(50)) AS customer_no,
                   CASE WHEN f.attribute_value = 'Bkam' THEN 'BKAM' ELSE 'BCRM' END AS portfolio_type,
                   e.flex_user_code AS owner_flex_user_code
            FROM   rpt.vw_Routing AS r
            JOIN   sec.employee AS e
                   ON e.flex_user_code = UPPER(LTRIM(RTRIM(CAST(r.crm_kam_code AS VARCHAR(50)))))
            JOIN   sec.user_attribute AS f
                   ON  f.flex_user_code = e.flex_user_code
                   AND f.attribute_code = 'FLAG'
            WHERE  r.Customer_ID IS NOT NULL
              AND  f.attribute_value IN ('Bkam','Bcrm')
        )
        MERGE sec.customer_portfolio AS tgt
        USING src ON tgt.customer_no = src.customer_no AND tgt.portfolio_type = src.portfolio_type
        WHEN MATCHED AND tgt.owner_flex_user_code <> src.owner_flex_user_code
            THEN UPDATE SET tgt.owner_flex_user_code = src.owner_flex_user_code,
                            tgt.refreshed_utc = SYSUTCDATETIME()
        WHEN NOT MATCHED BY TARGET
            THEN INSERT (customer_no, portfolio_type, owner_flex_user_code)
                 VALUES (src.customer_no, src.portfolio_type, src.owner_flex_user_code)
        WHEN NOT MATCHED BY SOURCE
            THEN DELETE;

    COMMIT;

    INSERT sec.refresh_log (component, started_utc, finished_utc, row_count, status)
    SELECT 'CUSTOMER_PORTFOLIO', @started, SYSUTCDATETIME(),
           (SELECT COUNT(*) FROM sec.customer_portfolio), 'OK';
END;


GO
--#END [sec].[usp_refresh_customer_portfolio]

--#BEGIN [sec].[usp_explain_access] | SQL_STORED_PROCEDURE | modified 2026-09-07 12:31:20 | chars 2607 | sha256 EC01C75AAF9D72AF88ADD61B67A854770BA52D81B8978998C7D8182C7795E5CC
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/*------------------------------------------------------------------------------
  3.7  DIAGNOSTICS  —  "why does this person see what they see?"
  The single most useful operational tool in the engine. Runs for ANY user
  without impersonation, which is what makes acceptance testing practical.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE sec.usp_explain_access
    @flex_user_code VARCHAR(50),
    @report_code    VARCHAR(60)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 'Decision' AS section, d.access_level, d.decision_reason
    FROM   sec.fn_access_decision_for(@flex_user_code, @report_code) AS d;

    SELECT 'Employee attributes' AS section, ua.attribute_code, ua.attribute_value
    FROM   sec.user_attribute AS ua
    WHERE  ua.flex_user_code = @flex_user_code
    ORDER BY ua.attribute_code;

    SELECT 'Audiences matched' AS section, m.condition_set_code, s.description
    FROM   sec.condition_set_member AS m
    JOIN   sec.condition_set AS s ON s.condition_set_code = m.condition_set_code
    WHERE  m.flex_user_code = @flex_user_code
    ORDER BY m.condition_set_code;

    SELECT 'Rules fired' AS section, r.rule_code, r.audience_code, r.effect, r.note
    FROM   sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
    ORDER BY CASE r.effect WHEN 'DENY' THEN 1 WHEN 'FULL' THEN 2 ELSE 3 END, r.rule_code;

    SELECT 'Rule matrix' AS section, m.*
    FROM   sec.fn_rule_matrix_for(@flex_user_code, @report_code) AS m
    ORDER BY m.rule_code;

    SELECT 'Resolved scope values' AS section, v.predicate_type, v.predicate_code,
           COUNT(*) AS value_count,
           CAST(LEFT((SELECT STRING_AGG(x.member_value, ',')
                      FROM (SELECT TOP (20) member_value
                            FROM sec.fn_scope_values_for(@flex_user_code, @report_code) AS i
                            WHERE i.predicate_type = v.predicate_type
                              AND i.predicate_code = v.predicate_code
                            ORDER BY member_value) AS x), 400) AS VARCHAR(400)) AS sample_values
    FROM   sec.fn_scope_values_for(@flex_user_code, @report_code) AS v
    GROUP BY v.predicate_type, v.predicate_code;

    SELECT 'Customer classes referenced' AS section,
           m.customer_class_code,
           (SELECT COUNT(*) FROM sec.customer_class_member AS cm
            WHERE cm.customer_class_code = m.customer_class_code) AS customer_count
    FROM   sec.fn_rule_matrix_for(@flex_user_code, @report_code) AS m
    WHERE  m.customer_class_code IS NOT NULL
    GROUP BY m.customer_class_code;
END;

GO
--#END [sec].[usp_explain_access]

--#BEGIN [sec].[usp_log_report_access] | SQL_STORED_PROCEDURE | modified 2026-08-29 14:06:53 | chars 2292 | sha256 858899CC564BB5BC88EDCFCC6C7382C9449E408665C8193FBDFF4562A7349CBA
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/*------------------------------------------------------------------------------
  3.6  AUDIT
  EXECUTE AS OWNER so report consumers need no INSERT right, while
  ORIGINAL_LOGIN() inside fn_current_employee still resolves the real caller.
  Failures are recorded, not swallowed silently: a suppressed audit that leaves
  no trace is how audit gaps become invisible.
------------------------------------------------------------------------------*/
CREATE   PROCEDURE sec.usp_log_report_access
    @report_code     VARCHAR(60),
    @effective_login VARCHAR(128) = NULL   -- supplied only by a trusted caller
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;

    -- An asserted identity is honoured only from a registered reporting service
    -- account. Anyone else supplying @effective_login is ignored, not trusted.
    IF @effective_login IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM sec.trusted_caller AS tc
                       WHERE tc.login_name = ORIGINAL_LOGIN() AND tc.is_active = 1)
        SET @effective_login = NULL;

    BEGIN TRY
        DECLARE @flex VARCHAR(50) =
            COALESCE((SELECT TOP (1) flex_user_code FROM sec.fn_resolve_login(@effective_login)
                      ORDER BY flex_user_code),
                     (SELECT TOP (1) flex_user_code FROM sec.fn_current_employee()
                      ORDER BY flex_user_code));

        INSERT sec.access_log
            (original_login, effective_login, flex_user_code, report_code,
             access_level, decision_reason, rule_count, session_id, host_name, app_name)
        SELECT ORIGINAL_LOGIN(), @effective_login, @flex, @report_code,
               d.access_level, d.decision_reason,
               (SELECT COUNT(*) FROM sec.fn_matched_rules_for(@flex, @report_code)),
               @@SPID, HOST_NAME(), APP_NAME()
        FROM   sec.fn_access_decision_for(@flex, @report_code) AS d;
    END TRY
    BEGIN CATCH
        -- A failed audit must not fail a report, but it must leave a trace.
        BEGIN TRY
            INSERT sec.refresh_log (component, started_utc, finished_utc, status, message)
            VALUES ('ACCESS_LOG_FAILURE', SYSUTCDATETIME(), SYSUTCDATETIME(), 'ERROR',
                    LEFT(ERROR_MESSAGE(), 2000));
        END TRY BEGIN CATCH END CATCH
    END CATCH
END;

GO
--#END [sec].[usp_log_report_access]

--#BEGIN [sec].[usp_refresh_user_access] | SQL_STORED_PROCEDURE | modified 2026-09-07 12:31:20 | chars 3535 | sha256 D0CB67C590577B0032D20929D65C0234094486F6D80503EF8D16609B6D0EB466
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE   PROCEDURE sec.usp_refresh_user_access
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @started DATETIME2(3) = SYSUTCDATETIME();
    DECLARE @rows    INT;

    BEGIN TRY
        BEGIN TRAN;

        DELETE FROM sec.user_scope_value;
        DELETE FROM sec.user_rule_matrix;
        DELETE FROM sec.user_access;

        ----------------------------------------------------------------------
        -- 2a. The decision, for every employee and every active report.
        --     NONE rows are kept so the banner can report the reason without
        --     falling back to the function chain.
        ----------------------------------------------------------------------
        INSERT sec.user_access (flex_user_code, report_code, access_level, decision_reason)
        SELECT e.flex_user_code, p.report_code, d.access_level, d.decision_reason
        FROM   sec.employee AS e
        CROSS  JOIN sec.report AS p
        CROSS  APPLY sec.fn_access_decision_for(e.flex_user_code, p.report_code) AS d
        WHERE  p.is_active = 1;

        SET @rows = @@ROWCOUNT;

        ----------------------------------------------------------------------
        -- 2b. The rule matrix, only for users who are actually SCOPED.
        ----------------------------------------------------------------------
        INSERT sec.user_rule_matrix
              (flex_user_code, report_code, rule_code, customer_class_code,
               customer_portfolio_scope, portfolio_scope_code,
               input_user_scope_code, branch_scope_code)
        SELECT ua.flex_user_code, ua.report_code, m.rule_code, m.customer_class_code,
               m.customer_portfolio_scope, m.portfolio_scope_code,
               m.input_user_scope_code, m.branch_scope_code
        FROM   sec.user_access AS ua
        CROSS  APPLY sec.fn_rule_matrix_for(ua.flex_user_code, ua.report_code) AS m
        WHERE  ua.access_level = 'SCOPED';

        ----------------------------------------------------------------------
        -- 2c. The resolved scope values, same population.
        ----------------------------------------------------------------------
        INSERT sec.user_scope_value
              (flex_user_code, report_code, predicate_type, predicate_code, member_value)
        SELECT DISTINCT ua.flex_user_code, ua.report_code,
               sv.predicate_type, sv.predicate_code, sv.member_value
        FROM   sec.user_access AS ua
        CROSS  APPLY sec.fn_scope_values_for(ua.flex_user_code, ua.report_code) AS sv
        WHERE  ua.access_level = 'SCOPED';

        COMMIT;

        -- Statistics matter here: this is the whole point of the exercise.
        UPDATE STATISTICS sec.user_access       WITH FULLSCAN;
        UPDATE STATISTICS sec.user_rule_matrix  WITH FULLSCAN;
        UPDATE STATISTICS sec.user_scope_value  WITH FULLSCAN;

        INSERT sec.refresh_log (component, status, row_count, message, started_utc, finished_utc)
        VALUES ('USER_ACCESS', 'OK', @rows,
                CONCAT('decisions=', @rows,
                       ' matrix=',  (SELECT COUNT(*) FROM sec.user_rule_matrix),
                       ' scope=',   (SELECT COUNT(*) FROM sec.user_scope_value)),
                @started, SYSUTCDATETIME());
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        INSERT sec.refresh_log (component, status, row_count, message, started_utc, finished_utc)
        VALUES ('USER_ACCESS', 'ERROR', 0, ERROR_MESSAGE(), @started, SYSUTCDATETIME());
        THROW;
    END CATCH
END

GO
--#END [sec].[usp_refresh_user_access]

--#BEGIN [sec].[usp_begin_report_session] | SQL_STORED_PROCEDURE | modified 2026-10-07 11:04:55 | chars 1449 | sha256 A1E2E248C2033A29ECBAB892F0BFB7E7E45515CF823CAA4116CE70943F42C09E
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE   PROCEDURE sec.usp_begin_report_session
    @report_code     VARCHAR(60),
    @ssrs_user_name  NVARCHAR(128) = NULL,   -- SSRS passes =User!UserID
    @write_log       BIT           = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @caller VARCHAR(128) =
        (SELECT n.login_name FROM sec.fn_normalise_login(ORIGINAL_LOGIN()) AS n);
    DECLARE @asserted VARCHAR(128) =
        (SELECT n.login_name FROM sec.fn_normalise_login(@ssrs_user_name) AS n);   -- '' when NULL
    DECLARE @is_trusted BIT =
        CASE WHEN EXISTS (SELECT 1 FROM sec.trusted_caller AS tc
                          WHERE tc.login_name = ORIGINAL_LOGIN() AND tc.is_active = 1)
             THEN 1 ELSE 0 END;

    -- Non-NULL only when the caller speaks for a DIFFERENT user.
    DECLARE @effective VARCHAR(128) = NULL;

    IF @asserted <> '' AND @asserted <> @caller
    BEGIN
        IF @is_trusted = 0
            THROW 60031, 'This login is not permitted to assert another user''s identity.', 1;

        SET @effective = @asserted;
    END;

    -- Always (re)set: a pooled connection must never carry a previous user.
    EXEC sys.sp_set_session_context @key = N'sec.effective_login',
                                    @value = @effective,
                                    @read_only = 0;

    IF @write_log = 1
        EXEC sec.usp_log_report_access @report_code = @report_code,
                                       @effective_login = @effective;
END;

GO
--#END [sec].[usp_begin_report_session]

--#BEGIN [sec].[usp_refresh_all] | SQL_STORED_PROCEDURE | modified 2026-09-06 18:34:28 | chars 1758 | sha256 F5CF5AD9A560E3AE21F0471155AAE09027346B74263956C8F9F62DA4C9EDECAA
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO




/*------------------------------------------------------------------------------
  3.4  REFRESH CUSTOMER PORTFOLIO
  ******************************************************************************
  * OPEN QUESTION FOR THE BUSINESS.                                            *
  * Report 2 (Customer Total Transactions) has no CRM Code column, but Business *
  * KAMs must still see their own portfolio there. That requires a customer ->  *
  * owner mapping, which exists in neither dim_user nor DimMapClient.          *
  *                                                                            *
  * The derivation below reads the assignment from the Routing feed, which is   *
  * the only place in scope that carries it. Replace the body with the          *
  * authoritative CRM source once it is identified. Nothing else changes.       *
  ******************************************************************************
------------------------------------------------------------------------------*/

/*------------------------------------------------------------------------------
  3.5  ORCHESTRATOR  —  schedule this nightly, and run it after any config change
------------------------------------------------------------------------------*/
CREATE   PROCEDURE [sec].[usp_refresh_all]
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sec.usp_refresh_employee_directory;      -- order matters: attributes first,
    EXEC sec.usp_refresh_condition_membership;    -- membership depends on them,
    EXEC sec.usp_refresh_customer_class;          -- then the customer sets,
    EXEC sec.usp_refresh_customer_portfolio;      -- then the portfolio map.
	EXEC sec.usp_refresh_user_access; -- access of users
	----EXEC sec.usp_refresh_visible_customer; 
END;


GO
--#END [sec].[usp_refresh_all]
-- END OF FILE 04_procedures.sql
--?>