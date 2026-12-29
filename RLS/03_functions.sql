<?code --
-- FILE 03_functions.sql | database DataHub | objects 14 | extracted 2026-12-29 10:10:56
USE [DataHub];
GO

--#BEGIN [sec].[fn_actor_scope_members_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:46:55 | chars 1373 | sha256 B13EF3A99E2240F2FADCEB8961F9A27A88B2E855E7E4866BDDB74FDEB30CE7DD
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_actor_scope_members_for (@flex_user_code VARCHAR(50))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT s.actor_scope_code, t.flex_user_code AS member_flex_user_code
    FROM   sec.actor_scope AS s
    CROSS  JOIN sec.employee AS t
    WHERE  s.is_active = 1
      AND  EXISTS (SELECT 1 FROM sec.employee AS me WHERE me.flex_user_code = @flex_user_code)
      AND  (
              ( s.peer_mode = 'SELF'  AND t.flex_user_code = @flex_user_code )
           OR ( s.peer_mode = 'GLOBAL' )
           OR ( s.peer_mode = 'PEER'
                AND EXISTS (SELECT 1
                            FROM   sec.user_attribute AS ta
                            JOIN   sec.user_attribute AS ma
                                   ON  ma.attribute_code  = ta.attribute_code
                                   AND ma.attribute_value = ta.attribute_value
                            WHERE  ta.attribute_code = s.peer_attribute_code
                              AND  ta.flex_user_code = t.flex_user_code
                              AND  ma.flex_user_code = @flex_user_code) )
           )
      AND  ( s.member_condition_set_code IS NULL
             OR EXISTS (SELECT 1 FROM sec.condition_set_member AS m
                        WHERE m.condition_set_code = s.member_condition_set_code
                          AND m.flex_user_code     = t.flex_user_code) );

GO
--#END [sec].[fn_actor_scope_members_for]

--#BEGIN [sec].[fn_condition_set_members] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:46:35 | chars 2738 | sha256 038C66AB2D7799B4BEB1E416F98DAA4B47BA00D23AFFD0628B79D629DD03A682
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_condition_set_members (@condition_set_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT s.condition_set_code, e.flex_user_code
    FROM   sec.condition_set AS s
    CROSS  JOIN sec.employee AS e
    WHERE  s.is_active = 1
      AND  (@condition_set_code IS NULL OR s.condition_set_code = @condition_set_code)
      -- fail closed: a set with no conditions matches nobody
      AND  EXISTS (SELECT 1 FROM sec.condition AS g
                   WHERE g.condition_set_code = s.condition_set_code)
      -- every condition in the set must be satisfied (AND)
      AND  NOT EXISTS
      (
          SELECT 1
          FROM   sec.condition AS c
          WHERE  c.condition_set_code = s.condition_set_code
            AND  NOT EXISTS
            (
                SELECT 1
                WHERE
                    ( c.operator = 'IN'
                      AND EXISTS (SELECT 1
                                  FROM   sec.user_attribute AS ua
                                  JOIN   sec.condition_value AS cv
                                         ON  cv.condition_set_code = c.condition_set_code
                                         AND cv.attribute_code     = c.attribute_code
                                         AND cv.value              = ua.attribute_value
                                  WHERE  ua.flex_user_code = e.flex_user_code
                                    AND  ua.attribute_code = c.attribute_code) )
                 OR ( c.operator = 'NOT_IN'
                      AND NOT EXISTS (SELECT 1
                                      FROM   sec.user_attribute AS ua
                                      JOIN   sec.condition_value AS cv
                                             ON  cv.condition_set_code = c.condition_set_code
                                             AND cv.attribute_code     = c.attribute_code
                                             AND cv.value              = ua.attribute_value
                                      WHERE  ua.flex_user_code = e.flex_user_code
                                        AND  ua.attribute_code = c.attribute_code) )
                 OR ( c.operator = 'IS_EMPTY'
                      AND NOT EXISTS (SELECT 1 FROM sec.user_attribute AS ua
                                      WHERE ua.flex_user_code = e.flex_user_code
                                        AND ua.attribute_code = c.attribute_code) )
                 OR ( c.operator = 'IS_NOT_EMPTY'
                      AND EXISTS (SELECT 1 FROM sec.user_attribute AS ua
                                  WHERE ua.flex_user_code = e.flex_user_code
                                    AND ua.attribute_code = c.attribute_code) )
            )
      );

GO
--#END [sec].[fn_condition_set_members]

--#BEGIN [sec].[fn_generate_report_view] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 14:07:39 | chars 6197 | sha256 6174E4B0E0FAEDBDED05947FB89496ADCBD6F6B48D0F49FA7B5E9044FDCC83C8
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


/*------------------------------------------------------------------------------
  3.8  SECURED VIEW GENERATOR
  Emits the CREATE OR ALTER VIEW statement for a report from configuration.
  The generated SQL is deliberately readable and statically typed: genericity
  lives in the generator, not in a runtime interpreter, so every deployed view
  produces a sargable plan a DBA can read.
------------------------------------------------------------------------------*/
CREATE   FUNCTION sec.fn_generate_report_view (@report_code VARCHAR(60))
RETURNS TABLE
AS
RETURN
    WITH r AS
    (
        SELECT p.report_code, p.base_object, p.secured_object
        FROM   sec.report AS p
        WHERE  p.report_code = @report_code AND p.is_active = 1
    ),
    cols AS
    (
        -- One comma-separated expression list per column role. Two columns in
        -- the same role (debit / credit) become an IN list, which is ANY-of.
        SELECT rc.column_role,
               STRING_AGG(
                   CAST(CASE WHEN rc.cast_as IS NULL
                             THEN 't.' + QUOTENAME(rc.data_column)
                             ELSE 'CAST(t.' + QUOTENAME(rc.data_column) + ' AS ' + rc.cast_as + ')'
                        END AS NVARCHAR(MAX)), ', ')
                   WITHIN GROUP (ORDER BY rc.ordinal, rc.data_column) AS col_list
        FROM   sec.report_column AS rc
        WHERE  rc.report_code = @report_code AND rc.is_active = 1
        GROUP BY rc.column_role
    )
    SELECT
        r.report_code,
          CAST('CREATE OR ALTER VIEW ' AS NVARCHAR(MAX)) + r.secured_object + CHAR(13)+CHAR(10)
        + 'AS' + CHAR(13)+CHAR(10)
        + '/* GENERATED BY sec.fn_generate_report_view - DO NOT EDIT BY HAND.' + CHAR(13)+CHAR(10)
        + '   Regenerate with: EXEC sec.usp_deploy_report_view ''' + r.report_code + '''; */' + CHAR(13)+CHAR(10)
        + 'SELECT t.*' + CHAR(13)+CHAR(10)
        + 'FROM   ' + r.base_object + ' AS t' + CHAR(13)+CHAR(10)
        + 'CROSS  JOIN sec.fn_access_decision(''' + r.report_code + ''') AS d' + CHAR(13)+CHAR(10)
        + 'WHERE  d.access_level = ''FULL''' + CHAR(13)+CHAR(10)
        + '   OR (d.access_level = ''SCOPED'' AND EXISTS (' + CHAR(13)+CHAR(10)
        + '        SELECT 1' + CHAR(13)+CHAR(10)
        + '        FROM   sec.fn_rule_matrix(''' + r.report_code + ''') AS m' + CHAR(13)+CHAR(10)
        + '        WHERE  1 = 1' + CHAR(13)+CHAR(10)

        -- CUSTOMER_CLASS  ->  role CUSTOMER
        + ISNULL(
            '          AND (m.customer_class_code IS NULL OR EXISTS (' + CHAR(13)+CHAR(10)
          + '                 SELECT 1 FROM sec.customer_class_member AS cm' + CHAR(13)+CHAR(10)
          + '                 WHERE  cm.customer_class_code = m.customer_class_code' + CHAR(13)+CHAR(10)
          + '                   AND  cm.customer_no IN (' + cu.col_list + ')))' + CHAR(13)+CHAR(10)
          , '          AND m.customer_class_code IS NULL' + CHAR(13)+CHAR(10))

        -- CUSTOMER_PORTFOLIO  ->  role CUSTOMER (owner reached via sec.customer_portfolio)
        + ISNULL(
            '          AND (m.customer_portfolio_scope IS NULL OR EXISTS (' + CHAR(13)+CHAR(10)
          + '                 SELECT 1 FROM sec.customer_portfolio AS cp' + CHAR(13)+CHAR(10)
          + '                 JOIN   sec.fn_scope_values(''' + r.report_code + ''') AS sv' + CHAR(13)+CHAR(10)
          + '                        ON  sv.predicate_type = ''CUSTOMER_PORTFOLIO''' + CHAR(13)+CHAR(10)
          + '                        AND sv.predicate_code = m.customer_portfolio_scope' + CHAR(13)+CHAR(10)
          + '                        AND sv.member_value   = cp.owner_flex_user_code' + CHAR(13)+CHAR(10)
          + '                 WHERE  cp.customer_no IN (' + cu.col_list + ')))' + CHAR(13)+CHAR(10)
          , '          AND m.customer_portfolio_scope IS NULL' + CHAR(13)+CHAR(10))

        -- PORTFOLIO_SCOPE  ->  role PORTFOLIO_OWNER (CRM Code / CRM Code Debit / CRM Code Credit)
        + ISNULL(
            '          AND (m.portfolio_scope_code IS NULL OR EXISTS (' + CHAR(13)+CHAR(10)
          + '                 SELECT 1 FROM sec.fn_scope_values(''' + r.report_code + ''') AS sv' + CHAR(13)+CHAR(10)
          + '                 WHERE  sv.predicate_type = ''PORTFOLIO_SCOPE''' + CHAR(13)+CHAR(10)
          + '                   AND  sv.predicate_code = m.portfolio_scope_code' + CHAR(13)+CHAR(10)
          + '                   AND  sv.member_value  IN (' + po.col_list + ')))' + CHAR(13)+CHAR(10)
          , '          AND m.portfolio_scope_code IS NULL' + CHAR(13)+CHAR(10))

        -- INPUT_USER_SCOPE  ->  role INPUT_USER (who keyed the transaction)
        + ISNULL(
            '          AND (m.input_user_scope_code IS NULL OR EXISTS (' + CHAR(13)+CHAR(10)
          + '                 SELECT 1 FROM sec.fn_scope_values(''' + r.report_code + ''') AS sv' + CHAR(13)+CHAR(10)
          + '                 WHERE  sv.predicate_type = ''INPUT_USER_SCOPE''' + CHAR(13)+CHAR(10)
          + '                   AND  sv.predicate_code = m.input_user_scope_code' + CHAR(13)+CHAR(10)
          + '                   AND  sv.member_value  IN (' + iu.col_list + ')))' + CHAR(13)+CHAR(10)
          , '          AND m.input_user_scope_code IS NULL' + CHAR(13)+CHAR(10))

        -- BRANCH_SCOPE  ->  role BRANCH
        + ISNULL(
            '          AND (m.branch_scope_code IS NULL OR EXISTS (' + CHAR(13)+CHAR(10)
          + '                 SELECT 1 FROM sec.fn_scope_values(''' + r.report_code + ''') AS sv' + CHAR(13)+CHAR(10)
          + '                 WHERE  sv.predicate_type = ''BRANCH_SCOPE''' + CHAR(13)+CHAR(10)
          + '                   AND  sv.predicate_code = m.branch_scope_code' + CHAR(13)+CHAR(10)
          + '                   AND  sv.member_value  IN (' + br.col_list + ')))' + CHAR(13)+CHAR(10)
          , '          AND m.branch_scope_code IS NULL' + CHAR(13)+CHAR(10))

        + '   ));'
        AS view_sql
    FROM   r
    LEFT   JOIN cols AS cu ON cu.column_role = 'CUSTOMER'
    LEFT   JOIN cols AS po ON po.column_role = 'PORTFOLIO_OWNER'
    LEFT   JOIN cols AS iu ON iu.column_role = 'INPUT_USER'
    LEFT   JOIN cols AS br ON br.column_role = 'BRANCH';

GO
--#END [sec].[fn_generate_report_view]

--#BEGIN [sec].[fn_matched_rules_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:47:24 | chars 711 | sha256 B41F5F31AE527536C3D8557C691A8583BD5A7BC1E277FBC24DD8B59C76626AFC
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_matched_rules_for (@flex_user_code VARCHAR(50), @report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT r.rule_code, r.report_code, r.audience_code, r.effect, r.note
    FROM   sec.access_rule AS r
    JOIN   sec.report      AS p ON p.report_code = r.report_code AND p.is_active = 1
    JOIN   sec.condition_set_member AS m
           ON  m.condition_set_code = r.audience_code
           AND m.flex_user_code     = @flex_user_code
    WHERE  r.report_code = @report_code
      AND  r.is_active   = 1
      AND  (r.valid_from IS NULL OR r.valid_from <= CAST(SYSDATETIME() AS DATE))
      AND  (r.valid_to   IS NULL OR r.valid_to   >= CAST(SYSDATETIME() AS DATE));

GO
--#END [sec].[fn_matched_rules_for]

--#BEGIN [sec].[fn_normalise_login] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:44:01 | chars 658 | sha256 96BC4C0C0E595FDBFAE03A558FBCB22510E50FFAE3A0516EC5A68C51AB1A7185
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_normalise_login (@raw_login NVARCHAR(128))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT CAST(
             UPPER(
               LTRIM(RTRIM(
                 CASE
                   WHEN CHARINDEX('\', t.trimmed) > 0
                        THEN SUBSTRING(t.trimmed, CHARINDEX('\', t.trimmed) + 1, 128)
                   WHEN CHARINDEX('@', t.trimmed) > 0
                        THEN LEFT(t.trimmed, CHARINDEX('@', t.trimmed) - 1)
                   ELSE t.trimmed
                 END
               ))
             ) AS VARCHAR(128)) AS login_name
    FROM (SELECT LTRIM(RTRIM(ISNULL(@raw_login, N''))) AS trimmed) AS t;

GO
--#END [sec].[fn_normalise_login]

--#BEGIN [sec].[fn_access_decision_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:47:43 | chars 2179 | sha256 9BBD11C93F1B95F405B710F3A489D4DF4C1E18D09F5160941B5B69C8F71F3A3C
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_access_decision_for (@flex_user_code VARCHAR(50), @report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT
        CAST(CASE
            WHEN @flex_user_code IS NULL
              OR NOT EXISTS (SELECT 1 FROM sec.employee AS e WHERE e.flex_user_code = @flex_user_code)
                 THEN 'NONE'
            WHEN NOT EXISTS (SELECT 1 FROM sec.report AS p
                             WHERE p.report_code = @report_code AND p.is_active = 1)
                 THEN 'NONE'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'DENY')
                 THEN 'NONE'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'FULL')
                 THEN 'FULL'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'SCOPED')
                 THEN 'SCOPED'
            ELSE 'NONE'
        END AS VARCHAR(20)) AS access_level,
        CAST(
        CASE
            WHEN @flex_user_code IS NULL
              OR NOT EXISTS (SELECT 1 FROM sec.employee AS e WHERE e.flex_user_code = @flex_user_code)
                 THEN 'NO_IDENTITY'
            WHEN NOT EXISTS (SELECT 1 FROM sec.report AS p
                             WHERE p.report_code = @report_code AND p.is_active = 1)
                 THEN 'UNKNOWN_REPORT'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'DENY')
                 THEN 'EXCLUDED_BY_DENY_RULE'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'FULL')
                 THEN 'FULL_ACCESS_RULE'
            WHEN EXISTS (SELECT 1 FROM sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
                         WHERE r.effect = 'SCOPED')
                 THEN 'SCOPED_BY_RULE'
            ELSE 'NO_MATCHING_RULE'
        END AS VARCHAR(40)) AS decision_reason;

GO
--#END [sec].[fn_access_decision_for]

--#BEGIN [sec].[fn_actor_scope_branches_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-09-07 14:49:54 | chars 405 | sha256 16D3E2CC1164DAA34EFCB0B73FB78039D9DFE5AC33DCF48B34CC31DD9B9B9005
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


CREATE FUNCTION [sec].[fn_actor_scope_branches_for] (@flex_user_code VARCHAR(50))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT DISTINCT a.actor_scope_code, ua.attribute_value AS branch_code
    FROM   sec.fn_actor_scope_members_for(@flex_user_code) AS a
    JOIN   sec.user_attribute AS ua
           ON  ua.flex_user_code = a.member_flex_user_code
           AND ua.attribute_code = 'BRANCH';

GO
--#END [sec].[fn_actor_scope_branches_for]

--#BEGIN [sec].[fn_resolve_login] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:44:01 | chars 610 | sha256 2BEC7AE74F4FFEE47A4EBCEBC56427FFFD96E7C32DBFA6942E1582693204B0BC
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_resolve_login (@raw_login NVARCHAR(128))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT TOP (1) x.flex_user_code, x.login_name, x.source
    FROM  sec.fn_normalise_login(@raw_login) AS n
    CROSS APPLY
    (
        SELECT a.flex_user_code, n.login_name, 1 AS priority, 'ALIAS' AS source
        FROM   sec.login_alias AS a
        WHERE  a.login_name = n.login_name AND a.is_active = 1
        UNION ALL
        SELECT e.flex_user_code, n.login_name, 2, 'DIRECTORY'
        FROM   sec.employee AS e
        WHERE  e.login_name = n.login_name
    ) AS x
    ORDER BY x.priority;

GO
--#END [sec].[fn_resolve_login]

--#BEGIN [sec].[fn_rule_matrix_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:47:55 | chars 942 | sha256 FD998828A2D6777A455DE7E7363937A70D16DC4720E4F556084020C4132125D7
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_rule_matrix_for (@flex_user_code VARCHAR(50), @report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT
        r.rule_code,
        MAX(CASE WHEN c.predicate_type = 'CUSTOMER_CLASS'     THEN c.predicate_code END) AS customer_class_code,
        MAX(CASE WHEN c.predicate_type = 'CUSTOMER_PORTFOLIO' THEN c.predicate_code END) AS customer_portfolio_scope,
        MAX(CASE WHEN c.predicate_type = 'PORTFOLIO_SCOPE'    THEN c.predicate_code END) AS portfolio_scope_code,
        MAX(CASE WHEN c.predicate_type = 'INPUT_USER_SCOPE'   THEN c.predicate_code END) AS input_user_scope_code,
        MAX(CASE WHEN c.predicate_type = 'BRANCH_SCOPE'       THEN c.predicate_code END) AS branch_scope_code
    FROM   sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
    LEFT   JOIN sec.access_rule_clause AS c ON c.rule_code = r.rule_code
    WHERE  r.effect = 'SCOPED'
    GROUP BY r.rule_code;

GO
--#END [sec].[fn_rule_matrix_for]

--#BEGIN [sec].[fn_current_employee] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:45:52 | chars 552 | sha256 3126E768A77349A9C3299C05C20C7345689EB6FEB183526F1BBDC586BFB7DEC3
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_current_employee ()
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT r.flex_user_code, r.login_name, r.source
    FROM (
        SELECT CASE
                 WHEN EXISTS (SELECT 1 FROM sec.trusted_caller AS tc
                              WHERE tc.login_name = ORIGINAL_LOGIN() AND tc.is_active = 1)
                 THEN CONVERT(NVARCHAR(128), SESSION_CONTEXT(N'sec.effective_login'))
               END AS asserted_login
    ) AS x
    CROSS APPLY sec.fn_resolve_login(COALESCE(x.asserted_login, ORIGINAL_LOGIN())) AS r;

GO
--#END [sec].[fn_current_employee]

--#BEGIN [sec].[fn_scope_values_for] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-09-07 14:49:59 | chars 1039 | sha256 AD05F4C90989AF5CB9CE4A3B58900DCF97A1286BB2EAE96D50801DF9C358CC7D
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


CREATE FUNCTION [sec].[fn_scope_values_for] (@flex_user_code VARCHAR(50), @report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT DISTINCT c.predicate_type, c.predicate_code, a.member_flex_user_code AS member_value
    FROM   sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
    JOIN   sec.access_rule_clause AS c ON c.rule_code = r.rule_code
    JOIN   sec.fn_actor_scope_members_for(@flex_user_code) AS a
           ON a.actor_scope_code = c.predicate_code
    WHERE  r.effect = 'SCOPED'
      AND  c.predicate_type IN ('PORTFOLIO_SCOPE','INPUT_USER_SCOPE','CUSTOMER_PORTFOLIO')

    UNION ALL

    SELECT DISTINCT c.predicate_type, c.predicate_code, b.branch_code
    FROM   sec.fn_matched_rules_for(@flex_user_code, @report_code) AS r
    JOIN   sec.access_rule_clause AS c ON c.rule_code = r.rule_code
    JOIN   sec.fn_actor_scope_branches_for(@flex_user_code) AS b
           ON b.actor_scope_code = c.predicate_code
    WHERE  r.effect = 'SCOPED'
      AND  c.predicate_type = 'BRANCH_SCOPE';

GO
--#END [sec].[fn_scope_values_for]

--#BEGIN [sec].[fn_access_decision] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:48:11 | chars 510 | sha256 D15EFBA8149D1E6CC56DF730B147D6D879523BF5385F5E0958C878B629DEC654
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_access_decision (@report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT d.access_level, d.decision_reason
    FROM   sec.fn_current_employee() AS me
    CROSS  APPLY sec.fn_access_decision_for(me.flex_user_code, @report_code) AS d

    UNION ALL
    -- an unresolved login yields no employee row at all: emit the deny row
    SELECT CAST('NONE' AS VARCHAR(20)), CAST('NO_IDENTITY' AS VARCHAR(40))
    WHERE  NOT EXISTS (SELECT 1 FROM sec.fn_current_employee());

GO
--#END [sec].[fn_access_decision]

--#BEGIN [sec].[fn_rule_matrix] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-08-29 13:48:11 | chars 382 | sha256 399A28F42598DEE6D39F49DD4BE4247638EE8C71618CD1AB10493CD2E8B26959
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE FUNCTION sec.fn_rule_matrix (@report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT m.rule_code, m.customer_class_code, m.customer_portfolio_scope,
           m.portfolio_scope_code, m.input_user_scope_code, m.branch_scope_code
    FROM   sec.fn_current_employee() AS me
    CROSS  APPLY sec.fn_rule_matrix_for(me.flex_user_code, @report_code) AS m;

GO
--#END [sec].[fn_rule_matrix]

--#BEGIN [sec].[fn_scope_values] | SQL_INLINE_TABLE_VALUED_FUNCTION | modified 2026-09-07 14:50:05 | chars 297 | sha256 FB4F553B464635616E8E9AF56025AF79DC7733F2DE3D5003ED0D1A232B628A4A
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


CREATE FUNCTION [sec].[fn_scope_values] (@report_code VARCHAR(60))
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT v.predicate_type, v.predicate_code, v.member_value
    FROM   sec.fn_current_employee() AS me
    CROSS  APPLY sec.fn_scope_values_for(me.flex_user_code, @report_code) AS v;

GO
--#END [sec].[fn_scope_values]
-- END OF FILE 03_functions.sql
--?>